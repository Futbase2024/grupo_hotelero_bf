-- ============================================================================
-- Registro de versión de la app (1.0.58, tarea A5)
-- ----------------------------------------------------------------------------
-- Para saber qué versiones siguen en uso antes de cambiar el destino de la URL
-- (Fase 7). Desde la 1.0.58 la app llama a report_app_version al iniciar
-- sesión y al arrancar o volver a primer plano, como mucho una vez al día por
-- usuario y versión. Si la llamada falla, la app la ignora.
--
-- Las versiones <= 1.0.56 no llaman: sus usuarios se detectan por exclusión
-- (sesiones con actividad sin fila aquí). Ver .claude/plans/release_1_0_58_plan.md §2.3.
--
-- Seguridad (modelo de invitados anónimos = rol authenticated):
--   - Nadie escribe directamente en la tabla: solo la RPC (SECURITY DEFINER).
--   - La RPC solo escribe filas del propio auth.uid(); is_anonymous y role los
--     pone el servidor (JWT y user_roles), no el cliente.
--   - Formatos validados y como mucho 20 filas por usuario, para que no se
--     pueda llenar la tabla con versiones inventadas.
--   - Lectura: solo staff.
--
-- Se puede aplicar antes de publicar la 1.0.58: hasta entonces nadie la llama.
-- Rollback: 20261221130000_app_version_log.ROLLBACK.sql
-- ============================================================================

BEGIN;

CREATE TABLE IF NOT EXISTS public.app_version_log (
  user_id       uuid        NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  platform      text        NOT NULL CHECK (platform IN ('ios', 'android', 'web')),
  app_version   text        NOT NULL CHECK (app_version ~ '^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$'),
  build_number  integer     NOT NULL CHECK (build_number BETWEEN 0 AND 1000000),
  is_anonymous  boolean     NOT NULL,
  role          text        NOT NULL,
  first_seen_at timestamptz NOT NULL DEFAULT now(),
  last_seen_at  timestamptz NOT NULL DEFAULT now(),
  report_count  integer     NOT NULL DEFAULT 1,
  PRIMARY KEY (user_id, platform, app_version, build_number)
);

COMMENT ON TABLE public.app_version_log IS
  'Qué versión de la app usa cada usuario (1.0.58+). Se escribe solo con report_app_version; lectura solo staff.';

CREATE INDEX IF NOT EXISTS app_version_log_last_seen_idx
  ON public.app_version_log (last_seen_at DESC);
CREATE INDEX IF NOT EXISTS app_version_log_version_idx
  ON public.app_version_log (app_version, build_number);

ALTER TABLE public.app_version_log ENABLE ROW LEVEL SECURITY;

-- Supabase da todos los privilegios por defecto a anon/authenticated en public.
REVOKE ALL ON TABLE public.app_version_log FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.app_version_log TO authenticated;

DROP POLICY IF EXISTS app_version_log_select_staff ON public.app_version_log;
CREATE POLICY app_version_log_select_staff
  ON public.app_version_log
  FOR SELECT
  TO authenticated
  USING ((SELECT public.is_staff()));

-- ----------------------------------------------------------------------------
-- RPC: la app informa de su versión
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.report_app_version(
  p_platform text,
  p_version  text,
  p_build    integer
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid     uuid := auth.uid();
  v_is_anon boolean;
  v_role    text;
  v_rows    integer;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'report_app_version: sin sesión' USING ERRCODE = '42501';
  END IF;

  IF p_platform IS NULL OR p_platform NOT IN ('ios', 'android', 'web') THEN
    RAISE EXCEPTION 'report_app_version: plataforma no válida' USING ERRCODE = '22023';
  END IF;

  IF p_version IS NULL OR p_version !~ '^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$' THEN
    RAISE EXCEPTION 'report_app_version: versión no válida' USING ERRCODE = '22023';
  END IF;

  IF p_build IS NULL OR p_build < 0 OR p_build > 1000000 THEN
    RAISE EXCEPTION 'report_app_version: build no válido' USING ERRCODE = '22023';
  END IF;

  v_is_anon := coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false);

  SELECT coalesce(
           (SELECT ur.role FROM public.user_roles ur WHERE ur.user_id = v_uid LIMIT 1),
           'guest')
    INTO v_role;

  -- Ya registrada: solo se actualiza.
  UPDATE public.app_version_log l
     SET last_seen_at = now(),
         report_count = l.report_count + 1,
         is_anonymous = v_is_anon,
         role         = v_role
   WHERE l.user_id = v_uid
     AND l.platform = p_platform
     AND l.app_version = p_version
     AND l.build_number = p_build;
  IF FOUND THEN
    RETURN;
  END IF;

  -- Nueva combinación: como mucho 20 por usuario (se ignora en silencio).
  SELECT count(*) INTO v_rows FROM public.app_version_log WHERE user_id = v_uid;
  IF v_rows >= 20 THEN
    RETURN;
  END IF;

  INSERT INTO public.app_version_log AS l
         (user_id, platform, app_version, build_number, is_anonymous, role)
  VALUES (v_uid, p_platform, p_version, p_build, v_is_anon, v_role)
  ON CONFLICT (user_id, platform, app_version, build_number) DO UPDATE
     SET last_seen_at = now(),
         report_count = l.report_count + 1;
END;
$$;

COMMENT ON FUNCTION public.report_app_version(text, text, integer) IS
  'La app (1.0.58+) informa de su plataforma, versión y build. Solo escribe filas del propio usuario.';

REVOKE ALL ON FUNCTION public.report_app_version(text, text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.report_app_version(text, text, integer) TO authenticated;

COMMIT;
