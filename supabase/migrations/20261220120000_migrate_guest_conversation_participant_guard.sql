-- ============================================================================
-- migrate_guest_conversation_participant: solo las conversaciones propias
-- ----------------------------------------------------------------------------
-- Problema (revisión de seguridad del 2026-12-20, R11 del inventario de
-- infra-proyectos): la función es SECURITY DEFINER, la puede ejecutar
-- cualquier usuario autenticado (también anónimo) y solo comprobaba que
-- p_new_user_id = auth.uid(). Cualquiera podía pasar como p_old_user_id el uid
-- de OTRO usuario (por ejemplo, la admin, que está en todas las conversaciones)
-- y quedarse con todas sus participaciones y mensajes: leer todos los chats de
-- huéspedes y sacar a la admin de ellos. Sin indicios de uso (2026-12-20: la
-- admin sigue en las 310 conversaciones y cada huésped está solo en la de su
-- reserva, como titular).
--
-- Uso legítimo: la app (GuestSessionService.getSession) la llama cuando cambia
-- el uid de la sesión del huésped, para pasar su chat del uid antiguo al nuevo.
--
-- Cambio: staff y service_role, como antes. Un huésped solo puede traer a su
-- uid las participaciones y mensajes de las conversaciones de reservas de las
-- que ES TITULAR, y nunca las de un usuario de staff. Fuera de eso no hace nada
-- (la app ya ignora los errores de esta llamada).
--
-- Se puede aplicar ya: es compatible con la app publicada.
-- Rollback: 20261220120000_migrate_guest_conversation_participant_guard.ROLLBACK.sql
-- ============================================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.migrate_guest_conversation_participant(p_old_user_id uuid, p_new_user_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF public.is_staff() OR auth.role() = 'service_role' THEN
    UPDATE conversation_participants SET user_id = p_new_user_id WHERE user_id = p_old_user_id;
    UPDATE messages SET sender_user_id = p_new_user_id WHERE sender_user_id = p_old_user_id;
    RETURN;
  END IF;

  IF auth.uid() IS NULL OR p_new_user_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;

  IF p_old_user_id IS NULL OR p_old_user_id = p_new_user_id THEN
    RETURN;
  END IF;

  -- Nunca se traen participaciones o mensajes de staff/admin.
  IF EXISTS (SELECT 1 FROM user_roles r
              WHERE r.user_id = p_old_user_id AND r.role IN ('admin', 'staff')) THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;

  -- Solo conversaciones de reservas de las que el llamante es titular.
  UPDATE conversation_participants cp
     SET user_id = p_new_user_id
   WHERE cp.user_id = p_old_user_id
     AND cp.conversation_id IN (
           SELECT c.id FROM conversations c
             JOIN bookings b ON b.id = c.booking_id
            WHERE b.primary_guest_user_id = auth.uid())
     AND NOT EXISTS (
           SELECT 1 FROM conversation_participants x
            WHERE x.conversation_id = cp.conversation_id
              AND x.user_id = p_new_user_id);

  DELETE FROM conversation_participants cp
   WHERE cp.user_id = p_old_user_id
     AND cp.conversation_id IN (
           SELECT c.id FROM conversations c
             JOIN bookings b ON b.id = c.booking_id
            WHERE b.primary_guest_user_id = auth.uid());

  UPDATE messages m
     SET sender_user_id = p_new_user_id
   WHERE m.sender_user_id = p_old_user_id
     AND m.conversation_id IN (
           SELECT c.id FROM conversations c
             JOIN bookings b ON b.id = c.booking_id
            WHERE b.primary_guest_user_id = auth.uid());
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.migrate_guest_conversation_participant(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.migrate_guest_conversation_participant(uuid, uuid) TO authenticated, service_role;

COMMIT;

-- ── Comprobación tras aplicar (solo lectura) ────────────────────────────────
-- SELECT prosrc LIKE '%primary_guest_user_id = auth.uid()%' AND prosrc LIKE '%admin%'
--   FROM pg_proc WHERE proname = 'migrate_guest_conversation_participant';   → true
-- SELECT array_to_string(proacl, ',') FROM pg_proc
--  WHERE proname = 'migrate_guest_conversation_participant';
--   → postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres
