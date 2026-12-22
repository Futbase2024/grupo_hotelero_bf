# Versión 1.0.58 (build 58): spec → plan → tareas

> Fecha: 2026-12-21 · Estado: **PLAN aprobado, sin código** (el bloque A empieza cuando lo diga el
> usuario) · Antes llamada "1.0.57".
> Rama: `features/registronuevo` (pubspec ya en `1.0.58+58`, sin commitear).
> **Alcance (decisión del usuario, 2026-12-21): solo el bloque A.** Varios dispositivos, el botón
> "Regenerar código" y el motivo de la pérdida de acceso van en la **1.0.59**
> (`guest_multi_device_plan.md`).
> Relacionado: en infra-proyectos, `PLAN.md` (Fase 4), `docs/specs/05-prod-bfstay.md`,
> `docs/inventario/bf-stay-claves-jwt.md` (§4 "Obligatorio", opción A2) y
> `docs/runbooks/proxy-ip-cliente.md`.

---

## 1. SPEC — qué tiene que cumplir la 1.0.58

| # | Requisito | Criterio de aceptación |
|---|---|---|
| O1 | **URL de Supabase desde algo versionado**: `https://api-bfstay.axnoria.com` en app (Android, iOS) y web | Ninguna build de producción depende del `.env` local. El valor sale de un fichero del repo |
| O2 | **`ENVIRONMENT=prod` y sin modo `debug`** de Supabase en tiendas y web | `Supabase.initialize(debug: false)` en release; ningún `.env` dentro del paquete |
| O3 | **`build_and_verify.sh` comprueba el binario** (AAB, IPA y web) | Falla si el binario no lleva la URL `api-bfstay.axnoria.com` y `prod`/`debug=false`, si lleva la URL `qwepisgdqlmqfxwqkztz.supabase.co`, si lleva un `.env` empaquetado, o si la versión no coincide con `pubspec.yaml` |
| O4 | **Registro de versión** (Fase 4): quién usa qué versión | Cada sesión (huésped anónimo o staff) deja usuario, plataforma, versión, build y primera/última vez vista. Hay una consulta que dice cuántos usuarios activos siguen en versiones viejas |
| O5 | **Vuelta atrás de la URL sin publicar versión** | Si `api-bfstay.axnoria.com` falla, se recupera el servicio en minutos sin tocar la app, sin cerrar sesiones y **pasando a Supabase la IP real del cliente** (ver §3) |

### Situación actual (comprobada el 2026-12-21)

- `lib/core/config/app_config.dart` da prioridad al **`.env` empaquetado como asset**, que no está
  en git.
- **El `.env` solo tiene variables públicas por diseño.** Comprobado sin mostrar valores en el
  `.env` local, en `build/web/assets/.env`, en el AAB del 20-dic (14:09) y en los dos archivos de
  Xcode de la 1.0.56 (build 56):

  | Variable | Contenido | ¿Secreta? |
  |---|---|---|
  | `SUPABASE_URL` | `qwepisgdqlmqfxwqkztz.supabase.co` | No (URL pública) |
  | `SUPABASE_ANON_KEY` | JWT con `role=anon` | No (anon key, pública por diseño) |
  | `ENVIRONMENT` | `dev` | No, **pero activa `debug: true` de Supabase** |

- **Móvil 1.0.56 (AAB e IPA)**: llevan el `.env`, así que en producción usan **`ENVIRONMENT=dev`
  y `debug: true`**.
- **Web publicada**: `bf-stay.pages.dev/assets/.env` devuelve el `index.html`, no el fichero.
  Cloudflare Pages no subió el fichero oculto. `dotenv` no encuentra nada y la web usa el
  `--dart-define` de `build_web.sh` (`prod`). Está bien de casualidad, no por diseño.
- Hay una URL y una anon key de respaldo escritas en `app_config.dart` (Cloud), y otra URL de Cloud
  en `scripts/build_web.sh`.
- `build_and_verify.sh` solo hace el AAB de Android y comprueba la alineación de 16 KB. iOS se
  compila a mano desde Xcode, sin ninguna comprobación.
- Los datos no guardan URLs de Cloud: imágenes, fotos, guía y mensajes tienen 0 URLs
  `*.supabase.co`, así que todo pasará por el dominio nuevo.
- La anon key legacy **no cambia** (opción A2). No hay que tocar claves en esta versión.

