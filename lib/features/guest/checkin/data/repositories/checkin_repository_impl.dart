import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../../core/config/supabase_config.dart';
import '../../../../../core/services/crashlytics_service.dart';
import '../../../../auth/data/services/guest_session_service.dart';
import '../../domain/entities/guest_entity.dart';
import '../../domain/repositories/checkin_repository.dart';

/// Implementación del repositorio de check-in
class CheckinRepositoryImpl implements CheckinRepository {
  CheckinRepositoryImpl();

  SupabaseClient get _client => SupabaseConfig.client;
  String? get _userId => SupabaseConfig.currentSession?.user.id;

  /// Bucket de storage para documentos de huéspedes
  static const String _documentsBucket = 'guest-documents';

  /// Asegura que hay sesión y que la reserva está vinculada a ella
  /// (`primary_guest_user_id`), sin la cual las políticas RLS del check-in
  /// niegan el acceso.
  ///
  /// El huésped entra siempre con una sesión anónima y el código de reserva es
  /// la credencial: si la reserva es de otra sesión (otro móvil,
  /// reinstalación), se vuelve a canjear el código con `claim_booking_by_code`,
  /// que la pasa a esta sesión y traslada el chat y las notificaciones. Ya no
  /// se usan cuentas con el email del huésped ni una contraseña común
  /// (R10, 2026-12-20).
  Future<void> _ensurePrimaryGuestUserId(String bookingId) async {
    // 1. Sesión (anónima si no hay ninguna)
    var userId = _userId;
    if (userId == null) {
      debugPrint('🔐 [_ensurePrimaryGuestUserId] Creando sesión anónima...');
      final anonSession = await _client.auth.signInAnonymously();
      userId = anonSession.user?.id;
    }
    if (userId == null) {
      throw Exception('No se pudo crear sesión para el huésped');
    }

    // 2. ¿La reserva ya es de esta sesión? Si es de otra, RLS no deja leerla y
    //    llega null.
    final booking = await _client
        .from('bookings')
        .select('primary_guest_user_id, booking_code')
        .eq('id', bookingId)
        .maybeSingle();

    if (booking?['primary_guest_user_id'] == userId) {
      debugPrint('✅ [_ensurePrimaryGuestUserId] La reserva ya es de esta sesión');
      return;
    }

    // 3. Volver a canjear el código (el de la reserva o el guardado al entrar)
    final bookingCode = booking?['booking_code'] as String? ??
        await GuestSessionService.instance.getSavedBookingCode();
    if (bookingCode == null || bookingCode.isEmpty) {
      throw Exception('No se pudo vincular la reserva: falta el código de reserva');
    }

    debugPrint('🔑 [_ensurePrimaryGuestUserId] Canjeando el código para vincular la reserva a $userId');
    await _client.rpc(
      'claim_booking_by_code',
      params: {'p_code': bookingCode.toUpperCase().trim()},
    );
  }

  @override
  Future<CheckinBookingData> getBookingForCheckin(String bookingId) async {
    try {
      debugPrint('📋 [getBookingForCheckin] Obteniendo datos de reserva: $bookingId');

      // Consulta base sin JOINs problemáticos (en web causan aserción si son null)
      final response = await _client
          .from('bookings')
          .select('''
            id,
            booking_code,
            unit_id,
            property_id,
            checkin_date,
            checkout_date,
            num_adults,
            num_children,
            children_ages,
            guest_first_name,
            last_name,
            guest_email,
            guest_phone,
            traveller_form_enabled,
            checkins (
              id,
              status
            )
          ''')
          .eq('id', bookingId)
          .single();

      debugPrint('📋 [getBookingForCheckin] Reserva obtenida');

      // Obtener datos de unit y property por separado
      String? unitName;
      String? propertyId;
      String? propertyName;

      final unitId = response['unit_id'] as String?;
      final propId = response['property_id'] as String?;

      if (unitId != null) {
        try {
          final unitResponse = await _client
              .from('units')
              .select('name')
              .eq('id', unitId)
              .maybeSingle();
          unitName = unitResponse?['name'] as String?;
        } catch (e) {
          debugPrint('⚠️ [getBookingForCheckin] Error obteniendo unit: $e');
        }
      }

      if (propId != null) {
        try {
          final propertyResponse = await _client
              .from('properties')
              .select('id, name')
              .eq('id', propId)
              .maybeSingle();
          propertyId = propertyResponse?['id'] as String?;
          propertyName = propertyResponse?['name'] as String?;
        } catch (e) {
          debugPrint('⚠️ [getBookingForCheckin] Error obteniendo property: $e');
        }
      }

      // checkins puede ser un Map (relación uno-a-uno) o null
      final checkinRaw = response['checkins'];
      final checkin = checkinRaw != null && checkinRaw is Map<String, dynamic>
          ? checkinRaw
          : null;

      return CheckinBookingData.fromJson({
        ...response,
        'unit_name': unitName ?? '',
        'property_id': propertyId ?? propId ?? '',
        'property_name': propertyName ?? '',
        'checkin_id': checkin?['id'],
        'checkin_status': checkin?['status'],
      });
    } catch (e, s) {
      debugPrint('❌ [getBookingForCheckin] Error: $e');
      debugPrint('❌ [getBookingForCheckin] StackTrace: $s');
      await CrashlyticsService.recordError(
        e,
        s,
        reason: 'getBookingForCheckin - Error obteniendo reserva',
        information: ['bookingId: $bookingId'],
      );
      rethrow;
    }
  }

