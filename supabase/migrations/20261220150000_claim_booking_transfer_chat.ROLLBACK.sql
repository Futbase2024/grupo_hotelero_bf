-- ROLLBACK de 20261220150000_claim_booking_transfer_chat.sql
-- Restaura claim_booking_by_code EXACTAMENTE como la dejó 20261220140000
-- (registro en audit_log y regla del chat sin huésped, sin traslado) y borra
-- el helper private.log_booking_guest_event_extra.
-- No deshace datos: las participaciones, mensajes y notificaciones ya
-- trasladadas se quedan a nombre del nuevo titular (cada traslado está en
-- audit_log, action = 'booking_claimed', details.transfer).

BEGIN;

-- Validaciones, errores y respuesta: iguales que en producción.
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

DROP FUNCTION IF EXISTS private.log_booking_guest_event_extra(text, uuid, uuid, uuid, text, jsonb);

COMMIT;
