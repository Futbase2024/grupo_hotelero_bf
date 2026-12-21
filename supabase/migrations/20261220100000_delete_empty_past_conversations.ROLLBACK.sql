-- ROLLBACK de 20261220100000_delete_empty_past_conversations.sql
-- Restaura las conversaciones vacías borradas y sus participantes desde la
-- copia en private.*. No dispara add_staff_to_conversation de forma dañina:
-- los participantes se restauran tal cual estaban (ON CONFLICT DO NOTHING).

BEGIN;

INSERT INTO public.conversations
SELECT * FROM private.backup_20261220_conversations
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.conversation_participants
SELECT * FROM private.backup_20261220_conversation_participants
ON CONFLICT DO NOTHING;

COMMIT;

-- Cuando ya no haga falta la copia:
-- DROP TABLE private.backup_20261220_conversations;
-- DROP TABLE private.backup_20261220_conversation_participants;