  @override
  Future<List<GuestEntity>> getBookingGuests(String bookingId) async {
    try {
      debugPrint('📋 [getBookingGuests] Obteniendo huéspedes de reserva: $bookingId');

      final response = await _client
          .from('booking_guests')
          .select('''
            is_primary,
            guests (
              id,
              full_name,
              email,
              phone,
              type,
              age,
              document_type,
              document_number,
              nationality,
              birth_date
            )
          ''')
          .eq('booking_id', bookingId);

      // Verificar qué caras del documento tiene subidas cada huésped
      final documentsResponse = await _client
          .from('guest_documents')
          .select('guest_id, doc_kind')
          .eq('booking_id', bookingId);

      final frontByGuest = <String>{};
      final backByGuest = <String>{};
      for (final doc in documentsResponse as List) {
        final guestId = doc['guest_id'] as String?;
        if (guestId == null) continue;
        // 'dni_back' es la única cara trasera; el resto ('dni_front',
        // 'passport', 'other') cuentan como cara frontal del documento.
        if (doc['doc_kind'] == 'dni_back') {
          backByGuest.add(guestId);
        } else {
          frontByGuest.add(guestId);
        }
      }

      final guests = (response as List).map((row) {
        final guestData = row['guests'] as Map<String, dynamic>;
        final guestId = guestData['id'] as String?;
        return GuestEntity.fromJson({
          ...guestData,
          'is_primary': row['is_primary'] as bool? ?? false,
          'has_document_front': guestId != null && frontByGuest.contains(guestId),
          'has_document_back': guestId != null && backByGuest.contains(guestId),
        });
      }).toList();

      debugPrint('📋 [getBookingGuests] ${guests.length} huéspedes obtenidos, ${frontByGuest.length} con anverso, ${backByGuest.length} con reverso');
      return guests;
    } catch (e, s) {
      debugPrint('❌ [getBookingGuests] Error: $e');
      debugPrint('❌ [getBookingGuests] StackTrace: $s');
      await CrashlyticsService.recordError(
        e,
        s,
        reason: 'getBookingGuests - Error obteniendo huéspedes',
        information: ['bookingId: $bookingId'],
      );
      rethrow;
    }
  }

  @override
  Future<GuestEntity> saveGuest({
    required String bookingId,
    required GuestEntity guest,
  }) async {
    try {
      debugPrint('💾 [saveGuest] Guardando huésped: ${guest.fullName}');

      // 🔑 Asegurar que el primary_guest_user_id está asignado antes de guardar
      await _ensurePrimaryGuestUserId(bookingId);

      if (guest.id != null) {
        // Actualizar huésped existente via RPC con SECURITY DEFINER
        await _client.rpc(
          'update_guest_for_booking',
          params: {
            'p_guest_id': guest.id,
            'p_booking_id': bookingId,
            'p_full_name': guest.fullName,
            'p_email': guest.email,
            'p_phone': guest.phone,
            'p_type': guest.type == GuestType.child ? 'child' : 'adult',
            'p_age': guest.age,
            'p_document_type': guest.documentType?.dbValue,
            'p_document_number': guest.documentNumber,
            'p_nationality': guest.nationality,
            'p_birth_date': guest.birthDate?.toIso8601String().split('T').first,
          },
        );

        debugPrint('💾 [saveGuest] Huésped actualizado via RPC: ${guest.id}');
        return guest;
      } else {
        // Crear nuevo huésped via RPC con SECURITY DEFINER
        final newGuestId = await _client.rpc(
          'insert_guest_for_booking',
          params: {
            'p_booking_id': bookingId,
            'p_full_name': guest.fullName,
            'p_email': guest.email,
            'p_phone': guest.phone,
            'p_type': guest.type == GuestType.child ? 'child' : 'adult',
            'p_age': guest.age,
            'p_document_type': guest.documentType?.dbValue,
            'p_document_number': guest.documentNumber,
            'p_nationality': guest.nationality,
            'p_birth_date': guest.birthDate?.toIso8601String().split('T').first,
            'p_is_primary': guest.isPrimary,
          },
        );

        debugPrint('💾 [saveGuest] Huésped creado via RPC: $newGuestId');

        return guest.copyWith(id: newGuestId as String);
      }
    } catch (e, s) {
      debugPrint('❌ [saveGuest] Error: $e');
      debugPrint('❌ [saveGuest] StackTrace: $s');
      await CrashlyticsService.recordError(
        e,
        s,
        reason: 'saveGuest - Error guardando huésped',
        information: ['bookingId: $bookingId', 'guestId: ${guest.id}'],
      );
      rethrow;
    }
  }

