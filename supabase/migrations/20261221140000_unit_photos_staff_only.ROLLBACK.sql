-- ROLLBACK de 20261221140000_unit_photos_staff_only.sql
-- Deja las políticas y el bucket `unit-photos` exactamente como estaban el 2026-12-21
-- (escritura para cualquier autenticado, sin SELECT, sin límites). Vuelve a abrir R2:
-- usarlo solo si la migración rompe algo, y corregirlo después.
BEGIN;

DROP POLICY IF EXISTS unit_photos_staff_select ON storage.objects;
DROP POLICY IF EXISTS unit_photos_staff_insert ON storage.objects;
DROP POLICY IF EXISTS unit_photos_staff_update ON storage.objects;
DROP POLICY IF EXISTS unit_photos_staff_delete ON storage.objects;

CREATE POLICY unit_photos_write_authenticated ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'unit-photos');

CREATE POLICY unit_photos_update_authenticated ON storage.objects
  FOR UPDATE TO authenticated
  USING (bucket_id = 'unit-photos');

CREATE POLICY unit_photos_delete_authenticated ON storage.objects
  FOR DELETE TO authenticated
  USING (bucket_id = 'unit-photos');

UPDATE storage.buckets
   SET file_size_limit = NULL, allowed_mime_types = NULL
 WHERE id = 'unit-photos';

COMMIT;
