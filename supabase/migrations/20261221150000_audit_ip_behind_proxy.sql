-- ============================================================================
-- 20261221150000_audit_ip_behind_proxy — IP real en el registro de auditoría
-- detrás del proxy api-bfstay (Caddy) y del Worker de reserva
-- ----------------------------------------------------------------------------
-- Problema (C1 de la 1.0.58, 2026-12-21): private.log_booking_guest_event y
-- private.log_booking_guest_event_extra toman la IP de `cf-connecting-ip`. Con la
-- app yendo por api-bfstay, esa cabecera la pone el Cloudflare de Supabase con la
-- IP de quien le conecta: el VPS (5.183.33.76) o el Worker (2a06:98c0:3600::103).
-- Los `booking_claimed` hechos por el proxy quedaban con la IP del VPS. Auth no
-- tiene el problema (usa X-Forwarded-For).
--
-- Los tres casos (comprobados en el runbook bf-stay-api-caida, 2026-12-21):
--   * directo (1.0.56 y anteriores): cf-connecting-ip = IP real del cliente.
--     X-Forwarded-For lo puede mandar el propio cliente → NO se usa.
--   * Caddy: cf-connecting-ip = IP del VPS. Caddy sustituye X-Forwarded-For por la
--     IP real ({client_ip}, solo si la conexión viene de Cloudflare); el gateway de
--     Supabase puede añadir valores AL FINAL → se usa el PRIMER valor.
--   * Worker: cf-connecting-ip = 2a06:98c0:3600::103. El Worker borra el
--     X-Forwarded-For del cliente y pone solo CF-Connecting-IP → PRIMER valor.
--
-- Regla: si cf-connecting-ip es una de nuestras salidas conocidas (VPS por IPv4 o
-- IPv6, salida de Workers), la IP es el primer valor de X-Forwarded-For (si es
-- una IP válida; si no, la de cf-connecting-ip). En cualquier otro caso, como
-- hasta ahora: cf-connecting-ip, luego X-Forwarded-For, luego X-Real-IP.
--
-- Además se guardan `ip_via` (direct | proxy | worker | unknown) y, cuando la
-- petición viene por proxy o Worker, `edge_ip` (la IP de salida).
--
-- Límite conocido: la IP de salida de Workers es compartida por todos los Workers
-- de Cloudflare. Alguien con un Worker propio podría llamar a Supabase directamente
-- y elegir la IP que queda registrada; en ese caso queda `ip_via = worker` y
-- `edge_ip`, así que se distingue. Solo afecta a este registro de auditoría (Auth y
-- sus límites por IP no cambian).
--
-- Sin cambios en la app ni en las firmas, permisos o comportamiento de las
-- funciones: el registro nunca impide el canje (se mantiene el EXCEPTION).
-- Si cambia la IP del VPS o la salida de Workers, actualizar private.request_ip_info.
-- Pruebas: supabase/tests/audit_ip_behind_proxy_pruebas.sql (se deshacen solas).
-- Rollback: 20261221150000_audit_ip_behind_proxy.ROLLBACK.sql
-- ============================================================================
BEGIN;

CREATE OR REPLACE FUNCTION private.request_ip_info(p_headers jsonb)
RETURNS jsonb
LANGUAGE plpgsql
IMMUTABLE
SET search_path TO ''
AS $function$
DECLARE
  -- Salidas conocidas hacia Supabase: VPS prod-bfstay (IPv4 e IPv6) y Workers.
  c_proxy  constant inet[] := ARRAY['5.183.33.76'::inet, '2a02:c207:2385:8776::1'::inet];
  c_worker constant inet[] := ARRAY['2a06:98c0:3600::103'::inet];
  v_cf     text := nullif(btrim(p_headers ->> 'cf-connecting-ip'), '');
  v_xff    text := nullif(btrim(split_part(coalesce(p_headers ->> 'x-forwarded-for', ''), ',', 1)), '');
  v_real   text := nullif(btrim(p_headers ->> 'x-real-ip'), '');
  v_cf_ip  inet;
  v_xff_ip inet;
  v_via    text;
