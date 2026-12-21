import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Marca de error: la reserva ya no es de esta sesión (se ha canjeado el código
/// en otro dispositivo).
const kBookingOnOtherDeviceError = 'booking_on_other_device';

/// Detecta los errores que significan "esta sesión ya no tiene la reserva" y
/// avisa para revalidar la sesión del huésped.
///
/// Cuando el código de reserva se canjea en otro móvil, las políticas RLS dejan
/// de mostrar la reserva a este: las lecturas con `.single()` fallan con
/// `PGRST116` (0 filas) y las escrituras con `42501`. Ninguna pantalla debe
/// enseñar ese error técnico. Se llama a [report] con el error y, si es de este
/// tipo, el `GuestSessionWatcher` lanza `AuthCheckRequested`. Ese chequeo es el
/// que decide: si la reserva sigue visible no pasa nada; si no, cierra la
/// sesión y la pantalla del código muestra el aviso de "otro dispositivo".
class BookingAccessGuard {
  BookingAccessGuard._();

  static final BookingAccessGuard instance = BookingAccessGuard._();

  /// Tiempo mínimo entre dos señales: una pantalla puede fallar en varias
  /// consultas a la vez y basta con revalidar una vez.
  static const Duration debounce = Duration(seconds: 2);

  static const _accessLostPostgrestCodes = {'PGRST116', '42501'};

  /// `not_allowed` es el error de las RPC del huésped (check-in, acceso,
  /// registro de viajeros) cuando la reserva no es de `auth.uid()`.
  static const _accessLostMarkers = [
    kBookingOnOtherDeviceError,
    'PGRST116',
    '42501',
    'row-level security',
    'not_allowed',
  ];

  final StreamController<void> _controller = StreamController<void>.broadcast();
  DateTime? _lastEmission;

  /// Señales de "posible reserva perdida".
  Stream<void> get stream => _controller.stream;

  /// Si [error] (excepción o mensaje ya convertido a texto) indica que la
  /// sesión no puede ver o tocar la reserva.
  static bool isAccessLostError(Object? error) {
    if (error == null) return false;
    if (error is PostgrestException && _accessLostPostgrestCodes.contains(error.code)) {
      return true;
    }
    final text = error.toString();
    return _accessLostMarkers.any(text.contains);
  }

  /// Si [error] es de acceso perdido, pide revalidar la sesión y devuelve
  /// `true` (la pantalla no debe mostrar el error). Si no, devuelve `false`.
  bool report(Object? error) {
    if (!isAccessLostError(error)) return false;
    final now = DateTime.now();
    final last = _lastEmission;
    if (last == null || now.difference(last) >= debounce) {
      _lastEmission = now;
      if (!_controller.isClosed) _controller.add(null);
    }
    return true;
  }

  /// Solo para tests: olvida la última señal para no arrastrar el antirrebote.
  void resetForTesting() => _lastEmission = null;
}
