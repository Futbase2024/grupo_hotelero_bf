-- ============================================================================
-- claim_booking_by_code: el chat de la reserva pasa al nuevo titular
-- ----------------------------------------------------------------------------
-- Contexto (R10, 1.0.56, 2026-12-20): el huésped entra con una sesión anónima
-- y el código de reserva es la credencial. Si reinstala la app o cambia de
-- móvil, entra con OTRA sesión; el canje le da la reserva, pero el chat seguía
-- a nombre de la sesión anterior: veía la conversación sin poder leerla ni
-- escribir (messages exige ser participante) y sus mensajes antiguos le salían
-- como recibidos (la app compara sender_user_id con su uid).
--
-- Decisión del usuario: quien canjea el código ya obtiene la reserva y el
-- código de la caja de llaves, así que negarle el chat apenas protege y deja
-- sin chat a huéspedes legítimos.
--
-- Cambio (parte de la versión de claim_booking_by_code de 20261220140000; el
-- resto de la función, sus validaciones, errores y respuesta, no cambia):
-- al canjear, SOLO PARA ESA RESERVA, se pasa al nuevo titular:
--   - la participación como huésped en las conversaciones de la reserva
--     (conserva no leídos y última lectura; una por conversación);
--   - la autoría de los mensajes que el huésped anterior envió en ellas;
--   - las notificaciones del huésped anterior de esa reserva: las que llevan
--     booking_id y las de chat (sin booking_id, con data->>'conversation_id'
--     de una conversación de la reserva).
-- "Huésped anterior" = el titular anterior y cualquier otro participante
-- 'guest' de esas conversaciones (sesiones intermedias que no se trasladaron).
-- NUNCA si el titular anterior o el nuevo es staff/admin: en ese caso solo se
-- aplica la regla de 20261220140000 (chat sin huésped → entra el titular).
-- No se tocan extra_requests (sus políticas dependen de la reserva, no de
-- user_id) ni a los participantes staff.
--
-- Registro: el evento 'booking_claimed' de audit_log incluye ahora
-- details.transfer = {from, participants, messages, notifications}, o
-- {error} si el traslado falló. El traslado va en un bloque aparte: si falla,
-- se deshace solo el traslado y el canje sigue adelante.
--
-- Compatible con la app publicada (1.0.53) y con la 1.0.56.
-- Rollback: 20261220150000_claim_booking_transfer_chat.ROLLBACK.sql
-- ============================================================================

BEGIN;

-- ── Helper de registro con datos extra ──────────────────────────────────────
-- Igual que private.log_booking_guest_event (20261220140000), con un jsonb
-- adicional que se mezcla en details.

CREATE OR REPLACE FUNCTION private.log_booking_guest_event_extra(
  p_action     text,
  p_booking_id uuid,
  p_prev       uuid,
  p_new        uuid,
  p_reason     text,
  p_extra      jsonb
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
    ) || coalesce(p_extra, '{}'::jsonb)
  );
EXCEPTION WHEN others THEN
  -- El registro nunca debe impedir el canje.
  RAISE WARNING 'log_booking_guest_event_extra: %', SQLERRM;
END;
$function$;

REVOKE EXECUTE ON FUNCTION private.log_booking_guest_event_extra(text, uuid, uuid, uuid, text, jsonb)
  FROM PUBLIC, anon, authenticated;

