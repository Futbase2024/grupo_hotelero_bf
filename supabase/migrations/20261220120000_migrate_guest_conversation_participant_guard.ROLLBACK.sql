-- ROLLBACK de 20261220120000_migrate_guest_conversation_participant_guard.sql
-- Restaura EXACTAMENTE la función del 2026-12-20 (leída de producción).
-- ⚠️ Vuelve a abrir R11 (cualquier usuario puede quedarse con las
-- conversaciones de otro, admin incluida). Solo si la app falla por el cambio.

BEGIN;

CREATE OR REPLACE FUNCTION public.migrate_guest_conversation_participant(p_old_user_id uuid, p_new_user_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NOT (public.is_staff() OR auth.role() = 'service_role' OR p_new_user_id = auth.uid()) THEN RAISE EXCEPTION 'not_allowed'; END IF;
  UPDATE conversation_participants SET user_id = p_new_user_id WHERE user_id = p_old_user_id;
  UPDATE messages SET sender_user_id = p_new_user_id WHERE sender_user_id = p_old_user_id;
  RAISE NOTICE 'Migrados participantes y mensajes de % a %', p_old_user_id, p_new_user_id;
END; $function$;

REVOKE EXECUTE ON FUNCTION public.migrate_guest_conversation_participant(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.migrate_guest_conversation_participant(uuid, uuid) TO authenticated, service_role;

COMMIT;
