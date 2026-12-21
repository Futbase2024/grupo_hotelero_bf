-- ROLLBACK de 20261219100000_send_fcm_notifications_internal_secret.sql
-- Restaura el cron y las funciones trigger sin cabecera de autenticación.
-- ⚠️ Solo tiene sentido si también se vuelve a desplegar la versión anterior
-- (sin autenticación) de send-fcm-notifications; con la nueva, el cron daría 401.

BEGIN;

SELECT cron.unschedule(jobid)
  FROM cron.job
 WHERE jobname = 'process-stuck-notifications';

SELECT cron.schedule(
  'process-stuck-notifications',
  '*/5 * * * *',
  $cron$
  SELECT net.http_post(
    url := 'https://qwepisgdqlmqfxwqkztz.supabase.co/functions/v1/send-fcm-notifications',
    headers := '{"Content-Type": "application/json"}'::jsonb,
    body := '{}'::jsonb
  );
  $cron$
);

CREATE OR REPLACE FUNCTION public.notify_fcm_immediately()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM net.http_post(
    url := 'https://qwepisgdqlmqfxwqkztz.supabase.co/functions/v1/send-fcm-notifications',
    headers := '{"Content-Type": "application/json"}'::jsonb,
    body := '{}'::jsonb
  );
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.process_notification_queue_trigger()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM net.http_post(
    url := 'https://qwepisgdqlmqfxwqkztz.supabase.co/functions/v1/send-fcm-notifications',
    headers := '{"Content-Type": "application/json"}'::jsonb,
    body := '{}'::jsonb
  );
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.trigger_process_notification_queue()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM net.http_post(
    url := 'https://qwepisgdqlmqfxwqkztz.supabase.co/functions/v1/send-fcm-notifications',
    headers := '{"Content-Type": "application/json"}'::jsonb,
    body := '{"trigger": "auto"}'::jsonb
  );
  RETURN NEW;
END;
$function$;

-- internal_functions_secret() con su search_path original
CREATE OR REPLACE FUNCTION public.internal_functions_secret()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT decrypted_secret FROM vault.decrypted_secrets
   WHERE name = 'internal_functions_secret' LIMIT 1;
$function$;

-- Guard sin autoría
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

  RETURN NEW;
END;
$function$;

DROP INDEX IF EXISTS public.notification_queue_pending_created_by_idx;
ALTER TABLE public.notification_queue DROP COLUMN IF EXISTS created_by;

COMMIT;
