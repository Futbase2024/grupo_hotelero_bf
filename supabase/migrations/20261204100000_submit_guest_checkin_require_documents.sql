-- ============================================================================
-- submit_guest_checkin: exigir documento a todos los huéspedes de la reserva
-- ----------------------------------------------------------------------------
-- Caso real (BF-K2H5-QD7L, 2026-12-03): reserva de 4 adultos enviada con solo
-- 2 documentos. El pull-to-refresh del check-in sustituía la lista local por
-- los huéspedes ya guardados y se perdían los huecos pendientes, así que la app
-- daba los documentos por completos. El servidor no comprobaba nada.
--
-- Ahora, si quien envía es el huésped (no staff ni service_role), se exige que
-- haya tantos huéspedes vinculados con la cara frontal del documento subida
-- (dni_front / passport / other) como adultos + niños de 14 años o más tenga
-- la reserva. Se cuentan también documentos ya borrados por privacidad: lo que
-- importa es que se aportaron.
--
-- Rollback: 20261204100000_submit_guest_checkin_require_documents.ROLLBACK.sql
-- ============================================================================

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
  v_required INT;
  v_with_document INT;
BEGIN
  IF NOT (public.is_staff() OR auth.role() = 'service_role' OR EXISTS (
      SELECT 1 FROM bookings WHERE id = p_booking_id AND (primary_guest_user_id = auth.uid() OR primary_guest_user_id IS NULL)
  )) THEN RAISE EXCEPTION 'not_allowed'; END IF;

  -- Documentos completos (solo para el huésped; el staff puede forzar)
  IF NOT (public.is_staff() OR auth.role() = 'service_role') THEN
    SELECT COALESCE(b.num_adults, 1)
           + (SELECT count(*) FROM unnest(COALESCE(b.children_ages, '{}'::int[])) AS a(age) WHERE a.age >= 14)
      INTO v_required
      FROM bookings b
     WHERE b.id = p_booking_id;

    SELECT count(DISTINCT bg.guest_id)
      INTO v_with_document
      FROM booking_guests bg
     WHERE bg.booking_id = p_booking_id
       AND EXISTS (
         SELECT 1 FROM guest_documents d
          WHERE d.booking_id = p_booking_id
            AND d.guest_id = bg.guest_id
            AND d.doc_kind IN ('dni_front', 'passport', 'other')
       );

    IF v_with_document < v_required THEN
      RAISE EXCEPTION 'missing_guest_documents: % de % huéspedes con documento', v_with_document, v_required
        USING ERRCODE = 'P0001';
    END IF;
  END IF;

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

  -- Auto-validacion. Dos motivos independientes:
  --   a) la reserva tiene el interruptor del admin activado (cualquier hora)
  --   b) ya pasaron las 23:00 locales del dia de entrada (llegada nocturna)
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
