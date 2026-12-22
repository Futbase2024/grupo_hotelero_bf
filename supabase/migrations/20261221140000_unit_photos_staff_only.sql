-- ============================================================================
-- 20261221140000_unit_photos_staff_only — R2 (inventario de infra-proyectos)
-- ----------------------------------------------------------------------------
-- Problema: en el bucket PÚBLICO `unit-photos`, las políticas
--   unit_photos_write_authenticated  (INSERT)
--   unit_photos_update_authenticated (UPDATE)
--   unit_photos_delete_authenticated (DELETE)
-- solo comprueban bucket_id. Como el alta anónima está abierta, cualquiera puede
-- subir ficheros arbitrarios que se sirven en api-bfstay.axnoria.com (y en
-- *.supabase.co). El bucket no tiene límite de tamaño ni de tipo.
--
-- Quién escribe hoy en unit-photos (comprobado el 2026-12-21):
--   * la app (huésped, staff y web) NO sube, ni sustituye ni borra: solo getPublicUrl;
--   * ninguna edge function toca el bucket (admin-panel desplegada v27 no usa Storage);
--   * los 93 objetos no tienen owner: se subieron desde el panel de Supabase, que usa
--     service_role y no pasa por RLS (sigue funcionando igual).
--
-- Cambios:
--   1. INSERT / UPDATE / DELETE solo para staff (is_staff(): rol staff o admin en user_roles).
--   2. SELECT solo para staff. Sin una política SELECT, PostgreSQL no deja que un UPDATE o
--      DELETE con WHERE encuentre filas (ni para el staff), y la API de Storage necesita SELECT
--      para borrar y para subir con upsert. NO afecta a las URL públicas
--      (/object/public/...), que no pasan por RLS; los anónimos siguen sin poder listar.
--   3. Límites del bucket (se aplican a TODAS las subidas, también las del panel y
--      service_role): 10 MB y solo jpeg, png, webp y heic. Los ficheros que ya hay no cambian
--      (incluidos los 2 PDF antiguos de Normas/, que la app ya no usa).
--
-- Compatible con la app publicada (1.0.56) y con la 1.0.58. Sin cambios en la app.
-- Pruebas: supabase/tests/unit_photos_staff_only_pruebas.sql (se deshacen solas).
-- Rollback: 20261221140000_unit_photos_staff_only.ROLLBACK.sql
-- ============================================================================
BEGIN;

DROP POLICY IF EXISTS unit_photos_write_authenticated  ON storage.objects;
DROP POLICY IF EXISTS unit_photos_update_authenticated ON storage.objects;
DROP POLICY IF EXISTS unit_photos_delete_authenticated ON storage.objects;

CREATE POLICY unit_photos_staff_select ON storage.objects
  FOR SELECT TO authenticated
  USING (bucket_id = 'unit-photos' AND public.is_staff());

CREATE POLICY unit_photos_staff_insert ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'unit-photos' AND public.is_staff());

CREATE POLICY unit_photos_staff_update ON storage.objects
  FOR UPDATE TO authenticated
  USING (bucket_id = 'unit-photos' AND public.is_staff())
  WITH CHECK (bucket_id = 'unit-photos' AND public.is_staff());

CREATE POLICY unit_photos_staff_delete ON storage.objects
  FOR DELETE TO authenticated
  USING (bucket_id = 'unit-photos' AND public.is_staff());

UPDATE storage.buckets
   SET file_size_limit    = 10485760,  -- 10 MB
       allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/heic']
 WHERE id = 'unit-photos';

-- Comprobación: si algo no ha quedado como se espera, se deshace todo.
DO $$
DECLARE
  v_pol integer;
  v_old integer;
  v_ok  boolean;
BEGIN
  SELECT count(*) INTO v_pol FROM pg_policies
   WHERE schemaname = 'storage' AND tablename = 'objects'
     AND policyname IN ('unit_photos_staff_select', 'unit_photos_staff_insert',
                        'unit_photos_staff_update', 'unit_photos_staff_delete');
  SELECT count(*) INTO v_old FROM pg_policies
   WHERE schemaname = 'storage' AND tablename = 'objects'
     AND policyname IN ('unit_photos_write_authenticated', 'unit_photos_update_authenticated',
                        'unit_photos_delete_authenticated');
  SELECT file_size_limit = 10485760
         AND allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/heic']
    INTO v_ok FROM storage.buckets WHERE id = 'unit-photos';
  IF v_pol <> 4 OR v_old <> 0 OR v_ok IS NOT TRUE THEN
    RAISE EXCEPTION 'unit_photos_staff_only: estado inesperado (nuevas %, antiguas %, bucket %)',
      v_pol, v_old, v_ok;
  END IF;
END $$;

COMMIT;
