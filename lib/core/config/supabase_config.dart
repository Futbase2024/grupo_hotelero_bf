import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_config.dart';

/// Configuración e inicialización de Supabase
class SupabaseConfig {
  SupabaseConfig._();

  static SupabaseClient get client => Supabase.instance.client;

  static GoTrueClient get auth => client.auth;

  /// Inicializa Supabase con la configuración del ambiente
  static Future<void> initialize() async {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
      debug: AppConfig.supabaseDebug,
      headers: await appVersionHeaders(isWeb: kIsWeb),
      authOptions: authOptions(),
    );
  }

  /// Clave con la que se guarda la sesión (SharedPreferences en móvil,
  /// `localStorage` en web).
  ///
  /// Es la que generaban las versiones <= 1.0.56: `supabase_flutter` la deriva
  /// del host de la URL (`sb-<primer trozo del host>-auth-token`). Se fija a
  /// propósito: si dependiera de la URL, pasar al proxy (`api-bfstay`), al
  /// Worker de reserva o al Supabase autoalojado cerraría la sesión de todos
  /// los usuarios al actualizar. NO cambiar.
  static const String authStorageKey = 'sb-qwepisgdqlmqfxwqkztz-auth-token';

  /// Opciones de Auth: PKCE y la sesión guardada siempre en [authStorageKey].
  @visibleForTesting
  static FlutterAuthClientOptions authOptions() {
    return FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
      localStorage: SharedPreferencesLocalStorage(persistSessionKey: authStorageKey),
    );
  }

  /// Nombre de la cabecera con la versión de la app (la registra Caddy).
  static const String appVersionHeader = 'x-app-version';

  /// Cabecera `x-app-version: 1.0.58+58 (ios|android)` en todas las peticiones.
  ///
  /// En web no se envía: una cabecera propia obliga al navegador a hacer un
  /// preflight CORS, y las edge functions solo permiten
  /// `authorization, x-client-info, apikey, content-type`. La versión de la
  /// web queda en el registro de versión.
  @visibleForTesting
  static Future<Map<String, String>?> appVersionHeaders({required bool isWeb}) async {
    if (isWeb) return null;
    try {
      final info = await PackageInfo.fromPlatform();
      final value = appVersionHeaderValue(
        version: info.version,
        buildNumber: info.buildNumber,
        platform: defaultTargetPlatform,
      );
      return value == null ? null : {appVersionHeader: value};
    } catch (e) {
      debugPrint('⚠️ [SupabaseConfig] Sin versión para $appVersionHeader: $e');
      return null;
    }
  }

  /// Valor de la cabecera de versión, o `null` si no es iOS ni Android o
  /// falta la versión.
  @visibleForTesting
  static String? appVersionHeaderValue({
    required String version,
    required String buildNumber,
    required TargetPlatform platform,
  }) {
    final platformName = switch (platform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      _ => null,
    };
    if (platformName == null || version.isEmpty) return null;
    final build = buildNumber.isEmpty ? '' : '+$buildNumber';
    return '$version$build ($platformName)';
  }

  /// Obtiene la sesión actual
  static Session? get currentSession => auth.currentSession;

  /// Obtiene el usuario actual
  static User? get currentUser => auth.currentUser;

  /// Verifica si hay un usuario autenticado
  static bool get isAuthenticated => currentUser != null;

  /// Stream de cambios de estado de autenticación
  static Stream<AuthState> get authStateChanges => auth.onAuthStateChange;
}

/// Nombres de tablas en Supabase (según schema 0001_bf_stay_init.sql)
class SupabaseTables {
  SupabaseTables._();

  // Roles y autenticación
  static const String userRoles = 'user_roles';

  // Propiedades y unidades
  static const String properties = 'properties';
  static const String units = 'units';
  static const String unitsWithFullAddress = 'units_with_full_address';
  static const String unitPhotos = 'unit_photos';

  // Reservas y huéspedes
  static const String bookings = 'bookings';
  static const String guests = 'guests';
  static const String bookingGuests = 'booking_guests';

  // Check-in
  static const String checkins = 'checkins';
  static const String guestDocuments = 'guest_documents';

  // Stay Guide
  static const String guideItems = 'guide_items';

  // House Rules
  static const String houseRules = 'house_rules';

  // Places to See (Qué ver)
  static const String places = 'places';
  static const String placeCollections = 'place_collections';

  // Chat
  static const String conversations = 'conversations';
  static const String conversationParticipants = 'conversation_participants';
  static const String messages = 'messages';

  /// Vista con el último mensaje de cada conversación (1 fila por
  /// `conversation_id`). Evita descargar el histórico completo de mensajes
  /// solo para pintar la previsualización de la lista de conversaciones.
  static const String conversationLastMessages = 'conversation_last_messages';

  // Payments
  static const String payments = 'payments';

  // Reviews
  static const String reviews = 'reviews';

  // Incidents
  static const String incidents = 'incidents';

  // Common Areas Photos
  static const String commonAreasPhotos = 'common_areas_photos';
}

/// Nombres de funciones RPC en Supabase
class SupabaseFunctions {
  SupabaseFunctions._();

  static const String getGuestAccess = 'get_guest_access';
  static const String currentRole = 'current_role';
  static const String currentPropertyId = 'current_property_id';
  static const String isAdmin = 'is_admin';
  static const String isStaff = 'is_staff';
}
