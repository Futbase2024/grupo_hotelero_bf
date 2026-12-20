-- ROLLBACK de 20261220110000_profiles_rls_and_upsert_profile_guard.sql
-- Restaura EXACTAMENTE el estado del 2026-12-20 (leído de producción antes del
-- cambio): políticas de profiles con acceso por email, INSERT con user_id NULL,
-- permisos por defecto de Supabase y upsert_profile sin guarda.
-- ⚠️ Vuelve a abrir R1/R4 (acceso a perfiles ajenos). Solo si la app falla por
-- la migración y mientras se corrige.

BEGIN;

DROP POLICY IF EXISTS profiles_select_own ON public.profiles;
DROP POLICY IF EXISTS profiles_update_own ON public.profiles;

CREATE POLICY "Users can insert own profile" ON public.profiles
  FOR INSERT TO public
  WITH CHECK (((SELECT auth.uid() AS uid) = user_id) OR (user_id IS NULL));

CREATE POLICY profiles_select_own ON public.profiles
  FOR SELECT TO public
  USING (((SELECT auth.uid() AS uid) = user_id) OR (email = (SELECT (auth.jwt() ->> 'email'::text))));

CREATE POLICY profiles_update_own ON public.profiles
  FOR UPDATE TO public
  USING (((SELECT auth.uid() AS uid) = user_id) OR (email = (SELECT (auth.jwt() ->> 'email'::text))));

-- Permisos por defecto de Supabase (los que había).
REVOKE UPDATE (full_name, phone, document_type, document_number, nationality, birth_date, updated_at)
  ON public.profiles FROM authenticated;
GRANT ALL ON public.profiles TO anon, authenticated;

CREATE OR REPLACE FUNCTION public.upsert_profile(p_email text, p_user_id uuid DEFAULT NULL::uuid, p_full_name text DEFAULT NULL::text, p_phone text DEFAULT NULL::text, p_document_type text DEFAULT NULL::text, p_document_number text DEFAULT NULL::text, p_nationality text DEFAULT NULL::text, p_birth_date date DEFAULT NULL::date)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_profile_id UUID;
BEGIN
    UPDATE profiles SET
        user_id = COALESCE(p_user_id, user_id),
        full_name = COALESCE(p_full_name, full_name),
        phone = COALESCE(p_phone, phone),
        document_type = COALESCE(p_document_type, document_type),
        document_number = COALESCE(p_document_number, document_number),
        nationality = COALESCE(p_nationality, nationality),
        birth_date = COALESCE(p_birth_date, birth_date),
        updated_at = NOW()
    WHERE email = p_email
    RETURNING id INTO v_profile_id;

    IF v_profile_id IS NULL THEN
        INSERT INTO profiles (
            email, user_id, full_name, phone,
            document_type, document_number, nationality, birth_date
        ) VALUES (
            p_email, p_user_id, p_full_name, p_phone,
            p_document_type, p_document_number, p_nationality, p_birth_date
        )
        RETURNING id INTO v_profile_id;
    END IF;

    RETURN v_profile_id;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.upsert_profile(text, uuid, text, text, text, text, text, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.upsert_profile(text, uuid, text, text, text, text, text, date) TO authenticated, service_role;

COMMIT;
