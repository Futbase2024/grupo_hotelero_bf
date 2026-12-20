-- ============================================================================
-- Códigos de reserva: generador criptográfico, permisos, regeneración que
-- expulsa al titular y registro de cada canje
-- ----------------------------------------------------------------------------
-- Contexto (revisión del 2026-12-20, previa a R10): el código de reserva va a
-- ser la credencial del huésped. Esta migración endurece lo que se puede
-- endurecer YA, sin cambiar la app publicada (1.0.53) ni la del hotfix.
--
-- 1. generate_unique_booking_code usa extensions.gen_random_bytes (CSPRNG) en
--    lugar de random(). Mismo formato BF-XXXX-XXXX, mismo alfabeto de 32
--    símbolos (byte % 32 no tiene sesgo). generate_booking_code (sin uso)
--    delega en ella.
-- 2. Permisos: generate_booking_code, generate_unique_booking_code y
--    assign_primary_guest dejan de ser ejecutables por PUBLIC/anon/
--    authenticated (solo service_role). Ninguna versión de la app ni de las
--    Edge Functions las llama (comprobado en todas las ramas y en el historial);
--    create_booking_with_code y regenerate_booking_code las llaman como
--    SECURITY DEFINER (propietario postgres) y no se ven afectadas.
-- 3. regenerate_booking_code, además del código y la caja de llaves:
--    - quita al titular (primary_guest_user_id = NULL, previous_guest_user_id
--      = NULL) y pone code_first_used_at = NULL ("código nuevo sin usar");
--    - saca al titular anterior (si no es staff) del chat de la reserva.
--    Para que eso sirva de algo:
--    - assign_primary_guest_to_booking (reclamo SOLO con el booking_id, que la
--      app hace al arrancar si la reserva está sin titular) deja de funcionar
--      para huéspedes mientras code_first_used_at sea NULL: tras regenerar,
--      solo entra quien tenga el código NUEVO. El flujo de corrección de email
--      del staff no cambia (no toca code_first_used_at).
--    - claim_booking_by_code mete al nuevo titular como huésped en el chat de
--      la reserva SOLO si ese chat se ha quedado sin huésped (lo que deja la
--      regeneración). Hoy no hay ninguno así (0 de 310), así que en el uso
--      normal no cambia nada: canjear un código ajeno NO da acceso al chat.
-- 4. Registro en audit_log:
--    - 'booking_claimed': cada canje correcto con claim_booking_by_code, cambie
--      o no el titular (titular anterior, nuevo, si cambió, IP, user-agent).
--    - 'booking_primary_guest_changed': cualquier otro cambio de titular
--      (assign_primary_guest_to_booking, corrección de email, regeneración,
--      staff), por trigger.
--    El registro nunca hace fallar la operación (si falla, solo avisa).
--    Limitación: la regeneración entra por la Edge Function admin-panel con
--    service_role, así que el registro no sabe QUÉ admin la pidió (reason =
--    'regenerate_booking_code', role = service_role).
--
-- Compatible con la app publicada. Se puede aplicar ya.
-- ⚠️ La migración 20261220130000 (rama del hotfix, NO aplicada) reemplaza
--    claim_booking_by_code entera: si se retoma, debe partir de la versión de
--    esta migración (registro y chat huérfano).
-- Rollback: 20261220140000_booking_codes_hardening.ROLLBACK.sql
-- ============================================================================

BEGIN;

-- ── 1. Generador criptográfico ──────────────────────────────────────────────

CREATE OR REPLACE FUNCTION public.generate_unique_booking_code()
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
  v_chars    constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; -- 32 símbolos, sin O,0,I,1
  v_bytes    bytea;
  v_body     text;
  v_code     text;
  v_attempts int := 0;
BEGIN
  LOOP
    v_attempts := v_attempts + 1;
    IF v_attempts > 100 THEN
      RAISE EXCEPTION 'No se pudo generar un código único después de 100 intentos';
    END IF;

    -- 8 bytes del CSPRNG; 256 es múltiplo de 32, así que byte % 32 es uniforme.
    v_bytes := extensions.gen_random_bytes(8);
    v_body  := '';
    FOR i IN 0..7 LOOP
      v_body := v_body || substr(v_chars, (get_byte(v_bytes, i) % 32) + 1, 1);
    END LOOP;

    -- Formato: BF-XXXX-XXXX
    v_code := 'BF-' || substr(v_body, 1, 4) || '-' || substr(v_body, 5, 4);

    IF NOT EXISTS (SELECT 1 FROM public.bookings WHERE booking_code = v_code) THEN
      RETURN v_code;
    END IF;
  END LOOP;
