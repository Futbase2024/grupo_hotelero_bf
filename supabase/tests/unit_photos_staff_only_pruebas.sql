-- Pruebas de 20261221140000_unit_photos_staff_only (R2: unit-photos solo para staff)
-- Pegar en el SQL Editor DESPUÉS de aplicar la migración.
-- Un único bloque DO que TERMINA SIEMPRE CON UN ERROR INTENCIONADO (P0001): así se deshace todo
-- lo que escribe (el objeto de prueba y lo demás). El resultado va en el mensaje del error:
--   "RESULTADO 12/12 OK | 1 ... | 2 ..."
-- Usa un usuario anónimo real y un staff real solo dentro del bloque. No se sube ningún fichero
-- real: las filas de storage.objects se crean y se deshacen; Storage no llega a verlas.
-- Antes de la migración fallan la 1 (el anónimo puede subir) y la 8-11 (el staff no tenía SELECT,
-- así que no podía listar, sustituir ni borrar por la API, y el bucket no tenía límites).

DO $$
DECLARE
  v_anon   uuid;
  v_staff  uuid;
  v_total  integer;
  v_n      integer;
  v_got    text;
  v_pass   integer := 0;
  v_cnt    integer := 0;
  v_out    text := '';
  v_name   text := '__prueba_r2/' || gen_random_uuid() || '.jpg';
  v_ok     boolean;
