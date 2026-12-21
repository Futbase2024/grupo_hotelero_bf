import 'package:bf_stay/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// Los tests se ejecutan sin `--dart-define-from-file`, así que comprueban el
/// respaldo: sin valores de compilación, la app va a producción por el proxy.
void main() {
  group('AppConfig sin valores de compilación', () {
    test('usa la URL de producción (proxy), nunca la de Supabase Cloud', () {
      expect(AppConfig.supabaseUrl, AppConfig.productionSupabaseUrl);
      expect(AppConfig.supabaseUrl, 'https://api-bfstay.axnoria.com');
      expect(AppConfig.supabaseUrl, isNot(contains('supabase.co')));
    });

    test('tiene anon key y queda configurada', () {
      expect(AppConfig.supabaseAnonKey, isNotEmpty);
      expect(AppConfig.isConfigured, isTrue);
    });

    test('el entorno por defecto es prod', () {
      expect(AppConfig.environment, 'prod');
      expect(AppConfig.isProduction, isTrue);
      expect(AppConfig.isDevelopment, isFalse);
      expect(AppConfig.isStaging, isFalse);
      expect(AppConfig.environmentInfo, 'Producción');
    });

    test('el modo debug de Supabase está apagado en prod', () {
      expect(AppConfig.supabaseDebug, isFalse);
    });

    test('la marca de compilación recoge entorno, URL y debug', () {
      expect(
        AppConfig.buildMarker,
        'BFSTAY_BUILD|env=prod|url=https://api-bfstay.axnoria.com|debug=false',
      );
    });
  });
}
