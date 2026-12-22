-- Pruebas de 20261221130000_app_version_log (report_app_version + RLS)
-- Ejecutadas el 2026-12-21: 19/19 (17 y 19 corregidas después: el booleano salía como t/f).
-- Un único bloque DO que TERMINA SIEMPRE CON UN ERROR INTENCIONADO (P0001):
-- así se deshace todo lo que escribe. El resultado va en el mensaje del error.
-- Usa un usuario anónimo real y un staff real solo dentro del bloque; no queda nada.

DO $$
DECLARE
  v_anon  uuid;
  v_staff uuid;
  v_got   text;
  v_n     integer;
  v_all   boolean := true;
  v_out   text := '';
  v_row   public.app_version_log%ROWTYPE;
BEGIN
  SELECT u.id INTO v_anon
    FROM auth.users u
   WHERE u.is_anonymous
     AND NOT EXISTS (SELECT 1 FROM public.app_version_log l WHERE l.user_id = u.id)
   LIMIT 1;
  SELECT ur.user_id INTO v_staff
    FROM public.user_roles ur JOIN auth.users u ON u.id = ur.user_id
   WHERE ur.role IN ('staff', 'admin')
   LIMIT 1;
  IF v_anon IS NULL OR v_staff IS NULL THEN
    RAISE EXCEPTION 'No hay usuario anónimo o staff para probar';
  END IF;

  -- ── Como huésped anónimo ────────────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_anon, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  SET LOCAL ROLE authenticated;

  -- 1. Alta válida
  BEGIN
    PERFORM public.report_app_version('ios', '1.0.58', 58);
    v_got := 'ok';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 1 alta anónimo: esperado ok, obtenido %s, %s', v_got, v_got = 'ok');
  v_all := v_all AND v_got = 'ok';

  -- 2. Repetir la misma versión (debe actualizar, no duplicar)
  BEGIN
    PERFORM public.report_app_version('ios', '1.0.58', 58);
    v_got := 'ok';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 2 repetir: esperado ok, obtenido %s, %s', v_got, v_got = 'ok');
  v_all := v_all AND v_got = 'ok';

  -- 3. Plataforma no válida
  BEGIN
    PERFORM public.report_app_version('windows', '1.0.58', 58);
    v_got := 'sin error';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 3 plataforma windows: esperado 22023, obtenido %s, %s', v_got, v_got = '22023');
  v_all := v_all AND v_got = '22023';

  -- 4. Versión no válida (corta)
  BEGIN
    PERFORM public.report_app_version('ios', '1.0', 58);
    v_got := 'sin error';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 4 versión 1.0: esperado 22023, obtenido %s, %s', v_got, v_got = '22023');
  v_all := v_all AND v_got = '22023';

  -- 5. Versión no válida (texto añadido)
  BEGIN
    PERFORM public.report_app_version('ios', '1.0.58-x', 58);
    v_got := 'sin error';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 5 versión 1.0.58-x: esperado 22023, obtenido %s, %s', v_got, v_got = '22023');
  v_all := v_all AND v_got = '22023';

  -- 6. Build negativo
  BEGIN
    PERFORM public.report_app_version('ios', '1.0.58', -1);
    v_got := 'sin error';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 6 build -1: esperado 22023, obtenido %s, %s', v_got, v_got = '22023');
  v_all := v_all AND v_got = '22023';

  -- 7. Build nulo
  BEGIN
    PERFORM public.report_app_version('ios', '1.0.58', NULL);
    v_got := 'sin error';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 7 build nulo: esperado 22023, obtenido %s, %s', v_got, v_got = '22023');
  v_all := v_all AND v_got = '22023';

  -- 8. El huésped no ve la tabla (ni su propia fila)
  SELECT count(*) INTO v_n FROM public.app_version_log;
  v_out := v_out || format(' | 8 huésped lee: esperado 0 filas, obtenido %s, %s', v_n, v_n = 0);
  v_all := v_all AND v_n = 0;

  -- 9. El huésped no puede insertar directamente
  BEGIN
    INSERT INTO public.app_version_log (user_id, platform, app_version, build_number, is_anonymous, role)
    VALUES (v_anon, 'ios', '9.9.9', 1, false, 'admin');
    v_got := 'sin error';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 9 huésped INSERT directo: esperado 42501, obtenido %s, %s', v_got, v_got = '42501');
  v_all := v_all AND v_got = '42501';

  -- 10. Ni actualizar ni borrar directamente
  BEGIN
    UPDATE public.app_version_log SET role = 'admin' WHERE user_id = v_anon;
    v_got := 'sin error';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 10 huésped UPDATE directo: esperado 42501, obtenido %s, %s', v_got, v_got = '42501');
  v_all := v_all AND v_got = '42501';

  BEGIN
    DELETE FROM public.app_version_log WHERE user_id = v_anon;
    v_got := 'sin error';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 11 huésped DELETE directo: esperado 42501, obtenido %s, %s', v_got, v_got = '42501');
  v_all := v_all AND v_got = '42501';

  -- 12. Límite de 20 combinaciones por usuario (25 intentos, sin error)
  BEGIN
    FOR i IN 1..25 LOOP
      PERFORM public.report_app_version('android', '9.9.' || i, i);
    END LOOP;
    v_got := 'ok';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 12 25 versiones distintas: esperado ok, obtenido %s, %s', v_got, v_got = 'ok');
  v_all := v_all AND v_got = 'ok';

  -- 13. Sin sesión
  PERFORM set_config('request.jwt.claims', '{"role":"authenticated"}', true);
  BEGIN
    PERFORM public.report_app_version('ios', '1.0.58', 58);
    v_got := 'sin error';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 13 sin sesión: esperado 42501, obtenido %s, %s', v_got, v_got = '42501');
  v_all := v_all AND v_got = '42501';

  -- 14. Rol anon (sin sesión de PostgREST) no puede ejecutar la RPC
  RESET ROLE;
  SET LOCAL ROLE anon;
  BEGIN
    PERFORM public.report_app_version('ios', '1.0.58', 58);
    v_got := 'sin error';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 14 rol anon ejecuta: esperado 42501, obtenido %s, %s', v_got, v_got = '42501');
  v_all := v_all AND v_got = '42501';

  -- ── Como staff ──────────────────────────────────────────────────────────
  RESET ROLE;
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_staff, 'role', 'authenticated', 'is_anonymous', false)::text, true);
  SET LOCAL ROLE authenticated;

  -- 15. Alta del staff
  BEGIN
    PERFORM public.report_app_version('web', '1.0.58', 58);
    v_got := 'ok';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_out := v_out || format(' | 15 alta staff: esperado ok, obtenido %s, %s', v_got, v_got = 'ok');
  v_all := v_all AND v_got = 'ok';

  -- 16. El staff lee las 20 filas del huésped (1 iOS + 19 Android, límite) y la suya
  SELECT count(*) INTO v_n FROM public.app_version_log WHERE user_id IN (v_anon, v_staff);
  v_out := v_out || format(' | 16 staff lee: esperado 21 filas, obtenido %s, %s', v_n, v_n = 21);
  v_all := v_all AND v_n = 21;

  -- ── Comprobación de los datos (como postgres) ───────────────────────────
  RESET ROLE;

  SELECT * INTO v_row FROM public.app_version_log
   WHERE user_id = v_anon AND platform = 'ios' AND app_version = '1.0.58' AND build_number = 58;
  v_got := format('anon=%s role=%s count=%s', v_row.is_anonymous::text, v_row.role, v_row.report_count);
  v_out := v_out || format(' | 17 fila huésped: esperado anon=true role=guest count=2, obtenido %s, %s',
                           v_got, v_got = 'anon=true role=guest count=2');
  v_all := v_all AND v_got = 'anon=true role=guest count=2';

  SELECT count(*) INTO v_n FROM public.app_version_log WHERE user_id = v_anon;
  v_out := v_out || format(' | 18 filas del huésped (límite): esperado 20, obtenido %s, %s', v_n, v_n = 20);
  v_all := v_all AND v_n = 20;

  SELECT * INTO v_row FROM public.app_version_log WHERE user_id = v_staff AND platform = 'web';
  v_got := format('anon=%s staff=%s', v_row.is_anonymous::text, (v_row.role IN ('staff', 'admin'))::text);
  v_out := v_out || format(' | 19 fila staff: esperado anon=false staff=true, obtenido %s, %s',
                           v_got, v_got = 'anon=false staff=true');
  v_all := v_all AND v_got = 'anon=false staff=true';

  -- Fin: error intencionado para deshacer todo
  RAISE EXCEPTION 'PRUEBAS app_version_log: % %', CASE WHEN v_all THEN 'TODO OK' ELSE 'HAY FALLOS' END, v_out;
END;
$$;
