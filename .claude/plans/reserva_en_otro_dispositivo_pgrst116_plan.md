# Plan: reserva abierta en otro dispositivo → nunca error técnico (1.0.56, prueba 5)

## Problema
Con la reserva canjeada en A, el dispositivo B (titular anterior, app abierta) entra
en el check-in "En línea" y ve `PostgrestException PGRST116 (0 rows)`: RLS oculta la
reserva y `getBookingForCheckin` usa `.single()`. Sin canje automático (comprobado en
audit_log). Lo mismo puede pasar en cualquier pantalla del huésped que lea datos de
la reserva (0 filas) o escriba en ella (RLS 42501).

## Solución
1. `core/services/booking_access_guard.dart`
   - `BookingAccessGuard.isAccessLostError(error)`: PGRST116, 42501 / row-level
     security, `booking_on_other_device`.
   - `report(error)`: si coincide, emite (con antirrebote) y devuelve `true`.
   - `kBookingOnOtherDeviceError` pasa aquí (checkin lo reexporta).
2. `GuestSessionWatcher` escucha el guard → `AuthCheckRequested` (solo huésped).
   `getCurrentUser` ya decide: reserva invisible → aviso + cierre de sesión → pantalla
   del código con `BookingOnOtherDeviceDialog`. Si la reserva sigue visible, no pasa nada.
3. `shared/widgets/booking_access_lost_gate.dart`: envuelve las vistas de error; si el
   error es de acceso perdido, informa al guard y muestra carga (tras 10 s, mensaje
   genérico sin detalle técnico).
4. Pantallas: vistas de error con el gate; snackbars y `catch` con `report(...)`;
   check-in/checkout/extras: `.single()` sobre la reserva → `maybeSingle()` + marca.
5. Tests: guard (clasificación + antirrebote), watcher (señal → revalidación, staff no),
   gate (no muestra el error técnico), repositorio de check-in.
