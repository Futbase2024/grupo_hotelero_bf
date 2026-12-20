# Auditoría de BF Stay en Supabase para migrar a un VPS

> Fecha: 2026-12-07 · Proyecto `bf-stay-prod` (`qwepisgdqlmqfxwqkztz`) · Región `eu-west-1` (Irlanda) · Postgres 17.6
> Fuente: consultas en vivo a la BD de producción, la lista de Edge Functions desplegadas y el código del repositorio (rama `features/registronuevo`).

---

## 1. Resumen

| Bloque | Estado actual | Dificultad de migración |
|---|---|---|
| Base de datos | 56 MB, 45 tablas + 8 vistas, 316 funciones, 107 políticas RLS | Baja (por tamaño). Media por las extensiones de Supabase |
| Auth | 2.054 usuarios (1.340 email/contraseña + 714 **anónimos**), sin MFA ni OAuth | **Alta**: los huéspedes anónimos dependen del JWT secret |
| Storage | 6 buckets, ~1,7 GB (1,6 GB son PDFs de reservas) | Media |
| Cron | 7 jobs `pg_cron`, 2 llaman a Edge Functions con URL fija | Baja |
| Edge Functions | **58 desplegadas**, solo 14 en uso | Media: hay que limpiar antes |
| Realtime | 6 tablas publicadas, 11 `stream()` en la app | Media |
| Servicios externos | Brevo (email), Firebase (FCM + Crashlytics), OpenAI (traducción) | Baja: solo mover secretos |

**Conclusión:** es un proyecto pequeño en datos, pero muy acoplado a Supabase (Auth, RLS con `auth.uid()`, Realtime, Storage, pg_net, Vault). La opción razonable es **Supabase self-hosted (Docker) en el VPS**, no reescribir el backend. Los dos puntos críticos son mantener las sesiones de los huéspedes anónimos y la transición de las versiones de la app que apuntan a `supabase.co`.

---

## 2. Base de datos

### 2.1 Esquemas propios
- `public`: 43 tablas + 8 vistas.
- `private`: `properties` y `units` (secretos como `keybox_code`). En `public` son **vistas** con triggers `INSTEAD OF` (`properties_view_update`, `units_view_update`).

### 2.2 Tablas con más volumen

| Tabla | Filas aprox. | Tamaño |
|---|---|---|
| checkins | 1.495 | 3,7 MB |
| notification_log | 2.709 | 1,9 MB |
| guest_documents | 4.039 | 1,9 MB |
| bookings | 1.514 | 1,5 MB |
| fcm_tokens | 1.979 | 1,2 MB |
| guest_notifications | 1.975 | 1,1 MB |
| messages | 1.749 | 608 kB |
| audit_log | 1.427 | 608 kB |
| booking_guests / guests | ~2.600 | ~600 kB |

Resto: tablas de configuración y catálogo (places, parkings, house_rules, invoices…) con pocas filas.

### 2.3 Lógica en la BD (se migra con el dump)
- **316 funciones** en `public`, **92 con `SECURITY DEFINER`**.
- **~33 RPC** llamadas desde la app (`submit_guest_checkin`, `claim_booking_by_code`, `validate_checkin`, `get_dashboard_summary`, etc.).
- **31 triggers** en tablas propias: notificaciones (`trg_booking_status_notify`, `trigger_notify_chat_message`…), guardas anti-UPDATE directo (`trg_guard_booking_direct_update`, `trg_guard_checkin_direct_update`), inmutabilidad (`trg_guest_signatures_immutable`, `trg_traveller_entry_forms_immutable`).
- **107 políticas RLS** en `public`/`private` + 15 en `storage`. Todas dependen de `auth.uid()` y de los roles `anon`/`authenticated`/`service_role` → **requieren Postgres de Supabase** (o recrear esos roles y el esquema `auth` a mano).

### 2.4 Extensiones instaladas

| Extensión | Uso | Nota VPS |
|---|---|---|
| `pg_cron` 1.6.4 | 7 jobs | Incluida en la imagen de Supabase |
| `pg_net` 0.19.5 | Llamadas HTTP a Edge Functions desde SQL | Solo existe en la imagen de Supabase |
| `supabase_vault` 0.3.1 | 1 secreto (`internal_functions_secret`) | El secreto cifrado **no sobrevive a un dump**: hay que recrearlo |
| `pgcrypto`, `uuid-ossp` | UUID, hashes | Estándar |
| `btree_gist` | Instalada en esquema `public` | Estándar |
| `pg_stat_statements` | Métricas | Estándar |

