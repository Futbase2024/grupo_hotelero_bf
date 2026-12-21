// Tests de BookingAccessGuard: qué errores significan "la reserva ya no es de
// esta sesión" (código canjeado en otro dispositivo) y la señal que emite.

import 'package:bf_stay/core/services/booking_access_guard.dart';
import 'package:bf_stay/features/guest/traveller_register/domain/repositories/traveller_register_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('isAccessLostError', () {
    test('PGRST116 (0 filas en .single()) es acceso perdido', () {
      const error = PostgrestException(
        message: 'Cannot coerce the result to a single JSON object',
        code: 'PGRST116',
        details: 'The result contains 0 rows',
      );
      expect(BookingAccessGuard.isAccessLostError(error), isTrue);
    });

    test('42501 (RLS / not_allowed) es acceso perdido', () {
      const error = PostgrestException(message: 'not_allowed', code: '42501');
      expect(BookingAccessGuard.isAccessLostError(error), isTrue);
    });

    test('reconoce el error ya convertido a texto por el bloc', () {
      expect(
        BookingAccessGuard.isAccessLostError(
          'Error al subir documento: PostgrestException(message: new row '
          'violates row-level security policy, code: 42501)',
        ),
        isTrue,
      );
      expect(
        BookingAccessGuard.isAccessLostError(
          'Exception: PostgrestException(message: Cannot coerce the result to '
          'a single JSON object, code: PGRST116, details: The result contains '
          '0 rows)',
        ),
        isTrue,
      );
      expect(
        BookingAccessGuard.isAccessLostError(
          Exception(kBookingOnOtherDeviceError),
        ),
        isTrue,
      );
    });

    test('not_allowed de las RPC del huésped es acceso perdido', () {
      expect(
        BookingAccessGuard.isAccessLostError(
          const TravellerRegisterException('not_allowed'),
        ),
        isTrue,
      );
    });

    test('otros errores no lo son', () {
      expect(BookingAccessGuard.isAccessLostError(null), isFalse);
      expect(
        BookingAccessGuard.isAccessLostError(Exception('SocketException')),
        isFalse,
      );
      expect(
        BookingAccessGuard.isAccessLostError(
          const PostgrestException(message: 'duplicate key', code: '23505'),
        ),
        isFalse,
      );
      expect(
        BookingAccessGuard.isAccessLostError('Falta la firma del titular'),
        isFalse,
      );
    });
  });

  group('report', () {
    setUp(BookingAccessGuard.instance.resetForTesting);

    test('emite una señal y devuelve true con un error de acceso perdido',
        () async {
      final signals = <void>[];
      final sub = BookingAccessGuard.instance.stream.listen(signals.add);
      addTearDown(sub.cancel);

      final reported = BookingAccessGuard.instance.report(
        Exception(kBookingOnOtherDeviceError),
      );
      await Future<void>.delayed(Duration.zero);

      expect(reported, isTrue);
      expect(signals, hasLength(1));
    });

    test('no emite y devuelve false con otros errores', () async {
      final signals = <void>[];
      final sub = BookingAccessGuard.instance.stream.listen(signals.add);
      addTearDown(sub.cancel);

      final reported = BookingAccessGuard.instance.report(Exception('timeout'));
      await Future<void>.delayed(Duration.zero);

      expect(reported, isFalse);
      expect(signals, isEmpty);
    });

    test('varias consultas fallando a la vez dan una sola señal', () async {
      final signals = <void>[];
      final sub = BookingAccessGuard.instance.stream.listen(signals.add);
      addTearDown(sub.cancel);

      for (var i = 0; i < 5; i++) {
        expect(BookingAccessGuard.instance.report('code: PGRST116'), isTrue);
      }
      await Future<void>.delayed(Duration.zero);

      expect(signals, hasLength(1));
    });
  });
}
