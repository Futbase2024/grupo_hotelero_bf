import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/supabase_config.dart';
import '../../domain/entities/admin_entities.dart';
import '../../domain/repositories/admin_panel_repository.dart';

/// Implementación del repositorio del panel de administración.
/// Todas las operaciones van a través de Edge Functions de Supabase.
class AdminPanelRepositoryImpl implements AdminPanelRepository {
  AdminPanelRepositoryImpl();

  SupabaseClient get _client => SupabaseConfig.client;
  String get _accessToken => SupabaseConfig.currentSession?.accessToken ?? '';

  /// Nombres de unidades y propiedades cacheados en memoria.
  ///
  /// Son catálogos diminutos (14 y 7 filas) y prácticamente estáticos, pero
  /// `listBookings` los consultaba en cada carga: al entrar al tab, al tirar
  /// para refrescar y en cada recarga disparada por Realtime. Se piden solo los
  /// ids que aún no estén cacheados.
  static final Map<String, String> _unitNamesCache = {};
  static final Map<String, String> _propertyNamesCache = {};

  /// Vacía los catálogos cacheados (tras renombrar una unidad o propiedad).
  static void clearCatalogCache() {
    _unitNamesCache.clear();
    _propertyNamesCache.clear();
  }

  Future<Map<String, dynamic>> _callAdminPanel({
    required String action,
    Map<String, dynamic>? params,
  }) async {
    final response = await _client.functions.invoke(
      'admin-panel',
      headers: {
        'Authorization': 'Bearer $_accessToken',
        'Content-Type': 'application/json',
      },
      body: {
        'action': action,
        ...?params,
      },
    );

    if (response.status != 200) {
      final data = response.data as Map<String, dynamic>?;
      throw Exception(
        data?['message'] ?? data?['error'] ?? 'Error en la operación: ${response.status}',
      );
    }

    return response.data as Map<String, dynamic>;
  }

  // ✅ OPTIMIZADO: Usar RPC para consolidar 5 queries en 1
  // Reduce tráfico de red y carga en la base de datos
  @override
  Future<DashboardSummaryEntity> getDashboardSummary({
    String? propertyId,
  }) async {
    try {
      debugPrint('📊 [getDashboardSummary] Iniciando consulta RPC...');

      // Llamar a la función RPC optimizada
      final response = await _client.rpc(
        'get_dashboard_summary',
        params: {'p_property_id': propertyId},
      );

      if (response == null) {
        throw Exception('No se recibió respuesta del dashboard');
      }

      final data = response as Map<String, dynamic>;
      debugPrint('📊 [getDashboardSummary] Datos recibidos: pending=${data['pending_checkins']}, upcoming=${data['upcoming_checkins']}');

      return DashboardSummaryEntity.fromJson(data);
    } catch (e, s) {
      debugPrint('❌ [getDashboardSummary] Error: $e');
    debugPrint('❌ [getDashboardSummary] StackTrace: $s');
      rethrow;
    }
  }