---

## 2. PLAN — cómo

### 2.1 Configuración versionada (O1, O2)

- **`config/prod.json`** (en git): `SUPABASE_URL=https://api-bfstay.axnoria.com`,
  `SUPABASE_ANON_KEY` (la anon legacy, que es pública y ya está en git en `build_web.sh`) y
  `ENVIRONMENT=prod`.
- **`config/dev.json`** (en git) para desarrollo, con el mismo esquema.
  **Hoy `dev.json` apunta a producción** (`api-bfstay`, con `ENVIRONMENT=dev`) porque BF-Stay no
  tiene Supabase de desarrollo. Cuando exista (Fase 7, en `lokisoft-dev`), `dev.json` pasará a
  apuntar ahí. Para medir Cloud directo se usa un `config/local*.json` (ignorado por git).
- Todas las builds se hacen con `--dart-define-from-file=config/prod.json`: AAB, IPA y web.
- **`AppConfig`**:
  - en **release** (`kReleaseMode`) **ignora `dotenv`** y solo usa los valores de compilación;
  - si faltan, usa como respaldo los valores de **producción** (`api-bfstay`), nunca los de Cloud;
  - `isProduction` sale de `ENVIRONMENT`;
  - `SupabaseConfig.initialize(debug: kDebugMode && !AppConfig.isProduction)`.
- **Quitar `.env` de `assets` en `pubspec.yaml`** y `dotenv.load` de `main.dart`. Desarrollo pasa a
  `--dart-define-from-file=config/dev.json`, también en `.vscode/launch.json`. Así ninguna build
  vuelve a empaquetar un `.env`.
- **Marca de compilación**: una constante que la app usa de verdad, para que no se elimine al
  compilar. Algo como `BFSTAY_BUILD|env=prod|url=https://api-bfstay.axnoria.com|debug=false`,
  montada con los valores de compilación. Es lo que busca `build_and_verify.sh`. También se puede
  ver en Ajustes (staff).
- **Cabecera `x-app-version: 1.0.58+58 (ios|android)`** en todas las peticiones (`headers` de
  `Supabase.initialize`). Así Caddy registra qué versión llama, sin depender del registro de versión.
  **En web no se envía**: una cabecera propia provoca un preflight CORS y las edge functions solo
  permiten `authorization, x-client-info, apikey, content-type`. La web queda en el registro (§2.3).
- `scripts/build_web.sh` pasa a usar `config/prod.json`.

### 2.2 `build_and_verify.sh` (O3)

Uso: `./build_and_verify.sh android|ios|web|all`. Tiene que fallar (exit ≠ 0) si algo no cuadra.

1. Comprueba que hay `config/prod.json` con la URL `https://api-bfstay.axnoria.com` y
   `ENVIRONMENT=prod`, y lee la versión de `pubspec.yaml`.
2. `flutter clean` y después las builds con `--dart-define-from-file=config/prod.json --release`,
   que se mantiene:
   - Android: `appbundle` con `android-arm,android-arm64`;
   - iOS: `ipa`, sin subirla;
   - web: `web`.
   Después restaura los pods, como ahora.
3. **Comprobaciones sobre los binarios**:
   - **Android**: extraer `base/lib/*/libapp.so`.
     - `strings` debe contener la marca con `env=prod`, la URL de `api-bfstay` y `debug=false`;
     - **no** debe contener `qwepisgdqlmqfxwqkztz.supabase.co`;
     - **no** debe haber `base/assets/flutter_assets/.env`;
     - `versionName`/`versionCode` del manifiesto del AAB deben coincidir con `pubspec`;
     - se mantiene la alineación de 16 KB.
   - **iOS**: en el `.ipa`, mirar `Payload/Runner.app/Frameworks/App.framework/App` (las mismas
     cadenas); que no exista `flutter_assets/.env`; y en `Info.plist`,
     `CFBundleShortVersionString`/`CFBundleVersion` igual que `pubspec`.
   - **Web**: `build/web/main.dart.js` (las mismas cadenas), que no exista
     `build/web/assets/.env`, y `version.json` igual que `pubspec`.
4. Resumen final con ✅ o ❌ por plataforma.

### 2.3 Registro de versión (O4)

