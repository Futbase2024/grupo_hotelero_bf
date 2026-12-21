-- Rollback de 20261205100000_guest_documents_delete_after_checkout.sql
-- Vuelve a borrar las imágenes 24 h después de validar el check-in.
-- ⚠️ Al aplicarlo, las reservas validadas hace más de 24 h pasan a vencidas y
-- el cron borrará sus imágenes en la siguiente pasada (máx. 15 min).
-- Las filas ya marcadas con 'after_checkout' se conservan (por eso el valor
-- sigue en el CHECK).

ALTER TABLE public.guest_documents
  DROP CONSTRAINT IF EXISTS guest_documents_deleted_reason_check;
ALTER TABLE public.guest_documents
  ADD CONSTRAINT guest_documents_deleted_reason_check CHECK (
    deleted_reason IS NULL OR deleted_reason IN (
      'validated_24h', 'booking_cancelled', 'checkout_not_validated', 'manual',
      'after_checkout'
    )
  );

COMMENT ON COLUMN public.guest_documents.deleted_reason IS
  'validated_24h | booking_cancelled | checkout_not_validated | manual';

CREATE OR REPLACE FUNCTION public.booking_documents_deletion_schedule(p_booking_id UUID)
 RETURNS TABLE (scheduled_at TIMESTAMPTZ, reason TEXT)
 LANGUAGE sql
 STABLE
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    CASE
      WHEN r.booking_id IS NOT NULL THEN NULL
      WHEN b.status = 'cancelled' THEN COALESCE(b.updated_at, now())
      WHEN c.status = 'validated' AND c.validated_at IS NOT NULL
        THEN c.validated_at + INTERVAL '24 hours'
      ELSE ((b.checkout_date + 1)::timestamp AT TIME ZONE 'Europe/Madrid')
    END,
    CASE
      WHEN r.booking_id IS NOT NULL THEN NULL
      WHEN b.status = 'cancelled' THEN 'booking_cancelled'
      WHEN c.status = 'validated' AND c.validated_at IS NOT NULL THEN 'validated_24h'
      ELSE 'checkout_not_validated'
    END
  FROM public.bookings b
  LEFT JOIN public.checkins c ON c.booking_id = b.id
  LEFT JOIN public.booking_document_retentions r ON r.booking_id = b.id
  WHERE b.id = p_booking_id;
$function$;

REVOKE EXECUTE ON FUNCTION public.booking_documents_deletion_schedule(UUID) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.booking_documents_deletion_schedule(UUID) TO service_role;
