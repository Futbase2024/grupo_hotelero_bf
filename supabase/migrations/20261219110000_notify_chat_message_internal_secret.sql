-- ============================================================================
-- notify_chat_message: llamar a send-fcm-notifications con x-internal-secret
-- ----------------------------------------------------------------------------
-- Desde la v48 de send-fcm-notifications (2026-12-19) toda llamada sin
-- autenticación recibe 401. Este trigger (messages.trigger_notify_chat_message)
-- la llamaba sin cabecera tras encolar los push del chat → los push no se
-- perdían (los recoge el cron cada 5 min) pero llegaban con retraso.
--
-- Cambios respecto a la definición en producción:
--   · Cabecera x-internal-secret en net.http_post.
--   · SET search_path = '' y nombres totalmente cualificados (SECURITY DEFINER).
--   · La lógica (qué se encola, notificaciones in-app, last_message_at) NO cambia.
--
-- Rollback: 20261219110000_notify_chat_message_internal_secret.ROLLBACK.sql
-- ============================================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.notify_chat_message()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = ''
AS $function$
DECLARE
    conversation_rec RECORD;
    sender_name TEXT;
    sender_role TEXT;
    notification_title TEXT;
    notification_body TEXT;
BEGIN
    -- Solo procesar mensajes nuevos (INSERT)
    IF TG_OP = 'INSERT' THEN
        -- Obtener información de la conversación
        SELECT c.property_id, c.booking_id INTO conversation_rec
        FROM public.conversations c
        WHERE c.id = NEW.conversation_id;

        -- Si no hay conversación, salir
        IF conversation_rec.property_id IS NULL THEN
            RETURN NEW;
        END IF;

        -- Obtener info del remitente
        SELECT si.full_name, si.role INTO sender_name, sender_role
        FROM public.get_senders_info(ARRAY[NEW.sender_user_id]) si
        LIMIT 1;

        -- Si no hay nombre, usar uno por defecto
        IF sender_name IS NULL THEN
            sender_name := 'Usuario';
        END IF;

        -- Preparar título y cuerpo de la notificación
        notification_title := '💬 Nuevo mensaje';

        -- El contenido de los adjuntos es un storage path: nunca mostrarlo
        IF NEW.msg_type = 'image' THEN
            notification_body := sender_name || ': 📷 Imagen';
        ELSIF NEW.msg_type = 'file' THEN
            notification_body := sender_name || ': 📎 ' ||
                COALESCE(NULLIF(NEW.file_name, ''), 'Documento');
        ELSIF LENGTH(NEW.content) > 100 THEN
            notification_body := sender_name || ': ' || SUBSTRING(NEW.content FROM 1 FOR 97) || '...';
        ELSE
            notification_body := sender_name || ': ' || COALESCE(NEW.content, 'Mensaje');
        END IF;

        -- Insertar notificaciones push para todos los participantes excepto el remitente
        INSERT INTO public.notification_queue (
            id, user_id, token, title, body, data, processed, created_at
        )
        SELECT
            gen_random_uuid(),
            cp.user_id,
            ft.token,
            notification_title,
            notification_body,
            jsonb_build_object(
                'type', 'chat_message',
                'conversation_id', NEW.conversation_id,
                'message_id', NEW.id,
                'sender_id', NEW.sender_user_id,
                'sender_name', sender_name,
                'property_id', conversation_rec.property_id
            ),
            false,
            NOW()
        FROM public.conversation_participants cp
        JOIN public.fcm_tokens ft ON ft.user_id = cp.user_id AND ft.is_active = true
        WHERE cp.conversation_id = NEW.conversation_id
        AND cp.user_id != NEW.sender_user_id;

        -- Crear notificaciones in-app según el rol del remitente
        IF sender_role = 'guest' THEN
            INSERT INTO public.staff_notifications (
                type, title, body, property_id, data, is_read, created_at
            ) VALUES (
                'chat_message',
                notification_title,
                notification_body,
                conversation_rec.property_id,
                jsonb_build_object(
                    'conversation_id', NEW.conversation_id,
                    'message_id', NEW.id,
                    'sender_id', NEW.sender_user_id,
                    'sender_name', sender_name
                ),
                false,
                NOW()
            );
        ELSE
            INSERT INTO public.guest_notifications (
                user_id, type, title, body, data, is_read, created_at
            )
            SELECT
                cp.user_id,
                'chat_message',
                notification_title,
                notification_body,
                jsonb_build_object(
                    'conversation_id', NEW.conversation_id,
                    'message_id', NEW.id,
                    'sender_id', NEW.sender_user_id,
                    'sender_name', sender_name
                ),
                false,
                NOW()
            FROM public.conversation_participants cp
            WHERE cp.conversation_id = NEW.conversation_id
            AND cp.user_id != NEW.sender_user_id
            AND cp.role = 'guest';
        END IF;

        -- Actualizar last_message_at en la conversación
        UPDATE public.conversations
        SET last_message_at = NEW.created_at
        WHERE id = NEW.conversation_id;

        -- Llamar a la Edge Function UNA SOLA VEZ para procesar la cola
        PERFORM net.http_post(
            url     := 'https://qwepisgdqlmqfxwqkztz.supabase.co/functions/v1/send-fcm-notifications',
            headers := jsonb_build_object(
                'Content-Type', 'application/json',
                'x-internal-secret', public.internal_functions_secret()
            ),
            body    := '{}'::jsonb
        );
    END IF;

    RETURN NEW;
END;
$function$;

COMMIT;