-- ── claim_booking_by_code ───────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION public.claim_booking_by_code(p_code text, p_email text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
    v_uid       uuid := auth.uid();
    v_code      text := upper(btrim(coalesce(p_code, '')));
    v_email     text := lower(btrim(coalesce(p_email, '')));
    v_booking   public.bookings%ROWTYPE;
    v_prev      uuid;
    v_uid_staff boolean;
    v_prev_staff boolean;
    v_convs     uuid[];
    v_old       uuid[];
    v_n_part    int := 0;
    v_n_msg     int := 0;
    v_n_notif   int := 0;
    v_transfer  jsonb := NULL;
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

    v_uid_staff := EXISTS (SELECT 1 FROM public.user_roles r
                            WHERE r.user_id = v_uid AND r.role IN ('admin', 'staff'));
    v_prev_staff := v_prev IS NOT NULL
                    AND EXISTS (SELECT 1 FROM public.user_roles r
                                 WHERE r.user_id = v_prev AND r.role IN ('admin', 'staff'));

    v_convs := ARRAY(SELECT c.id FROM public.conversations c WHERE c.booking_id = v_booking.id);

    -- Traslado del chat y las notificaciones de ESTA reserva al nuevo titular.
    IF NOT v_uid_staff AND NOT v_prev_staff THEN
        -- Huéspedes anteriores: el titular anterior y los participantes
        -- 'guest' de las conversaciones de la reserva, salvo el nuevo y staff.
        v_old := ARRAY(
            SELECT DISTINCT s.u
              FROM (SELECT v_prev AS u
                    UNION
                    SELECT p.user_id FROM public.conversation_participants p
                     WHERE p.conversation_id = ANY (v_convs) AND p.role = 'guest') s
             WHERE s.u IS NOT NULL
               AND s.u <> v_uid
               AND NOT EXISTS (SELECT 1 FROM public.user_roles r
                                WHERE r.user_id = s.u AND r.role IN ('admin', 'staff')));

        IF cardinality(v_old) > 0 THEN
            BEGIN
                -- Una participación por conversación pasa al nuevo titular
                -- (prioridad: la del titular anterior, luego la más reciente).
                UPDATE public.conversation_participants cp
                   SET user_id = v_uid
                  FROM (SELECT DISTINCT ON (p.conversation_id) p.conversation_id, p.user_id
                          FROM public.conversation_participants p
                         WHERE p.conversation_id = ANY (v_convs)
                           AND p.role = 'guest'
                           AND p.user_id = ANY (v_old)
                           AND NOT EXISTS (SELECT 1 FROM public.conversation_participants x
                                            WHERE x.conversation_id = p.conversation_id
                                              AND x.user_id = v_uid)
                         ORDER BY p.conversation_id,
                                  (p.user_id = v_prev) DESC NULLS LAST,
                                  p.last_read_at DESC NULLS LAST) pick
                 WHERE cp.conversation_id = pick.conversation_id
                   AND cp.user_id = pick.user_id;
                GET DIAGNOSTICS v_n_part = ROW_COUNT;

                -- Los demás huéspedes anteriores salen del chat de la reserva.
                DELETE FROM public.conversation_participants cp
                 WHERE cp.conversation_id = ANY (v_convs)
                   AND cp.role = 'guest'
                   AND cp.user_id = ANY (v_old);

                UPDATE public.messages m
                   SET sender_user_id = v_uid
                 WHERE m.conversation_id = ANY (v_convs)
                   AND m.sender_user_id = ANY (v_old);
                GET DIAGNOSTICS v_n_msg = ROW_COUNT;

                UPDATE public.guest_notifications n
                   SET user_id = v_uid
                 WHERE n.user_id = ANY (v_old)
                   AND (n.booking_id = v_booking.id
                        OR (n.booking_id IS NULL
                            AND n.data ->> 'conversation_id' = ANY (v_convs::text[])));
                GET DIAGNOSTICS v_n_notif = ROW_COUNT;

                v_transfer := jsonb_build_object(
                    'from',          to_jsonb(v_old),
                    'participants',  v_n_part,
                    'messages',      v_n_msg,
                    'notifications', v_n_notif);
            EXCEPTION WHEN others THEN
                -- Se deshace solo el traslado; el canje sigue adelante.
                RAISE WARNING 'claim_booking_by_code: traslado fallido: %', SQLERRM;
                v_transfer := jsonb_build_object('from', to_jsonb(v_old), 'error', SQLERRM);
            END;
        END IF;
    END IF;

    -- Chat que sigue sin huésped (p. ej. tras regenerar el código): entra el
    -- nuevo titular. Si el chat ya tiene huésped, no se toca.
    IF NOT v_uid_staff THEN
        INSERT INTO public.conversation_participants (conversation_id, user_id, role)
        SELECT c.id, v_uid, 'guest'
          FROM public.conversations c
         WHERE c.booking_id = v_booking.id
           AND NOT EXISTS (SELECT 1 FROM public.conversation_participants p
                            WHERE p.conversation_id = c.id
                              AND (p.role = 'guest' OR p.user_id = v_uid));
    END IF;

    PERFORM private.log_booking_guest_event_extra(
        'booking_claimed', v_booking.id, v_prev, v_uid, 'claim_booking_by_code',
        CASE WHEN v_transfer IS NULL THEN '{}'::jsonb
             ELSE jsonb_build_object('transfer', v_transfer) END);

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
-- SELECT prosrc LIKE '%log_booking_guest_event_extra%' AND prosrc LIKE '%guest_notifications%'
--   FROM pg_proc WHERE proname = 'claim_booking_by_code';                  → true
-- SELECT array_to_string(proacl, ',') FROM pg_proc WHERE proname = 'claim_booking_by_code';
--   → postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres
-- SELECT array_to_string(proacl, ',') FROM pg_proc WHERE proname = 'log_booking_guest_event_extra';
--   → postgres=X/postgres
-- Tras un canje real desde otro dispositivo:
-- SELECT created_at, details FROM audit_log WHERE action = 'booking_claimed'
--  AND details ? 'transfer' ORDER BY created_at DESC LIMIT 5;
