-- ROLLBACK de 20261220140000_booking_codes_hardening.sql
-- Restaura EXACTAMENTE el estado del 2026-12-20 (leído de producción antes del
-- cambio): generador con random(), permisos anteriores, regenerate_booking_code
-- sin expulsar al titular, assign_primary_guest_to_booking y
-- claim_booking_by_code sin registro, y sin trigger de registro.
-- No deshace datos: los códigos ya regenerados, los participantes ya sacados
-- del chat y las filas de audit_log se quedan como están.
-- ⚠️ Vuelve a dejar el reclamo por booking_id abierto tras regenerar y el
-- generador no criptográfico. Solo si la migración rompe algo.

BEGIN;

DROP TRIGGER IF EXISTS trg_log_primary_guest_change ON public.bookings;
DROP FUNCTION IF EXISTS public.trg_log_primary_guest_change();

CREATE OR REPLACE FUNCTION public.generate_unique_booking_code()
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_code text;
  v_attempts int := 0;
  v_chars text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_char1 char;
  v_char2 char;
  v_char3 char;
  v_char4 char;
  v_char5 char;
  v_char6 char;
  v_char7 char;
  v_char8 char;
begin
  loop
    v_attempts := v_attempts + 1;
    if v_attempts > 100 then
      raise exception 'No se pudo generar un código único después de 100 intentos';
    end if;

    -- Generar 8 caracteres aleatorios
    v_char1 := substr(v_chars, floor(random() * length(v_chars) + 1)::int, 1);
    v_char2 := substr(v_chars, floor(random() * length(v_chars) + 1)::int, 1);
    v_char3 := substr(v_chars, floor(random() * length(v_chars) + 1)::int, 1);
    v_char4 := substr(v_chars, floor(random() * length(v_chars) + 1)::int, 1);
    v_char5 := substr(v_chars, floor(random() * length(v_chars) + 1)::int, 1);
    v_char6 := substr(v_chars, floor(random() * length(v_chars) + 1)::int, 1);
    v_char7 := substr(v_chars, floor(random() * length(v_chars) + 1)::int, 1);
    v_char8 := substr(v_chars, floor(random() * length(v_chars) + 1)::int, 1);

    -- Construir código: BF-XXXX-XXXX
    v_code := 'BF-' || v_char1 || v_char2 || v_char3 || v_char4 || '-' || v_char5 || v_char6 || v_char7 || v_char8;

    -- Verificar que no existe
    if not exists (select 1 from public.bookings where booking_code = v_code) then
      return v_code;
    end if;
  end loop;
end;
$function$;

CREATE OR REPLACE FUNCTION public.generate_booking_code()
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_chars  text    := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; -- sin O,0,I,1
  v_code   text;
  v_exists boolean := true;
  v_part1  text;
  v_part2  text;
  v_tries  int     := 0;
BEGIN
  WHILE v_exists AND v_tries < 100 LOOP
    -- Generar dos bloques de 4 caracteres aleatorios
    v_part1 := '';
    v_part2 := '';
    FOR i IN 1..4 LOOP
      v_part1 := v_part1 || substr(v_chars, floor(random() * length(v_chars) + 1)::int, 1);
      v_part2 := v_part2 || substr(v_chars, floor(random() * length(v_chars) + 1)::int, 1);
    END LOOP;
    v_code := 'BF-' || v_part1 || '-' || v_part2;

    -- Verificar unicidad global
    SELECT EXISTS(SELECT 1 FROM bookings WHERE booking_code = v_code) INTO v_exists;
    v_tries := v_tries + 1;
  END LOOP;

  IF v_exists THEN
    RAISE EXCEPTION 'No se pudo generar un código único tras 100 intentos';
  END IF;

  RETURN v_code;
END;
$function$;

-- Permisos anteriores
GRANT EXECUTE ON FUNCTION public.generate_unique_booking_code() TO PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.generate_booking_code() TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.assign_primary_guest(text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.regenerate_booking_code(p_booking_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_booking_code text; v_keybox_code text;
begin
  if not (public.is_staff() or auth.role() = 'service_role') then raise exception 'not_allowed: se requiere rol staff'; end if;
  v_booking_code := public.generate_unique_booking_code();
  v_keybox_code := public.generate_unique_keybox_code();
  update public.bookings set booking_code = v_booking_code, keybox_code = v_keybox_code, code_sent_at = null where id = p_booking_id;
  if not found then raise exception 'booking_not_found'; end if;
  return jsonb_build_object('booking_code', v_booking_code, 'keybox_code', v_keybox_code);
end; $function$;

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

  SELECT id, primary_guest_user_id, previous_guest_user_id, guest_email, status
    INTO v_booking_record
    FROM bookings
   WHERE id = p_booking_id;

  IF NOT FOUND THEN RAISE EXCEPTION 'Booking not found'; END IF;
  IF v_booking_record.primary_guest_user_id = p_user_id THEN RETURN; END IF;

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

    UPDATE public.bookings
    SET primary_guest_user_id = v_uid,
        guest_email = CASE
            WHEN p_email IS NOT NULL AND v_email <> '' THEN v_email
            ELSE guest_email
        END,
        code_first_used_at = coalesce(code_first_used_at, now())
    WHERE id = v_booking.id
    RETURNING * INTO v_booking;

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

-- El helper se borra al final (claim ya no lo usa).
DROP FUNCTION IF EXISTS private.log_booking_guest_event(text, uuid, uuid, uuid, text);

COMMIT;