### 2.5 Migraciones: el repo NO sirve para reconstruir la BD
- Remoto: **143 migraciones** (última `20261205051610`).
- Repo `supabase/migrations/`: **63** (sin contar ROLLBACK).
- → La migración debe hacerse con **`pg_dump` del esquema + datos**, no reaplicando migraciones. Conviene después generar una migración "baseline" nueva para que el repo vuelva a ser la fuente de verdad.

---

## 3. Auth

### 3.1 Usuarios
| Tipo | Nº |
|---|---|
| Total `auth.users` | 2.054 |
| Email + contraseña | 1.340 |
| Anónimos (`is_anonymous`) | 714 |
| Con MFA | 0 |
| OAuth (Google/Apple…) | 0 |
| Sesiones activas | 1.236 · refresh tokens 5.612 |

`user_roles`: 1 admin, 3 guest (el resto de roles se resuelve por `profiles`/funciones).

### 3.2 Métodos usados por la app
- `signInWithPassword` (staff y huéspedes con cuenta).
- `signInAnonymously` (huésped que entra con código de reserva).
- `signUp` sin confirmación de email (`emailRedirectTo: null`).
- `resetPasswordForEmail` → depende del **SMTP y plantillas de Auth** configurados en el dashboard.
- No hay hooks de Auth (custom access token, etc.) ni triggers en el esquema `auth`.

### 3.3 Riesgo principal: huéspedes anónimos
Un usuario anónimo **no tiene credenciales**: solo existe mientras conserve su refresh token. Si en el VPS cambia el JWT secret o no se copian `auth.sessions`/`auth.refresh_tokens`, esos 714 huéspedes pierden el acceso a su reserva (podrían volver a entrar con el código vía `claim_booking_by_code`, pero quedaría un usuario nuevo distinto y la conversación de chat, documentos, etc. asociados al antiguo).

**Cómo evitarlo:**
1. Volcar el esquema `auth` completo (usuarios, identidades, sesiones, refresh tokens).
2. Configurar el self-hosted con **el mismo JWT secret** que el proyecto actual (Dashboard → Settings → API → JWT Secret, el proyecto usa claves "legacy" `eyJ…`).
3. Con eso los tokens y contraseñas (bcrypt) siguen siendo válidos; solo cambia la URL.

### 3.4 Configuración a copiar a mano (no se lee por SQL)
Revisar y anotar en Dashboard → Authentication:
- Anonymous sign-ins: **activado** (obligatorio).
- Confirm email: desactivado (según el código).
- Site URL y Redirect URLs.
- SMTP propio (si lo hay) y plantillas de email (reset de contraseña).
- Rate limits, duración de JWT y de sesión.

---

## 4. Storage

| Bucket | Público | Objetos | Tamaño | Límites | Uso |
|---|---|---|---|---|---|
| `email-assets` | **Sí** | 542 | **1,6 GB** | — | `heroimagen.png` + **541 PDFs en `booking-pdfs/`** |
| `unit-photos` | Sí | 93 | 23 MB | — | Fotos de alojamientos |
| `poi-images` | Sí | 40 | 18 MB | — | Imágenes de "Qué ver" |
| `guest-documents` | No | 84 | 15 MB | 10 MB, img/pdf/html | DNI/pasaportes (se purgan tras checkout) |
| `chat-media` | No | 26 | 14 MB | 10 MB, img/pdf/office | Adjuntos del chat |
| `imagenes` | Sí | 0 | 0 | — | Vacío, candidato a borrar |

- 15 políticas RLS en `storage.objects` (se migran con el dump del esquema `storage`).
- En la BD **no hay URLs de `supabase.co` guardadas** en columnas (se guardan rutas) → bien para migrar.
- Los ficheros no están en Postgres sino en S3 de Supabase: hay que **copiarlos aparte** (rclone/`supabase storage` o script con la API S3 de Supabase) al backend de storage del VPS (disco local o MinIO).