- **Tabla `public.app_version_log`**:
  - columnas: `user_id`, `platform` (`ios|android|web`), `app_version`, `build_number`,
    `first_seen_at`, `last_seen_at`, `is_anonymous` y `role`;
  - PK `(user_id, platform, app_version, build_number)`;
  - RLS: solo puede leer el staff, y no se escribe directamente.
- **RPC `report_app_version(p_platform, p_version, p_build)`**:
  - `SECURITY DEFINER`, con `search_path` fijo;
  - hace upsert de `last_seen_at`;
  - límites de formato (versión `^\d+\.\d+\.\d+$`, build entero) para que no se pueda ensuciar
    la tabla.
- **App**: llamarla tras iniciar sesión y en cada arranque o vuelta a primer plano, **como mucho una
  vez al día por usuario y versión**. Si falla, se ignora y nunca bloquea nada.
- **Limitación**: las versiones ≤ 1.0.56 no se registran. Sus usuarios se detectan por exclusión:
  sesiones con actividad (`auth.sessions.updated_at`, refresh) de usuarios **sin** fila en el
  registro. También por el tráfico que llega a Cloud sin pasar por Caddy.
- **Criterio para dar por terminada la espera** (decisión del usuario, 2026-12-21):
  - la 1.0.58 está publicada en las dos tiendas;
  - se fuerza la actualización con `app_config` (`minimum_version = 1.0.58`, `force_update`);
  - **desde ese día, 14 días seguidos sin usuarios activos en versiones antiguas** (fuera del
    registro o con una versión < 1.0.58).
  Como la actualización es obligatoria, se espera que la espera real sea corta. Los 14 días se
  cuentan desde que se fuerza, no desde que se publica.

### 2.4 Fuera de la 1.0.58

- **Cajetín en `regenerate_booking_code`**: es solo SQL, así que va **aparte y antes**, sin
  esperar a la app: migración `20261221120000_regenerate_booking_code_keep_keybox` (+ ROLLBACK),
  preparada y sin aplicar.
  - Deja `keybox_code` como está y la respuesta solo lleva `booking_code`. El resto no cambia.
  - La usan `admin-panel` (`regenerate_code`) y el runbook de reserva comprometida. Ninguno lee el
    `keybox_code` de la respuesta.
  - Después de aplicarla, el runbook puede llamar a la RPC en lugar de restaurar el cajetín a mano.
  - Pendiente para la 1.0.59: `admin-panel` devuelve `new_code` como objeto
    (`{booking_code: …}`), pero `AdminPanelRepository.regenerateCode()` espera un `String`. Hoy no
    falla porque nadie llama a ese método; hay que corregirlo con el botón.
- **1.0.59**: varios dispositivos, botón "Regenerar código" (incluido limitarlo al staff de la
  propiedad) y motivo de la pérdida de acceso (`code_regenerated` / `revoked` / `other_device`),
  según `guest_multi_device_plan.md`. Hay que partir del `claim_booking_by_code` de
  **20261220150000**, que es el que está hoy en producción.
  Antes que todo eso, la primera tarea de la 1.0.59: crear el router una sola vez y liberarlo en
  `dispose` (fallo `Provider._inheritedElementOf` de Crashlytics), ver la sección 5.

### 2.5 Orden de despliegue de la 1.0.58

1. (Aparte, ya) migración del cajetín.
2. Migración del registro de versión (tabla y RPC), compatible con la 1.0.56.
3. Worker de reserva desplegado **sin ruta** y probado (§3).
4. Build de prueba contra el proxy y mediciones (§4.2).
5. App y web 1.0.58 con `build_and_verify.sh all` en verde, y publicación.
6. Con la 1.0.58 en las dos tiendas, forzar la actualización con `app_config`. Ese día empiezan
   los 14 días.

---

## 3. Vuelta atrás de la URL sin publicar otra versión (O5)

La app solo conoce `api-bfstay.axnoria.com`. Ese nombre es nuestro (Cloudflare de Axnoria), así que
**la vuelta atrás se hace en la infraestructura, no en la app**. Mientras el destino final siga
siendo Supabase Cloud (hasta la Fase 7), cualquier camino lleva a la misma base de datos y a los
mismos tokens: **no se pierden sesiones**.

