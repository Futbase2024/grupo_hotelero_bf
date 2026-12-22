import 'package:flutter/foundation.dart';

/// Configuración de la aplicación.
///
/// Los valores llegan **solo en compilación**, desde un fichero versionado:
/// `--dart-define-from-file=config/prod.json` (tiendas y web) o
/// `config/dev.json` (desarrollo). No se lee ningún `.env` en ejecución.
///
/// Si falta algún valor, se usa el de **producción** (el dominio propio
/// `api-bfstay`), nunca la URL directa del proyecto de Supabase Cloud: así una
/// build mal lanzada sigue pasando por el proxy y se puede cambiar de destino
/// sin publicar otra versión.
class AppConfig {
  AppConfig._();

  /// Valores de producción (respaldo). La anon key es pública por diseño.
  static const String productionSupabaseUrl = 'https://api-bfstay.axnoria.com';
  static const String _productionSupabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InF3ZXBpc2dkcWxtcWZ4d3FrenR6Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzE5MDYxOTIsImV4cCI6MjA4NzQ4MjE5Mn0.pUdETUpzY4wdnK54CVxUdo3BDe0GDFles82IG000SY0';

  static const String _compiledSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _compiledSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String _compiledEnvironment = String.fromEnvironment('ENVIRONMENT');

  static const String supabaseUrl =
      _compiledSupabaseUrl == '' ? productionSupabaseUrl : _compiledSupabaseUrl;

  static const String supabaseAnonKey =
      _compiledSupabaseAnonKey == '' ? _productionSupabaseAnonKey : _compiledSupabaseAnonKey;

  static const String environment =
      _compiledEnvironment == '' ? 'prod' : _compiledEnvironment;

  static const bool isProduction = environment == 'prod';
  static const bool isDevelopment = environment == 'dev';
  static const bool isStaging = environment == 'staging';

  /// Logs detallados del cliente de Supabase: solo en debug y nunca en `prod`.
  static const bool supabaseDebug = kDebugMode && !isProduction;

  /// Marca de compilación. `build_and_verify.sh` la busca en el binario para
  /// comprobar contra qué entorno y URL se ha compilado. Se imprime y se
  /// adjunta a Crashlytics al arrancar, así que el compilador no la elimina.
  static const String buildMarker =
      'BFSTAY_BUILD|env=$environment|url=$supabaseUrl|debug=$supabaseDebug';

  /// Valida que las configuraciones críticas estén presentes
  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Retorna información del ambiente actual
  static String get environmentInfo {
    if (isProduction) return 'Producción';
    if (isStaging) return 'Staging';
    return 'Desarrollo';
  }
}
