# Plan: blindaje de validate-booking-code y send-fcm-notifications (2026-12-19)

## Hallazgos

### validate-booking-code (v19 desplegada, verify_jwt=false, sin código en el repo)
- Con un código válido de una reserva SIN `primary_guest_user_id`, la comprobación
  "email_mismatch" no se aplica → para cualquier email existente (admin incluido):
  1. `user_roles.upsert({role:'guest'}, onConflict:'user_id')` → sobrescribe el rol (admin → guest).
  2. Vincula la reserva a ese usuario.
  3. `generateLink(magiclink)` + `verifyOtp` → devuelve access/refresh token de ESE usuario
     (o el magic link en el fallback). Toma de cuenta completa con email + código.
- Además: no comprueba que el email sea el de la reserva (`bookings.guest_email`);
  un código ya reclamado permite re-vincular la reserva; `listUsers()` solo mira la
  primera página; el rol se guarda en `user_metadata` (editable por el usuario).
- Uso: ninguno. La app entra con `signInAnonymously` y nunca la ha llamado (ni en el
  historial de git). Sin rastro de explotación en BD (único admin intacto, 0 reservas
  vinculadas a él, 0 usuarios creados por la función).

### send-fcm-notifications (v47 desplegada, verify_jwt=false)
- El código desplegado NO comprueba autenticación (el del repo solo la comprobaba si
  venía cabecera). Cualquiera puede invocarla: procesa la cola, gasta cuota FCM y borra
  tokens de `fcm_tokens` que fallen.
- El repo está desfasado respecto a lo desplegado (v43: retry OAuth, limpieza de tokens).
- Llamadores: cron `process-stuck-notifications` (*/5, sin cabecera) y la app
  (`functions.invoke` → JWT del usuario). Las 3 funciones trigger antiguas
  (`notify_fcm_immediately`, `process_notification_queue_trigger`,
  `trigger_process_notification_queue`) no están enganchadas a ningún trigger.

## Cambios

1. `supabase/functions/validate-booking-code/index.ts` (nuevo en repo, corregido):
   - El email debe coincidir con `bookings.guest_email`.
   - Si la reserva ya tiene huésped → 409, nunca re-vincula.
   - Crea SIEMPRE un usuario nuevo; si el email ya existe en auth → 409. Nunca emite
     sesión para un usuario preexistente.
   - Rol: `insert` (no upsert) en `user_roles` solo para el usuario recién creado; rol en
     `app_metadata`. Jamás modifica roles existentes.
   - Vinculación atómica (`primary_guest_user_id IS NULL`); si pierde la carrera borra
     el usuario creado.
   - Sin fallback de magic link en la respuesta.
   - **Recomendación alternativa: borrarla**, ya que nada la usa.
2. `supabase/functions/send-fcm-notifications/index.ts`: base = v47 desplegada +
   `isAuthorized()`: service_role, `x-internal-secret` (Vault, mismo patrón que send-fcm
   y cleanup-documents) o JWT de usuario válido (`auth.getUser`). 401 en otro caso.
3. Migración `20261219100000_send_fcm_notifications_internal_secret.sql` (+ ROLLBACK):
   cron y las 3 funciones trigger envían `x-internal-secret`.
4. README de send-fcm-notifications actualizado.

## Revisión 2 (decisiones del usuario, 2026-12-19)
- validate-booking-code: se BORRA. v19 archivada en `supabase/archive/validate-booking-code_v19/`
  (fuera de functions/, con README del motivo). Se descarta la versión corregida.
- send-fcm-notifications, vía JWT limitada: solo staff no anónimo; solo procesa filas
  con `created_by = uid`; nunca borra tokens. Nueva columna `notification_queue.created_by`
  fijada por el trigger guard (authenticated/anon → auth.uid(); servidor → NULL).
  Vías x-internal-secret y service role: acceso completo.
- Vault: `internal_functions_secret` existe (64 chars), dueño postgres, cron corre como
  postgres; cleanup-documents ya lo usa con 200.
- Siguiente: auditar admin-login (solo lectura).

## Estado (2026-12-19)
- [x] Paso 1: migración aplicada (search_path = '' en las 4 funciones SECURITY DEFINER).
      Cron 13:15 → 200.