| Si falla… | Vuelta atrás | Tiempo |
|---|---|---|
| La configuración de Caddy (cambio reciente) | `Caddyfile` anterior versionado y `caddy reload` | < 1 min |
| **El VPS entero** (caído, red, disco) | **Worker de reserva** en Cloudflare, ruta `api-bfstay.axnoria.com/*`, que reenvía a `https://qwepisgdqlmqfxwqkztz.supabase.co`. Desplegado **sin ruta**; activarlo = añadir la ruta (panel o `wrangler`) | 1–2 min |
| Cloudflare entero | No hay arreglo sin publicar versión (es el mismo riesgo que hoy con el DNS). Se acepta | — |

### Worker de reserva (en infra-proyectos, `stacks/bf-stay/cloudflare-worker-fallback/`)

Tiene que hacer lo mismo que Caddy en la etapa 1 (`docs/runbooks/proxy-ip-cliente.md`):

- **IP real del cliente**:
  - `X-Forwarded-For` = **solo** el valor de `CF-Connecting-IP` de la petición entrante. Cloudflare
    lo pone en nuestra zona y el cliente no lo puede falsear;
  - se **descarta** el `X-Forwarded-For` que mande el cliente.
  Así Auth vuelve a ver la IP real (el primer valor de `X-Forwarded-For`), y no la IP del Worker
  ni una inventada.
- **Quitar** `X-Forwarded-Host`, `Cdn-Loop`, `Cf-Connecting-Ip`, `Cf-Ipcountry`, `Cf-Ray`,
  `Cf-Visitor` y `True-Client-Ip` antes de reenviar, igual que en el `Caddyfile`.
- `Host` del upstream (Supabase Cloud enruta por `Host`).
- Pasar intactos el método, el cuerpo (subidas a Storage) y las cabeceras de la app (`apikey`,
  `Authorization`, `x-client-info`, `x-app-version`).
- **WebSocket** de Realtime (`Upgrade: websocket`).
- Sin caché ni reescritura de respuestas.

**Riesgo que hay que probar**: el Worker llama a `*.supabase.co`, que también está detrás de
Cloudflare (otra zona). Cloudflare puede añadir la IP del Worker a `X-Forwarded-For` o cambiar
`CF-Connecting-IP` al pasar de una zona a otra. Lo que importa es qué IP registra Auth. Se
comprueba con el mismo procedimiento del runbook:
1. petición de solo lectura con `X-Forwarded-For: 192.0.2.1` inventada a través del Worker;
2. un login anónimo de prueba a través del Worker;
3. en los logs de Auth (`remote_addr`), tiene que aparecer **la IP real del Mac** y **nunca**
   `192.0.2.1` ni una IP de Cloudflare.

Si Auth acabara viendo la IP del Worker, los límites por IP se compartirían entre todos los
usuarios mientras el Worker esté activo. Antes de dar el Worker por bueno hay que encontrar una
solución, y dejarlo anotado en el runbook.

**Además**:
- volumen: en el plan gratuito son 100.000 peticiones al día. Se mide el volumen real (logs de
  Caddy) para decidir entre gratuito y Workers de pago (5 $/mes);
- prueba **antes de publicar la 1.0.58**: se activa unos minutos en horario tranquilo, se pasan
  `proxy-smoke.sh` y `realtime-check.mjs` contra el Worker, más la comprobación de IP, y se
  desactiva;
- runbook "api-bfstay caída" en infra-proyectos: UptimeRobot avisa, se decide activar el Worker,
  se comprueba y se vuelve a Caddy cuando el VPS esté bien.

**Por qué no una URL de respaldo dentro de la app**:
- habría que reinicializar Supabase en caliente y decidir cuándo cambiar;
- los arranques sin conexión fallarían;
- el día de la Fase 7 el respaldo apuntaría a Cloud y separaría sesiones;
- es lo que el informe de claves ya descartó como opción B.

**Condición previa para publicar**: el proxy tiene que pasar las pruebas del §4 **con una build
real**. Hoy en la spec 05 siguen sin marcar "con una build de prueba de la app" y "Realtime
recibiendo un cambio".

---

## 4. Plan de pruebas

### 4.1 Automáticas (85 % de cobertura en lo nuevo)
- `AppConfig`: en release ignora `dotenv`; usa el respaldo de producción; `debug` falso en `prod`;
  la marca de compilación.
- Cabecera `x-app-version` presente en las peticiones.
- Registro de versión: repositorio y servicio. Una vez al día por usuario y versión, y si falla no
  bloquea.
