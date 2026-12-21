# Edge Function: send-fcm-notifications

Procesa la cola de notificaciones (`notification_queue`) y envía push notifications a Firebase Cloud Messaging (FCM).

## Configuración de Secrets

Antes de deployar, necesitas configurar los secrets de Firebase en Supabase:

### 1. Obtener Service Account de Firebase

1. Ve a [Firebase Console](https://console.firebase.google.com/)
2. Selecciona tu proyecto
3. Ve a **Project Settings** > **Service accounts**
4. Haz clic en **Generate new private key**
5. Guarda el archivo JSON de forma segura

### 2. Configurar Secrets en Supabase

Usa la CLI de Supabase para configurar los secrets:

```bash
# Configurar secrets (reemplaza con tus valores)
supabase secrets set FIREBASE_PROJECT_ID=tu-project-id

supabase secrets set FIREBASE_CLIENT_EMAIL=firebase-adminsdk-xxxxx@tu-project-id.iam.gserviceaccount.com

supabase secrets set FIREBASE_PRIVATE_KEY="$(cat firebase-key.json | jq -r '.private_key')"
```

## Autenticación (obligatoria desde 2026-12-19)

La función se despliega con `verify_jwt = false` (la BD la llama sin JWT) y
comprueba la autenticación en el código. Acepta **una** de estas:

| Llamador | Cabecera | Alcance |
|----------|----------|---------|
| BD (cron / triggers) | `x-internal-secret: <secreto de Vault internal_functions_secret>` | Toda la cola + limpieza de tokens inválidos |
| Servidor (manual) | `Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>` | Toda la cola + limpieza de tokens inválidos |
| App, staff (tras encolar) | `Authorization: Bearer <JWT del usuario>` (lo pone `functions.invoke`) | Solo las filas con `created_by = uid`; nunca borra tokens |

Vía JWT: se rechazan los usuarios anónimos (`is_anonymous`) y los que no son
staff (`is_staff_user`). `notification_queue.created_by` lo fija el trigger
`trg_guard_notification_queue_insert` (no el cliente); las filas que encola el
servidor tienen `created_by = NULL` y solo las procesa la vía interna.

La anon key no sirve. Cualquier otra petición → `401`.

### 3. Deployar la Edge Function

```bash
# Desde la raíz del proyecto
supabase functions deploy send-fcm-notifications --no-verify-jwt
```

### 4. pg_cron (procesamiento automático)

Lo programa la migración `20261219100000_send_fcm_notifications_internal_secret.sql`
(job `process-stuck-notifications`, cada 5 min, con `x-internal-secret`).

## Uso Manual

```bash
curl -X POST \
  'https://qwepisgdqlmqfxwqkztz.supabase.co/functions/v1/send-fcm-notifications' \
  -H 'Content-Type: application/json' \
  -H "Authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY" \
  -d '{}'
```

## Estructura de la Cola

La tabla `notification_queue` debe tener:

| Campo | Tipo | Descripción |
|-------|------|-------------|
| id | uuid | ID único |
| user_id | uuid | Usuario destinatario |
| token | text | Token FCM del dispositivo |
| title | text | Título de la notificación |
| body | text | Cuerpo del mensaje |
| data | jsonb | Datos adicionales |
| processed | boolean | Si ya fue procesado |
| processed_at | timestamp | Cuándo se procesó |
| error | text | Error si falló |