- [x] Paso 2: send-fcm-notifications v48 desplegada (verify_jwt=false). Sin cabecera,
      anon key, secreto falso y JWT anónimo → 401. Cron 13:50 → 200. v47 archivada en
      `supabase/archive/send-fcm-notifications_v47/`.
- [ ] Prueba del staff desde la app: pendiente del próximo check-in real (consulta abajo).
- [ ] Paso 3: borrar validate-booking-code — APROBADO por el usuario, pero la CLI da 403
      (cuenta sin privilegios) y el MCP no tiene borrado. Hay que borrarla desde el
      dashboard (Edge Functions → validate-booking-code → Delete). Después: comprobar 404.
- [x] REGRESIÓN detectada tras el paso 2: el trigger activo `messages.trigger_notify_chat_message`
      (función `notify_chat_message`) llamaba a send-fcm-notifications sin cabecera → con la
      v48 recibía 401 y los push de chat salían solo con el cron (≤5 min). Corregido con
      `20261219110000_notify_chat_message_internal_secret.sql` (aplicada 2026-12-19,
      search_path = '', nombres cualificados). 0 llamadas de chat afectadas antes del arreglo.
- [x] Búsqueda completa (funciones de todos los esquemas, crons, tgargs de triggers,
      vistas, webhooks): 5 llamadores de send-fcm-notifications, los 5 con x-internal-secret.
- [x] Auditoría de admin-login: sin toma de cuenta; no la usa la app. Archivada en
      `supabase/archive/admin-login_v20/`.
- [x] Borrado desde el dashboard (usuario): validate-booking-code y admin-login.
      Comprobado 2026-12-19 ~14:05 UTC: ambas URLs → 404 NOT_FOUND.
- [x] Prueba de chat (2026-12-19 14:04:35 UTC): 7 filas chat_message, created_by NULL,
      enviadas en 1-4 s por la llamada del trigger (200, processed 7, errors 0).

## Consulta de verificación de la cola (solo lectura)
```sql
SELECT q.created_at,
       q.data->>'type'                                    AS tipo,
       q.created_by,
       q.processed,
       round(extract(epoch FROM q.processed_at - q.created_at)) AS segundos_hasta_envio,
       q.error
  FROM public.notification_queue q
 WHERE q.created_at > now() - interval '2 hours'
   AND q.data->>'type' IN ('checkin_status_update', 'chat_message')
 ORDER BY q.created_at DESC
 LIMIT 20;
```
- checkin_status_update (vía staff): created_by = uid del staff, segundos_hasta_envio pequeño.
- chat_message (vía servidor): created_by NULL; con la corrección, segundos pequeños; sin
  ella, se envía en la siguiente pasada del cron.

## Pendientes
- **Timeouts de DNS en pg_net** (ya ocurrían antes, 1-8/hora): algunas llamadas del
  cron mueren con "Timeout of 5000 ms reached (DNS time 5000 ms)". El cron de
  send-fcm-notifications usa el timeout por defecto (5 s); la siguiente pasada lo
  recoge. Valorar subir `timeout_milliseconds` o revisarlo con soporte de Supabase.
- **Push duplicados (aplazado por el usuario 2026-12-19)**: el cron (vía interna) y la
  llamada del staff (vía JWT) pueden leer la misma fila `processed=false` a la vez y
  enviarla dos veces. Preexistente. Solución prevista: RPC que reserve filas de forma
  atómica (`UPDATE … WHERE id IN (SELECT … FOR UPDATE SKIP LOCKED) RETURNING *`) y que
  la Edge Function procese solo lo reservado.

## Orden de despliegue (lo aprueba el usuario)
1. Migración (el cron empieza a mandar la cabecera; la versión vieja la ignora).
2. Desplegar send-fcm-notifications (verify_jwt=false).
3. validate-booking-code: desplegar versión corregida (verify_jwt=false) o borrarla.

## Verificación
- curl sin cabecera a send-fcm-notifications → 401.
- Cron: `net._http_response` con status 200 tras 5 min.
- App: enviar un chat/push y comprobar que llega.
- validate-booking-code con email de admin → 409 y rol del admin intacto.