- `dart fix --apply && dart analyze` limpio y `flutter test --coverage`.

### 4.2 Base de datos (rama de Supabase o transacción que se deshace)
- `report_app_version`: upsert, formatos inválidos rechazados, RLS de lectura solo para staff,
  anónimo y staff.
- Migración del cajetín: tras regenerar, el `keybox_code` sigue igual, cambia el `booking_code`,
  el titular sale y la respuesta no lleva el cajetín.
- Asesores de seguridad de Supabase sin avisos nuevos.

### 4.3 Build contra el proxy y latencia
1. **Antes de tocar la app**: medir con `curl` desde el Mac (fibra) y desde un móvil con 4G
   (compartiendo datos), **directo a Cloud** y **por el proxy**, 50 peticiones de cada:
   - `GET /auth/v1/health`;
   - `GET /rest/v1/app_config?key=eq.app_version`;
   - un objeto público de Storage (`unit-photos`);
   - el tiempo hasta que se abre el WebSocket de Realtime (`realtime-check.mjs`).
   Se anota p50 y p95. Objetivo de la spec 05: **< 50 ms añadidos por petición en p50**. Va en un
   script versionado (`stacks/bf-stay/tests/latency.sh`) que reutiliza `proxy-smoke.sh`.
2. **Build de prueba** de la 1.0.58 con `config/prod.json` (ya contra el proxy), instalada en un
   Android y un iPhone (TestFlight o prueba interna), más la web en una URL de preview de
   Cloudflare Pages:
   - recorrido completo del huésped: código, reserva, check-in con documentos, registro de
     viajeros, chat (enviar, recibir en tiempo real y traducir), notificaciones push, extras,
     checkout;
   - recorrido del staff: login, reservas, chat admin, fianza (`send-deposit-email`), facturas;
   - medir en la app, con un **build `--profile`** y un `Stopwatch` alrededor de las llamadas clave
     (arranque hasta la home, carga de la reserva, enviar mensaje): directo frente a proxy,
     cambiando solo `config/*.json`. Diferencia aceptable: < 10 % en el tiempo de arranque hasta
     la home;
   - comprobar en los logs de Caddy que llegan `x-app-version` y la IP real en `X-Forwarded-For`,
     y que el registro de versión tiene filas de la build de prueba.
3. **Vuelta atrás**: con la build de prueba abierta y con sesión, activar el Worker de reserva:
   - la app sigue sin volver a entrar (REST, Realtime y Storage);
   - Auth registra la IP real (§3);
   - se vuelve a Caddy.
4. **`build_and_verify.sh all`** en verde, y además los casos que tienen que fallar: con el `.env`
   empaquetado, con la URL de Cloud y con la versión desalineada.

---

## 5. TAREAS

Aparte (ya, sin app):
- [ ] K1 (aplicada y verificada en lectura el 2026-12-21; falta la prueba con reserva y el
      runbook) Aplicar `20261221120000_regenerate_booking_code_keep_keybox` (con OK) y probarla con una
      reserva de prueba. Actualizar el runbook de reserva comprometida.

Bloque A — 1.0.58 (unos 2–3 días):
- [x] A1 `config/prod.json` y `config/dev.json`; `AppConfig` sin `dotenv` en release; `debug` solo
      en desarrollo; quitar `.env` de los assets y de `main.dart`; `launch.json`.
- [x] A2 Marca de compilación y cabecera `x-app-version`.
- [x] A3 `build_web.sh` con `config/prod.json`.
- [x] A4 `build_and_verify.sh android|ios|web|all` con las comprobaciones del §2.2.
- [x] A5 Migración del registro de versión (tabla, RPC, ROLLBACK) y el servicio en la app.
      Aplicada el 2026-12-21; pruebas 19/19 (`supabase/tests/app_version_log_pruebas.sql`).
- [x] A6 (infra) Script de latencia y mediciones directo/proxy, anotadas en la spec 05.
      Hecho el 2026-12-21 (detalle en infra-proyectos).
- [x] A7 (infra) Worker de reserva (IP real, cabeceras, WebSocket), runbook y prueba de activación,
      de IP y de desactivación. Hecho el 2026-12-21 (detalle en infra-proyectos), **salvo** repetir
      la prueba de activación/desactivación con la build de prueba de la 1.0.58 abierta y con
      sesión (§4.3.3), que va con C1.
