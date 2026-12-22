import 'package:bf_stay/core/utils/perf_timer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> lines;

  setUp(() {
    lines = [];
    PerfTimer.output = lines.add;
    PerfTimer.enabled = true;
    PerfTimer.markAppStart();
  });

  tearDown(() {
    PerfTimer.output = debugPrint;
    PerfTimer.enabled = !kReleaseMode;
  });

  final line = RegExp(r'^⏱ \[perf\] (\w+): (\d+) ms$');

  group('measure', () {
    test('devuelve el resultado y anota el tiempo', () async {
      final result = await PerfTimer.measure('carga_reserva', () async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return 42;
      });

      expect(result, 42);
      expect(lines, hasLength(1));
      final match = line.firstMatch(lines.single)!;
      expect(match.group(1), 'carga_reserva');
      expect(int.parse(match.group(2)!), greaterThanOrEqualTo(20));
    });

    test('anota también si la acción falla y relanza el error', () async {
      await expectLater(
        PerfTimer.measure<void>('enviar_mensaje', () async => throw StateError('sin red')),
        throwsStateError,
      );
      expect(lines.single, startsWith('${PerfTimer.logPrefix} enviar_mensaje: '));
    });

    test('desactivado no anota nada', () async {
      PerfTimer.enabled = false;

      expect(await PerfTimer.measure('x', () async => 'ok'), 'ok');
      expect(lines, isEmpty);
    });
  });

  group('markOnceSinceStart', () {
    test('anota el tiempo desde el arranque solo la primera vez', () async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      PerfTimer.markOnceSinceStart('arranque_hasta_home_con_reserva');
      PerfTimer.markOnceSinceStart('arranque_hasta_home_con_reserva');

      expect(lines, hasLength(1));
      final match = line.firstMatch(lines.single)!;
      expect(match.group(1), 'arranque_hasta_home_con_reserva');
      expect(int.parse(match.group(2)!), greaterThanOrEqualTo(10));
    });

    test('un nuevo arranque permite volver a anotarlo', () {
      PerfTimer.markOnceSinceStart('arranque');
      PerfTimer.markAppStart();
      PerfTimer.markOnceSinceStart('arranque');

      expect(lines, hasLength(2));
    });

    test('desactivado no anota nada', () {
      PerfTimer.enabled = false;
      PerfTimer.markOnceSinceStart('arranque');

      expect(lines, isEmpty);
    });
  });
}