  // Consulta directa a la base de datos (sin Edge Function)
  @override
  Future<List<AdminBookingEntity>> listBookings({
    String? propertyId,
    String? statusFilter,
    DateTime? fromDate,
    DateTime? toDate,
    String? searchQuery,
    String? checkinStatusFilter,
    List<String>? bookingIds,
    int? limit,
    bool lightweight = false,
  }) async {
    try {
      debugPrint('📋 [listBookings] Iniciando consulta...');

      // Cuando se filtra por estado de check-in, el embed pasa a ser un JOIN
      // interno y el filtro se resuelve en el servidor: la consulta devuelve
      // solo las reservas con check-in en ese estado (p. ej. 2 filas en lugar
      // de las ~500 de la ventana deslizante).
      final filterByCheckinStatus =
          checkinStatusFilter != null && checkinStatusFilter != 'all';
      final checkinsEmbed = filterByCheckinStatus ? 'checkins!inner' : 'checkins';

      // Columnas disponibles en la tabla bookings:
      // id, property_id, unit_id, booking_code, last_name, checkin_date, checkout_date,
      // status, primary_guest_user_id, created_at, num_guests, staff_notes,
      // code_first_used_at, guest_first_name, guest_email, guest_phone, code_sent_at,
      // keybox_code, num_adults, num_children, children_ages
      // Consulta base sin JOINs problemáticos
      // En web, los JOINs con relaciones null lanzan aserción
      //
      // `booking_units(count)` sustituye a la consulta aparte que contaba las
      // unidades de cada reserva: PostgREST devuelve `[{"count": n}]` por fila.
      const listColumns = '''
            id,
            booking_code,
            unit_id,
            property_id,
            checkin_date,
            checkout_date,
            status,
            last_name,
            guest_first_name,
            num_guests,
            primary_guest_user_id,
            deposit_status''';

      const fullColumns = '''
$listColumns,
            booking_status,
            guest_email,
            guest_phone,
            num_adults,
            num_children,
            staff_notes,
            code_first_used_at,
            code_sent_at,
            created_at''';

      final selectColumns = '''
            ${lightweight ? listColumns : fullColumns},
            booking_units (
              count
            ),
            $checkinsEmbed (
              id,
              status
            )
          ''';

      // Una página de resultados con todos los filtros aplicados.
      //
      // PostgREST limita cada respuesta a `db-max-rows` (1000 en Supabase), así
      // que la consulta se pagina con `range`. Sin esto, en cuanto el filtro
      // encajaba con más de 1000 reservas se perdían las sobrantes: por eso los
      // check-ins recién validados dejaban de aparecer en "Validados" (ya había
      // más de 1000 y el corte se quedaba en los más antiguos).
      //
      // El orden es descendente por `checkin_date` (con `id` como desempate
      // para que la paginación sea determinista): las páginas van de lo más
      // reciente a lo más antiguo. El orden final de la lista se recalcula en
      // el estado del BLoC según la preferencia del usuario.
      Future<List<Map<String, dynamic>>> fetchPage(int from, int to) {
        var query = _client.from('bookings').select(selectColumns);

        if (filterByCheckinStatus) {
          query = query.eq('checkins.status', checkinStatusFilter);
        }

        // Aplicar filtros ANTES del order
        if (bookingIds != null) {
          query = query.inFilter('id', bookingIds);
        }
        if (propertyId != null) {
          query = query.eq('property_id', propertyId);
        }
        if (statusFilter != null && statusFilter != 'all') {
          query = query.eq('status', statusFilter);
        }
        if (fromDate != null) {
          query = query.gte('checkin_date', fromDate.toIso8601String().split('T').first);
        }
        if (toDate != null) {
          query = query.lte('checkout_date', toDate.toIso8601String().split('T').first);
        }
        if (searchQuery != null && searchQuery.isNotEmpty) {
          // Buscar por código de reserva o apellido
          query = query.or('booking_code.ilike.%$searchQuery%,last_name.ilike.%$searchQuery%');
        }

        // Aplicar orden DESPUÉS de los filtros
        return query
            .order('checkin_date', ascending: false)
            .order('id', ascending: false)
            .range(from, to);
      }

      // Se piden páginas hasta agotar los resultados: sin tope artificial, el
      // filtro aplicado decide cuántas reservas se traen. Con los filtros por
      // defecto (ventana deslizante o estado de check-in) suele bastar una o
      // dos páginas. Con `limit` se corta antes, para pintar rápido.
      const maxPageSize = 1000;
      final pageSize = limit == null ? maxPageSize : limit.clamp(1, maxPageSize);

      final response = <Map<String, dynamic>>[];
      while (true) {
        final page = await fetchPage(
          response.length,
          response.length + pageSize - 1,
        );
        response.addAll(page);
        if (page.length < pageSize) break;
        if (limit != null && response.length >= limit) break;
      }

      debugPrint('📋 [listBookings] Respuesta recibida: ${response.length} registros');

      // Cargar nombres de units y properties por separado para evitar errores de JOIN en web
      final unitIds = <String>{};
      final propertyIds = <String>{};
      // Unidades por reserva, ya resueltas por el embed `booking_units(count)`.
      final unitsCounts = <String, int>{};
      for (final row in response) {
        final bookingId = row['id'] as String;
        if (row['unit_id'] != null) unitIds.add(row['unit_id'] as String);
        if (row['property_id'] != null) propertyIds.add(row['property_id'] as String);

        final countRaw = row['booking_units'];
        if (countRaw is List && countRaw.isNotEmpty) {
          final count = (countRaw.first as Map)['count'];
          if (count is int && count > 0) unitsCounts[bookingId] = count;
        }
      }

      // Las dos consultas auxiliares que quedan son independientes entre sí: se
      // lanzan a la vez (antes eran 3 idas y vueltas encadenadas después de la
      // de reservas). Cada una absorbe su propio error para que un fallo
      // parcial no tumbe la lista.
      // Nombres de unidades y propiedades: son un puñado de filas que casi
      // nunca cambian (14 unidades y 7 propiedades), así que se cachean en
      // memoria. Antes se consultaban en CADA carga de la lista, incluida cada
      // recarga por Realtime.
      final unitNames = <String, String>{};
      final propertyNames = <String, String>{};

      Future<void> loadUnitNames() async {
        final missing = unitIds.difference(_unitNamesCache.keys.toSet());
        if (missing.isNotEmpty) {
          try {
            final unitsResponse = await _client
                .from('units')
                .select('id, name')
                .inFilter('id', missing.toList());
            for (final u in unitsResponse) {
              _unitNamesCache[u['id'] as String] = u['name'] as String? ?? '';
            }
          } catch (e) {
            debugPrint('⚠️ [listBookings] Error cargando units: $e');
          }
        }
        for (final id in unitIds) {
          unitNames[id] = _unitNamesCache[id] ?? '';
        }
      }

      Future<void> loadPropertyNames() async {
        final missing = propertyIds.difference(_propertyNamesCache.keys.toSet());
        if (missing.isNotEmpty) {
          try {
            final propertiesResponse = await _client
                .from('properties')
                .select('id, name')
                .inFilter('id', missing.toList());
            for (final p in propertiesResponse) {
              _propertyNamesCache[p['id'] as String] =
                  p['name'] as String? ?? '';
            }
          } catch (e) {
            debugPrint('⚠️ [listBookings] Error cargando properties: $e');
          }
        }
        for (final id in propertyIds) {
          propertyNames[id] = _propertyNamesCache[id] ?? '';
        }
      }

      await Future.wait([
        loadUnitNames(),
        loadPropertyNames(),
      ]);

      // Mapear respuesta a entidades
      return response.map((row) {
        // checkins puede ser un Map (relación uno-a-uno) o null
        final checkinRaw = row['checkins'];
        final checkin = checkinRaw != null && checkinRaw is Map<String, dynamic>
            ? checkinRaw
            : null;

        final unitId = row['unit_id'] as String?;
        final propertyId = row['property_id'] as String?;

        final bookingId = row['id'] as String;
        // Para booking_status, priorizar el campo 'status' (legacy) que tiene valores correctos
        // sobre 'booking_status' que puede estar desactualizado en la BD
        final statusValue = row['status'] ?? 'confirmed';
        return AdminBookingEntity.fromJson({
          'id': bookingId,
          'booking_code': row['booking_code'],
          'unit_id': unitId ?? '',
          'unit_name': unitId != null ? (unitNames[unitId] ?? '') : '',
          'property_id': propertyId ?? '',
          'property_name': propertyId != null ? (propertyNames[propertyId] ?? '') : '',
          'check_in_date': row['checkin_date'],
          'check_out_date': row['checkout_date'],
          'num_guests': row['num_guests'] ?? 1,
          'status': statusValue,
          'booking_status': statusValue, // Usar status para filtrado correcto
          'checkout_status': null, // No existe en la tabla
          'guest_email': row['guest_email'] ?? '',
          'guest_first_name': row['guest_first_name'],
          'guest_last_name': row['last_name'],
          'guest_phone': row['guest_phone'],
          'staff_notes': row['staff_notes'],
          'code_first_used_at': row['code_first_used_at'],
          'code_sent_at': row['code_sent_at'],
          'checkin_id': checkin?['id'],
          'checkin_status': checkin?['status'],
          'docs_pending': 0,
          'activated_at': null, // No existe en la tabla
          'closed_at': null, // No existe en la tabla
          'checkout_requested_at': null, // No existe en la tabla
          'checkout_validated_at': null, // No existe en la tabla
          'created_at': row['created_at'],
          'updated_at': null,
          'total_units': unitsCounts[bookingId] ?? 1,
          'primary_guest_user_id': row['primary_guest_user_id'],
        });
      }).toList();
    } catch (e, s) {
      debugPrint('❌ [listBookings] Error: $e');
      debugPrint('❌ [listBookings] StackTrace: $s');
      rethrow;
    }
  }

