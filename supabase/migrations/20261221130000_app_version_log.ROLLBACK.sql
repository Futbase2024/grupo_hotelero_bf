-- ROLLBACK de 20261221130000_app_version_log.sql
-- Borra la RPC y la tabla del registro de versión, con todas sus filas.
-- Las apps 1.0.58+ seguirán llamando a report_app_version: la llamada fallará
-- (función inexistente) y la app lo ignora sin afectar al usuario.

BEGIN;

DROP FUNCTION IF EXISTS public.report_app_version(text, text, integer);

DROP POLICY IF EXISTS app_version_log_select_staff ON public.app_version_log;
DROP TABLE IF EXISTS public.app_version_log;

COMMIT;
