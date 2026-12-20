-- ============================================================================
-- profiles: sin acceso por coincidencia de email y upsert_profile con guarda
-- ----------------------------------------------------------------------------
-- Problema (revisión de seguridad del 2026-12-20, inventario de infra-proyectos
-- docs/inventario/bf-stay.md §13, R1 y R4):
--
-- 1. profiles_select_own y profiles_update_own daban acceso al perfil cuyo
--    email coincide con el del JWT. Con "Confirm email" DESACTIVADO y el
--    registro abierto, cualquiera puede registrarse con el email de un huésped
--    (sin confirmarlo) y leer o cambiar su perfil: documento, fecha de
--    nacimiento, teléfono y nacionalidad (1.340 perfiles). El UPDATE no tenía
--    WITH CHECK, así que además dejaba cambiar user_id y email.
-- 2. "Users can insert own profile" admitía user_id IS NULL para el rol public,
--    es decir, incluso sin sesión (solo con la clave pública).
-- 3. upsert_profile (SECURITY DEFINER, ejecutable por cualquier usuario
--    autenticado, también anónimo) no comprobaba NADA: cualquiera podía
--    sobrescribir el perfil de cualquier email y ponerle su propio user_id,
--    y después leerlo con profiles_select_own.
--
-- Uso real en la app (revisado en lib/ el 2026-12-20):
--   - Nadie lee ni escribe la tabla profiles directamente.
--   - Lectura: RPC get_profile_by_email (SECURITY DEFINER, ya exige staff o ser
--     el titular de una reserva con ese email). No cambia.
--   - Escritura: RPC upsert_profile desde CheckinBloc (titular, al enviar el
--     check-in), siempre con p_user_id = NULL.
--
-- Cambios:
--   a) profiles: SELECT y UPDATE solo de la fila propia (user_id = auth.uid()),
--      sin criterio de email. UPDATE con WITH CHECK y, por permisos de columna,
--      sin poder tocar id, user_id, email ni created_at. Sin INSERT ni DELETE
--      desde clientes. anon sin ningún permiso sobre la tabla.
--   b) upsert_profile: misma guarda que get_profile_by_email (staff,
--      service_role o titular de una reserva con ese email). Solo staff o
--      service_role pueden fijar user_id. Búsqueda por email sin distinguir
--      mayúsculas (como get_profile_by_email).
--
-- Efecto en la app: ninguno en el flujo normal. Si un titular escribe en el
-- check-in un email distinto del de su reserva, su perfil no se guarda (la app
-- ya ignora ese error: "guardado secundario").
--
-- NO corrige la contraseña común de los huéspedes (BFGuest2024!, escrita en la
-- app y visible en la web pública): quien la use entra como ese huésped y pasa
-- estas guardas. Eso exige un cambio en la app (aparte).
--
-- Rollback: 20261220110000_profiles_rls_and_upsert_profile_guard.ROLLBACK.sql
-- ============================================================================

BEGIN;

-- ── a) Políticas y permisos de public.profiles ──────────────────────────────

DROP POLICY IF EXISTS "Users can insert own profile" ON public.profiles;
DROP POLICY IF EXISTS profiles_select_own ON public.profiles;
DROP POLICY IF EXISTS profiles_update_own ON public.profiles;

CREATE POLICY profiles_select_own ON public.profiles
  FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));

CREATE POLICY profiles_update_own ON public.profiles
  FOR UPDATE TO authenticated
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

-- Permisos: anon, nada; authenticated, leer y actualizar solo columnas de datos.
REVOKE ALL ON public.profiles FROM anon;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON public.profiles FROM authenticated;
GRANT SELECT ON public.profiles TO authenticated;
GRANT UPDATE (full_name, phone, document_type, document_number, nationality, birth_date, updated_at)
  ON public.profiles TO authenticated;

-- ── b) upsert_profile con guarda ────────────────────────────────────────────

CREATE OR REPLACE FUNCTION public.upsert_profile(
  p_email text,
  p_user_id uuid DEFAULT NULL::uuid,
  p_full_name text DEFAULT NULL::text,
  p_phone text DEFAULT NULL::text,
  p_document_type text DEFAULT NULL::text,
  p_document_number text DEFAULT NULL::text,
  p_nationality text DEFAULT NULL::text,
  p_birth_date date DEFAULT NULL::date)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_profile_id UUID;
    v_privileged BOOLEAN := public.is_staff() OR auth.role() = 'service_role';
    v_user_id    UUID;
BEGIN
    IF p_email IS NULL OR btrim(p_email) = '' THEN
        RAISE EXCEPTION 'invalid_email' USING ERRCODE = '22023';
    END IF;

    -- Misma regla que get_profile_by_email: staff, service_role o titular de
    -- una reserva con ese email.
    IF NOT (v_privileged OR EXISTS (
        SELECT 1 FROM bookings b
         WHERE b.primary_guest_user_id = auth.uid()
           AND lower(b.guest_email) = lower(btrim(p_email))
    )) THEN
        RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
    END IF;

    -- Solo staff o service_role pueden vincular el perfil a un usuario.
    v_user_id := CASE WHEN v_privileged THEN p_user_id ELSE NULL END;

    UPDATE profiles SET
        user_id = COALESCE(v_user_id, user_id),
        full_name = COALESCE(p_full_name, full_name),
        phone = COALESCE(p_phone, phone),
        document_type = COALESCE(p_document_type, document_type),
        document_number = COALESCE(p_document_number, document_number),
        nationality = COALESCE(p_nationality, nationality),
        birth_date = COALESCE(p_birth_date, birth_date),
        updated_at = NOW()
    WHERE lower(email) = lower(btrim(p_email))
    RETURNING id INTO v_profile_id;

    IF v_profile_id IS NULL THEN
        INSERT INTO profiles (
            email, user_id, full_name, phone,
            document_type, document_number, nationality, birth_date
        ) VALUES (
            btrim(p_email), v_user_id, p_full_name, p_phone,
            p_document_type, p_document_number, p_nationality, p_birth_date
        )
        RETURNING id INTO v_profile_id;
    END IF;

    RETURN v_profile_id;
END;
$function$;

-- Los permisos de ejecución no cambian (CREATE OR REPLACE los conserva); se
-- reafirman por si acaso.
REVOKE EXECUTE ON FUNCTION public.upsert_profile(text, uuid, text, text, text, text, text, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.upsert_profile(text, uuid, text, text, text, text, text, date) TO authenticated, service_role;

COMMIT;

-- ── Comprobación tras aplicar (solo lectura) ────────────────────────────────
-- SELECT policyname, cmd, roles, qual, with_check FROM pg_policies
--  WHERE schemaname = 'public' AND tablename = 'profiles';
--   → 2 filas: profiles_select_own (SELECT) y profiles_update_own (UPDATE),
--     roles {authenticated}, sin "email" en qual ni with_check.
-- SELECT has_table_privilege('anon', 'public.profiles', 'SELECT'),
--        has_table_privilege('authenticated', 'public.profiles', 'INSERT'),
--        has_column_privilege('authenticated', 'public.profiles', 'email', 'UPDATE'),
--        has_column_privilege('authenticated', 'public.profiles', 'user_id', 'UPDATE'),
--        has_column_privilege('authenticated', 'public.profiles', 'phone', 'UPDATE');
--   → false, false, false, false, true
-- SELECT prosrc LIKE '%not_allowed%' FROM pg_proc WHERE proname = 'upsert_profile';
--   → true
