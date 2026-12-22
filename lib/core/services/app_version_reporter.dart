import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Versión y build de la app en ejecución.
@immutable
class AppBuildInfo {
  const AppBuildInfo({required this.version, required this.buildNumber});

  final String version;
  final int buildNumber;
}

/// Llama a una RPC de Supabase.
typedef RpcCall = Future<void> Function(String function, Map<String, dynamic> params);

/// Informa al servidor de la versión de la app (`report_app_version`).
///
/// Sirve para saber qué versiones siguen en uso antes de cambiar el destino de
/// la URL de Supabase. Se llama al iniciar sesión, al arrancar con sesión y al
/// volver a primer plano, pero **como mucho una vez al día** por usuario,
/// plataforma y versión. Si falla, se ignora: nunca bloquea nada.
class AppVersionReporter with WidgetsBindingObserver {
  AppVersionReporter({
    required RpcCall rpc,
    required String? Function() currentUserId,
    required Future<AppBuildInfo?> Function() loadBuildInfo,
    required String? platform,
    Future<SharedPreferences> Function()? prefs,
    DateTime Function()? now,
  })  : _rpc = rpc,
        _currentUserId = currentUserId,
        _loadBuildInfo = loadBuildInfo,
        _platform = platform,
        _prefs = prefs ?? SharedPreferences.getInstance,
        _now = now ?? DateTime.now;

  /// Instancia de la app, sobre el cliente de Supabase ya inicializado.
  static final AppVersionReporter instance = AppVersionReporter(
    rpc: (function, params) async {
      await Supabase.instance.client.rpc<dynamic>(function, params: params);
    },
    currentUserId: () => Supabase.instance.client.auth.currentUser?.id,
    loadBuildInfo: packageBuildInfo,
    platform: platformName(isWeb: kIsWeb, platform: defaultTargetPlatform),
  );

  static const String rpcName = 'report_app_version';

  @visibleForTesting
  static const String prefsKeyPrefix = 'app_version_reported:';

  final RpcCall _rpc;
  final String? Function() _currentUserId;
  final Future<AppBuildInfo?> Function() _loadBuildInfo;
  final String? _platform;
  final Future<SharedPreferences> Function() _prefs;
  final DateTime Function() _now;

  StreamSubscription<AuthState>? _authSubscription;
  Future<bool>? _inFlight;
  AppBuildInfo? _buildInfo;

  /// Nombre de plataforma que acepta el servidor, o `null` si no se informa
  /// (escritorio en desarrollo).
  @visibleForTesting
  static String? platformName({required bool isWeb, required TargetPlatform platform}) {
    if (isWeb) return 'web';
    return switch (platform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      _ => null,
    };
  }

  /// Empieza a informar: con cada inicio de sesión y al volver a primer plano.
  void start({Stream<AuthState>? authChanges}) {
    if (_authSubscription != null) return;
    final changes = authChanges ?? Supabase.instance.client.auth.onAuthStateChange;
    _authSubscription = changes.listen((state) {
      if (state.session == null) return;
      if (state.event == AuthChangeEvent.signedIn ||
          state.event == AuthChangeEvent.initialSession) {
        unawaited(reportIfDue());
      }
    });
    WidgetsBinding.instance.addObserver(this);
    unawaited(reportIfDue());
  }

  /// Deja de escuchar (tests y cierre).
  Future<void> stop() async {
    await _authSubscription?.cancel();
    _authSubscription = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(reportIfDue());
    }
  }

  /// Informa si toca hoy. Devuelve `true` si se ha llamado a la RPC con éxito.
  Future<bool> reportIfDue() => _inFlight ??= _report().whenComplete(() => _inFlight = null);

  Future<bool> _report() async {
    try {
      final platform = _platform;
      final userId = _currentUserId();
      if (platform == null || userId == null) return false;

      final info = _buildInfo ??= await _loadBuildInfo();
      if (info == null) return false;

      final prefs = await _prefs();
      final key = '$prefsKeyPrefix$userId';
      final today = _now().toUtc().toIso8601String().substring(0, 10);
      final stamp = '$platform|${info.version}+${info.buildNumber}|$today';
      if (prefs.getString(key) == stamp) return false;

      await _rpc(rpcName, {
        'p_platform': platform,
        'p_version': info.version,
        'p_build': info.buildNumber,
      });
      await prefs.setString(key, stamp);
      return true;
    } catch (e) {
      debugPrint('⚠️ [AppVersionReporter] No se pudo informar de la versión: $e');
      return false;
    }
  }

  /// Versión y build desde `PackageInfo` (en web, desde `version.json`).
  @visibleForTesting
  static Future<AppBuildInfo?> packageBuildInfo() async {
    final info = await PackageInfo.fromPlatform();
    return parseBuildInfo(info.version, info.buildNumber);
  }

  /// Convierte versión y build de `PackageInfo`, o `null` si no tienen el
  /// formato que acepta el servidor (`N.N.N` y build entero).
  @visibleForTesting
  static AppBuildInfo? parseBuildInfo(String version, String buildNumber) {
    final build = int.tryParse(buildNumber);
    if (build == null || !RegExp(r'^\d{1,3}\.\d{1,3}\.\d{1,3}$').hasMatch(version)) {
      return null;
    }
    return AppBuildInfo(version: version, buildNumber: build);
  }
}
