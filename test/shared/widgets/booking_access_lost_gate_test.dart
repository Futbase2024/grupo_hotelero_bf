// Tests de BookingAccessLostGate: con la reserva abierta en otro dispositivo
// la pantalla nunca muestra el error técnico (PGRST116...).

import 'package:bf_stay/core/services/booking_access_guard.dart';
import 'package:bf_stay/l10n/app_localizations.dart';
import 'package:bf_stay/shared/widgets/booking_access_lost_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _pgrst116 = 'PostgrestException(message: Cannot coerce the result to a '
    'single JSON object, code: PGRST116, details: The result contains 0 rows)';

Widget _wrap(Object? error) {
  return MaterialApp(
    locale: const Locale('es'),
    localizationsDelegates: S.localizationsDelegates,
    supportedLocales: S.supportedLocales,
    home: Scaffold(
      body: BookingAccessLostGate(
        error: error,
        child: Text('Error al cargar: $error'),
      ),
    ),
  );
}

void main() {
  setUp(BookingAccessGuard.instance.resetForTesting);

  testWidgets('con PGRST116 no enseña el error, carga y pide revalidar',
      (tester) async {
    final signals = <void>[];
    final sub = BookingAccessGuard.instance.stream.listen(signals.add);
    addTearDown(sub.cancel);

    await tester.pumpWidget(_wrap(_pgrst116));
    await tester.pump();

    expect(find.textContaining('PGRST116'), findsNothing);
    expect(find.textContaining('Error al cargar'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(signals, hasLength(1));
  });

  testWidgets(
      'si la sesión sigue abierta, a los 10 s muestra un mensaje genérico sin '
      'detalle técnico', (tester) async {
    await tester.pumpWidget(_wrap(Exception(kBookingOnOtherDeviceError)));
    await tester.pump(BookingAccessLostGate.fallbackDelay);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining(kBookingOnOtherDeviceError), findsNothing);
    expect(find.text('Volver al inicio'), findsOneWidget);
  });

  testWidgets('con otros errores muestra la vista de error de la pantalla',
      (tester) async {
    final signals = <void>[];
    final sub = BookingAccessGuard.instance.stream.listen(signals.add);
    addTearDown(sub.cancel);

    await tester.pumpWidget(_wrap('Error de conexión'));
    await tester.pump();

    expect(find.text('Error al cargar: Error de conexión'), findsOneWidget);
    expect(signals, isEmpty);
  });
}
