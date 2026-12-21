import 'package:bf_stay/core/config/app_config.dart';
import 'package:bf_stay/core/config/supabase_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  group('SupabaseConfig.appVersionHeaders', () {
    setUp(() {
      PackageInfo.setMockInitialValues(
        appName: 'BF Stay',
        packageName: 'com.bfstay.app',
        version: '1.0.58',
        buildNumber: '58',
        buildSignature: '',
      );
    });

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('en el móvil envía x-app-version con la versión de PackageInfo', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;

      expect(
        await SupabaseConfig.appVersionHeaders(isWeb: false),
        {'x-app-version': '1.0.58+58 (android)'},
      );
    });

    test('en web no envía la cabecera (preflight CORS)', () async {
      expect(await SupabaseConfig.appVersionHeaders(isWeb: true), isNull);
    });

    test('en escritorio no envía la cabecera', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;

      expect(await SupabaseConfig.appVersionHeaders(isWeb: false), isNull);
    });
  });

  group('SupabaseConfig.authOptions (sesión guardada)', () {
    test('la clave es la de las versiones <= 1.0.56 (host de Supabase Cloud)', () {
      expect(SupabaseConfig.authStorageKey, 'sb-qwepisgdqlmqfxwqkztz-auth-token');
    });

    test('no depende de la URL configurada (proxy api-bfstay)', () {
      final derivedFromCurrentUrl =
          'sb-${Uri.parse(AppConfig.supabaseUrl).host.split('.').first}-auth-token';
      expect(derivedFromCurrentUrl, isNot(SupabaseConfig.authStorageKey));
    });

    test('las opciones guardan la sesión con esa clave y usan PKCE', () {
      final options = SupabaseConfig.authOptions();

      expect(options.authFlowType, AuthFlowType.pkce);
      expect(options.localStorage, isA<SharedPreferencesLocalStorage>());
      expect(
        (options.localStorage! as SharedPreferencesLocalStorage).persistSessionKey,
        SupabaseConfig.authStorageKey,
      );
    });

    test('lee la sesión que dejó la 1.0.56 en el móvil', () async {
      SharedPreferences.setMockInitialValues({
        'sb-qwepisgdqlmqfxwqkztz-auth-token': '{"access_token":"sesion-1.0.56"}',
      });
      final storage = SupabaseConfig.authOptions().localStorage!;
      await storage.initialize();

      expect(await storage.hasAccessToken(), isTrue);
      expect(await storage.accessToken(), '{"access_token":"sesion-1.0.56"}');
    });
  });
}