- [x] A8 Tests del bloque A (2026-12-21): `test/core/config`, `app_version_reporter_test`,
      `perf_timer_test` (252/252 en total; lo nuevo ≥ 85 % salvo lo que llama al Supabase real) y
      `scripts/tests/build_and_verify_test.sh` (19 casos, sin compilar). `PerfTimer` mide en
      `--profile`: `arranque_hasta_home_con_reserva`, `carga_reserva`, `enviar_mensaje`.

Cierre:
- [ ] C1 Build de prueba contra el proxy (§4.3) y `build_and_verify.sh all`.
      Incluye la repetición de A7 con la build de prueba (§4.3.3).
- [ ] C2 Publicar en tiendas y web; con las dos tiendas, forzar la 1.0.58 en `app_config` y
      anotar la fecha (inicio de los 14 días).
- [ ] C3 Inventario (infra-proyectos): Fase 4 en espera, fecha de inicio y consulta de seguimiento.

Pendientes detectados (no bloquean la 1.0.58):
- [ ] P1 **dSYM de iOS sin subir a Crashlytics.** El podspec de `firebase_crashlytics` ejecuta
      `ruby crashlytics_add_upload_symbols -p <ruta>` sin comillas, y la ruta del repo tiene un
      espacio ("Grupo BF"), así que `pod install` avisa "Project at …/Grupo/Runner.xcodeproj does
      not exist" y **no añade** la fase de subida de símbolos: `project.pbxproj` no tiene ninguna
      fase de Crashlytics. Los fallos de iOS pueden llegar sin simbolizar. Opciones: añadir la fase
      a mano en Xcode (`"${PODS_ROOT}/FirebaseCrashlytics/run"` con los `inputPaths` del dSYM),
      subir los dSYM de cada versión con `upload-symbols`, o compilar desde una ruta sin espacios.
      Comprobar en la consola de Crashlytics si la 1.0.56 tiene dSYM.
- [ ] P2 Aviso de `pod install` sobre la configuración base del target `Runner` (perfil
      `profile`), anterior a la 1.0.58.

Añadido durante C1 (decisión 2026-12-21):
- [x] D1 Sesión: clave de almacenamiento fija (`SupabaseConfig.authStorageKey`, la de las
      versiones <= 1.0.56) para no cerrar la sesión de nadie al pasar al proxy. Probado encima de
      la 1.0.56 en Android e iPhone (mismo usuario y sesión). Falta la web en el mismo origen y C2.
- [x] D2 Registro de viajeros: el error `missing_guest_documents` (falta la foto del documento,
      guarda de `submit_guest_checkin`) mostraba "Revisa tu conexión". Ahora tiene mensaje propio
      en los 6 idiomas (`guest_traveller_error_missing_documents`) y test.
- [ ] 1.0.59, **primera tarea** (decidido 2026-12-22; Crashlytics):
      `Provider._inheritedElementOf` "Null check operator used on a null value" (1.0.17–1.0.54, 102 eventos, 3 usuarios, recurrente; nada de
      1.0.56/1.0.58 todavía, pero llevan poco tiempo). Es un `context.read/watch` sobre un
      `context` ya desmontado (en release, `State.context`/`Element.widget` hacen `!`). El código
      no ha cambiado en esto desde la 1.0.54, así que **puede seguir pasando en la 1.0.58**.
      Causa principal sospechada, `lib/main.dart:216-221`: `AppRouter.createRouter(authBloc)` va
      dentro de un `Builder` que hace `watch` de `ThemeCubit` y `LocaleCubit`. Los dos cubits
      emiten al arrancar si hay preferencia guardada (`_loadThemePreference`,
      `_loadLocalePreference`), así que quien eligió idioma o tema distinto del de por defecto
      recibe en **cada arranque** un `GoRouter` nuevo (mismo `rootNavigatorKey`). Se desmonta todo
      el árbol de pantallas con su trabajo asíncrono a medias. El router viejo y su
      `GoRouterRefreshStream` no se liberan: quedan suscritos a `authBloc.stream`, y cada cambio
      de idioma o tema deja uno más. Encaja con el rango: el `watch` del idioma entró en la 1.0.18.
      Arreglo: crear el router una vez (en el `State`, tras crear `AuthBloc`) y liberarlo en
      `dispose`, con un test de widget que cambie idioma/tema y compruebe que la ruta y las
      pantallas se mantienen.
      Secundarios (revisar en el mismo paso): `alojamiento_detail_screen.dart:24`
      (`addPostFrameCallback` con `context.read` dentro de un `build` de `StatelessWidget`, se
      programa en cada build y no comprueba `context.mounted`); `app_update_wrapper.dart:28`
      (`GoRouter.of(context)` en `dispose`); `bookings_tab.dart:607` (diálogo que usa el `context`
      de la pestaña, solo admin). Antes de cerrarlo, mirar en Crashlytics los frames de debajo de
      `_inheritedElementOf` y el rol y la pantalla de los 3 usuarios.
