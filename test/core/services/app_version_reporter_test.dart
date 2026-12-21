import 'dart:async';

import 'package:bf_stay/core/services/app_version_reporter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _RpcSpy {
  final List<Map<String, dynamic>> calls = [];
  Object? error;

  Future<void> call(String function, Map<String, dynamic> params) async {
    expect(function, AppVersionReporter.rpcName);
    calls.add(params);
    if (error != null) throw error!;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _RpcSpy rpc;
  late DateTime now;
  String? userId;
  AppBuildInfo? buildInfo;
  late int buildInfoLoads;

  AppVersionReporter buildReporter({String? platform = 'ios'}) {
    return AppVersionReporter(
      rpc: rpc.call,
      currentUserId: () => userId,
      loadBuildInfo: () async {
        buildInfoLoads++;
        return buildInfo;
      },
      platform: platform,
      now: () => now,
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rpc = _RpcSpy();
    now = DateTime.utc(2026, 12, 21, 10);
    userId = 'user-1';
    buildInfo = const AppBuildInfo(version: '1.0.58', buildNumber: 58);
    buildInfoLoads = 0;
  });

  group('reportIfDue', () {
    test('informa plataforma, versión y build', () async {
      final reported = await buildReporter().reportIfDue();

      expect(reported, isTrue);
      expect(rpc.calls, [
        {'p_platform': 'ios', 'p_version': '1.0.58', 'p_build': 58},
      ]);
    });

    test('como mucho una vez al día por usuario y versión', () async {
      final reporter = buildReporter();
      await reporter.reportIfDue();
      now = now.add(const Duration(hours: 10));
      final second = await reporter.reportIfDue();

      expect(second, isFalse);
      expect(rpc.calls, hasLength(1));
    });

    test('vuelve a informar al día siguiente', () async {
      final reporter = buildReporter();
      await reporter.reportIfDue();
      now = now.add(const Duration(days: 1));
      final second = await reporter.reportIfDue();

      expect(second, isTrue);
      expect(rpc.calls, hasLength(2));
    });

    test('el día se cuenta en UTC', () async {
      now = DateTime.utc(2026, 12, 21, 23, 30);
      final reporter = buildReporter();
      await reporter.reportIfDue();
      now = DateTime.utc(2026, 12, 22, 0, 10);

      expect(await reporter.reportIfDue(), isTrue);
    });

    test('otro usuario en el mismo dispositivo informa aparte', () async {
      final reporter = buildReporter();
      await reporter.reportIfDue();
      userId = 'user-2';

      expect(await reporter.reportIfDue(), isTrue);
      expect(rpc.calls, hasLength(2));
    });

    test('una versión nueva el mismo día informa otra vez', () async {
      await buildReporter().reportIfDue();
      buildInfo = const AppBuildInfo(version: '1.0.59', buildNumber: 59);

      expect(await buildReporter().reportIfDue(), isTrue);
      expect(rpc.calls.last['p_version'], '1.0.59');
    });

    test('sin sesión no informa', () async {
      userId = null;

      expect(await buildReporter().reportIfDue(), isFalse);
      expect(rpc.calls, isEmpty);
    });

    test('en plataformas no soportadas no informa', () async {
      expect(await buildReporter(platform: null).reportIfDue(), isFalse);
      expect(rpc.calls, isEmpty);
    });

    test('sin versión válida no informa', () async {
      buildInfo = null;

      expect(await buildReporter().reportIfDue(), isFalse);
      expect(rpc.calls, isEmpty);
    });

    test('si la RPC falla, no lanza y lo reintenta la próxima vez', () async {
      rpc.error = Exception('sin red');
      final reporter = buildReporter();

      expect(await reporter.reportIfDue(), isFalse);

      rpc.error = null;
      expect(await reporter.reportIfDue(), isTrue);
      expect(rpc.calls, hasLength(2));
    });

    test('si leer la versión falla, no lanza', () async {
      final reporter = AppVersionReporter(
        rpc: rpc.call,
        currentUserId: () => userId,
        loadBuildInfo: () async => throw Exception('PackageInfo'),
        platform: 'android',
        now: () => now,
      );

      expect(await reporter.reportIfDue(), isFalse);
      expect(rpc.calls, isEmpty);
    });

    test('llamadas simultáneas hacen una sola petición', () async {
      final reporter = buildReporter();
      final results = await Future.wait([reporter.reportIfDue(), reporter.reportIfDue()]);

      expect(results, [isTrue, isTrue]);
      expect(rpc.calls, hasLength(1));
    });

    test('lee la versión una sola vez', () async {
      final reporter = buildReporter();
      await reporter.reportIfDue();
      now = now.add(const Duration(days: 1));
      await reporter.reportIfDue();

      expect(buildInfoLoads, 1);
    });
  });

  group('start', () {
    late StreamController<AuthState> auth;
    late AppVersionReporter reporter;

    setUp(() {
      auth = StreamController<AuthState>.broadcast();
      reporter = buildReporter();
    });

    tearDown(() async {
      await reporter.stop();
      await auth.close();
    });

    Session session() => Session(
          accessToken: 'token',
          tokenType: 'bearer',
          user: const User(
            id: 'user-1',
            appMetadata: {},
            userMetadata: {},
            aud: 'authenticated',
            createdAt: '2026-12-21T00:00:00Z',
          ),
        );

    test('informa al arrancar con sesión', () async {
      reporter.start(authChanges: auth.stream);
      await pumpEventQueue();

      expect(rpc.calls, hasLength(1));
    });

    test('informa al iniciar sesión (otro usuario)', () async {
      reporter.start(authChanges: auth.stream);
      await pumpEventQueue();
      userId = 'user-2';
      auth.add(AuthState(AuthChangeEvent.signedIn, session()));
      await pumpEventQueue();

      expect(rpc.calls, hasLength(2));
    });

    test('ignora cierres de sesión y refrescos de token', () async {
      userId = null;
      reporter.start(authChanges: auth.stream);
      await pumpEventQueue();
      userId = 'user-1';
      auth
        ..add(const AuthState(AuthChangeEvent.signedOut, null))
        ..add(AuthState(AuthChangeEvent.tokenRefreshed, session()));
      await pumpEventQueue();

      expect(rpc.calls, isEmpty);
    });

    test('informa al volver a primer plano', () async {
      userId = null;
      reporter.start(authChanges: auth.stream);
      await pumpEventQueue();
      userId = 'user-1';
      reporter.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await pumpEventQueue();

      expect(rpc.calls, hasLength(1));
    });

    test('start dos veces no duplica la escucha', () async {
      userId = null;
      reporter
        ..start(authChanges: auth.stream)
        ..start(authChanges: auth.stream);
      await pumpEventQueue();
      userId = 'user-1';
      auth.add(AuthState(AuthChangeEvent.signedIn, session()));
      await pumpEventQueue();

      expect(rpc.calls, hasLength(1));
    });
  });

  group('platformName', () {
    test('web, iOS y Android', () {
      expect(AppVersionReporter.platformName(isWeb: true, platform: TargetPlatform.android), 'web');
      expect(AppVersionReporter.platformName(isWeb: false, platform: TargetPlatform.iOS), 'ios');
      expect(AppVersionReporter.platformName(isWeb: false, platform: TargetPlatform.android), 'android');
    });

    test('escritorio no se informa', () {
      for (final platform in [TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.linux]) {
        expect(AppVersionReporter.platformName(isWeb: false, platform: platform), isNull);
      }
    });
  });

  group('packageBuildInfo', () {
    test('lee versión y build de PackageInfo', () async {
      PackageInfo.setMockInitialValues(
        appName: 'BF Stay',
        packageName: 'com.bfstay.app',
        version: '1.0.58',
        buildNumber: '58',
        buildSignature: '',
      );

      final result = await AppVersionReporter.packageBuildInfo();
      expect(result?.version, '1.0.58');
      expect(result?.buildNumber, 58);
    });
  });

  group('parseBuildInfo', () {
    test('acepta N.N.N y build entero', () {
      final info = AppVersionReporter.parseBuildInfo('1.0.58', '58');
      expect(info?.version, '1.0.58');
      expect(info?.buildNumber, 58);
    });

    test('rechaza lo que el servidor no acepta', () {
      expect(AppVersionReporter.parseBuildInfo('1.0', '58'), isNull);
      expect(AppVersionReporter.parseBuildInfo('1.0.58-beta', '58'), isNull);
      expect(AppVersionReporter.parseBuildInfo('1.0.58', ''), isNull);
      expect(AppVersionReporter.parseBuildInfo('1.0.58', 'x'), isNull);
    });
  });
}