  // La EF no tiene get_booking individual → consulta directa a la vista
  @override
  Future<AdminBookingEntity?> getBooking(String bookingId) async {
    try {
      debugPrint('📋 [getBooking] Consultando booking: $bookingId');
      return await loadBookingConcurrently(
        fetchBooking: () => _client
            .from('admin_bookings_dashboard')
            .select()
            .eq('booking_id', bookingId)
            .maybeSingle(),
        fetchUnits: () => _fetchBookingUnits(bookingId),
      );
    } on PostgrestException catch (e) {
      debugPrint('❌ [getBooking] PostgrestException: ${e.message}');
      debugPrint('❌ [getBooking] Code: ${e.code}');
      debugPrint('❌ [getBooking] Details: ${e.details}');
      rethrow;
    } catch (e, stackTrace) {
      debugPrint('❌ [getBooking] Error: $e');
      debugPrint('❌ [getBooking] StackTrace: $stackTrace');
      rethrow;
    }
  }

  /// Carga la reserva y sus unidades **a la vez**: las unidades solo necesitan
  /// el id de la reserva, así que no hace falta esperar a la vista (una ida y
  /// vuelta menos en el arranque del huésped).
  ///
  /// Mismo resultado que en secuencia:
  /// - si la reserva no existe (o RLS la oculta) devuelve `null`;
  /// - si falla la reserva, el error se propaga;
  /// - si fallan las unidades, la reserva se devuelve sin unidades.
  @visibleForTesting
  static Future<AdminBookingEntity?> loadBookingConcurrently({
    required Future<Map<String, dynamic>?> Function() fetchBooking,
    required Future<List<Map<String, dynamic>>> Function() fetchUnits,
  }) async {
    // Se lanza antes de esperar a la reserva. Los errores se capturan aquí
    // mismo, así que nunca queda un error sin atender aunque la reserva falle.
    Future<List<Map<String, dynamic>>> loadUnits() async {
      try {
        return await fetchUnits();
      } catch (e) {
        debugPrint('⚠️ [getBooking] Error cargando unidades: $e');
        return <Map<String, dynamic>>[];
      }
    }

    final unitsFuture = loadUnits();

    final data = await fetchBooking();
    if (data == null) {
      debugPrint('📋 [getBooking] No se encontró booking');
      return null;
    }

    debugPrint('📋 [getBooking] Datos recibidos, parseando entity...');
    final unitsData = await unitsFuture;

    // Añadir las unidades al data antes de parsear
    final json = Map<String, dynamic>.of(data)
      ..['units'] = unitsData
      ..['total_units'] = unitsData.length;

    final entity = AdminBookingEntity.fromJson(json);
    debugPrint('📋 [getBooking] Entity creado: unitName=${entity.unitName}, units=${entity.units.length}');
    return entity;
  }

  /// Unidades asociadas a una reserva con sus códigos e instrucciones
  Future<List<Map<String, dynamic>>> _fetchBookingUnits(String bookingId) async {
    final bookingUnitsResponse = await _client
        .from('booking_units')
        .select('''
          id,
          unit_id,
          units (
            id,
            name,
            unit_type,
            wifi_network,
            wifi_password,
            box_code,
            access_instructions
          )
        ''')
        .eq('booking_id', bookingId);

    debugPrint('📋 [getBooking] Unidades encontradas: ${bookingUnitsResponse.length}');
    return bookingUnitsFromResponse(bookingUnitsResponse);
  }

  /// Convierte la respuesta de `booking_units` (con `units` incrustado) en la
  /// lista que espera [AdminBookingEntity.fromJson].
  @visibleForTesting
  static List<Map<String, dynamic>> bookingUnitsFromResponse(
    List<Map<String, dynamic>> bookingUnitsResponse,
  ) {
    final unitsData = <Map<String, dynamic>>[];
    for (final bu in bookingUnitsResponse) {
      // La relación 'units' puede ser null, un Map, o una lista vacía
      final rawUnits = bu['units'];
      Map<String, dynamic>? unitData;

      if (rawUnits is Map<String, dynamic>) {
        unitData = rawUnits;
      } else if (rawUnits is List && rawUnits.isNotEmpty) {
        // Si es una lista, tomar el primer elemento
        unitData = rawUnits.first as Map<String, dynamic>?;
      }

      if (unitData != null) {
        unitsData.add({
          'id': bu['id'],
          'unit_id': bu['unit_id'],
          'name': unitData['name'],
          'unit_type': unitData['unit_type'],
          'wifi_network': unitData['wifi_network'],
          'wifi_password': unitData['wifi_password'],
          'box_code': unitData['box_code'],
          'access_instructions': unitData['access_instructions'],
        });
      }
    }
    return unitsData;
  }

  // EF devuelve: { success, booking: {...}, email_sent, email_result }
  @override
  Future<CreateBookingResult> createBooking({
    required List<String> unitIds,
    required String guestFirstName,
    required String guestLastName,
    required String guestEmail,
    String? guestPhone,
    required DateTime checkInDate,
    required DateTime checkOutDate,
    required int numGuests,
    int numAdults = 1,
    int numChildren = 0,
    List<int> childrenAges = const [],
    String? staffNotes,
    String? propertyId,
  }) async {
    // num_guests se calcula automáticamente en la RPC (num_adults + num_children)
    final response = await _callAdminPanel(
      action: 'create_booking',
      params: {
        if (propertyId != null) 'property_id': propertyId,
        'unit_ids': unitIds,  // Soporte multi-unidad (1-9 habitaciones)
        'guest_first_name': guestFirstName,
        'last_name': guestLastName,           // EF usa 'last_name'
        'guest_email': guestEmail,
        if (guestPhone != null) 'guest_phone': guestPhone,
        'checkin_date': checkInDate.toIso8601String().split('T').first,
        'checkout_date': checkOutDate.toIso8601String().split('T').first,
        'num_adults': numAdults,
        'num_children': numChildren,
        'children_ages': childrenAges,
        if (staffNotes != null) 'staff_notes': staffNotes,
      },
    );

    return CreateBookingResult.fromJson(
      response['booking'] as Map<String, dynamic>,
    );
  }

  // EF devuelve: { success, new_code: "BF-XXXX-XXXX", email_sent, ... }
  @override
  Future<String> regenerateCode(String bookingId) async {
    final response = await _callAdminPanel(
      action: 'regenerate_code',
      params: {'booking_id': bookingId},
    );

    return response['new_code'] as String;
  }

  // EF devuelve aplanado: { success, recipient, provider_id, code }
  @override
  Future<ResendCodeResult> resendCode(String bookingId) async {
    final response = await _callAdminPanel(
      action: 'resend_code',
      params: {'booking_id': bookingId},
    );

    return ResendCodeResult.fromJson(response);
  }

