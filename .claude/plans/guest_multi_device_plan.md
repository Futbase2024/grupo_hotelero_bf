# Plan: varios dispositivos por reserva (huésped sin contraseña común)

> Fecha: 2026-12-20 · Estado: DISEÑO (no implementado) · Versión: **1.0.59** (antes "1.0.57"; la 1.0.58 solo lleva lo de infraestructura, ver `release_1_0_58_plan.md`). El cajetín de `regenerate_booking_code` se corrige antes, aparte, con la migración `20261221120000` · Relacionado: R10, migración 20261220130000 (aparcada), 20261220140000

## Problema

Con R10 cada móvil entra con su propia sesión anónima. Con un único titular
(`bookings.primary_guest_user_id`), un segundo móvil con el mismo código le
quita la reserva al primero (y con 20261220130000, también el chat). No se
distingue un acompañante de alguien que ha conseguido el código.

Medición (reservas con check-in en los últimos 90 días, 411 reservas, todas
con cuenta de email hoy):
- 25 (6,1 %) tienen 2 o más tokens FCM. Es un techo: los tokens no traen
  `device_name` y una reinstalación crea otro token.
- 11 (2,7 %) tienen iOS y Android a la vez → 2 dispositivos físicos seguro.
- Uso real de varios dispositivos: entre el 3 % y el 6 % de las reservas.
  Con R10 tal cual, ese 3–6 % sufriría el "ping-pong" de la reserva.

## Modelo

### Tabla `public.booking_guest_devices`

| Columna | Tipo | Notas |
|---|---|---|
| booking_id | uuid FK bookings ON DELETE CASCADE | |
| user_id | uuid FK auth.users ON DELETE CASCADE | uid anónimo del dispositivo |
| is_owner | boolean | primer dispositivo (sigue en `primary_guest_user_id`) |
| platform | text | ios / android / web |
| device_label | text | "iPhone de …", lo manda la app (opcional) |
| created_at / last_seen_at | timestamptz | |
| revoked_at / revoked_by | timestamptz / uuid | revocado = sin acceso |

PK (booking_id, user_id). RLS: el huésped ve los dispositivos de sus reservas;
el staff, los de su propiedad. Escritura solo vía RPC.

Límite: `max(num_guests, 2) + 1` dispositivos activos por reserva (configurable).

### Helper único de acceso

```sql
public.is_booking_guest(p_booking_id uuid) RETURNS boolean
  STABLE SECURITY DEFINER
  -- true si auth.uid() es primary_guest_user_id (compatibilidad con la app
  -- publicada) O tiene un dispositivo activo (revoked_at IS NULL) en la reserva.
```

Todo lo que hoy compara `b.primary_guest_user_id = auth.uid()` pasa a
`public.is_booking_guest(b.id)`. Así la BD es compatible con las dos apps a la vez.

## Cambios

### Base de datos (una migración, compatible con la app publicada)

1. Tabla + RLS + `is_booking_guest`, y backfill: una fila por reserva vigente
   con `primary_guest_user_id` (is_owner = true).
2. **25 políticas** a reescribir con el helper (lista sacada de producción):
   bookings, booking_units, units, checkins, guests (3), booking_guests (3),
   guest_documents (3), storage.objects (3), guest_signatures,
   traveller_entry_forms, extra_requests (2), incidents (2), payments,
   reviews, conversations. Es mecánico: cambiar una condición por la llamada al helper.
   De paso: `guests_insert` hoy permite insertar si el uid es titular de
   CUALQUIER reserva; atarla a la reserva concreta.
3. **~20 funciones** SECURITY DEFINER que comprueban el titular:
   can_view_booking_secrets / unit / property, can_read_unit,
   get_access_for_booking, get_guest_access, get_booking_full_status,
   submit_guest_checkin, insert/update_guest_for_booking, request_checkout,
   complete_guest_checkout, _can_access_traveller_register, get_senders_info,
   y los triggers de notificación (booking/checkin/checkout/deposit), que
   hoy notifican a UN uid y pasan a notificar a todos los dispositivos activos.
4. **Chat**: cada dispositivo es participante `guest` de la conversación de la
   reserva (se añade al canjear y se quita al revocar). No se trasladan mensajes:
   cada uno firma los suyos. `validate_conversation_participants` ya admite
   varios huéspedes.
5. **Notificaciones**: `guest_notifications` se sigue escribiendo por uid; los
   triggers insertan una fila por dispositivo (o se pasa a lectura por
   reserva con `is_booking_guest(booking_id)`; preferible lo primero para no
   tocar la app de notificaciones).
6. **`claim_booking_by_code_v2(p_code, p_device_label, p_platform)`**
   - Devuelve JSON, nunca lanza en los fallos esperados:
     `{ok:true, booking:{…}, device:{is_owner, devices_count}}` o
     `{ok:false, error:'booking_not_found'|'code_expired:…'|'too_many_attempts'|'device_limit'}`.
     Así el intento fallido SE QUEDA registrado (un RAISE lo desharía).
   - Límite de intentos en `private.booking_claim_attempts(uid, ip, success, created_at)`:
     más de 5 fallos en 15 min por uid o más de 20 en 15 min por IP →
     `too_many_attempts` con `retry_after`. Limpieza por cron (> 7 días).
   - Éxito: upsert en `booking_guest_devices`; si no hay titular, este es el
     owner (`primary_guest_user_id`). **Nunca quita a otro dispositivo.**
   - Registro en audit_log ('booking_device_added') con IP/user-agent (helper
     de 20261220140000).
   - El `claim_booking_by_code` antiguo se mantiene para la app publicada y se
     retira cuando `app_config.app_version.min` supere la versión nueva.
