-- Rollback de 20261204100000_submit_guest_checkin_require_documents.sql
-- ⚠️ El huésped vuelve a poder enviar el check-in sin todos los documentos.

CREATE OR REPLACE FUNCTION public.submit_guest_checkin(p_booking_id uuid, p_signature_svg text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_existing_checkin_id UUID;
  v_primary_guest_user_id UUID;
  v_auto_validate BOOLEAN;
  v_checkin_date DATE;
  v_timezone TEXT;
  v_is_late BOOLEAN;
  v_checkin_id UUID;
BEGIN
  IF NOT (public.is_staff() OR auth.role() = 'service_role' OR EXISTS (
      SELECT 1 FROM bookings WHERE id = p_booking_id AND (primary_guest_user_id = auth.uid() OR primary_guest_user_id IS NULL)
  )) THEN RAISE EXCEPTION 'not_allowed'; END IF;

  SELECT b.primary_guest_user_id,
         COALESCE(b.auto_validate_checkin, false),
         b.checkin_date,
         COALESCE(p.timezone, 'Europe/Madrid')
    INTO v_primary_guest_user_id, v_auto_validate, v_checkin_date, v_timezone
    FROM bookings b
    LEFT JOIN properties p ON p.id = b.property_id
   WHERE b.id = p_booking_id;

  IF v_primary_guest_user_id IS NULL THEN
    UPDATE bookings SET primary_guest_user_id = auth.uid() WHERE id = p_booking_id;
  END IF;

  SELECT id INTO v_existing_checkin_id FROM checkins WHERE booking_id = p_booking_id;

  IF v_existing_checkin_id IS NOT NULL THEN
    UPDATE checkins SET status = 'submitted', submitted_at = NOW(), signature_svg = p_signature_svg
      WHERE id = v_existing_checkin_id;
    v_checkin_id := v_existing_checkin_id;
  ELSE
    INSERT INTO checkins (booking_id, status, submitted_at, signature_svg)
      VALUES (p_booking_id, 'submitted', NOW(), p_signature_svg)
      RETURNING id INTO v_checkin_id;
  END IF;

  v_is_late := public.is_late_checkin_window(v_checkin_date, v_timezone);

  IF v_auto_validate OR v_is_late THEN
    PERFORM public.apply_checkin_validation(
      v_checkin_id,
      p_booking_id,
      CASE WHEN v_auto_validate THEN 'auto_validate_flag' ELSE 'late_night_rule' END
    );
  END IF;
END;
$function$;