  /// Usa la RPC `validate_checkin` (igual que el detalle del check-in) en vez
  /// de la acción homónima de `admin-panel`: esa escribía el estado a mano, sin
  /// actualizar la reserva ni el audit_log, y sin respetar la fianza pendiente.
  @override
  Future<void> validateCheckin({
    required String checkinId,
    required String bookingId,
  }) async {
    try {
      await _client.rpc(
        'validate_checkin',
        params: {'p_checkin_id': checkinId},
      );
    } catch (e, s) {
      debugPrint('❌ [validateCheckin] Error: $e');
      debugPrint('❌ [validateCheckin] StackTrace: $s');
      rethrow;
    }
  }

  /// Activa/desactiva la auto-validación del check-in de una reserva
  ///
  /// La RPC valida en el acto el check-in si ya estaba enviado y pendiente
  @override
  Future<bool> setBookingAutoValidateCheckin({
    required String bookingId,
    required bool enabled,
  }) async {
    try {
      debugPrint('⚙️ [setBookingAutoValidateCheckin] Reserva: $bookingId, activada: $enabled');

      final response = await _client.rpc(
        'set_booking_auto_validate_checkin',
        params: {
          'p_booking_id': bookingId,
          'p_enabled': enabled,
        },
      );

      final data = response as Map<String, dynamic>?;
      if (data == null || data['success'] != true) {
        final error = data?['error'] as String? ?? 'Error desconocido';
        throw Exception(error);
      }

      final validatedNow = data['validated_now'] as bool? ?? false;
      debugPrint('✅ [setBookingAutoValidateCheckin] Actualizado (validado ahora: $validatedNow)');
      return validatedNow;
    } catch (e, s) {
      debugPrint('❌ [setBookingAutoValidateCheckin] Error: $e');
      debugPrint('❌ [setBookingAutoValidateCheckin] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<void> rejectCheckin({
    required String checkinId,
    required String bookingId,
    String? reason,
  }) async {
    await _callAdminPanel(
      action: 'reject_checkin',
      params: {
        'checkin_id': checkinId,
        'booking_id': bookingId,
        if (reason != null) 'rejection_reason': reason,  // EF usa 'rejection_reason'
      },
    );
  }

  /// Cancela un check-in usando RPC
  /// A diferencia del rechazo, la cancelación NO permite corrección por el huésped
  @override
  Future<void> cancelCheckin({
    required String checkinId,
    required String bookingId,
    String? reason,
  }) async {
    try {
      debugPrint('🚫 [cancelCheckin] Cancelando check-in: $checkinId');

      final success = await _client.rpc(
        'cancel_checkin',
        params: {
          'p_checkin_id': checkinId,
          'p_reason': reason ?? 'Sin motivo especificado',
        },
      ) as bool?;

      if (success != true) {
        throw Exception('No se pudo cancelar el check-in');
      }

      debugPrint('✅ [cancelCheckin] Check-in cancelado correctamente');
    } catch (e, s) {
      debugPrint('❌ [cancelCheckin] Error: $e');
      debugPrint('❌ [cancelCheckin] StackTrace: $s');
      rethrow;
    }
  }

  /// Borra los datos del check-in de una reserva sin borrar la reserva
  @override
  Future<List<String>> deleteCheckin({
    required String bookingId,
  }) async {
    try {
      debugPrint('🗑️ [deleteCheckin] Borrando check-in de la reserva: $bookingId');

      final response = await _client.rpc(
        'delete_checkin',
        params: {'p_booking_id': bookingId},
      ) as Map<String, dynamic>?;

      if (response == null) {
        throw Exception('No se recibió respuesta del servidor');
      }

      final success = response['success'] as bool? ?? false;

      if (!success) {
        final error = response['error'] as String? ?? 'Error desconocido';
        throw Exception(error);
      }

      final storagePaths = (response['storage_paths'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [];

      debugPrint(
          '✅ [deleteCheckin] Check-in reseteado. ${storagePaths.length} archivos de storage pendientes');

      return storagePaths;
    } catch (e, s) {
      debugPrint('❌ [deleteCheckin] Error: $e');
      debugPrint('❌ [deleteCheckin] StackTrace: $s');
      rethrow;
    }
  }

  /// Valida un check-in manualmente sin datos del huésped
  /// Útil cuando el check-in se ha hecho offline o en recepción
  @override
  Future<String> manualCheckinValidate(String bookingId) async {
    try {
      debugPrint('✅ [manualCheckinValidate] Validando check-in manual para reserva: $bookingId');

      final response = await _client.rpc(
        'manual_checkin_validate',
        params: {'p_booking_id': bookingId},
      );

      if (response == null) {
        throw Exception('No se recibió respuesta del servidor');
      }

      final data = response as Map<String, dynamic>;
      final success = data['success'] as bool? ?? false;

      if (!success) {
        final error = data['error'] as String? ?? 'Error desconocido';
        throw Exception(error);
      }

      final checkinId = data['checkin_id'] as String;
      debugPrint('✅ [manualCheckinValidate] Check-in validado: $checkinId');
      return checkinId;
    } catch (e, s) {
      debugPrint('❌ [manualCheckinValidate] Error: $e');
      debugPrint('❌ [manualCheckinValidate] StackTrace: $s');
      rethrow;
    }
  }

  // ==================== FIANZA OPCIONAL ====================

  /// Llama a una RPC de fianza: todas devuelven `{success, error?, ...}`
  Future<Map<String, dynamic>> _callDepositRpc(
    String function,
    Map<String, dynamic> params,
  ) async {
    try {
      debugPrint('💶 [$function] Params: $params');
      final response = await _client.rpc(function, params: params);

      final data = response as Map<String, dynamic>?;
      if (data == null || data['success'] != true) {
        throw Exception(data?['error'] as String? ?? 'Error desconocido');
      }

      debugPrint('✅ [$function] OK: $data');
      return data;
    } catch (e, s) {
      debugPrint('❌ [$function] Error: $e');
      debugPrint('❌ [$function] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<BookingDepositEntity> getBookingDeposit(String bookingId) async {
    try {
      final data = await _client
          .from('bookings')
          .select('''
            id,
            booking_code,
            property_id,
            guest_first_name,
            last_name,
            guest_email,
            guest_phone,
            primary_guest_user_id,
            deposit_status,
            deposit_amount_cents,
            deposit_payment_link,
            deposit_sent_via,
            deposit_requested_at,
            deposit_paid_at,
            deposit_reference,
            deposit_returned_at,
            deposit_returned_cents,
            deposit_retained_cents,
            deposit_retained_reason,
            properties ( name, default_deposit_cents ),
            checkins ( status )
          ''')
          .eq('id', bookingId)
          .single();

      return BookingDepositEntity.fromJson(data);
    } catch (e, s) {
      debugPrint('❌ [getBookingDeposit] Error: $e');
      debugPrint('❌ [getBookingDeposit] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<bool> requestBookingDeposit({
    required String bookingId,
    required int amountCents,
    required String paymentLink,
    required List<String> sentVia,
  }) async {
    final data = await _callDepositRpc('request_booking_deposit', {
      'p_booking_id': bookingId,
      'p_amount_cents': amountCents,
      'p_payment_link': paymentLink,
      'p_sent_via': sentVia,
    });
    return data['resend'] as bool? ?? false;
  }

  @override
  Future<void> waiveBookingDeposit(String bookingId) async {
    await _callDepositRpc('waive_booking_deposit', {
      'p_booking_id': bookingId,
    });
  }

  @override
  Future<bool> confirmDepositAndValidate({
    required String bookingId,
    String? reference,
  }) async {
    final data = await _callDepositRpc('confirm_deposit_and_validate', {
      'p_booking_id': bookingId,
      'p_reference': reference,
    });
    return data['validated_now'] as bool? ?? false;
  }

  @override
  Future<void> registerDepositReturn({
    required String bookingId,
    required int returnedCents,
    String? retainedReason,
  }) async {
    await _callDepositRpc('register_deposit_return', {
      'p_booking_id': bookingId,
      'p_returned_cents': returnedCents,
      'p_retained_reason': retainedReason,
    });
  }

  @override
  Future<void> updatePropertyDefaultDeposit({
    required String propertyId,
    required int amountCents,
  }) async {
    try {
      await _client
          .from('properties')
          .update({'default_deposit_cents': amountCents})
          .eq('id', propertyId);
    } catch (e, s) {
      debugPrint('❌ [updatePropertyDefaultDeposit] Error: $e');
      debugPrint('❌ [updatePropertyDefaultDeposit] StackTrace: $s');
      rethrow;
    }
  }

  /// Obtiene el detalle completo de un check-in usando la función RPC
  @override
  Future<CheckinDetailEntity> getCheckinDetail(String checkinId) async {
    try {
      debugPrint('📋 [getCheckinDetail] Obteniendo detalle: $checkinId');

      final response = await _client.rpc(
        'get_checkin_details',
        params: {'p_checkin_id': checkinId},
      );

      if (response == null || (response is List && response.isEmpty)) {
        throw Exception('Check-in no encontrado');
      }

      final data = response is List ? response.first : response;
      debugPrint('📋 [getCheckinDetail] Datos recibidos');

      return CheckinDetailEntity.fromJson(data as Map<String, dynamic>);
    } catch (e, s) {
      debugPrint('❌ [getCheckinDetail] Error: $e');
      debugPrint('❌ [getCheckinDetail] StackTrace: $s');
      rethrow;
    }
  }

  /// Obtiene la URL firmada para ver un documento
  @override
  Future<String> getDocumentUrl(String storagePath) async {
    try {
      debugPrint('📄 [getDocumentUrl] Generando URL para: $storagePath');

      // Generar URL firmada válida por 1 año (31536000 segundos)
      final url = await _client.storage
          .from('guest-documents')
          .createSignedUrl(storagePath, 31536000);

      debugPrint('✅ [getDocumentUrl] URL generada');
      return url;
    } catch (e, s) {
      debugPrint('❌ [getDocumentUrl] Error: $e');
      debugPrint('❌ [getDocumentUrl] StackTrace: $s');
      rethrow;
    }
  }

  // ==================== PRIVACIDAD DE DOCUMENTOS ====================

  @override
  Future<BookingDocumentsStatusEntity> getBookingDocumentsStatus(String bookingId) async {
    try {
      final response = await _client.rpc(
        'get_booking_documents_status',
        params: {'p_booking_id': bookingId},
      );
      return BookingDocumentsStatusEntity.fromJson(response as Map<String, dynamic>);
    } catch (e, s) {
      debugPrint('❌ [getBookingDocumentsStatus] Error: $e');
      debugPrint('❌ [getBookingDocumentsStatus] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<void> setBookingDocumentsRetention({
    required String bookingId,
    required bool retain,
    String? reason,
  }) async {
    try {
      debugPrint('🛡️ [setBookingDocumentsRetention] $bookingId → retain=$retain');
      await _client.rpc(
        'set_booking_documents_retention',
        params: {
          'p_booking_id': bookingId,
          'p_retain': retain,
          'p_reason': reason,
        },
      );
    } catch (e, s) {
      debugPrint('❌ [setBookingDocumentsRetention] Error: $e');
      debugPrint('❌ [setBookingDocumentsRetention] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<int> deleteBookingDocumentsNow({
    required String bookingId,
    required List<CheckinDocumentEntity> documents,
  }) async {
    final pending = documents.where((d) => !d.isDeleted).toList();
    if (pending.isEmpty) return 0;

    try {
      debugPrint('🗑️ [deleteBookingDocumentsNow] ${pending.length} imágenes de $bookingId');

      // La retención se comprueba ANTES de tocar el bucket: el RPC también la
      // rechaza, pero para entonces los archivos ya estarían borrados.
      final status = await getBookingDocumentsStatus(bookingId);
      if (status.isRetained) {
        throw StateError('retained: los documentos de esta reserva están retenidos');
      }

      // Primero los archivos; si después falla el marcado, el cron lo
      // reintenta (borrar un archivo que ya no existe no da error).
      await _client.storage
          .from('guest-documents')
          .remove(pending.map((d) => d.storagePath).toList());

      final marked = await _client.rpc(
        'mark_booking_documents_deleted',
        params: {
          'p_booking_id': bookingId,
          'p_document_ids': pending.map((d) => d.id).toList(),
        },
      );

      return (marked as num?)?.toInt() ?? 0;
    } catch (e, s) {
      debugPrint('❌ [deleteBookingDocumentsNow] Error: $e');
      debugPrint('❌ [deleteBookingDocumentsNow] StackTrace: $s');
      rethrow;
    }
  }

  // ==================== MÉTODOS DE CHECK-OUT ====================

  /// Valida el check-out de una reserva usando RPC
  @override
  Future<void> validateCheckout({
    required String bookingId,
    String? notes,
  }) async {
    try {
      debugPrint('✅ [validateCheckout] Validando check-out: $bookingId');

      final success = await _client.rpc(
        'validate_checkout',
        params: {
          'p_booking_id': bookingId,
          if (notes != null) 'p_notes': notes,
        },
      ) as bool?;

      if (success != true) {
        throw Exception('No se pudo validar el check-out');
      }

      debugPrint('✅ [validateCheckout] Check-out validado correctamente');
    } catch (e, s) {
      debugPrint('❌ [validateCheckout] Error: $e');
      debugPrint('❌ [validateCheckout] StackTrace: $s');
      rethrow;
    }
  }

  /// Rechaza el check-out con motivo (incidencias)
  @override
  Future<void> rejectCheckout({
    required String bookingId,
    required String reason,
  }) async {
    try {
      debugPrint('🔴 [rejectCheckout] Rechazando check-out: $bookingId');

      final success = await _client.rpc(
        'reject_checkout',
        params: {
          'p_booking_id': bookingId,
          'p_reason': reason,
        },
      ) as bool?;

      if (success != true) {
        throw Exception('No se pudo rechazar el check-out');
      }

      debugPrint('✅ [rejectCheckout] Check-out rechazado correctamente');
    } catch (e, s) {
      debugPrint('❌ [rejectCheckout] Error: $e');
      debugPrint('❌ [rejectCheckout] StackTrace: $s');
      rethrow;
    }
  }

  /// Cierra una reserva manualmente
  @override
  Future<void> closeBooking({
    required String bookingId,
    String? notes,
  }) async {
    try {
      debugPrint('🔒 [closeBooking] Cerrando reserva: $bookingId');

      final success = await _client.rpc(
        'close_booking',
        params: {
          'p_booking_id': bookingId,
          if (notes != null) 'p_notes': notes,
        },
      ) as bool?;

      if (success != true) {
        throw Exception('No se pudo cerrar la reserva');
      }

      debugPrint('✅ [closeBooking] Reserva cerrada correctamente');
    } catch (e, s) {
      debugPrint('❌ [closeBooking] Error: $e');
      debugPrint('❌ [closeBooking] StackTrace: $s');
      rethrow;
    }
  }

  /// Cancela una reserva
  @override
  Future<void> cancelBooking({
    required String bookingId,
    String? reason,
  }) async {
    try {
      debugPrint('🚫 [cancelBooking] Cancelando reserva: $bookingId');

      final success = await _client.rpc(
        'cancel_booking',
        params: {
          'p_booking_id': bookingId,
          if (reason != null) 'p_reason': reason,
        },
      ) as bool?;

      if (success != true) {
        throw Exception('No se pudo cancelar la reserva');
      }

      debugPrint('✅ [cancelBooking] Reserva cancelada correctamente');
    } catch (e, s) {
      debugPrint('❌ [cancelBooking] Error: $e');
      debugPrint('❌ [cancelBooking] StackTrace: $s');
      rethrow;
    }
  }

  /// Reactiva una reserva cancelada (vuelve a estado confirmado)
  @override
  Future<void> reactivateBooking({
    required String bookingId,
  }) async {
    try {
      debugPrint('♻️ [reactivateBooking] Reactivando reserva: $bookingId');

      final success = await _client.rpc(
        'reactivate_booking',
        params: {'p_booking_id': bookingId},
      ) as bool?;

      if (success != true) {
        throw Exception('No se pudo reactivar la reserva');
      }

      debugPrint('✅ [reactivateBooking] Reserva reactivada correctamente');
    } on PostgrestException catch (e, s) {
      debugPrint('❌ [reactivateBooking] Error: ${e.message}');
      debugPrint('❌ [reactivateBooking] StackTrace: $s');
      // La RPC devuelve mensajes con prefijo (unit_conflict:, invalid_status:...)
      // que no aportan nada al admin; se muestra solo la parte legible.
      final message = e.message.contains(':')
          ? e.message.split(':').sublist(1).join(':').trim()
          : e.message;
      throw Exception(message);
    } catch (e, s) {
      debugPrint('❌ [reactivateBooking] Error: $e');
      debugPrint('❌ [reactivateBooking] StackTrace: $s');
      rethrow;
    }
  }

  /// Elimina completamente una reserva y todos sus datos relacionados
  @override
  Future<List<String>> deleteBooking({
    required String bookingId,
  }) async {
    try {
      debugPrint('🗑️ [deleteBooking] Eliminando reserva: $bookingId');

      final response = await _client.rpc(
        'delete_booking',
        params: {'p_booking_id': bookingId},
      ) as Map<String, dynamic>?;

      if (response == null) {
        throw Exception('No se recibió respuesta del servidor');
      }

      final success = response['success'] as bool? ?? false;

      if (!success) {
        final error = response['error'] as String? ?? 'Error desconocido';
        throw Exception(error);
      }

      // Obtener paths de storage a eliminar
      final storagePaths = (response['storage_paths'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [];

      debugPrint(
          '✅ [deleteBooking] Reserva eliminada. ${storagePaths.length} archivos de storage pendientes');

      return storagePaths;
    } catch (e, s) {
      debugPrint('❌ [deleteBooking] Error: $e');
      debugPrint('❌ [deleteBooking] StackTrace: $s');
      rethrow;
    }
  }

  // ==================== MÉTODOS DE UNIDADES ====================

  /// Lista unidades de una propiedad directamente desde la base de datos
  @override
  Future<List<AdminUnitEntity>> listUnits(String propertyId) async {
    try {
      debugPrint('🏠 [listUnits] Cargando unidades de propiedad: $propertyId');

      final response = await _client
          .from('units')
          .select('''
            id,
            property_id,
            name,
            unit_type,
            address_line1,
            city,
            postal_code,
            box_code,
            access_instructions,
            wifi_network,
            wifi_password,
            created_at
          ''')
          .eq('property_id', propertyId)
          .order('name');

      final units = (response as List)
          .map((e) => AdminUnitEntity.fromJson(e as Map<String, dynamic>))
          .toList();

      debugPrint('✅ [listUnits] ${units.length} unidades encontradas');
      return units;
    } catch (e, s) {
      debugPrint('❌ [listUnits] Error: $e');
      debugPrint('❌ [listUnits] StackTrace: $s');
      rethrow;
    }
  }

  // Consulta directa + RPC is_unit_available
  @override
  Future<List<UnitWithAvailability>> listUnitsWithAvailability({
    String? propertyId,
    DateTime? checkInDate,
    DateTime? checkOutDate,
  }) async {
    var query = _client.from('units').select(
      'id, property_id, name, unit_type, address_line1, city, '
      'postal_code, box_code, access_instructions, max_guests, created_at',
    );

    if (propertyId != null) query = query.eq('property_id', propertyId);

    final unitsResponse = await query;
    final units = (unitsResponse as List)
        .map((e) => AdminUnitEntity.fromJson(e as Map<String, dynamic>))
        .toList();

    if (checkInDate == null || checkOutDate == null) {
      return units
          .map((u) => UnitWithAvailability(unit: u, isAvailable: true))
          .toList();
    }

    final checkIn  = checkInDate.toIso8601String().split('T').first;
    final checkOut = checkOutDate.toIso8601String().split('T').first;

    final result = <UnitWithAvailability>[];
    for (final unit in units) {
      final available = await _client.rpc('is_unit_available', params: {
        'p_unit_id':  unit.id,
        'p_checkin':  checkIn,
        'p_checkout': checkOut,
      }) as bool? ?? true;

      String? conflictingGuestName;
      String? conflictingBookingId;
      if (!available) {
        final conflicts = await _client
            .from('bookings')
            .select('id, guest_first_name, last_name')
            .eq('unit_id', unit.id)
            .not('status', 'in', '(cancelled,checked_out)')
            .lt('checkin_date', checkOut)
            .gt('checkout_date', checkIn)
            .limit(1);

        if ((conflicts as List).isNotEmpty) {
          final b = conflicts.first;
          conflictingBookingId = b['id'] as String?;
          final first = (b['guest_first_name'] as String?) ?? '';
          final last  = (b['last_name'] as String?) ?? '';
          final name  = '$first $last'.trim();
          conflictingGuestName = name.isEmpty ? null : name;
        }
      }

      result.add(UnitWithAvailability(
        unit: unit,
        isAvailable: available,
        conflictingBookingId: conflictingBookingId,
        conflictingGuestName: conflictingGuestName,
      ));
    }

    return result;
  }

  /// Actualiza los datos de WiFi de una unidad
  @override
  Future<void> updateUnitWifi({
    required String unitId,
    required String wifiNetwork,
    required String wifiPassword,
  }) async {
    try {
      debugPrint('📶 [updateUnitWifi] Actualizando WiFi de unidad: $unitId');

      await _client
          .from('units')
          .update({
            'wifi_network': wifiNetwork,
            'wifi_password': wifiPassword,
          })
          .eq('id', unitId);

      debugPrint('✅ [updateUnitWifi] WiFi actualizado correctamente');
    } catch (e, s) {
      debugPrint('❌ [updateUnitWifi] Error: $e');
      debugPrint('❌ [updateUnitWifi] StackTrace: $s');
      rethrow;
    }
  }

  /// Actualiza el código de la caja/keybox de una unidad
  @override
  Future<void> updateUnitBoxCode({
    required String unitId,
    required String boxCode,
  }) async {
    try {
      debugPrint('📦 [updateUnitBoxCode] Actualizando código de caja de unidad: $unitId');

      await _client
          .from('units')
          .update({'box_code': boxCode})
          .eq('id', unitId);

      debugPrint('✅ [updateUnitBoxCode] Código de caja actualizado correctamente');
    } catch (e, s) {
      debugPrint('❌ [updateUnitBoxCode] Error: $e');
      debugPrint('❌ [updateUnitBoxCode] StackTrace: $s');
      rethrow;
    }
  }

  /// Actualiza el código de la puerta principal de una propiedad
  @override
  Future<void> updatePropertyMainDoorKeycode({
    required String propertyId,
    required String keycode,
  }) async {
    try {
      debugPrint('🔑 [updatePropertyMainDoorKeycode] Actualizando keycode de propiedad: $propertyId');

      await _client
          .from('properties')
          .update({'main_door_keycode': keycode})
          .eq('id', propertyId);

      debugPrint('✅ [updatePropertyMainDoorKeycode] Keycode actualizado correctamente');
    } catch (e, s) {
      debugPrint('❌ [updatePropertyMainDoorKeycode] Error: $e');
      debugPrint('❌ [updatePropertyMainDoorKeycode] StackTrace: $s');
      rethrow;
    }
  }

  /// Actualiza el código KeyBox de una reserva
  @override
  Future<void> updateBookingKeyboxCode({
    required String bookingId,
    required String keyboxCode,
  }) async {
    try {
      debugPrint('🔑 [updateBookingKeyboxCode] Actualizando KeyBox de reserva: $bookingId');

      await _client
          .from('bookings')
          .update({'keybox_code': keyboxCode})
          .eq('id', bookingId);

      debugPrint('✅ [updateBookingKeyboxCode] KeyBox actualizado correctamente');
    } catch (e, s) {
      debugPrint('❌ [updateBookingKeyboxCode] Error: $e');
      debugPrint('❌ [updateBookingKeyboxCode] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<void> updateBookingGuestPhone({
    required String bookingId,
    required String guestPhone,
  }) async {
    try {
      await _client
          .from('bookings')
          .update({'guest_phone': guestPhone})
          .eq('id', bookingId);
    } catch (e, s) {
      debugPrint('❌ [updateBookingGuestPhone] Error: $e');
      debugPrint('❌ [updateBookingGuestPhone] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<GuestContactUpdateResult> updateBookingGuestContact({
    required String bookingId,
    required String guestEmail,
    String? guestPhone,
  }) async {
    try {
      debugPrint('📇 [updateBookingGuestContact] Actualizando contacto de la reserva: $bookingId');

      final response = await _client.rpc(
        'admin_update_booking_guest_contact',
        params: {
          'p_booking_id': bookingId,
          'p_guest_email': guestEmail,
          'p_guest_phone': guestPhone,
        },
      );

      final result = GuestContactUpdateResult.fromJson(
        (response as Map).cast<String, dynamic>(),
      );

      debugPrint(
        '✅ [updateBookingGuestContact] Contacto actualizado '
        '(emailChanged: ${result.emailChanged}, accessReset: ${result.accessReset})',
      );

      return result;
    } catch (e, s) {
      debugPrint('❌ [updateBookingGuestContact] Error: $e');
      debugPrint('❌ [updateBookingGuestContact] StackTrace: $s');
      rethrow;
    }
  }

  /// Marca que el early check-in está disponible para una reserva
  @override
  Future<void> setEarlyCheckinAvailable({
    required String bookingId,
  }) async {
    try {
      debugPrint('🏨 [setEarlyCheckinAvailable] Marcando early check-in disponible para reserva: $bookingId');

      await _client
          .from('bookings')
          .update({'early_checkin_available_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', bookingId);

      debugPrint('✅ [setEarlyCheckinAvailable] Early check-in marcado correctamente');
    } catch (e, s) {
      debugPrint('❌ [setEarlyCheckinAvailable] Error: $e');
      debugPrint('❌ [setEarlyCheckinAvailable] StackTrace: $s');
      rethrow;
    }
  }

  // Obtener notificaciones directamente desde la base de datos
  @override
  Future<List<StaffNotificationEntity>> getNotifications({
    String? propertyId,
    bool? unreadOnly,
  }) async {
    try {
      debugPrint('📬 [getNotifications] Obteniendo notificaciones...');

      var query = _client
          .from('staff_notifications')
          .select('''
            id,
            property_id,
            type,
            title,
            body,
            booking_id,
            data,
            is_read,
            created_at
          ''');

      if (propertyId != null) {
        query = query.eq('property_id', propertyId);
      }

      if (unreadOnly == true) {
        query = query.eq('is_read', false);
      }

      final response = await query
          .order('created_at', ascending: false)
          .limit(100);

      final notifications = (response as List)
          .map((e) => StaffNotificationEntity.fromJson(e as Map<String, dynamic>))
          .toList();

      debugPrint('✅ [getNotifications] ${notifications.length} notificaciones encontradas');
      return notifications;
    } catch (e, s) {
      debugPrint('❌ [getNotifications] Error: $e');
      debugPrint('❌ [getNotifications] StackTrace: $s');
      rethrow;
    }
  }

  // La EF no tiene 'mark_notifications_read' → actualización directa
  @override
  Future<void> markNotificationsAsRead(List<String> notificationIds) async {
    try {
      debugPrint('📬 [markNotificationsAsRead] Marcando ${notificationIds.length} notificaciones como leídas');
      await _client
          .from('staff_notifications')
          .update({'is_read': true})
          .inFilter('id', notificationIds);
      debugPrint('✅ [markNotificationsAsRead] Notificaciones marcadas como leídas');
    } catch (e, s) {
      debugPrint('❌ [markNotificationsAsRead] Error: $e');
      debugPrint('❌ [markNotificationsAsRead] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<void> markAllNotificationsAsRead() async {
    try {
      debugPrint('📬 [markAllNotificationsAsRead] Marcando todas las notificaciones como leídas');
      await _client
          .from('staff_notifications')
          .update({'is_read': true})
          .eq('is_read', false);
      debugPrint('✅ [markAllNotificationsAsRead] Todas las notificaciones marcadas como leídas');
    } catch (e, s) {
      debugPrint('❌ [markAllNotificationsAsRead] Error: $e');
      debugPrint('❌ [markAllNotificationsAsRead] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<void> deleteNotification(String notificationId) async {
    try {
      debugPrint('🗑️ [deleteNotification] Eliminando notificación: $notificationId');
      await _client
          .from('staff_notifications')
          .delete()
          .eq('id', notificationId);
      debugPrint('✅ [deleteNotification] Notificación eliminada');
    } catch (e, s) {
      debugPrint('❌ [deleteNotification] Error: $e');
      debugPrint('❌ [deleteNotification] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<void> deleteAllNotifications() async {
    try {
      debugPrint('🗑️ [deleteAllNotifications] Eliminando todas las notificaciones');
      await _client
          .from('staff_notifications')
          .delete()
          .neq('id', '00000000-0000-0000-0000-000000000000'); // Truco para eliminar todas
      debugPrint('✅ [deleteAllNotifications] Todas las notificaciones eliminadas');
    } catch (e, s) {
      debugPrint('❌ [deleteAllNotifications] Error: $e');
      debugPrint('❌ [deleteAllNotifications] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Stream<StaffNotificationEntity> watchNotifications({
    String? propertyId,
  }) {
    return _client
        .from('staff_notifications')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .limit(50)
        .expand((list) => list)
        .where((row) => propertyId == null || row['property_id'] == propertyId)
        .map((row) => StaffNotificationEntity.fromJson(row));
  }

  // ✅ OPTIMIZADO: Filtrar por estado 'submitted' para reducir tráfico de Realtime
  // Solo escucha cambios en checkins que son relevantes para el dashboard
  @override
  Stream<Set<String>> watchCheckins({
    String? propertyId,
  }) {
    // Solo escuchar cambios en checkins con status: submitted o draft
    // Reduce drásticamente el tráfico comparado con escuchar TODOS los cambios
    final stream = _client
        .from('checkins')
        .stream(primaryKey: ['id'])
        .inFilter('status', ['submitted', 'draft']);

    // El stream reemite el snapshot completo del filtro en cada cambio, así que
    // se compara con el anterior para saber QUÉ ha cambiado:
    //   · check-in nuevo o con estado distinto → su reserva se ha modificado
    //   · check-in que desaparece del snapshot → ha salido del filtro (lo
    //     típico: acaba de validarse), y su reserva también hay que refrescarla
    //
    // Emitir los `booking_id` afectados permite al dashboard actualizar solo
    // esas filas en vez de volver a descargar la lista entera.
    final previousStatuses = <String, String>{};
    final previousBookingIds = <String, String>{};

    return stream
        .where((rows) {
          if (propertyId == null) return true;
          return rows.any((row) => row['property_id'] == propertyId);
        })
        .map((rows) {
          final changedBookingIds = <String>{};
          final currentIds = <String>{};

          for (final row in rows) {
            final checkinId = row['id'] as String;
            final bookingId = row['booking_id'] as String?;
            final status = row['status'] as String? ?? '';
            currentIds.add(checkinId);

            if (previousStatuses[checkinId] != status) {
              if (bookingId != null) changedBookingIds.add(bookingId);
            }

            previousStatuses[checkinId] = status;
            if (bookingId != null) previousBookingIds[checkinId] = bookingId;
          }

          // Check-ins que ya no cumplen el filtro
          final goneIds =
              previousStatuses.keys.toSet().difference(currentIds);
          for (final checkinId in goneIds) {
            final bookingId = previousBookingIds.remove(checkinId);
            previousStatuses.remove(checkinId);
            if (bookingId != null) changedBookingIds.add(bookingId);
          }

          return changedBookingIds;
        });
  }

  // ==================== HORA DEL SERVIDOR ====================

  /// Obtiene la hora actual del servidor (para evitar manipulación del reloj del dispositivo)
  /// Usa la función now() de PostgreSQL que retorna la hora UTC del servidor
  @override
  Future<DateTime> getServerTime() async {
    try {
      // Consulta simple para obtener la hora del servidor
      final response = await _client.rpc('get_server_time');

      if (response != null) {
        final serverTime = DateTime.parse(response as String);
        debugPrint('🕐 [getServerTime] Hora del servidor: $serverTime');
        return serverTime;
      }

      // Fallback: si la RPC no existe, usar hora local (no ideal pero evita crash)
      debugPrint('⚠️ [getServerTime] RPC no disponible, usando hora local como fallback');
      return DateTime.now().toUtc();
    } catch (e, s) {
      debugPrint('❌ [getServerTime] Error: $e');
      debugPrint('❌ [getServerTime] StackTrace: $s');
      // Fallback: usar hora local si hay error
      return DateTime.now().toUtc();
    }
  }
}