-- ============================================================================
-- regenerate_booking_code: cambiar solo el código de reserva, nunca el cajetín
-- ----------------------------------------------------------------------------
-- Problema (visto el 2026-12-20, guest_multi_device_plan.md): además del código
-- de reserva, la función ponía un keybox_code ALEATORIO
-- (generate_unique_keybox_code), que no coincide con la caja física
-- (private.units.box_code, o properties.main_door_keycode en Bandera; ver
-- set_keybox_code_on_insert). Tras regenerar, el huésped recibía un código de
-- cajetín que no abre nada. Además devolvía ese keybox_code en la respuesta.
--
-- Cambio: keybox_code no se toca y la respuesta solo lleva booking_code.
-- Todo lo demás queda igual que en 20261220140000 (permisos, titular fuera,
-- salida del chat, motivo para el audit_log).
--
-- Llamadores: Edge Function admin-panel (acción regenerate_code) y el runbook
-- docs/runbooks/bf-stay-reserva-comprometida.md de infra-proyectos. Ninguno usa
-- keybox_code de la respuesta (admin-panel la devuelve tal cual como new_code).
--
-- Se puede aplicar ya: no necesita versión nueva de la app.
-- Rollback: 20261221120000_regenerate_booking_code_keep_keybox.ROLLBACK.sql
-- ============================================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.regenerate_booking_code(p_booking_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_booking_code text;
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

  PERFORM set_config('bf.primary_guest_change_reason', 'regenerate_booking_code', true);

  -- Código nuevo y sin titular: solo entra quien tenga el código nuevo.
  -- El cajetín (keybox_code) NO cambia: es el de la caja física.
  UPDATE public.bookings
     SET booking_code           = v_booking_code,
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

  RETURN jsonb_build_object('booking_code', v_booking_code);
END;
$function$;

-- Permisos sin cambios (CREATE OR REPLACE los conserva): postgres,
-- authenticated (la función exige staff) y service_role.

COMMIT;