7. **Aviso a la admin**: al añadirse el 2.º dispositivo en adelante,
   notificación al staff de la propiedad (push + fila en el panel):
   "Nuevo dispositivo en la reserva BF-…: iPhone, 3 dispositivos activos".
8. **Revocar**: `revoke_booking_device(p_booking_id, p_user_id)`:
   - staff de la propiedad: cualquiera; el owner: los demás de su reserva.
   - Marca revoked_at/by, saca del chat y desactiva sus fcm_tokens.
   - Si se revoca al owner, pasa a owner el dispositivo activo más antiguo.
   - "Revocar todos y regenerar código" = `regenerate_booking_code` (ya
     expulsa al titular desde 20261220140000) + revocar todos los dispositivos.
   - **Corregir `regenerate_booking_code`** (visto el 2026-12-20): además del
     código de reserva pone un `keybox_code` aleatorio
     (`generate_unique_keybox_code`), que no coincide con la caja física
     (`private.units.box_code`, o `main_door_keycode` en Bandera). Debe dejar
     el cajetín como está, o recalcularlo igual que `set_keybox_code_on_insert`.
     Lo mismo afecta a la acción `regenerate_code` de la Edge Function
     `admin-panel`. Y devolver solo el código de reserva, no el del cajetín.
   - Valorar limitar `regenerate_booking_code` al staff de la propiedad de la
     reserva (hoy vale cualquier `is_staff()`), como `get_guest_access`.
9. Edge Functions `send-fcm`, `send-fcm-notifications`, `send-checkin-notification`:
   destinatarios = tokens de todos los dispositivos activos de la reserva.

### App (Flutter)

- Login (`auth_repository_impl`): usar v2, mapear errores nuevos
  (`too_many_attempts` con espera, `device_limit` con mensaje "pide a la
  recepción que libere un dispositivo").
- Quitar las re-reclamaciones silenciosas: `_ensurePrimaryGuestUserId`
  (checkin_repository) y `_ensureBookingClaimed` / `_migrateGuestData`
  (guest_session_service). Si el dispositivo fue revocado → pantalla de
  "acceso retirado" y volver al login.
- Comprobaciones `primary_guest_user_id == uid` en la app → "tengo acceso a
  esta reserva" (lo resuelve RLS; basta con que la lectura no venga vacía).
- Admin: en el detalle de la reserva, sección "Dispositivos" (lista con
  plataforma, alta, última actividad, botón Revocar y "Revocar todos y
  regenerar código"). CeConfirmDialog al revocar.
- **Botón "Regenerar código"** (decidido el 2026-12-20: NO va en el hotfix
  1.0.56, va aquí). Hoy no hay ninguna pantalla que lo haga: existe
  `AdminPanelRepository.regenerateCode()` (Edge Function `admin-panel`,
  acción `regenerate_code`) sin usar. Con confirmación (CeConfirmDialog),
  opción de enviar o no el email y, al terminar, el código nuevo visible con
  Copiar/Compartir. Mientras no exista, procedimiento de emergencia por SQL:
  runbook `docs/runbooks/bf-stay-reserva-comprometida.md` de `infra-proyectos`.
- Huésped: cuando el código se ha regenerado, el aviso debe decir que el
  código ha cambiado y que lo pida a recepción, no "Reserva abierta en otro
  dispositivo" (hoy la app no distingue los dos casos).
- Huésped (opcional, fase 2): pantalla "Dispositivos con acceso" para el owner.
- Tests: bloc de login (v2 y errores), repositorio de dispositivos, admin.

## Tamaño

| Bloque | Estimación |
|---|---|
| Migración BD (tabla, helper, 25 políticas, ~20 funciones, v2, revocar, avisos) + ROLLBACK | 1 migración grande, ~1.000–1.300 líneas; 2–3 días con pruebas en una rama de Supabase |
| Edge Functions (3) | 0,5 día |
| App huésped (login v2, quitar reclamaciones, acceso retirado) | 1–1,5 días |
| Admin (sección dispositivos + revocar) | 1 día |
| Tests (85 %) + pruebas en dispositivos reales (2 móviles, revocar, regenerar) | 1,5–2 días |
| **Total** | **~6–8 días** |

## Recomendación de versiones

No cabe con seguridad en la versión del hotfix (1.0.55 b56). Propuesta:

1. **Ya (sin app)**: aplicar 20261220140000 (generador, permisos, regenerar
   que expulsa, registro de canjes).
2. **Versión intermedia (1.0.56)**: R10 SIN 20261220130000 y SIN reclamación
   silenciosa (si la reserva es de otra sesión, la app pide el código otra
   vez y avisa de que el otro móvil perderá el acceso). Con el registro de
   20261220140000 la admin ve los traslados. Afecta al 3–6 % de las reservas.
   Alternativa: retrasar R10 hasta la versión de varios dispositivos (1.0.59).
3. **1.0.59** (antes llamada 1.0.57): varios dispositivos (este plan). Primero la migración BD (es
   compatible con la 1.0.53/1.0.56), después la app, y por último retirar
   `claim_booking_by_code` con `app_config.app_version.min`.