  @override
  Future<void> deleteGuest(String guestId) async {
    try {
      debugPrint('🗑️ [deleteGuest] Eliminando huésped: $guestId');

      // La relación se elimina en cascada por la FK
      await _client.from('guests').delete().eq('id', guestId);

      debugPrint('🗑️ [deleteGuest] Huésped eliminado');
    } catch (e, s) {
      debugPrint('❌ [deleteGuest] Error: $e');
      debugPrint('❌ [deleteGuest] StackTrace: $s');
      await CrashlyticsService.recordError(
        e,
        s,
        reason: 'deleteGuest - Error eliminando huésped',
        information: ['guestId: $guestId'],
      );
      rethrow;
    }
  }

  @override
  Future<String> uploadDocument({
    required String bookingId,
    required String guestId,
    required String docKind,
    required List<int> bytes,
    required String mimeType,
  }) async {
    try {
      debugPrint('📤 [uploadDocument] Subiendo documento: $docKind para huésped $guestId');

      // 🔑 Asegurar que el primary_guest_user_id está asignado y autenticado
      // Esto es CRÍTICO para que las políticas RLS del storage funcionen
      await _ensurePrimaryGuestUserId(bookingId);

      // Verificar que tenemos un usuario autenticado
      final currentUserId = _userId;
      debugPrint('📤 [uploadDocument] Usuario autenticado: $currentUserId');

      if (currentUserId == null) {
        throw Exception('No hay usuario autenticado para subir documentos');
      }

      // Generar nombre de archivo único
      // Estructura: guests/{booking_id}/{guest_id}/{doc_kind}/{fileName}
      // Esto coincide con las políticas RLS del bucket guest-documents
      final extension = mimeType.split('/').last;
      final fileName = '${DateTime.now().millisecondsSinceEpoch}.$extension';
      final storagePath = 'guests/$bookingId/$guestId/$docKind/$fileName';

      debugPrint('📤 [uploadDocument] Ruta de storage: $storagePath');

      // Subir al bucket
      await _client.storage
          .from(_documentsBucket)
          .uploadBinary(storagePath, Uint8List.fromList(bytes));

      // Guardar metadatos en la base de datos. Si el insert falla, se revierte
      // la subida para no dejar el archivo huérfano en el bucket.
      try {
        await _client.from('guest_documents').insert({
          'booking_id': bookingId,
          'guest_id': guestId,
          'doc_kind': docKind,
          'storage_path': storagePath,
          'mime_type': mimeType,
          'uploaded_by': _userId,
        });
      } catch (e) {
        debugPrint('⚠️ [uploadDocument] Insert falló, revirtiendo subida: $e');
        try {
          await _client.storage.from(_documentsBucket).remove([storagePath]);
        } catch (removeError) {
          debugPrint('⚠️ [uploadDocument] No se pudo revertir $storagePath: $removeError');
        }
        rethrow;
      }

      // Eliminar documentos previos del mismo tipo para evitar duplicados.
      // Se hace DESPUÉS de subir el nuevo: si algo falla antes de este punto,
      // el huésped conserva el documento anterior en lugar de quedarse sin nada.
      await deleteGuestDocuments(
        bookingId: bookingId,
        guestId: guestId,
        docKind: docKind,
        exceptStoragePath: storagePath,
      );

      debugPrint('📤 [uploadDocument] Documento subido: $storagePath');
      return storagePath;
    } catch (e, s) {
      debugPrint('❌ [uploadDocument] Error: $e');
      debugPrint('❌ [uploadDocument] StackTrace: $s');
      await CrashlyticsService.recordError(
        e,
        s,
        reason: 'uploadDocument - Error subiendo documento',
        information: ['bookingId: $bookingId', 'guestId: $guestId', 'docKind: $docKind'],
      );
      rethrow;
    }
  }