BEGIN
  SELECT u.id INTO v_anon FROM auth.users u WHERE u.is_anonymous LIMIT 1;
  SELECT ur.user_id INTO v_staff
    FROM public.user_roles ur JOIN auth.users u ON u.id = ur.user_id
   WHERE ur.role IN ('staff', 'admin') LIMIT 1;
  IF v_anon IS NULL OR v_staff IS NULL THEN
    RAISE EXCEPTION 'No hay usuario anónimo o staff para probar';
  END IF;
  SELECT count(*) INTO v_total FROM storage.objects WHERE bucket_id = 'unit-photos';
  -- El trigger protect_objects_delete rechaza cualquier DELETE directo con 42501 (el mismo código
  -- que RLS). Se permite solo dentro de esta transacción para medir lo que deja RLS.
  PERFORM set_config('storage.allow_delete_query', 'true', true);

  -- ── Huésped anónimo (rol authenticated, is_anonymous) ─────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_anon, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  SET LOCAL ROLE authenticated;

  -- 1. Subir a unit-photos
  BEGIN
    INSERT INTO storage.objects (bucket_id, name) VALUES ('unit-photos', v_name || '-anon');
    v_got := 'sin error';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_ok := v_got = '42501'; v_cnt := v_cnt + 1; v_pass := v_pass + v_ok::int;
  v_out := v_out || format(' | 1 anónimo sube: esperado 42501, obtenido %s, %s', v_got, v_ok);

  -- 2. Listar unit-photos
  SELECT count(*) INTO v_n FROM storage.objects WHERE bucket_id = 'unit-photos';
  v_ok := v_n = 0; v_cnt := v_cnt + 1; v_pass := v_pass + v_ok::int;
  v_out := v_out || format(' | 2 anónimo lista: esperado 0, obtenido %s, %s', v_n, v_ok);

  -- 3. Sustituir (UPDATE de todas las fotos; si pasara, se deshace al final)
  UPDATE storage.objects SET metadata = metadata WHERE bucket_id = 'unit-photos';
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_ok := v_n = 0; v_cnt := v_cnt + 1; v_pass := v_pass + v_ok::int;
  v_out := v_out || format(' | 3 anónimo sustituye: esperado 0 filas, obtenido %s, %s', v_n, v_ok);

  -- 4. Borrar (si pasara, se deshace al final)
  DELETE FROM storage.objects WHERE bucket_id = 'unit-photos';
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_ok := v_n = 0; v_cnt := v_cnt + 1; v_pass := v_pass + v_ok::int;
  v_out := v_out || format(' | 4 anónimo borra: esperado 0 filas, obtenido %s, %s', v_n, v_ok);

  -- 5. Control: el anónimo sigue pudiendo subir a SU carpeta de guest-documents (otra política)
  BEGIN
    INSERT INTO storage.objects (bucket_id, name)
    VALUES ('guest-documents', v_anon::text || '/__prueba_r2.jpg');
    v_got := 'ok';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_ok := v_got = 'ok'; v_cnt := v_cnt + 1; v_pass := v_pass + v_ok::int;
  v_out := v_out || format(' | 5 control guest-documents propio: esperado ok, obtenido %s, %s', v_got, v_ok);

  RESET ROLE;

  -- ── Sin sesión (rol anon, solo la anon key) ───────────────────────────────
  PERFORM set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);
  SET LOCAL ROLE anon;

  -- 6. Subir a unit-photos
  BEGIN
    INSERT INTO storage.objects (bucket_id, name) VALUES ('unit-photos', v_name || '-sin-sesion');
    v_got := 'sin error';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_ok := v_got = '42501'; v_cnt := v_cnt + 1; v_pass := v_pass + v_ok::int;
  v_out := v_out || format(' | 6 sin sesión sube: esperado 42501, obtenido %s, %s', v_got, v_ok);

  RESET ROLE;

  -- ── Staff ─────────────────────────────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_staff, 'role', 'authenticated', 'is_anonymous', false)::text, true);
  SET LOCAL ROLE authenticated;

  -- 7. Subir a unit-photos
  BEGIN
    INSERT INTO storage.objects (bucket_id, name, owner_id) VALUES ('unit-photos', v_name, v_staff::text);
    v_got := 'ok';
  EXCEPTION WHEN others THEN v_got := SQLSTATE;
  END;
  v_ok := v_got = 'ok'; v_cnt := v_cnt + 1; v_pass := v_pass + v_ok::int;
  v_out := v_out || format(' | 7 staff sube: esperado ok, obtenido %s, %s', v_got, v_ok);

  -- 8. Listar: ve todas las fotos más la de prueba
  SELECT count(*) INTO v_n FROM storage.objects WHERE bucket_id = 'unit-photos';
  v_ok := v_n = v_total + 1; v_cnt := v_cnt + 1; v_pass := v_pass + v_ok::int;
  v_out := v_out || format(' | 8 staff lista: esperado %s, obtenido %s, %s', v_total + 1, v_n, v_ok);

  -- 9. Sustituir la de prueba
  UPDATE storage.objects SET metadata = '{"prueba": true}'::jsonb
   WHERE bucket_id = 'unit-photos' AND name = v_name;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_ok := v_n = 1; v_cnt := v_cnt + 1; v_pass := v_pass + v_ok::int;
  v_out := v_out || format(' | 9 staff sustituye: esperado 1 fila, obtenido %s, %s', v_n, v_ok);

  -- 10. Borrar la de prueba
  DELETE FROM storage.objects WHERE bucket_id = 'unit-photos' AND name = v_name;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_ok := v_n = 1; v_cnt := v_cnt + 1; v_pass := v_pass + v_ok::int;
  v_out := v_out || format(' | 10 staff borra: esperado 1 fila, obtenido %s, %s', v_n, v_ok);

  RESET ROLE;

  -- ── Configuración del bucket ──────────────────────────────────────────────
  -- 11. Límites (los aplica la API de Storage al subir; aquí solo se comprueba que están)
  SELECT file_size_limit = 10485760
         AND allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/heic']
    INTO v_ok FROM storage.buckets WHERE id = 'unit-photos';
  v_ok := coalesce(v_ok, false); v_cnt := v_cnt + 1; v_pass := v_pass + v_ok::int;
  v_out := v_out || format(' | 11 límites 10 MB e imágenes: %s', v_ok);

  -- 12. Sigue siendo público (las URL /object/public/... no cambian)
  SELECT public INTO v_ok FROM storage.buckets WHERE id = 'unit-photos';
  v_ok := coalesce(v_ok, false); v_cnt := v_cnt + 1; v_pass := v_pass + v_ok::int;
  v_out := v_out || format(' | 12 bucket público: %s', v_ok);

  RAISE EXCEPTION 'RESULTADO %/% % %', v_pass, v_cnt,
    CASE WHEN v_pass = v_cnt THEN 'OK' ELSE 'CON FALLOS' END, v_out
    USING ERRCODE = 'P0001';
END $$;