END;
$function$;

CREATE OR REPLACE FUNCTION public.generate_booking_code()
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  -- Sin uso. Se mantiene por compatibilidad y delega en el generador seguro.
  RETURN public.generate_unique_booking_code();
END;
$function$;

-- ── 2. Permisos ─────────────────────────────────────────────────────────────

REVOKE EXECUTE ON FUNCTION public.generate_unique_booking_code() FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.generate_unique_booking_code() TO service_role;

REVOKE EXECUTE ON FUNCTION public.generate_booking_code() FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.generate_booking_code() TO service_role;

REVOKE EXECUTE ON FUNCTION public.assign_primary_guest(text) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.assign_primary_guest(text) TO service_role;

-- ── 4a. Registro (helper y trigger) ─────────────────────────────────────────

CREATE OR REPLACE FUNCTION private.log_booking_guest_event(
  p_action     text,
  p_booking_id uuid,
  p_prev       uuid,
  p_new        uuid,
  p_reason     text
)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_headers jsonb;
  v_ip      text;
BEGIN
  BEGIN
    v_headers := nullif(current_setting('request.headers', true), '')::jsonb;
  EXCEPTION WHEN others THEN
    v_headers := NULL;
  END;

  v_ip := coalesce(
    nullif(v_headers ->> 'cf-connecting-ip', ''),
    nullif(btrim(split_part(coalesce(v_headers ->> 'x-forwarded-for', ''), ',', 1)), ''),
    nullif(v_headers ->> 'x-real-ip', '')
  );

  INSERT INTO public.audit_log (action, table_name, record_id, user_id, details)
  VALUES (
    p_action,
    'bookings',
    p_booking_id,
    auth.uid(),
    jsonb_build_object(
      'previous_user_id', p_prev,
      'new_user_id',      p_new,
      'changed',          p_prev IS DISTINCT FROM p_new,
      'reason',           p_reason,
      'role',             auth.role(),
      'ip',               v_ip,
      'user_agent',       left(v_headers ->> 'user-agent', 300)
    )
  );
EXCEPTION WHEN others THEN
  -- El registro nunca debe impedir el canje ni la regeneración.
  RAISE WARNING 'log_booking_guest_event: %', SQLERRM;
END;
$function$;

REVOKE EXECUTE ON FUNCTION private.log_booking_guest_event(text, uuid, uuid, uuid, text) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.trg_log_primary_guest_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_reason text := nullif(current_setting('bf.primary_guest_change_reason', true), '');
BEGIN
  -- claim_booking_by_code registra su propio evento ('booking_claimed').
  IF v_reason = 'claim_booking_by_code' THEN
    RETURN NULL;
  END IF;

  PERFORM private.log_booking_guest_event(
    'booking_primary_guest_changed',
    NEW.id,
    OLD.primary_guest_user_id,
    NEW.primary_guest_user_id,
    v_reason
  );
  RETURN NULL;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.trg_log_primary_guest_change() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_log_primary_guest_change ON public.bookings;
CREATE TRIGGER trg_log_primary_guest_change
  AFTER UPDATE OF primary_guest_user_id ON public.bookings
  FOR EACH ROW
  WHEN (OLD.primary_guest_user_id IS DISTINCT FROM NEW.primary_guest_user_id)
  EXECUTE FUNCTION public.trg_log_primary_guest_change();

-- ── 3a. regenerate_booking_code ─────────────────────────────────────────────

CREATE OR REPLACE FUNCTION public.regenerate_booking_code(p_booking_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_booking_code text;
  v_keybox_code  text;
  v_prev         uuid;
BEGIN
  IF NOT (public.is_staff() OR auth.role() = 'service_role') THEN
    RAISE EXCEPTION 'not_allowed: se requiere rol staff';
  END IF;

  SELECT primary_guest_user_id INTO v_prev
    FROM public.bookings
   WHERE id = p_booking_id
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'booking_not_found';
  END IF;

  v_booking_code := public.generate_unique_booking_code();
  v_keybox_code  := public.generate_unique_keybox_code();

  PERFORM set_config('bf.primary_guest_change_reason', 'regenerate_booking_code', true);

  -- Código nuevo y sin titular: solo entra quien tenga el código nuevo.
  UPDATE public.bookings
     SET booking_code           = v_booking_code,
         keybox_code            = v_keybox_code,
         code_sent_at           = NULL,
         code_first_used_at     = NULL,
         primary_guest_user_id  = NULL,
         previous_guest_user_id = NULL
   WHERE id = p_booking_id;

  PERFORM set_config('bf.primary_guest_change_reason', '', true);

  -- El titular anterior sale del chat de esta reserva (sus mensajes se quedan).
  -- Quien canjee el código nuevo entra en ese chat (ver claim_booking_by_code).
  IF v_prev IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.user_roles r
                      WHERE r.user_id = v_prev AND r.role IN ('admin', 'staff')) THEN
    DELETE FROM public.conversation_participants cp
     WHERE cp.user_id = v_prev
       AND cp.role = 'guest'
       AND cp.conversation_id IN (SELECT c.id FROM public.conversations c
                                   WHERE c.booking_id = p_booking_id);
  END IF;

  RETURN jsonb_build_object('booking_code', v_booking_code, 'keybox_code', v_keybox_code);