### ⚠️ Hallazgo de seguridad (independiente de la migración)
[booking_detail_screen.dart:231](lib/features/admin/bookings/presentation/screens/booking_detail_screen.dart#L231) sube el PDF de la reserva a `email-assets/booking-pdfs/{bookingCode}.pdf` en un **bucket público** y envía la URL pública por WhatsApp. Cualquiera que conozca o adivine un código de reserva puede descargar el PDF, y no caduca nunca. Son 541 ficheros (la mayor parte del almacenamiento). Recomendación: moverlos a un bucket privado con URL firmada de corta duración, o purgarlos tras el checkout igual que los documentos de identidad. Conviene decidirlo **antes** de migrar para no copiar 1,6 GB innecesarios.

También: las URLs firmadas de documentos se generan con **1 año** de validez ([checkin_repository_impl.dart:661](lib/features/guest/checkin/data/repositories/checkin_repository_impl.dart#L661), [admin_panel_repository_impl.dart:845](lib/features/admin/data/repositories/admin_panel_repository_impl.dart#L845)); dejarán de funcionar al cambiar de servidor (no es grave porque no se guardan) y conviene reducirlas.

---

## 5. Cron (`pg_cron`)

| # | Job | Frecuencia | Qué hace | Depende de URL |
|---|---|---|---|---|
| 1 | process-stuck-notifications | */5 min | POST a `send-fcm-notifications` | **Sí** (hardcodeada) |
| 3 | cleanup-old-notifications | lunes 04:00 | Borra `notification_queue` procesada >7 días | No |
| 4 | auto-close-expired-bookings | */5 min | `auto_close_finished_bookings()` | No |
| 5 | purge-cron-history | domingo 03:00 | Limpia `cron.job_run_details` | No |
| 6 | purge-net-responses | cada hora | Limpia `net._http_response` | No |
| 7 | auto-validate-late-checkins | */15 min | `auto_validate_late_checkins()` | No |
| 8 | cleanup-guest-documents | */15 min | POST a `cleanup-documents` con `x-internal-secret` (Vault) | **Sí** (hardcodeada) |

Todos sin fallos en los últimos 7 días. Los jobs viven en el esquema `cron`, que **no** entra en un dump normal de `public`: hay que exportarlos y recrearlos con la nueva URL.

---

## 6. Edge Functions

### 6.1 Desplegadas vs. usadas
- **58 desplegadas** en Supabase.
- **14 en el repo activo** (`supabase/functions/`), de las que la app invoca 11:
  `admin-panel`, `send-access-code-email`, `send-cancellation-email`, `send-checkin-cancellation-email`, `send-checkin-email`, `send-checkin-notification`, `send-deposit-email`, `send-early-checkin-email`, `send-fcm-notifications`, `send-new-booking-email`, `translate-message`.
  Las otras 3 (`cleanup-documents`, `send-fcm`, `fcm-sender`) se llaman desde cron/triggers SQL.
- **42 están en `_retired/` pero siguen desplegadas** y respondiendo (la mayoría con `verify_jwt: true`).
- **2 desplegadas sin código en el repo**: `validate-booking-code` y `admin-login` (ambas `verify_jwt: false`). Hay que descargarlas para revisar si algo las usa, o borrarlas.

**Recomendación:** antes de migrar, borrar del proyecto las 42 retiradas + las 2 huérfanas (si no se usan). Migrar solo ~14.

### 6.2 Funciones con `verify_jwt: false` (expuestas sin JWT)
`admin-panel`, `send-fcm`, `send-fcm-notifications`, `cleanup-documents`, `send-checkin-notification`, `send-access-code-email`, `send-cancellation-email`, `send-checkin-cancellation-email`, `send-checkin-email`, `send-early-checkin-email`, `send-new-booking-email`, `validate-booking-code`, `admin-login`.
Cada una debe validar por sí misma (secreto interno o `getUser()`); en el self-hosted hay que replicar exactamente el mismo flag por función.

### 6.3 Llamadas SQL → Edge Functions (pg_net)
Funciones SQL que hacen HTTP: `notify_fcm_immediately`, `process_notification_queue`, `process_notification_queue_trigger`, `trigger_process_notification_queue`, `notify_chat_message`, `notify_fcm`.
Destinos: `send-fcm`, `fcm-sender`, `send-fcm-notifications`. **Todas tienen la URL `https://qwepisgdqlmqfxwqkztz.supabase.co` escrita en el código** → hay que reescribirlas (ideal: leer la URL base de una tabla de config o de Vault).

### 6.4 Secretos de las Edge Functions
| Secreto | Usado por |
|---|---|
| `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` | Casi todas (las inyecta Supabase; en self-hosted también) |
| `BREVO_API_KEY` + `BREVO_TEMPLATE_ACCESS_CODE`, `_CANCELLATION`, `_REJECTION` | Emails (8 funciones activas) |
| `FIREBASE_PROJECT_ID`, `FIREBASE_CLIENT_EMAIL`, `FIREBASE_PRIVATE_KEY`, `FIREBASE_SERVICE_ACCOUNT`, `FCM_API_SECRET` | Push FCM |
| `OPENAI_API_KEY` | `translate-message` |
| ~30 `BREVO_TEMPLATE_*_ID` | Solo funciones retiradas → no migrar |

Además:
- Vault: `internal_functions_secret` (cron → `cleanup-documents`).
- Tabla `public.fcm_config` (1 fila) guarda `client_email`, **`private_key`** y `access_token` de Firebase en claro dentro de la BD. Viaja con el dump; valorar moverlo a Vault/secretos.

Los valores actuales se ven con `supabase secrets list` (solo nombres) / Dashboard; hay que tener los valores originales a mano.

### 6.5 URLs fijas en el código de funciones
`send-new-booking-email`, `send-early-checkin-email`, `send-deposit-email`, `send-checkin-email` usan `…supabase.co/storage/v1/object/public/email-assets/heroimagen.png` en la plantilla HTML.

---

## 7. Realtime
Publicación `supabase_realtime`: `checkins`, `conversations`, `conversation_participants`, `messages`, `staff_notifications`, `extra_requests`.
La app usa `.stream(primaryKey: …)` en 11 sitios (chat, notificaciones staff, check-ins). El servicio Realtime del self-hosted respeta RLS igual que el gestionado.

---

## 8. Cliente Flutter
- URL y anon key se leen de `.env` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `ENVIRONMENT`) con fallback **hardcodeado** a `qwepisgdqlmqfxwqkztz.supabase.co` en [app_config.dart:12](lib/core/config/app_config.dart#L12).
- Firebase (`firebase_core`, `firebase_messaging`, `firebase_crashlytics`) es independiente de Supabase: **no cambia**.
- Control de versión: `app_config.app_version` (min/latest/force_update) vive **en la BD actual**. Es la herramienta para forzar la actualización durante la transición (ver §10).

---

## 9. Dependencias de `supabase.co` a cambiar (checklist)

- [ ] `.env` y fallback en `lib/core/config/app_config.dart`
- [ ] Cron jobs 1 y 8
- [ ] 6 funciones SQL con `net.http_post` (`notify_fcm*`, `process_notification_queue*`, `trigger_process_notification_queue`, `notify_chat_message`)
- [ ] 4 Edge Functions con la URL de `heroimagen.png`
- [ ] Site URL / redirect URLs de Auth y enlaces de las plantillas de email
- [ ] Mensajes ya enviados por WhatsApp/email con URLs públicas de PDFs (dejarán de funcionar: asumible)

---

## 10. Plan de migración propuesto (alto nivel)

**Destino recomendado:** Supabase self-hosted con Docker Compose (Postgres + GoTrue + PostgREST + Realtime + Storage + Edge Runtime + Kong + Studio) en un VPS **en la UE** (hay datos de identidad / RD 933 → RGPD). Detrás de un dominio propio (`api.bfstay…`) con TLS. Así la app solo cambia la URL y la anon key se mantiene si se conserva el JWT secret.

Dimensionado orientativo: 2–4 vCPU, 4–8 GB RAM, 40–80 GB SSD (sobra con los datos actuales; el stack de Supabase consume ~2–3 GB RAM en reposo).

**Fases:**
1. **Limpieza previa** (en el proyecto actual): borrar Edge Functions retiradas/huérfanas, decidir qué hacer con los PDFs públicos, bucket `imagenes` vacío, sacar la URL base de las funciones SQL a configuración.
2. **Montar el VPS**: stack Docker, mismo `JWT_SECRET`, `ANON_KEY` y `SERVICE_ROLE_KEY` regenerados con ese secret (así coinciden con los actuales), SMTP, anonymous sign-in activado, backups (pg_dump diario + copia del storage fuera del VPS), monitorización.
3. **Ensayo**: `pg_dump` de `auth`, `storage`, `public`, `private` (+ roles/grants) → restaurar en el VPS; copiar ficheros de Storage; recrear Vault y cron; desplegar las ~14 funciones con sus secretos y flags `verify_jwt`; probar con una build de la app apuntando al VPS (login staff, huésped anónimo existente, check-in con documentos, chat realtime, push, emails, purga de documentos).
4. **Corte**:
   - Publicar build nueva apuntando al VPS.
   - Ventana de mantenimiento corta: parar escrituras (pausar cron, modo solo lectura), dump final + sync de storage, restaurar, reactivar cron en el VPS.
   - En el proyecto **antiguo**: `force_update = true` con la versión mínima = la nueva, para que las apps viejas obliguen a actualizar y no escriban en la BD vieja.
5. **Post-corte**: mantener el proyecto Supabase unas semanas en pausa/solo lectura como respaldo; luego eliminarlo.

---

## 11. Lo que se pierde al salir de Supabase gestionado
- Backups diarios automáticos y PITR → hay que montarlos.
- Actualizaciones de seguridad de Postgres y del stack → responsabilidad propia.
- Dashboard de advisors (seguridad/rendimiento), logs centralizados, métricas.
- Escalado y alta disponibilidad (un VPS es un punto único de fallo).

---

## 12. Datos pendientes de recoger (no accesibles por SQL)
- Valores de todos los secretos de Edge Functions y del JWT secret.
- Configuración de Auth (SMTP, plantillas, URLs, rate limits).
- Código de `validate-booking-code` y `admin-login` (solo existe desplegado).
- Plan/coste actual de Supabase para comparar con el VPS.