  @override
  Future<void> deleteGuestDocuments({
    required String bookingId,
    required String guestId,
    required String docKind,
    String? exceptStoragePath,
  }) async {
    try {
      debugPrint('🗑️ [deleteGuestDocuments] Buscando documentos previos: $docKind para huésped $guestId');

      // Buscar documentos existentes
      final existing = await _client
          .from('guest_documents')
          .select('id, storage_path')
          .eq('booking_id', bookingId)
          .eq('guest_id', guestId)
          .eq('doc_kind', docKind);

      // Excluir el documento recién subido, si se indica
      final previous = (existing as List)
          .where((doc) => doc['storage_path'] != exceptStoragePath)
          .toList();

      if (previous.isEmpty) {
        debugPrint('🗑️ [deleteGuestDocuments] No hay documentos previos');
        return;
      }

      debugPrint('🗑️ [deleteGuestDocuments] Encontrados ${previous.length} documentos previos');

      await _removeDocuments(previous, logTag: 'deleteGuestDocuments');
    } catch (e) {
      debugPrint('⚠️ [deleteGuestDocuments] Error: $e');
      // No relanzar — la subida del nuevo documento debe poder continuar
      // Si falla la limpieza, el nuevo documento se sube igualmente
    }
  }

  @override
  Future<void> deleteObsoleteDocuments({
    required String bookingId,
    required String guestId,
    required List<String> keepDocKinds,
  }) async {
    try {
      final existing = await _client
          .from('guest_documents')
          .select('id, storage_path, doc_kind')
          .eq('booking_id', bookingId)
          .eq('guest_id', guestId);

      // Caras que ya no encajan con el tipo de documento actual: por ejemplo
      // el anverso y el reverso de un DNI cuando el huésped pasa a pasaporte.
      final obsolete = (existing as List)
          .where((doc) => !keepDocKinds.contains(doc['doc_kind']))
          .toList();

      if (obsolete.isEmpty) {
        debugPrint('🗑️ [deleteObsoleteDocuments] No hay documentos obsoletos');
        return;
      }

      debugPrint('🗑️ [deleteObsoleteDocuments] Encontrados ${obsolete.length} documentos obsoletos');

      await _removeDocuments(obsolete, logTag: 'deleteObsoleteDocuments');
    } catch (e) {
      debugPrint('⚠️ [deleteObsoleteDocuments] Error: $e');
      // No relanzar — dejar documentos de más no debe impedir el check-in
    }
  }

  /// Borra las filas indicadas de `guest_documents` y sus archivos del bucket.
  ///
  /// Primero la fila y después el archivo: si RLS impide borrar la fila, el
  /// archivo se conserva y no queda un registro apuntando a un archivo
  /// inexistente (documento roto en el panel de admin).
  Future<void> _removeDocuments(
    List<dynamic> documents, {
    required String logTag,
  }) async {
    final docIds = documents.map((doc) => doc['id'] as String).toList();
    final deleted = await _client
        .from('guest_documents')
        .delete()
        .inFilter('id', docIds)
        .select('id, storage_path');

    if (deleted.length != docIds.length) {
      debugPrint(
        '⚠️ [$logTag] Se esperaban ${docIds.length} filas borradas '
        'y se borraron ${deleted.length} — revisa las políticas RLS de guest_documents',
      );
    }

    // Eliminar del storage solo los archivos cuya fila sí se ha borrado
    for (final doc in deleted) {
      final path = doc['storage_path'] as String;
      try {
        await _client.storage.from(_documentsBucket).remove([path]);
        debugPrint('🗑️ [$logTag] Archivo eliminado del storage: $path');
      } catch (e) {
        debugPrint('⚠️ [$logTag] Error eliminando archivo del storage: $e');
      }
    }

    debugPrint('🗑️ [$logTag] ${deleted.length} registros eliminados de BD');
  }

