import 'package:bf_stay/features/guest/traveller_register/domain/repositories/traveller_register_repository.dart';
import 'package:bf_stay/features/guest/traveller_register/presentation/traveller_l10n.dart';
import 'package:bf_stay/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('missing_guest_documents (falta la foto del documento)', () {
    test('el mensaje del servidor se convierte en el código missing_guest_documents', () {
      // Texto exacto que lanza submit_guest_checkin (llega a través de
      // submit_traveller_checkin)
      final error = TravellerRegisterException.fromServerMessage(
        'missing_guest_documents: 0 de 1 huéspedes con documento',
      );

      expect(error.code, 'missing_guest_documents');
    });

    for (final locale in S.supportedLocales) {
      test('en ${locale.languageCode} muestra un mensaje propio, no el genérico', () {
        final s = lookupS(locale);
        final message = s.travellerErrorMessage('missing_guest_documents');

        expect(message, s.guest_traveller_error_missing_documents);
        expect(message.trim(), isNotEmpty);
        expect(message, isNot(s.guest_traveller_error_generic));
      });
    }

    test('en español dice qué falta y qué hacer', () {
      final s = lookupS(const Locale('es'));

      expect(
        s.travellerErrorMessage('missing_guest_documents'),
        'Falta la foto del documento de algún huésped. '
        'Añádela y vuelve a enviar el check-in.',
      );
    });

    test('un código desconocido sigue mostrando el mensaje genérico', () {
      final s = lookupS(const Locale('es'));

      expect(s.travellerErrorMessage('algo_raro'), s.guest_traveller_error_generic);
    });
  });
}
