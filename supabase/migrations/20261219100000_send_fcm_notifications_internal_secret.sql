-- ============================================================================
-- send-fcm-notifications: las llamadas desde la BD envían x-internal-secret
-- ----------------------------------------------------------------------------
-- La Edge Function pasa a exigir autenticación (secreto interno, service_role
-- o JWT de usuario). Hasta ahora el cron y las funciones trigger la llamaban
-- sin cabecera alguna.
--
-- Aplicar ANTES de desplegar la nueva versión de la función: la versión
-- actual ignora la cabecera, así que no se corta el envío de push en ningún
-- momento.
--
-- Rollback: 20261219100000_send_fcm_notifications_internal_secret.ROLLBACK.sql
-- ============================================================================

BEGIN;

-- 1. Cron que vacía la cola cada 5 min
SELECT cron.unschedule(jobid)
  FROM cron.job
 WHERE jobname = 'process-stuck-notifications';

SELECT cron.schedule(
  'process-stuck-notifications',
  '*/5 * * * *',
  $cron$
  SELECT net.http_post(
    url     := 'https://qwepisgdqlmqfxwqkztz.supabase.co/functions/v1/send-fcm-notifications',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-internal-secret', public.internal_functions_secret()
    ),
    body    := '{}'::jsonb
  );
  $cron$
);

-- 2. Funciones trigger antiguas (hoy no enganchadas a ningún trigger). Se
--    actualizan para que, si alguien las vuelve a usar, no fallen con 401.
CREATE OR REPLACE FUNCTION public.notify_fcm_immediately()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = ''
AS $function$
BEGIN
  PERFORM net.http_post(
    url     := 'https://qwepisgdqlmqfxwqkztz.supabase.co/functions/v1/send-fcm-notifications',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-internal-secret', public.internal_functions_secret()
    ),
    body    := '{}'::jsonb
  );
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.process_notification_queue_trigger()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = ''
AS $function$
BEGIN
  PERFORM net.http_post(
    url     := 'https://qwepisgdqlmqfxwqkztz.supabase.co/functions/v1/send-fcm-notifications',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-internal-secret', public.internal_functions_secret()
    ),
    body    := '{}'::jsonb
  );
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.trigger_process_notification_queue()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = ''
AS $function$
BEGIN
  PERFORM net.http_post(
    url     := 'https://qwepisgdqlmqfxwqkztz.supabase.co/functions/v1/send-fcm-notifications',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-internal-secret', public.internal_functions_secret()
    ),
    body    := '{"trigger": "auto"}'::jsonb
  );
  RETURN NEW;
END;
$function$;

-- internal_functions_secret() también es SECURITY DEFINER: search_path vacío
-- y nombres cualificados (antes: SET search_path TO 'public').
CREATE OR REPLACE FUNCTION public.internal_functions_secret()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path = ''
AS $function$
  SELECT ds.decrypted_secret FROM vault.decrypted_secrets ds
   WHERE ds.name = 'internal_functions_secret' LIMIT 1;
$function$;

REVOKE EXECUTE ON FUNCTION public.internal_functions_secret() FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.internal_functions_secret() TO service_role;

-- Ninguna de las tres debe ser ejecutable desde la API
REVOKE EXECUTE ON FUNCTION public.notify_fcm_immediately()             FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.process_notification_queue_trigger() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.trigger_process_notification_queue() FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.notify_fcm_immediately()             TO service_role;
GRANT  EXECUTE ON FUNCTION public.process_notification_queue_trigger() TO service_role;
GRANT  EXECUTE ON FUNCTION public.trigger_process_notification_queue() TO service_role;

-- 3. Autoría de cada fila de la cola
--    La vía JWT de la Edge Function solo procesa las filas que el propio
--    usuario ha encolado (created_by = su uid). created_by lo fija SIEMPRE el
--    trigger guard (no se puede falsificar desde el cliente):
--      · INSERT directo desde la API (current_user = authenticated) → auth.uid()
--      · INSERT hecho por el servidor (SECURITY DEFINER, cron…)     → NULL
--    Las filas con NULL solo las procesa la vía interna (cron / service role).
ALTER TABLE public.notification_queue
  ADD COLUMN IF NOT EXISTS created_by uuid;

CREATE INDEX IF NOT EXISTS notification_queue_pending_created_by_idx
  ON public.notification_queue (created_by, created_at)
  WHERE processed = false;

CREATE OR REPLACE FUNCTION public.trg_guard_notification_queue_insert()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF public.is_direct_non_staff_write() THEN
    IF NOT public.is_staff_user(NEW.user_id) THEN
      RAISE EXCEPTION 'not_allowed: solo se pueden enviar avisos al staff'
        USING ERRCODE = '42501';
    END IF;

    IF NEW.token IS NULL OR NOT public.fcm_token_belongs_to(NEW.user_id, NEW.token) THEN
      RAISE EXCEPTION 'not_allowed: el token no pertenece al destinatario'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  -- Autoría: nunca la decide el cliente
  IF current_user IN ('authenticated', 'anon') THEN
    NEW.created_by := auth.uid();
  ELSE
    NEW.created_by := NULL;
  END IF;

  RETURN NEW;
END;
$function$;

COMMIT;
