-- Pruebas de 20261221150000_audit_ip_behind_proxy (aplicada).
-- Un solo bloque que SE DESHACE SOLO: termina con un error intencionado (P0001)
-- que lleva el resultado. No deja nada en audit_log.
-- Esperado: "PRUEBAS IP AUDITORÍA (se deshace): 14 de 14 OK".
-- IPs de ejemplo: 192.0.2.x / 198.51.100.x / 2001:db8:: (reservadas para documentación).

DO $$
DECLARE
  v_ok    int := 0;
  v_total int := 0;
  v_fail  text := '';
  v_r     jsonb;
  v_row   jsonb;
  v_id    uuid := gen_random_uuid();

BEGIN
  -- 1. Directo (1.0.56): cf-connecting-ip = cliente; se ignora un X-Forwarded-For falso
  v_total := v_total + 1;
  v_r := private.request_ip_info('{"cf-connecting-ip":"192.0.2.20","x-forwarded-for":"198.51.100.99"}');
  IF v_r = '{"ip":"192.0.2.20","ip_via":"direct"}'::jsonb THEN v_ok := v_ok + 1; ELSE v_fail := v_fail || ' 1=' || v_r; END IF;

  -- 2. Directo por IPv6
  v_total := v_total + 1;
  v_r := private.request_ip_info('{"cf-connecting-ip":"2001:db8::20"}');
  IF v_r = '{"ip":"2001:db8::20","ip_via":"direct"}'::jsonb THEN v_ok := v_ok + 1; ELSE v_fail := v_fail || ' 2=' || v_r; END IF;

  -- 3. Caddy (VPS IPv4): primer valor de X-Forwarded-For; el gateway añade el resto
  v_total := v_total + 1;
  v_r := private.request_ip_info('{"cf-connecting-ip":"5.183.33.76","x-forwarded-for":"192.0.2.10, 5.183.33.76"}');
  IF v_r = '{"ip":"192.0.2.10","ip_via":"proxy","edge_ip":"5.183.33.76"}'::jsonb THEN v_ok := v_ok + 1; ELSE v_fail := v_fail || ' 3=' || v_r; END IF;

  -- 4. Caddy saliendo por la IPv6 del VPS
  v_total := v_total + 1;
  v_r := private.request_ip_info('{"cf-connecting-ip":"2a02:c207:2385:8776::1","x-forwarded-for":"192.0.2.11"}');
  IF v_r = '{"ip":"192.0.2.11","ip_via":"proxy","edge_ip":"2a02:c207:2385:8776::1"}'::jsonb THEN v_ok := v_ok + 1; ELSE v_fail := v_fail || ' 4=' || v_r; END IF;

  -- 5. Worker de reserva
  v_total := v_total + 1;
  v_r := private.request_ip_info('{"cf-connecting-ip":"2a06:98c0:3600::103","x-forwarded-for":"192.0.2.12"}');
  IF v_r = '{"ip":"192.0.2.12","ip_via":"worker","edge_ip":"2a06:98c0:3600::103"}'::jsonb THEN v_ok := v_ok + 1; ELSE v_fail := v_fail || ' 5=' || v_r; END IF;

  -- 6. Cliente con IPv6 detrás de Caddy (se normaliza con host())
  v_total := v_total + 1;
  v_r := private.request_ip_info('{"cf-connecting-ip":"5.183.33.76","x-forwarded-for":"2001:DB8:0::30"}');
  IF v_r = '{"ip":"2001:db8::30","ip_via":"proxy","edge_ip":"5.183.33.76"}'::jsonb THEN v_ok := v_ok + 1; ELSE v_fail := v_fail || ' 6=' || v_r; END IF;

  -- 7. Proxy sin X-Forwarded-For: se queda la del proxy (no se inventa nada)
  v_total := v_total + 1;
  v_r := private.request_ip_info('{"cf-connecting-ip":"5.183.33.76"}');
  IF v_r = '{"ip":"5.183.33.76","ip_via":"proxy","edge_ip":"5.183.33.76"}'::jsonb THEN v_ok := v_ok + 1; ELSE v_fail := v_fail || ' 7=' || v_r; END IF;

  -- 8. Proxy con X-Forwarded-For que no es una IP: se queda la del proxy
  v_total := v_total + 1;
  v_r := private.request_ip_info('{"cf-connecting-ip":"2a06:98c0:3600::103","x-forwarded-for":"no-es-ip, 192.0.2.13"}');
  IF v_r = '{"ip":"2a06:98c0:3600::103","ip_via":"worker","edge_ip":"2a06:98c0:3600::103"}'::jsonb THEN v_ok := v_ok + 1; ELSE v_fail := v_fail || ' 8=' || v_r; END IF;

  -- 9. Sin cf-connecting-ip (llamadas internas): como antes, X-Forwarded-For y luego X-Real-IP
  v_total := v_total + 1;
  v_r := private.request_ip_info('{"x-forwarded-for":"192.0.2.14, 198.51.100.1","x-real-ip":"198.51.100.2"}');
  IF v_r = '{"ip":"192.0.2.14","ip_via":"unknown"}'::jsonb THEN v_ok := v_ok + 1; ELSE v_fail := v_fail || ' 9=' || v_r; END IF;

  -- 10. Solo X-Real-IP
  v_total := v_total + 1;
  v_r := private.request_ip_info('{"x-real-ip":"198.51.100.3"}');
  IF v_r = '{"ip":"198.51.100.3","ip_via":"unknown"}'::jsonb THEN v_ok := v_ok + 1; ELSE v_fail := v_fail || ' 10=' || v_r; END IF;

  -- 11. Sin cabeceras (p. ej. cron o SQL Editor)
  v_total := v_total + 1;
  v_r := private.request_ip_info(NULL);
  IF v_r ->> 'ip' IS NULL AND v_r ->> 'ip_via' = 'unknown' THEN v_ok := v_ok + 1; ELSE v_fail := v_fail || ' 11=' || coalesce(v_r::text, 'NULL'); END IF;

  -- 12. cf-connecting-ip que no es una IP: se trata como directo y se guarda tal cual (como antes)
  v_total := v_total + 1;
  v_r := private.request_ip_info('{"cf-connecting-ip":"basura","x-forwarded-for":"192.0.2.15"}');
  IF v_r = '{"ip":"basura","ip_via":"direct"}'::jsonb THEN v_ok := v_ok + 1; ELSE v_fail := v_fail || ' 12=' || v_r; END IF;

  -- 13. Registro real: log_booking_guest_event por Caddy escribe ip, ip_via y edge_ip
  v_total := v_total + 1;
  PERFORM set_config('request.headers',
    '{"cf-connecting-ip":"5.183.33.76","x-forwarded-for":"192.0.2.16, 5.183.33.76","user-agent":"prueba"}', true);
  PERFORM private.log_booking_guest_event('prueba_ip_auditoria', v_id, NULL, NULL, 'prueba');
  SELECT details INTO v_row FROM public.audit_log WHERE action = 'prueba_ip_auditoria' AND record_id = v_id;
  IF v_row ->> 'ip' = '192.0.2.16' AND v_row ->> 'ip_via' = 'proxy' AND v_row ->> 'edge_ip' = '5.183.33.76'
     AND v_row ->> 'user_agent' = 'prueba' AND v_row ->> 'reason' = 'prueba' THEN
    v_ok := v_ok + 1;
  ELSE
    v_fail := v_fail || ' 13=' || coalesce(v_row::text, 'sin fila');
  END IF;

  -- 14. Registro real directo con extra: sin edge_ip y con los campos extra
  v_total := v_total + 1;
  PERFORM set_config('request.headers', '{"cf-connecting-ip":"192.0.2.17","x-forwarded-for":"198.51.100.4"}', true);
  PERFORM private.log_booking_guest_event_extra('prueba_ip_auditoria_extra', v_id, NULL, NULL, 'prueba', '{"transfer":{"messages":1}}');
  SELECT details INTO v_row FROM public.audit_log WHERE action = 'prueba_ip_auditoria_extra' AND record_id = v_id;
  IF v_row ->> 'ip' = '192.0.2.17' AND v_row ->> 'ip_via' = 'direct' AND NOT (v_row ? 'edge_ip')
     AND v_row -> 'transfer' ->> 'messages' = '1' THEN
    v_ok := v_ok + 1;
  ELSE
    v_fail := v_fail || ' 14=' || coalesce(v_row::text, 'sin fila');
  END IF;

  RAISE EXCEPTION 'PRUEBAS IP AUDITORÍA (se deshace): % de % OK%', v_ok, v_total,
    CASE WHEN v_fail = '' THEN '' ELSE ' | FALLOS:' || v_fail END;
END $$;
