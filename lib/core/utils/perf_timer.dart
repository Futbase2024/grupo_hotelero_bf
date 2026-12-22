import 'package:flutter/foundation.dart';

/// Mediciones de tiempo para comparar Supabase directo frente al proxy (C1).
///
/// Solo mide fuera de release (`--profile` y debug): en las builds de tienda
/// no imprime nada. Las líneas salen con el prefijo [logPrefix] para poder
/// filtrarlas en la consola (`flutter run --profile`, Xcode o `adb logcat`).
class PerfTimer {
  PerfTimer._();

  static const String logPrefix = '⏱ [perf]';

  /// Marcas del arranque del huésped, en orden:
  /// sesión validada → inicio de la home → home con la reserva.
  static const String sessionValidatedMark = 'arranque_hasta_sesion_validada';
  static const String homeStartMark = 'arranque_hasta_inicio_home';
  static const String homeLoadedMark = 'arranque_hasta_home_con_reserva';

  /// Si se mide en esta build.
  static bool enabled = !kReleaseMode;

  /// Dónde se escriben las mediciones (se sustituye en tests).
  @visibleForTesting
  static void Function(String line) output = debugPrint;

  static final Stopwatch _sinceStart = Stopwatch();
  static final Set<String> _onceMarks = {};

  /// Pone en marcha el reloj del arranque. Se llama al principio de `main`.
  static void markAppStart() {
    _sinceStart
      ..reset()
      ..start();
    _onceMarks.clear();
  }

  /// Anota, solo la primera vez, el tiempo desde [markAppStart].
  static void markOnceSinceStart(String name) {
    if (!enabled || !_sinceStart.isRunning || !_onceMarks.add(name)) return;
    _log(name, _sinceStart.elapsed);
  }

  /// Mide lo que tarda [action] y lo anota (también si falla).
  static Future<T> measure<T>(String name, Future<T> Function() action) async {
    if (!enabled) return action();
    final watch = Stopwatch()..start();
    try {
      return await action();
    } finally {
      _log(name, watch.elapsed);
    }
  }

  static void _log(String name, Duration elapsed) {
    output('$logPrefix $name: ${elapsed.inMilliseconds} ms');
  }
}
