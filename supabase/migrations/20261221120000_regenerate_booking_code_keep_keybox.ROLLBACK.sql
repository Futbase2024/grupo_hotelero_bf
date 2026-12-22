-- ROLLBACK de 20261221120000_regenerate_booking_code_keep_keybox.sql
-- Restaura EXACTAMENTE la función del 2026-12-21 (leída de producción).
-- ⚠️ Vuelve a poner un keybox_code aleatorio al regenerar (no coincide con la
-- caja física). Solo si el cambio rompe algo.

BEGIN;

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

COMMIT;