  @override
  Future<String> getDocumentUrl(String storagePath) async {
    try {
      // Generar URL firmada válida por 1 año (31536000 segundos)
      final url = await _client.storage
          .from(_documentsBucket)
          .createSignedUrl(storagePath, 31536000);

      return url;
    } catch (e, s) {
      debugPrint('❌ [getDocumentUrl] Error: $e');
      debugPrint('❌ [getDocumentUrl] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<void> submitCheckin({
    required String bookingId,
    required String signatureSvg,
  }) async {
    try {
      debugPrint('✅ [submitCheckin] Enviando check-in para reserva: $bookingId');

      // Usar función RPC con SECURITY DEFINER
      await _client.rpc(
        'submit_guest_checkin',
        params: {
          'p_booking_id': bookingId,
          'p_signature_svg': signatureSvg,
        },
      );

      debugPrint('✅ [submitCheckin] Check-in enviado correctamente via RPC');
    } catch (e, s) {
      debugPrint('❌ [submitCheckin] Error: $e');
      debugPrint('❌ [submitCheckin] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<CheckinStatus> getCheckinStatus(String bookingId) async {
    try {
      final response = await _client
          .from('checkins')
          .select('status')
          .eq('booking_id', bookingId)
          .maybeSingle();

      if (response == null) return CheckinStatus.none;

      return CheckinStatusExtension.fromDbValue(response['status'] as String?);
    } catch (e, s) {
      debugPrint('❌ [getCheckinStatus] Error: $e');
      debugPrint('❌ [getCheckinStatus] StackTrace: $s');
      rethrow;
    }
  }

  @override
  Future<GuestEntity?> findGuestByEmail(String email) async {
    try {
      if (email.isEmpty) return null;

      debugPrint('🔍 [findGuestByEmail] Buscando huésped por email: $email');

      // Buscar el huésped más reciente con ese email que tenga documento
      // Usar ilike para búsqueda case-insensitive
      final response = await _client
          .from('guests')
          .select()
          .ilike('email', email.trim())
          .not('document_number', 'is', null)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (response == null) {
        debugPrint('🔍 [findGuestByEmail] No se encontró huésped con documento');
        return null;
      }

      debugPrint('✅ [findGuestByEmail] Huésped encontrado con documento: ${response['document_number']}');
      return GuestEntity.fromJson(response);
    } catch (e, s) {
      debugPrint('❌ [findGuestByEmail] Error: $e');
      debugPrint('❌ [findGuestByEmail] StackTrace: $s');
      return null; // No lanzar error, simplemente retornar null
    }
  }

  @override
  Future<ProfileData?> getProfileByEmail(String email) async {
    try {
      if (email.isEmpty) return null;

      debugPrint('🔍 [getProfileByEmail] Buscando perfil por email: $email');

      // Usar la función RPC para buscar perfil
      final response = await _client.rpc(
        'get_profile_by_email',
        params: {'p_email': email.trim()},
      );

      if (response == null || (response is List && response.isEmpty)) {
        debugPrint('🔍 [getProfileByEmail] No se encontró perfil');
        return null;
      }

      final profileData = response is List ? response.first : response;
      debugPrint('✅ [getProfileByEmail] Perfil encontrado: ${profileData['document_number']}');
      return ProfileData.fromJson(profileData);
    } catch (e, s) {
      debugPrint('❌ [getProfileByEmail] Error: $e');
      debugPrint('❌ [getProfileByEmail] StackTrace: $s');
      return null;
    }
  }

  @override
  Future<void> saveProfile(ProfileData profile) async {
    try {
      debugPrint('💾 [saveProfile] Guardando perfil: ${profile.email}');

      await _client.rpc(
        'upsert_profile',
        params: {
          'p_email': profile.email.trim(),
          'p_user_id': profile.userId,
          'p_full_name': profile.fullName,
          'p_phone': profile.phone,
          'p_document_type': profile.documentType,
          'p_document_number': profile.documentNumber,
          'p_nationality': profile.nationality,
          'p_birth_date': profile.birthDate?.toIso8601String().split('T').first,
        },
      );

      debugPrint('✅ [saveProfile] Perfil guardado correctamente');
    } catch (e, s) {
      debugPrint('❌ [saveProfile] Error: $e');
      debugPrint('❌ [saveProfile] StackTrace: $s');
      // No relanzar, es un guardado secundario
    }
  }

  @override
  Stream<CheckinStatus> watchCheckinStatus(String bookingId) {
    debugPrint('👁️ [watchCheckinStatus] Suscribiendo a cambios en check-in: $bookingId');

    return _client
        .from('checkins')
        .stream(primaryKey: ['id'])
        .eq('booking_id', bookingId)
        .map((data) {
          if (data.isEmpty) {
            debugPrint('👁️ [watchCheckinStatus] No hay datos');
            return CheckinStatus.none;
          }

          // Obtener el status del primer registro
          final record = data.first;
          final status = record['status'] as String?;
          debugPrint('👁️ [watchCheckinStatus] Nuevo estado: $status');
          return CheckinStatusExtension.fromDbValue(status);
        })
        .handleError((error) {
          debugPrint('❌ [watchCheckinStatus] Error en stream: $error');
        });
  }
}
