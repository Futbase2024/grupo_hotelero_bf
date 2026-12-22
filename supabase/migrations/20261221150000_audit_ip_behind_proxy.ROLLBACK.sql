-- ROLLBACK de 20261221150000_audit_ip_behind_proxy
-- Devuelve las dos funciones de registro a su versión anterior (IP desde
-- cf-connecting-ip, sin ip_via ni edge_ip) y borra private.request_ip_info.
-- Las filas de audit_log ya escritas con ip_via/edge_ip se quedan como están.
BEGIN;

CREATE OR REPLACE FUNCTION private.log_booking_guest_event(p_action text, p_booking_id uuid, p_prev uuid, p_new uuid, p_reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_headers jsonb;
  v_ip      text;
BEGIN
  BEGIN
    v_headers := nullif(current_setting('request.headers', true), '')::jsonb;
  EXCEPTION WHEN others THEN
    v_headers := NULL;
  END;

  v_ip := coalesce(
    nullif(v_headers ->> 'cf-connecting-ip', ''),
    nullif(btrim(split_part(coalesce(v_headers ->> 'x-forwarded-for', ''), ',', 1)), ''),
    nullif(v_headers ->> 'x-real-ip', '')
  );

  INSERT INTO public.audit_log (action, table_name, record_id, user_id, details)
  VALUES (
    p_action,
    'bookings',
    p_booking_id,
    auth.uid(),
    jsonb_build_object(
      'previous_user_id', p_prev,
      'new_user_id',      p_new,
      'changed',          p_prev IS DISTINCT FROM p_new,
      'reason',           p_reason,
      'role',             auth.role(),
      'ip',               v_ip,
      'user_agent',       left(v_headers ->> 'user-agent', 300)
    )
  );
EXCEPTION WHEN others THEN
  -- El registro nunca debe impedir el canje ni la regeneración.
  RAISE WARNING 'log_booking_guest_event: %', SQLERRM;
END;
$function$;

CREATE OR REPLACE FUNCTION private.log_booking_guest_event_extra(p_action text, p_booking_id uuid, p_prev uuid, p_new uuid, p_reason text, p_extra jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_headers jsonb;
  v_ip      text;
BEGIN
  BEGIN
    v_headers := nullif(current_setting('request.headers', true), '')::jsonb;
  EXCEPTION WHEN others THEN
    v_headers := NULL;
  END;

  v_ip := coalesce(
    nullif(v_headers ->> 'cf-connecting-ip', ''),
    nullif(btrim(split_part(coalesce(v_headers ->> 'x-forwarded-for', ''), ',', 1)), ''),
    nullif(v_headers ->> 'x-real-ip', '')
  );

  INSERT INTO public.audit_log (action, table_name, record_id, user_id, details)
  VALUES (
    p_action,
    'bookings',
    p_booking_id,
    auth.uid(),
    jsonb_build_object(
      'previous_user_id', p_prev,
      'new_user_id',      p_new,
      'changed',          p_prev IS DISTINCT FROM p_new,
      'reason',           p_reason,
      'role',             auth.role(),
      'ip',               v_ip,
      'user_agent',       left(v_headers ->> 'user-agent', 300)
    ) || coalesce(p_extra, '{}'::jsonb)
  );
EXCEPTION WHEN others THEN
  -- El registro nunca debe impedir el canje.
  RAISE WARNING 'log_booking_guest_event_extra: %', SQLERRM;
END;
$function$;

DROP FUNCTION IF EXISTS private.request_ip_info(jsonb);

COMMIT;
