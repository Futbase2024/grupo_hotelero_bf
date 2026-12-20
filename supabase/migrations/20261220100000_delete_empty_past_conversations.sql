-- ============================================================================
-- Borrado de conversaciones VACÍAS de reservas ya terminadas
-- ----------------------------------------------------------------------------
-- Contexto (2026-12-20): el admin participa en todas las conversaciones (547)
-- y la pantalla de mensajes dejó de cargar. 242 de ellas no tienen ni un
-- mensaje: se crean al abrir el chat aunque el huésped no escriba nada.
--
-- Se borran SOLO las que cumplen todo esto:
--   · sin ningún mensaje (así que no hay adjuntos ni avisos de chat);
--   · de una reserva checked_out / cancelled o con check-out pasado;
--   · con al menos 7 días de margen desde el check-out.
-- En cascada se borran sus filas de conversation_participants (FK CASCADE).
-- Ningún trigger de estas tablas se dispara en DELETE.
--
-- Copia de seguridad: lo borrado se guarda en private.* para poder
-- restaurarlo con el ROLLBACK. Borrar esas tablas cuando ya no hagan falta.
--
-- Rollback: 20261220100000_delete_empty_past_conversations.ROLLBACK.sql
-- ============================================================================

BEGIN;

CREATE TEMP TABLE _conv_a_borrar ON COMMIT DROP AS
SELECT c.id
  FROM public.conversations c
  JOIN public.bookings b ON b.id = c.booking_id
 WHERE NOT EXISTS (SELECT 1 FROM public.messages m WHERE m.conversation_id = c.id)
   AND (b.status IN ('checked_out', 'cancelled') OR b.checkout_date < current_date)
   AND b.checkout_date < current_date - 7;

-- Copia de seguridad (fuera de la API: el esquema private no está expuesto)
CREATE TABLE private.backup_20261220_conversations AS
SELECT c.* FROM public.conversations c WHERE c.id IN (SELECT id FROM _conv_a_borrar);

CREATE TABLE private.backup_20261220_conversation_participants AS
SELECT cp.* FROM public.conversation_participants cp
 WHERE cp.conversation_id IN (SELECT id FROM _conv_a_borrar);

REVOKE ALL ON private.backup_20261220_conversations FROM PUBLIC, anon, authenticated;
REVOKE ALL ON private.backup_20261220_conversation_participants FROM PUBLIC, anon, authenticated;

-- Borrado (participantes en cascada)
DELETE FROM public.conversations c
 WHERE c.id IN (SELECT id FROM _conv_a_borrar);

COMMIT;
