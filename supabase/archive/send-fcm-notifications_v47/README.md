# send-fcm-notifications (v47) — RESPALDO

> ⚠️ Código archivado. **No desplegar salvo para revertir.** Está fuera de
> `supabase/functions/` para que no se despliegue por accidente.

- **Origen**: descargada de producción (proyecto `qwepisgdqlmqfxwqkztz`) el
  2026-12-19, justo antes de sustituirla. Su cabecera interna dice "VERSION 43";
  en Supabase era la versión 47 (`verify_jwt = false`).
- **Motivo del respaldo**: se reemplazó por la versión con autenticación
  obligatoria (`supabase/functions/send-fcm-notifications/index.ts`).

## Por qué se reemplazó

No comprobaba ninguna autenticación: cualquiera podía invocarla, vaciar la cola
de notificaciones, gastar cuota de FCM y provocar borrados en `fcm_tokens`.

## Cómo revertir (solo en emergencia)

Desplegar este `index.ts` como `send-fcm-notifications` con `verify_jwt = false`.
Es compatible con la migración `20261219100000_send_fcm_notifications_internal_secret.sql`
(ignora la cabecera `x-internal-secret` y la columna `created_by`), así que no
hace falta revertir la migración. Al revertir se vuelve a abrir el agujero.
