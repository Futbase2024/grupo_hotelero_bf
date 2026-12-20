-- ============================================================================
-- claim_booking_by_code: traslada el chat y las notificaciones al nuevo titular
-- ----------------------------------------------------------------------------
-- Contexto (R10 del inventario de infra-proyectos, 2026-12-20): la app deja de
-- usar cuentas con el email del huésped y una contraseña común. El huésped
-- entra siempre con una sesión anónima y canjea el código con este RPC, que ya
-- pasaba la reserva a la sesión que lo canjea.
--
-- Problema que resuelve: si el huésped cambia de móvil o reinstala la app,
-- vuelve a entrar con OTRA sesión anónima. El RPC le pasaba la reserva, pero su
-- conversación, sus mensajes, sus notificaciones y sus peticiones de extras
-- seguían a nombre de la sesión anterior: perdía el chat (messages_insert exige
-- ser participante).
--
-- Cambio: al pasar la reserva de un titular anterior a la sesión actual,
-- traslada a la sesión actual, SOLO PARA ESA RESERVA:
--   - su participación en las conversaciones de la reserva (sin duplicar) y
--     los mensajes que envió en ellas;
--   - sus guest_notifications y extra_requests de la reserva.
-- Igual que ya hace assign_primary_guest_to_booking. No traslada nada si el
-- titular anterior o la sesión actual son staff/admin. El resto del RPC
-- (validaciones, errores y respuesta) no cambia.
--
-- Compatible con la app publicada: aplicar ANTES de publicar la versión nueva.
-- Rollback: 20261220130000_claim_booking_by_code_traslada_datos.ROLLBACK.sql
-- ============================================================================

BEGIN;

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

    UPDATE public.bookings
    SET primary_guest_user_id = v_uid,
        guest_email = CASE
            WHEN p_email IS NOT NULL AND v_email <> '' THEN v_email
            ELSE guest_email
        END,
        code_first_used_at = coalesce(code_first_used_at, now())
    WHERE id = v_booking.id
    RETURNING * INTO v_booking;

    -- Traslado de los datos de ESTA reserva del titular anterior al actual.
    IF v_prev IS NOT NULL
       AND v_prev <> v_uid
       AND NOT EXISTS (SELECT 1 FROM public.user_roles r
                        WHERE r.user_id IN (v_prev, v_uid)
                          AND r.role IN ('admin', 'staff')) THEN

        UPDATE public.conversation_participants cp
           SET user_id = v_uid
         WHERE cp.user_id = v_prev
           AND cp.conversation_id IN (SELECT c.id FROM public.conversations c
                                       WHERE c.booking_id = v_booking.id)
           AND NOT EXISTS (SELECT 1 FROM public.conversation_participants x
                            WHERE x.conversation_id = cp.conversation_id
                              AND x.user_id = v_uid);

        DELETE FROM public.conversation_participants cp
         WHERE cp.user_id = v_prev
           AND cp.conversation_id IN (SELECT c.id FROM public.conversations c
                                       WHERE c.booking_id = v_booking.id);

        UPDATE public.messages m
           SET sender_user_id = v_uid
         WHERE m.sender_user_id = v_prev
           AND m.conversation_id IN (SELECT c.id FROM public.conversations c
                                      WHERE c.booking_id = v_booking.id);

        UPDATE public.guest_notifications
           SET user_id = v_uid
         WHERE user_id = v_prev
           AND booking_id = v_booking.id;

        UPDATE public.extra_requests
           SET user_id = v_uid
         WHERE user_id = v_prev
           AND booking_id = v_booking.id;
    END IF;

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

REVOKE EXECUTE ON FUNCTION public.claim_booking_by_code(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_booking_by_code(text, text) TO authenticated, service_role;

COMMIT;

-- ── Comprobación tras aplicar (solo lectura) ────────────────────────────────
-- SELECT prosrc LIKE '%v_prev%' AND prosrc LIKE '%guest_notifications%'
--   FROM pg_proc WHERE proname = 'claim_booking_by_code';                   → true
-- SELECT array_to_string(proacl, ',') FROM pg_proc WHERE proname = 'claim_booking_by_code';
--   → postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres
