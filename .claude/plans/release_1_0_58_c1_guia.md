# 1.0.58 — C1: prueba contra el proxy (guía paso a paso)

> Parte de `release_1_0_58_plan.md` §4.3. **No es la build de tiendas**: son builds `--profile`
> instaladas por cable. `build_and_verify.sh all` y la subida a tiendas van después (C1 final y C2).

## 0. Qué se compara

| Build | Config | Destino |
|---|---|---|
| **Proxy** | `config/prod.json` | `https://api-bfstay.axnoria.com` (Caddy → Cloud) |
| **Directo** | `config/local_direct.json` (local, ignorado por git) | `https://qwepisgdqlmqfxwqkztz.supabase.co` |

Las dos con `ENVIRONMENT=prod`; solo cambia la URL. `--profile` compila AOT como release (tiempos
reales) pero deja salir las líneas `⏱ [perf]`:

- `arranque_hasta_home_con_reserva`: desde `main()` hasta la home del huésped con la reserva cargada.
- `carga_reserva`: la consulta de la reserva en la home.
- `enviar_mensaje`: enviar un mensaje de texto en el chat (ida y vuelta del INSERT).

## 1. Preparación

1. **Dispositivos físicos** (el modo profile no funciona en el simulador de iOS):
   - un **Android** por cable con depuración USB;
   - el **iPhone** por cable, desbloqueado y con Modo desarrollador.
   - `fvm flutter devices` → apunta los ids.
2. **Reserva de prueba**: SQL `1_crear_reserva_prueba.sql` (te lo doy aparte; se pega en el SQL
   Editor). Apartamento BF Jerez, del 21 al 23 de diciembre (sin otras reservas), con tu email,
   registro de viajeros activado y un **cajetín de prueba** solo en esa reserva (la unidad
   conserva su código real). Devuelve el código de reserva para entrar.
3. La build profile sustituye a la app de tienda en los dos móviles (en Android, con otra firma,
   `flutter run` la desinstala antes). Se pierde la sesión de esa app; al acabar, reinstala la de
   la tienda.
4. Red: **la misma** para las dos builds en cada móvil (wifi de casa y, si puedes, repetir en 4G).

### Estado inicial de la reserva de prueba (comprobado en lectura, 2026-12-21)

Creada a las 14:11:01 UTC con `1_crear_reserva_prueba.sql` (el primer intento falló por un
`ALTER TABLE` ajeno en la misma ejecución y no dejó nada):
- 1 reserva con la marca `PRUEBA C1 1.0.58 (se borra al terminar)`; ninguna otra en esa unidad y
  fecha; 0 check-ins huérfanos.
- Apartamento BF Jerez, 2026-12-21 → 2026-12-23, huésped "PRUEBA C1 (ignorar)" con el email del
  usuario.
- `confirmed` / `created` / checkout `not_started` / fianza `none`; registro de viajeros activado.
- Sin titular; código sin usar ni enviar. Check-in `draft`.
- Cajetín: existe y es **de prueba** (distinto del de la unidad).
- 0 conversaciones, 0 avisos al staff, 0 push en cola y 0 emails desde la creación.

## 2. Build proxy — instalar y entrar

```bash
fvm flutter run --profile --dart-define-from-file=config/prod.json -d <id_android>
fvm flutter run --profile --dart-define-from-file=config/prod.json -d <id_iphone>
```

En la consola de `flutter run` debe salir al arrancar:
`BFSTAY_BUILD|env=prod|url=https://api-bfstay.axnoria.com|debug=false`.

Entra como huésped con el código de la reserva de prueba. Deja la sesión abierta.

## 3. Medir el arranque (5 arranques en frío por móvil)

Cada arranque: cerrar la app del todo (quitarla de recientes) y abrirla desde el icono. La sesión
se conserva, así que entra directa a la home con la reserva.

- **Android**: en otra terminal
  `adb logcat -s flutter | grep --line-buffered "\[perf\]"`
- **iPhone**: app **Consola** del Mac → selecciona el iPhone → busca `[perf]` → *Iniciar*.
  (Al cerrar la app desde el móvil `flutter run` se desconecta; es normal.)

Apunta los 5 valores de `arranque_hasta_home_con_reserva` y de `carga_reserva`.

## 4. Medir el envío de mensajes (10 por móvil)

Abre el chat y envía 10 mensajes cortos ("prueba 1"…"prueba 10"). Apunta `enviar_mensaje`.
Desde el panel de staff (otro dispositivo o la web), comprueba que llegan **en tiempo real** y
contesta uno: debe aparecer en el móvil sin refrescar (Realtime por el proxy).

## 5. Recorrido funcional (build proxy, una vez por plataforma)

Huésped:
- [ ] Entrar con código → home con la reserva.
- [ ] Check-in con documentos (foto del documento: Storage por el proxy).
- [ ] Registro de viajeros.
- [ ] Chat: enviar, recibir en tiempo real y **traducir** (edge function).
- [ ] Notificación push (que el staff envíe un mensaje con la app del huésped en segundo plano).
- [ ] Extras: pedir uno.
- [ ] Fotos de la unidad y de zonas comunes cargan.
- [ ] Checkout.

Staff (login con email):
- [ ] Login, lista de reservas, detalle.
- [ ] Chat admin: enviar y recibir en tiempo real.
- [ ] Fianza: `send-deposit-email` (a un email tuyo).
- [ ] Facturas: abrir/generar una.
- [ ] Cambiar el cajetín de la reserva de prueba (vía del admin, debe seguir igual).
      ⚠️ **SOLO en el detalle de la reserva de prueba** (botón de editar el cajetín de la reserva).
      **NUNCA en la hoja de la unidad** (Apartamento BF Jerez): cambiar el código de la caja de la
      unidad cambia la caja real y lo copia a todas las reservas activas de esa unidad.

Push en builds profile de iOS: van por el entorno *sandbox* de APNs. Si no llegan en iOS y sí en
Android, no es del proxy: se repite con la build de TestFlight antes de publicar.

### Resultado del recorrido (2026-12-21, tablet Android = huésped, iPhone = staff)

| Comprobación | Resultado |
|---|---|
| Check-in con documentos (Storage por el proxy) | ✅ DNI frontal y trasero; enviado 16:52, validado por el admin 16:55 |
| Registro de viajeros | ✅ 1 huésped, 1 parte firmado vigente |
| Chat en tiempo real, traducir | ✅ 20 mensajes |
| Push en los dos sentidos | ✅ (avisos enviados en `notification_log`) |
| Fotos (galería, slider) | ✅ |
| Login staff, chat admin, facturas | ✅ |
| Cajetín en el detalle de la reserva de prueba | ✅ distinto del de la unidad; ninguna otra reserva con ese código; sin otras reservas activas en la unidad |
| Extra | No probado en C1: con el check-in validado la app no deja pedirlo. Misma vía que el resto (REST/functions, cubierta por proxy-smoke) |
| Fianza | No probada en C1: con el check-in validado la app no deja pedirla. Misma vía que el resto (REST/functions, cubierta por proxy-smoke) |

Hallazgos: el registro de viajeros decía "Revisa tu conexión" ante `missing_guest_documents`
(arreglado, D2); "Mi alojamiento" sin foto por faltar `booking_units` en la reserva de prueba
(script 4, no afecta a reservas reales); BF Jacuzzi sin foto por el nombre (arreglado, D3); IP del
registro de auditoría de huéspedes = IP del VPS cuando se pasa por el proxy (`log_booking_guest_event`
prioriza `cf-connecting-ip`; Auth sí registra la IP real). Migración pendiente tras C1.

## 6. Build directo — repetir 3 y 4

```bash
fvm flutter run --profile --dart-define-from-file=config/local_direct.json -d <id_android>
fvm flutter run --profile --dart-define-from-file=config/local_direct.json -d <id_iphone>
```

La marca debe decir `url=https://qwepisgdqlmqfxwqkztz.supabase.co`. Misma reserva, misma red.
Repite los 5 arranques y los 10 mensajes. (El recorrido funcional no hace falta repetirlo.)

## 7. Tabla de resultados (mediana de cada serie)

| Móvil / red | Medida | Directo | Proxy | Diferencia | Límite |
|---|---|---|---|---|---|
| Android / wifi | arranque_hasta_home_con_reserva | | 1658 ms | | < 10 % |
| Android / wifi | carga_reserva | | 371 ms | | < 50 ms |
| Android / wifi | enviar_mensaje | | 160 ms (10 envíos) | | < 50 ms |
| iPhone / wifi | arranque_hasta_home_con_reserva | | 1078 ms (913–1628) | | < 10 % |
| iPhone / wifi | carga_reserva | | 409 ms (310–667) | | < 50 ms |
| iPhone / wifi | enviar_mensaje | | 222 ms (7 envíos, 186–301) | | < 50 ms |
| Tablet Android / wifi, series seguidas (2026-12-21) | arranque_hasta_home_con_reserva | 1425 ms | 1786 ms | +361 ms (+25 %) ❌ | < 10 % |
| Tablet Android / wifi, series seguidas | carga_reserva | 274 ms | 379 ms | +105 ms ❌ | < 50 ms |
| Tablet Android / wifi, series seguidas | enviar_mensaje | 112 ms | 160 ms | +48 ms ✅ | < 50 ms |
| Tablet, series seguidas **con P1** (sin el 1.er arranque) | arranque_hasta_home_con_reserva | 1447 ms | 1521 ms | +74 ms (+5 %) ✅ | < 10 % |
| Tablet, con P1 | arranque_hasta_sesion_validada | 1142 ms | 1281 ms | +139 ms | — |
| Tablet, con P1 | arranque_hasta_inicio_home | 1195 ms | 1330 ms | +135 ms | — |
| Tablet, con P1 | carga_reserva | 277 ms | 245 ms | −32 ms ✅ | < 50 ms |
| Tablet, con P1 | enviar_mensaje | 112 ms | 189 ms | +77 ms (aceptado, decisión 6) | < 50 ms |
| (4G, opcional) | … | | | | |

### Hallazgo durante C1 (2026-12-21): la sesión guardada depende del host

`supabase_flutter` guarda la sesión en `sb-<primer trozo del host>-auth-token`. Con la URL nueva
la clave pasa de `sb-qwepisgdqlmqfxwqkztz-auth-token` a `sb-api-bfstay-auth-token`: al actualizar
a la 1.0.58 todos (móvil y web) perderían la sesión. Solución propuesta: fijar la clave antigua
en `SupabaseConfig` (`localStorage: SharedPreferencesLocalStorage(persistSessionKey: …)`).
Prueba: 1.0.56 local → entrar → 1.0.58 encima sin desinstalar (A, ahora); prueba interna de Play
y TestFlight encima de la versión de tienda (B, en C2); web en el mismo origen local.

Arreglo hecho en `1d09447` (clave fija `SupabaseConfig.authStorageKey` + 4 tests). Worktree de la
1.0.56 en `../bf_stay_v1056` (etiqueta `v1.0.56+56`, `.env` enlazado, borrar al terminar).

| Prueba de actualizar encima | Resultado |
|---|---|
| Android: 1.0.56 profile → código → 1.0.58 profile encima (2026-12-21) | ✅ sigue dentro sin código; mismo usuario anónimo, misma sesión, 0 anónimos nuevos, fila `android 1.0.58+58` del mismo usuario |
| iPhone: igual (2026-12-21) | ✅ sigue dentro sin código; mismo usuario anónimo, misma sesión, 0 anónimos nuevos, fila `ios 1.0.58+58` del mismo usuario |
| Web: mismo origen `localhost:8080`, 1.0.56 → 1.0.58 (2026-12-21) | ✅ sin pedir código; una sola clave `sb-qwepisgdqlmqfxwqkztz-auth-token`; mismo usuario y sesión; fila `web 1.0.58+58`; todo a `api-bfstay`, sin `x-app-version`; chat y galería OK |
| Play prueba interna / TestFlight encima de la tienda (C2) | pendiente |

## 8. Comprobaciones de servidor (cuando termines, me avisas)

- **Registro de versión**: lo compruebo yo en lectura (`app_version_log`: filas `1.0.58+58` de
  `ios` y `android` de la reserva de prueba y de tu staff).
- **Caddy** (ventana de infra): en los logs de `api-bfstay`, peticiones con
  `x-app-version: 1.0.58+58 (ios|android)` y `X-Forwarded-For` con tu IP pública real.
- **Auth**: el login anónimo de la prueba con tu IP real (no de Cloudflare).

## 9. Web (preview, sin tocar producción)

1. `bash scripts/build_web.sh` (usa `config/prod.json` y FVM).
2. Cloudflare Pages → bf-stay → *Create deployment* → entorno **Preview** (rama `c1-proxy`) →
   subir la carpeta `build/web`. **No** a Production.
3. Abrir la URL de preview en ventana privada: entrar con el código, chat (enviar/recibir), fotos,
   traducir. En la pestaña *Red* del navegador, las peticiones van a `api-bfstay.axnoria.com` y
   ninguna lleva `x-app-version` (es lo esperado en web).

**Resultado (2026-12-21):** §9 se da por cubierto con la prueba en `localhost:8080` (misma build de
`build_web.sh` con `config/prod.json`): todo a `api-bfstay`, sin errores ni `x-app-version`, chat y
galería OK, y la sesión se conserva al actualizar en el mismo origen. No se hizo la preview de
Cloudflare Pages: lo que solo ella cubre (alojamiento y caché de Pages) no cambia con el proxy y se
comprueba al publicar en C2.

## 10. Repetición de A7 (Worker de reserva) — con la build proxy abierta y con sesión

Desde la ventana de infra-proyectos, con el runbook del Worker:
1. Activar el Worker.
2. En el móvil, sin cerrar sesión: refrescar la home, enviar un mensaje, recibir uno en tiempo
   real y ver una foto. Todo debe seguir funcionando sin volver a entrar.
3. Comprobar en Auth que la IP registrada es la real.
4. Volver a Caddy y repetir el punto 2.

**Resultado del ensayo (2026-12-21):** Worker activo de 18:14 a 18:18 (hora local). W1–W6 OK con
la tablet: misma sesión y usuario, 0 anónimos, mensajes en los dos sentidos por el Worker (17:15:40 y
17:15:47 UTC). Con Caddy de vuelta, W1, W3 y W5 OK (mensajes 17:25:34 y 17:25:47). No se ejercitó la
renovación del token ni el registro de IP a través del Worker (el token seguía vigente): cubierto en A7.

**Cierre (2026-12-21):** K1 TODO OK (se deshizo solo; el titular sigue puesto, prueba de que no se
aplicó). Checkout en la web 1.0.58: reserva `checked_out / closed / validated`, check-in con
`checkout_status = completed`, 0 avisos al staff, 0 al huésped y 0 push, 0 anónimos nuevos.

**Borrado y limpieza (2026-12-21):** script 3 aplicado. Comprobado en lectura: 0 reservas con la
marca, la reserva no existe, 0 filas con su `booking_id` en ninguna tabla de `public`/`private`, el
huésped de la prueba borrado y 0 conversaciones huérfanas. La unidad Apartamento BF Jerez sigue con su
cajetín. Se conservan las 6 entradas de `audit_log` de la reserva (historial). Quedan 2 fotos del DNI
en el bucket `guest-documents` sin fila: las borra el cron `cleanup-guest-documents` (huérfanos de más
de 24 h), hacia el 2026-12-22 a las 17:00 UTC. Borrados `config/local_direct.json`, el worktree
`../bf_stay_v1056` y `/tmp/bf_stay_c1`. Los usuarios anónimos de la prueba quedan sin reserva (no se
borran). C1 cerrado; queda `build_and_verify.sh all` y C2.

## 11. Al terminar

1. **K1** (opcional, recomendado): `2_k1_regenerar_conserva_cajetin.sql`. Regenera el código de la
   reserva de prueba con `regenerate_booking_code` y comprueba que el cajetín no cambia; el bloque
   se deshace solo (error intencionado `PRUEBA K1 … TODO OK`). No afecta a nada.
2. **Borrado**: `3_borrar_reserva_prueba.sql`. Borra la reserva de prueba y todo lo suyo (check-in,
   chat, extras, registro de viajeros, huéspedes de la prueba); no toca la unidad ni otras
   reservas. Solo actúa si encuentra exactamente esa reserva. La comprobación final debe dar 0 y 0.
   Las fotos de documentos de la prueba las borra el cron de limpieza en menos de 24 h.
3. Me pasas la tabla del §7 y el resultado de las casillas; lo anoto en el plan y en la spec 05.
4. Borra `config/local_direct.json` si no lo vas a reutilizar (está ignorado por git).
5. Reinstala la app de la tienda en los dos móviles.
- Después: `build_and_verify.sh all` y C2 (tiendas), con tu OK.
