# Plan: cargar solo conversaciones recientes en el chat del admin

Fecha: 2026-12-20

## Objetivo
La pantalla de mensajes del admin carga por defecto solo las conversaciones con
actividad en los últimos 90 días (`last_message_at` o `created_at` >= hoy - 90).
Un botón "Ver archivadas" carga todas.

## Cambios
1. `chat_datasource.dart`: parámetro opcional `DateTime? activeSince` en
   `getConversationsByProperty`, `getConversationsForUser`,
   `watchUserConversations` y `_getConversationsBatch`. Filtro en servidor:
   `.or('last_message_at.gte.X,created_at.gte.X')`.
2. `chat_repository.dart` / `chat_repository_impl.dart`: pass-through del parámetro.
3. `conversations_bloc.dart`: `showArchived` en `ConversationsLoaded`, evento
   `ConversationsArchivedToggled`, constante `kConversationsRecentDays = 90`.
   Realtime y refresco respetan el modo actual.
4. Widget nuevo `conversations_archive_bar.dart` (barra "Últimos 90 días · Ver archivadas").
5. `conversations_screen.dart`: muestra la barra sobre la lista y en el estado vacío.
6. Textos en los 6 `.arb` + `flutter gen-l10n`.
7. Tests del bloc (toggle, activeSince) y actualizar fakes de tests existentes.

## Comprobación
`flutter gen-l10n`, `dart fix --apply`, `dart analyze`, `flutter test` (con autorización).
