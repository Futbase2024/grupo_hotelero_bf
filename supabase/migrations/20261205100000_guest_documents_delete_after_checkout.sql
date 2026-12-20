-- ============================================================================
-- Imágenes de documentos de identidad: se borran tras el check-out
-- ============================================================================
-- Antes: check-in validado → 24 h después de `checkins.validated_at`.
-- Ahora: toda reserva no cancelada (validada o no) → al día siguiente del
-- `checkout_date` a las 00:00 (Europe/Madrid), motivo `after_checkout`.
--
-- Se mantienen `validated_24h` y `checkout_not_validated` en el CHECK para
-- las filas ya borradas con esos motivos (histórico).
--
-- ⚠️ Privacidad: la foto queda guardada durante toda la estancia. La
-- normativa de registro de viajeros no ampara guardar la imagen; conviene
-- dejar documentado el motivo operativo de este plazo.
-- ============================================================================

ALTER TABLE public.guest_documents
  DROP CONSTRAINT IF EXISTS guest_documents_deleted_reason_check;
ALTER TABLE public.guest_documents
  ADD CONSTRAINT guest_documents_deleted_reason_check CHECK (
    deleted_reason IS NULL OR deleted_reason IN (
      'after_checkout', 'booking_cancelled', 'manual',
      'validated_24h', 'checkout_not_validated'
    )
  );

COMMENT ON COLUMN public.guest_documents.deleted_reason IS
  'after_checkout | booking_cancelled | manual (históricos: validated_24h, checkout_not_validated)';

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
      ELSE ((b.checkout_date + 1)::timestamp AT TIME ZONE 'Europe/Madrid')
    END,
    CASE
      WHEN r.booking_id IS NOT NULL THEN NULL
      WHEN b.status = 'cancelled' THEN 'booking_cancelled'
      ELSE 'after_checkout'
    END
  FROM public.bookings b
  LEFT JOIN public.booking_document_retentions r ON r.booking_id = b.id
  WHERE b.id = p_booking_id;
$function$;

REVOKE EXECUTE ON FUNCTION public.booking_documents_deletion_schedule(UUID) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.booking_documents_deletion_schedule(UUID) TO service_role;
