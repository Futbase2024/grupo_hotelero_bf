-- ROLLBACK de 20261221100000_before_user_created_hook.sql
-- ⚠️ ANTES: desactivar el hook en el panel (Authentication > Hooks > Before
-- User Created). Si se borra la función con el hook activo, Auth no podrá
-- crear NINGÚN usuario (tampoco las sesiones anónimas de los huéspedes).
-- Vuelve a dejar el alta con email abierta a cualquiera con la anon key.

BEGIN;

DROP FUNCTION IF EXISTS public.hook_before_user_created(jsonb);

DROP POLICY IF EXISTS signup_allowlist_auth_admin_read ON private.signup_allowlist;
DROP TABLE IF EXISTS private.signup_allowlist;

REVOKE USAGE ON SCHEMA private FROM supabase_auth_admin;

COMMIT;
