import 'package:bf_stay/core/config/supabase_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SupabaseConfig.appVersionHeaderValue', () {
    test('iOS incluye versión, build y plataforma', () {
      expect(
        SupabaseConfig.appVersionHeaderValue(
          version: '1.0.58',
          buildNumber: '58',
          platform: TargetPlatform.iOS,
        ),
        '1.0.58+58 (ios)',
      );
    });

    test('Android incluye versión, build y plataforma', () {
      expect(
        SupabaseConfig.appVersionHeaderValue(
          version: '1.0.58',
          buildNumber: '58',
          platform: TargetPlatform.android,
        ),
        '1.0.58+58 (android)',
      );
    });

    test('sin número de build, solo la versión', () {
      expect(
        SupabaseConfig.appVersionHeaderValue(
          version: '1.0.58',
          buildNumber: '',
          platform: TargetPlatform.android,
        ),
        '1.0.58 (android)',
      );
    });

    test('otras plataformas no envían la cabecera', () {
      for (final platform in [
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
        TargetPlatform.fuchsia,
      ]) {
        expect(
          SupabaseConfig.appVersionHeaderValue(
            version: '1.0.58',
            buildNumber: '58',
            platform: platform,
          ),
          isNull,
        );
      }
    });

    test('sin versión no se envía la cabecera', () {
      expect(
        SupabaseConfig.appVersionHeaderValue(
          version: '',
          buildNumber: '58',
          platform: TargetPlatform.iOS,
        ),
        isNull,
      );
    });

    test('el nombre de la cabecera es x-app-version', () {
      expect(SupabaseConfig.appVersionHeader, 'x-app-version');
    });
  });
}
