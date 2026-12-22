-- ============================================================================
-- Hook "Before User Created": solo se crean usuarios anónimos o autorizados
-- ----------------------------------------------------------------------------
-- Contexto (R10 cerrado el 2026-12-21, inventario de infra-proyectos): desde la
-- 1.0.56 el huésped entra con sesión anónima + claim_booking_by_code y ya no
-- hay ninguna alta con email legítima desde la app ni desde la web. Pero el
-- endpoint /auth/v1/signup sigue abierto: cualquiera con la anon key (pública)
-- puede crear cuentas con email y contraseña. Desactivar "Allow new users to
-- sign up" no sirve porque también corta las sesiones anónimas.
--
-- Regla del hook:
--   - Usuario anónimo (is_anonymous = true)      -> se deja pasar.
--   - Email en private.signup_allowlist, vigente -> se deja pasar (staff que
--     se crea desde el panel o por invitación: se apunta antes su email).
--   - Todo lo demás (email, teléfono, OAuth...)  -> 403.
--
-- Este fichero SOLO crea la función y la lista. El hook NO queda activo hasta
-- activarlo en el panel: Authentication > Hooks > Before User Created >
-- Postgres > public.hook_before_user_created. Pruebas antes: ver
-- .claude/plans/before_user_created_hook_plan.md
--
-- Se puede aplicar ya: sin el hook activado no cambia nada.
-- Rollback: 20261221100000_before_user_created_hook.ROLLBACK.sql
-- (antes, desactivar el hook en el panel).
-- ============================================================================

BEGIN;

-- Lista de emails autorizados a crearse con email (staff, pruebas).
CREATE TABLE IF NOT EXISTS private.signup_allowlist (
  email       text PRIMARY KEY CHECK (email = lower(btrim(email)) AND email <> ''),
  reason      text NOT NULL,
  created_at  timestamptz NOT NULL DEFAULT now(),
  expires_at  timestamptz NOT NULL DEFAULT now() + interval '7 days'
);

COMMENT ON TABLE private.signup_allowlist IS
  'Emails que el hook before-user-created deja crear (staff/pruebas). Apuntar antes de crear el usuario en el panel o invitarlo; caduca a los 7 días por defecto.';

ALTER TABLE private.signup_allowlist ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.signup_allowlist FROM PUBLIC, anon, authenticated;

-- La función del hook se ejecuta como supabase_auth_admin.
CREATE OR REPLACE FUNCTION public.hook_before_user_created(event jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
DECLARE
  v_user  jsonb := event -> 'user';
  v_email text  := lower(btrim(coalesce(v_user ->> 'email', '')));
BEGIN
  -- 1. Sesiones anónimas de la app (huéspedes): siempre.
  IF coalesce((v_user ->> 'is_anonymous')::boolean, false) THEN
    RETURN '{}'::jsonb;
  END IF;

  -- 2. Emails autorizados y vigentes (staff, pruebas).
  IF v_email <> '' AND EXISTS (
    SELECT 1 FROM private.signup_allowlist a
    WHERE a.email = v_email AND a.expires_at > now()
  ) THEN
    RETURN '{}'::jsonb;
  END IF;

  -- 3. Resto: rechazado.
  RETURN jsonb_build_object(
    'error', jsonb_build_object(
      'http_code', 403,
      'message', 'El registro no está disponible. Para acceder a tu reserva, actualiza la app y entra con tu código de reserva.'
    )
  );
END;
$function$;

COMMENT ON FUNCTION public.hook_before_user_created(jsonb) IS
  'Auth hook before-user-created: deja pasar anónimos y emails de private.signup_allowlist; rechaza el resto (403).';

-- Solo Auth puede ejecutarla (ni la API ni los usuarios).
REVOKE EXECUTE ON FUNCTION public.hook_before_user_created(jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.hook_before_user_created(jsonb) TO supabase_auth_admin;

-- Auth necesita leer la lista (y nada más del esquema private).
GRANT USAGE ON SCHEMA private TO supabase_auth_admin;
GRANT SELECT ON private.signup_allowlist TO supabase_auth_admin;
DROP POLICY IF EXISTS signup_allowlist_auth_admin_read ON private.signup_allowlist;
CREATE POLICY signup_allowlist_auth_admin_read ON private.signup_allowlist
  FOR SELECT TO supabase_auth_admin USING (true);

COMMIT;