END;
$function$;

-- ── 3b. assign_primary_guest_to_booking: sin reclamo por id tras regenerar ───

CREATE OR REPLACE FUNCTION public.assign_primary_guest_to_booking(p_booking_id uuid, p_user_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_booking_record RECORD;
  v_previous_user_id uuid;
BEGIN
  IF NOT (public.is_staff() OR auth.role() = 'service_role' OR p_user_id = auth.uid()) THEN
    RAISE EXCEPTION 'not_allowed';
  END IF;

  SELECT id, primary_guest_user_id, previous_guest_user_id, guest_email, status, code_first_used_at
    INTO v_booking_record
    FROM bookings
   WHERE id = p_booking_id;

  IF NOT FOUND THEN RAISE EXCEPTION 'Booking not found'; END IF;
  IF v_booking_record.primary_guest_user_id = p_user_id THEN RETURN; END IF;

  -- Un huésped solo puede reclamar por id una reserva cuyo código ya se ha
  -- canjeado. Tras regenerar el código (code_first_used_at = NULL) hay que
  -- entrar con el código nuevo (claim_booking_by_code).
  IF NOT (public.is_staff() OR auth.role() = 'service_role')
     AND v_booking_record.code_first_used_at IS NULL THEN
    RAISE EXCEPTION 'code_claim_required' USING ERRCODE = '42501';
  END IF;

  IF v_booking_record.primary_guest_user_id IS NOT NULL
     AND v_booking_record.primary_guest_user_id <> p_user_id
     AND NOT public.is_staff() THEN
    RAISE EXCEPTION 'booking already claimed';
  END IF;

  IF v_booking_record.status NOT IN ('confirmed', 'checked_in') THEN
    RAISE EXCEPTION 'Booking status does not allow update';
  END IF;

  v_previous_user_id := v_booking_record.previous_guest_user_id;

  UPDATE bookings
     SET primary_guest_user_id  = p_user_id,
         previous_guest_user_id = NULL
   WHERE id = p_booking_id;

  IF v_previous_user_id IS NOT NULL AND v_previous_user_id <> p_user_id THEN
    UPDATE conversation_participants cp
       SET user_id = p_user_id
     WHERE cp.user_id = v_previous_user_id
       AND cp.conversation_id IN (SELECT id FROM conversations WHERE booking_id = p_booking_id)
       AND NOT EXISTS (
         SELECT 1 FROM conversation_participants x
          WHERE x.conversation_id = cp.conversation_id
            AND x.user_id = p_user_id
       );

    DELETE FROM conversation_participants cp
     WHERE cp.user_id = v_previous_user_id
       AND cp.conversation_id IN (SELECT id FROM conversations WHERE booking_id = p_booking_id);

    UPDATE messages m
       SET sender_user_id = p_user_id
     WHERE m.sender_user_id = v_previous_user_id
       AND m.conversation_id IN (SELECT id FROM conversations WHERE booking_id = p_booking_id);

    UPDATE guest_notifications
       SET user_id = p_user_id
     WHERE user_id = v_previous_user_id
       AND booking_id = p_booking_id;

    UPDATE extra_requests
       SET user_id = p_user_id
     WHERE user_id = v_previous_user_id
       AND booking_id = p_booking_id;
  END IF;
END;
$function$;

-- ── 3c + 4b. claim_booking_by_code: registro y chat huérfano ────────────────
-- Validaciones, errores y respuesta: SIN CAMBIOS respecto a producción.

CREATE OR REPLACE FUNCTION public.claim_booking_by_code(p_code text, p_email text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
    v_uid     uuid := auth.uid();
    v_code    text := upper(btrim(coalesce(p_code, '')));
    v_email   text := lower(btrim(coalesce(p_email, '')));
    v_booking public.bookings%ROWTYPE;
    v_prev    uuid;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'no_session';
    END IF;

    IF v_code = '' THEN
        RAISE EXCEPTION 'booking_not_found';
    END IF;

    SELECT * INTO v_booking
    FROM public.bookings
    WHERE booking_code = v_code;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'booking_not_found';
    END IF;

    IF v_booking.status = 'cancelled' OR v_booking.booking_status = 'cancelled' THEN
        RAISE EXCEPTION 'code_expired:booking_cancelled';
    END IF;

    IF v_booking.status IS NOT NULL
       AND v_booking.status NOT IN ('confirmed', 'checked_in') THEN
        RAISE EXCEPTION 'code_expired:stay_finished';
    END IF;

    IF v_booking.booking_status = 'closed' THEN
        RAISE EXCEPTION 'code_expired:stay_finished';
    END IF;

    IF v_booking.checkout_date IS NOT NULL
       AND now() >= public.booking_access_ends_at(v_booking.property_id, v_booking.checkout_date) THEN
        RAISE EXCEPTION 'code_expired:stay_finished';
    END IF;

    IF p_email IS NOT NULL AND v_booking.guest_email IS NOT NULL THEN
        IF lower(btrim(v_booking.guest_email)) <> v_email THEN
            RAISE EXCEPTION 'email_mismatch';
        END IF;
    END IF;

    v_prev := v_booking.primary_guest_user_id;

    PERFORM set_config('bf.primary_guest_change_reason', 'claim_booking_by_code', true);

    UPDATE public.bookings
    SET primary_guest_user_id = v_uid,
        guest_email = CASE
            WHEN p_email IS NOT NULL AND v_email <> '' THEN v_email
            ELSE guest_email
        END,
        code_first_used_at = coalesce(code_first_used_at, now())
    WHERE id = v_booking.id
    RETURNING * INTO v_booking;

    PERFORM set_config('bf.primary_guest_change_reason', '', true);

    -- Chat que se ha quedado sin huésped (tras regenerar el código): entra el
    -- nuevo titular. Si el chat ya tiene huésped, no se toca.
    IF NOT EXISTS (SELECT 1 FROM public.user_roles r
                    WHERE r.user_id = v_uid AND r.role IN ('admin', 'staff')) THEN
        INSERT INTO public.conversation_participants (conversation_id, user_id, role)
        SELECT c.id, v_uid, 'guest'
          FROM public.conversations c
         WHERE c.booking_id = v_booking.id
           AND NOT EXISTS (SELECT 1 FROM public.conversation_participants p
                            WHERE p.conversation_id = c.id
                              AND (p.role = 'guest' OR p.user_id = v_uid));
    END IF;

    PERFORM private.log_booking_guest_event(
        'booking_claimed', v_booking.id, v_prev, v_uid, 'claim_booking_by_code');

    RETURN jsonb_build_object(
        'id',                v_booking.id,
        'property_id',       v_booking.property_id,
        'unit_id',           v_booking.unit_id,
        'booking_code',      v_booking.booking_code,
        'guest_first_name',  v_booking.guest_first_name,
        'last_name',         v_booking.last_name,
        'guest_email',       v_booking.guest_email,
        'num_guests',        v_booking.num_guests,
        'checkin_date',      v_booking.checkin_date,
        'checkout_date',     v_booking.checkout_date,
        'status',            v_booking.status,
        'code_first_used_at', v_booking.code_first_used_at
    );
END;
$function$;

COMMIT;

-- ── Comprobación tras aplicar (solo lectura) ────────────────────────────────
-- SELECT proname, array_to_string(proacl, ',') FROM pg_proc
--  WHERE pronamespace = 'public'::regnamespace
--    AND proname IN ('generate_unique_booking_code','generate_booking_code','assign_primary_guest');
--   → las tres: postgres=X/postgres,service_role=X/postgres
-- SELECT prosrc LIKE '%gen_random_bytes%' FROM pg_proc WHERE proname = 'generate_unique_booking_code'; → true
-- SELECT prosrc LIKE '%primary_guest_user_id  = NULL%' FROM pg_proc WHERE proname = 'regenerate_booking_code'; → true
-- SELECT prosrc LIKE '%code_claim_required%' FROM pg_proc WHERE proname = 'assign_primary_guest_to_booking'; → true
-- SELECT prosrc LIKE '%log_booking_guest_event%' FROM pg_proc WHERE proname = 'claim_booking_by_code'; → true
-- SELECT tgname FROM pg_trigger WHERE tgrelid = 'public.bookings'::regclass
--    AND tgname = 'trg_log_primary_guest_change';                         → 1 fila
-- Tras el primer login real: SELECT action, details FROM audit_log
--  WHERE action IN ('booking_claimed','booking_primary_guest_changed') ORDER BY created_at DESC LIMIT 5;