BEGIN
  IF v_cf IS NULL THEN
    RETURN jsonb_build_object('ip', coalesce(v_xff, v_real), 'ip_via', 'unknown');
  END IF;

  BEGIN
    v_cf_ip := v_cf::inet;
  EXCEPTION WHEN others THEN
    v_cf_ip := NULL;
  END;

  v_via := CASE
    WHEN v_cf_ip = ANY (c_proxy)  THEN 'proxy'
    WHEN v_cf_ip = ANY (c_worker) THEN 'worker'
    ELSE 'direct'
  END;

  IF v_via = 'direct' THEN
    RETURN jsonb_build_object('ip', v_cf, 'ip_via', 'direct');
  END IF;

  BEGIN
    v_xff_ip := v_xff::inet;
  EXCEPTION WHEN others THEN
    v_xff_ip := NULL;
  END;

  RETURN jsonb_build_object(
    'ip',      coalesce(host(v_xff_ip), v_cf),
    'ip_via',  v_via,
    'edge_ip', v_cf
  );
END;
$function$;

REVOKE ALL ON FUNCTION private.request_ip_info(jsonb) FROM PUBLIC;

COMMENT ON FUNCTION private.request_ip_info(jsonb) IS
  'IP del cliente para auditoría a partir de request.headers, teniendo en cuenta el proxy api-bfstay (Caddy) y el Worker de reserva. Ver migración 20261221150000.';

CREATE OR REPLACE FUNCTION private.log_booking_guest_event(p_action text, p_booking_id uuid, p_prev uuid, p_new uuid, p_reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_headers jsonb;
  v_ip_info jsonb;
BEGIN
  BEGIN
    v_headers := nullif(current_setting('request.headers', true), '')::jsonb;
  EXCEPTION WHEN others THEN
    v_headers := NULL;
  END;

  v_ip_info := private.request_ip_info(v_headers);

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
      'ip',               v_ip_info ->> 'ip',
      'user_agent',       left(v_headers ->> 'user-agent', 300)
    ) || jsonb_strip_nulls(jsonb_build_object(
      'ip_via',  v_ip_info ->> 'ip_via',
      'edge_ip', v_ip_info ->> 'edge_ip'
    ))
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
  v_ip_info jsonb;
BEGIN
  BEGIN
    v_headers := nullif(current_setting('request.headers', true), '')::jsonb;
  EXCEPTION WHEN others THEN
    v_headers := NULL;
  END;

  v_ip_info := private.request_ip_info(v_headers);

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
      'ip',               v_ip_info ->> 'ip',
      'user_agent',       left(v_headers ->> 'user-agent', 300)
    ) || jsonb_strip_nulls(jsonb_build_object(
      'ip_via',  v_ip_info ->> 'ip_via',
      'edge_ip', v_ip_info ->> 'edge_ip'
    )) || coalesce(p_extra, '{}'::jsonb)
  );
EXCEPTION WHEN others THEN
  -- El registro nunca debe impedir el canje.
  RAISE WARNING 'log_booking_guest_event_extra: %', SQLERRM;
END;
$function$;

-- Comprobación: si algo no ha quedado como se espera, se deshace todo.
DO $$
DECLARE
  v_r jsonb;
BEGIN
  v_r := private.request_ip_info('{"cf-connecting-ip":"5.183.33.76","x-forwarded-for":"192.0.2.10, 5.183.33.76"}'::jsonb);
  IF v_r ->> 'ip' IS DISTINCT FROM '192.0.2.10' OR v_r ->> 'ip_via' IS DISTINCT FROM 'proxy' THEN
    RAISE EXCEPTION 'audit_ip_behind_proxy: caso Caddy inesperado (%)', v_r;
  END IF;
  v_r := private.request_ip_info('{"cf-connecting-ip":"192.0.2.20","x-forwarded-for":"192.0.2.99"}'::jsonb);
  IF v_r ->> 'ip' IS DISTINCT FROM '192.0.2.20' OR v_r ->> 'ip_via' IS DISTINCT FROM 'direct' THEN
    RAISE EXCEPTION 'audit_ip_behind_proxy: caso directo inesperado (%)', v_r;
  END IF;
END $$;

COMMIT;