- [ ] 1.0.59: aviso previo en "Revisión y firma" si falta la foto del documento de algún huésped,
      antes de pulsar Enviar (igual que con las firmas).
- [x] D3 Fotos por nombre: la unidad se llama "Apartamento BF Jacuzzi Jerez" y la app buscaba
      "BF Jacuzzi Jerez" (sin foto en "Nuestros alojamientos"; también faltaba el Estudio). Nombre
      actual añadido en `UnitImageHelper` y en la tarjeta de alojamientos, con test de los 5
      nombres reales. No era R2: ninguna pantalla del huésped lee `storage.objects` de unit-photos.
- [ ] 1.0.59: usar la portada de `unit_photos` (`is_cover`) en la home, "Mi alojamiento" y la
      tarjeta de alojamientos, con la imagen de la app solo como respaldo (`coverPhoto` ya llega a
      la tarjeta y no se usa).
- [ ] 1.0.59: botón atrás del sistema en Android cierra la app en las pantallas del huésped que se
      abren con `context.go` (rutas planas en `app_router.dart`: chat, check-in, checkout, guía,
      alojamientos y detalle, parkings, qué ver, pack romántico, registro físico, notificaciones,
      ajustes). Viene de antes (igual en la 1.0.56). Primero el arreglo acotado: un único punto en
      la raíz que, si no hay nada que desapilar en una pantalla del huésped, vuelve a `/guest` como
      la flecha del appbar (con tests de widget). Después el de fondo (`push` o rutas anidadas),
      que arregla también el gesto de volver de iOS.

---

## 6. Decisiones (2026-12-21)

1. ✅ 1.0.58 = solo el bloque A; el bloque B va en la 1.0.59.
2. ✅ El cajetín se corrige en el servidor, aparte (migración pequeña, sin app).
3. ✅ Fin de la espera: 14 días sin versiones antiguas activas, **contados desde que se fuerza la
   actualización** a la 1.0.58.
4. ✅ Worker de reserva: sí, pasando a Supabase la IP real del cliente, como Caddy.
5. ✅ Worker de reserva en el **plan gratuito** de Cloudflare (decidido el 2026-12-21): máximo de la
   última semana, 5.371 peticiones al día, frente a un límite de 100.000 al día del plan gratuito.
   El detalle está en el runbook de infra-proyectos.
6. ✅ (2026-12-21, actualizada) Con P1 (reserva y unidades a la vez, `eb14cf8`) el arranque ya
   **cumple** el límite: tablet Android, series seguidas, 1447 ms directo frente a 1521 ms proxy
   (+5 %); la carga de la reserva también cumple (277 frente a 245 ms). Queda **aceptado solo el
   envío de mensajes**: 112 ms directo frente a 189 ms proxy (+77 ms, unos 0,19 s; la serie
   anterior daba +48 ms). El salto VPS → Supabase Cloud desaparece con la migración a Supabase
   autoalojado. P2 (adelantar la carga de la reserva mientras se valida la sesión) y P3 (retrasar
   `AlojamientosBloc`) siguen en la 1.0.59 como mejora. Según las marcas nuevas, casi todo el
   arranque es anterior a la sesión validada (1281 de 1521 ms con el proxy); de la sesión validada
   a la home con la reserva hay unos 240 ms, que es lo máximo que podría recortar P2.

### Infraestructura lista para la 1.0.58 (2026-12-21)
- UptimeRobot vigilando el proxy.
- Auto Backup de Contabo activo.
- Avisos de Healthchecks probados.
- Worker de reserva ensayado (A7); falta repetirlo con la build de prueba abierta (C1, guía §10).
