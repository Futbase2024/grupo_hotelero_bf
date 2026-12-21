import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/services/notification_service.dart';
import '../../domain/entities/guest_entity.dart';
import '../../domain/repositories/checkin_repository.dart';
import 'checkin_event.dart';
import 'checkin_state.dart';

/// BLoC para gestionar el flujo de check-in
class CheckinBloc extends Bloc<CheckinEvent, CheckinState> {
  CheckinBloc({
    required CheckinRepository repository,
  })  : _repository = repository,
        super(const CheckinInitial()) {
    on<CheckinStarted>(_onStarted);
    on<CheckinStepChanged>(_onStepChanged);
    on<CheckinGuestAdded>(_onGuestAdded);
    on<CheckinGuestUpdated>(_onGuestUpdated);
    on<CheckinGuestRemoved>(_onGuestRemoved);
    on<CheckinGuestSaved>(_onGuestSaved);
    on<CheckinDocumentUploaded>(_onDocumentUploaded);
    on<CheckinGuestDocumentUpdated>(_onGuestDocumentUpdated);
    on<CheckinSignatureSaved>(_onSignatureSaved);
    on<CheckinSubmitted>(_onSubmitted);
    on<CheckinRetry>(_onRetry);
    on<CheckinRefreshRequested>(_onRefreshRequested);
    on<CheckinStatusCheckRequested>(_onStatusCheckRequested);
  }

  final CheckinRepository _repository;

  /// Suscripción realtime al estado del check-in en Supabase.
  /// Permite refrescar la vista del huésped al instante cuando el admin
  /// valida o rechaza el check-in, sin necesidad de pull-to-refresh.
  StreamSubscription<CheckinStatus>? _statusSubscription;

  /// Se suscribe a los cambios de estado del check-in vía Realtime.
  /// Ante cualquier cambio, despacha [CheckinStatusCheckRequested] para que
  /// el BLoC recargue y reaccione (validado / rechazado).
  void _subscribeToStatus(String bookingId) {
    _statusSubscription?.cancel();
    _statusSubscription =
        _repository.watchCheckinStatus(bookingId).listen((_) {
      if (!isClosed) {
        add(CheckinStatusCheckRequested(bookingId));
      }
    });
  }

  Future<void> _onStarted(
    CheckinStarted event,
    Emitter<CheckinState> emit,
  ) async {
    emit(const CheckinLoading());

    // Escuchar cambios de estado en tiempo real (validación/rechazo del admin)
    _subscribeToStatus(event.bookingId);

    try {
      // Cargar datos de la reserva
      final bookingData = await _repository.getBookingForCheckin(event.bookingId);

      // Verificar si el check-in ya está completado
      final checkinStatus = await _repository.getCheckinStatus(event.bookingId);
      if (checkinStatus == CheckinStatus.submitted ||
          checkinStatus == CheckinStatus.validated) {
        debugPrint('✅ [CheckinBloc] Check-in ya completado con estado: $checkinStatus');
        // Cargar huéspedes existentes para mostrarlos
        final existingGuests = await _repository.getBookingGuests(event.bookingId);
        emit(CheckinAlreadyCompleted(
          bookingData: bookingData,
          guests: existingGuests,
          checkinStatus: checkinStatus,
        ));
        return;
      }

      // Cargar huéspedes existentes (si hay check-in guardado)
      final existingGuests = await _repository.getBookingGuests(event.bookingId);

      // Si ya hay huéspedes guardados, usarlos — pero completar los que falten
      if (existingGuests.isNotEmpty) {
        final mergedGuests = _mergeGuestsWithBooking(
          existing: existingGuests,
          bookingData: bookingData,
        );
        emit(CheckinLoaded(
          bookingData: bookingData,
          guests: mergedGuests,
          currentStep: 0,
          completedSteps: {},
        ));
        return;
      }

      // Si no, crear la lista de huéspedes inicial
      final guests = <GuestEntity>[];

      // 1. Buscar datos previos del huésped (primero en profiles, luego en guests)
      DocumentType? docType;
      String? docNumber;
      String? nationality;
      DateTime? birthDate;

      if (bookingData.guestEmail.isNotEmpty) {
        debugPrint('🔍 [CheckinBloc] Buscando datos previos con email: ${bookingData.guestEmail}');

        // Buscar primero en profiles (más rápido y persistente)
        final profile = await _repository.getProfileByEmail(bookingData.guestEmail);
        if (profile != null && profile.hasDocument) {
          debugPrint('✅ [CheckinBloc] Perfil encontrado - DNI: ${profile.documentNumber}');
          docType = _parseDocumentType(profile.documentType);
          docNumber = profile.documentNumber;
          nationality = profile.nationality;
          birthDate = profile.birthDate;
        } else {
          // Si no hay profile, buscar en guests (reservas anteriores)
          debugPrint('🔍 [CheckinBloc] Buscando en huéspedes previos...');
          final existingGuestData = await _repository.findGuestByEmail(bookingData.guestEmail);
          if (existingGuestData != null) {
            debugPrint('✅ [CheckinBloc] Huésped previo encontrado - DNI: ${existingGuestData.documentNumber}');
            docType = existingGuestData.documentType;
            docNumber = existingGuestData.documentNumber;
            nationality = existingGuestData.nationality;
            birthDate = existingGuestData.birthDate;
          } else {
            debugPrint('⚠️ [CheckinBloc] No se encontraron datos previos');
          }
        }
      } else {
        debugPrint('⚠️ [CheckinBloc] Email vacío, no se puede buscar datos previos');
      }

      // 2. Añadir el titular como primer huésped
      // Si tiene datos previos, usar el documento guardado
      guests.add(GuestEntity(
        fullName: '${bookingData.guestFirstName} ${bookingData.guestLastName}'.trim(),
        email: bookingData.guestEmail,
        phone: bookingData.guestPhone,
        type: GuestType.adult,
        isPrimary: true,
        // Pre-poblar datos del documento si existen
        documentType: docType,
        documentNumber: docNumber,
        nationality: nationality,
        birthDate: birthDate,
      ));

      // 3. Añadir placeholders para adultos adicionales
      for (var i = 1; i < bookingData.numAdults; i++) {
        guests.add(GuestEntity(
          fullName: '',
          type: GuestType.adult,
          isPrimary: false,
        ));
      }

      // 4. Añadir placeholders para niños según sus edades
      for (var i = 0; i < bookingData.childrenAges.length; i++) {
        final age = bookingData.childrenAges[i];
        final isUnder14 = age < 14;

        guests.add(GuestEntity(
          fullName: isUnder14 ? 'Niño ${i + 1} ($age años)' : '',
          type: GuestType.child,
          age: age,
          isPrimary: false,
          isReadOnly: isUnder14, // Niños < 14 son readonly
        ));
      }

      emit(CheckinLoaded(
        bookingData: bookingData,
        guests: guests,
        currentStep: 0,
        completedSteps: {},
      ));
    } catch (e) {
      emit(CheckinError(e.toString()));
    }
  }

  void _onStepChanged(
    CheckinStepChanged event,
    Emitter<CheckinState> emit,
  ) {
    final currentState = state;
    if (currentState is CheckinLoaded) {
      emit(currentState.copyWith(currentStep: event.step));
    }
  }

  void _onGuestAdded(
    CheckinGuestAdded event,
    Emitter<CheckinState> emit,
  ) {
    final currentState = state;
    if (currentState is CheckinLoaded) {
      final newGuests = [...currentState.guests, event.guest];
      emit(currentState.copyWith(guests: newGuests));
    }
  }

  void _onGuestUpdated(
    CheckinGuestUpdated event,
    Emitter<CheckinState> emit,
  ) {
    final currentState = state;
    if (currentState is CheckinLoaded) {
      final newGuests = List<GuestEntity>.from(currentState.guests);
      if (event.index >= 0 && event.index < newGuests.length) {
        newGuests[event.index] = event.guest;
        emit(currentState.copyWith(guests: newGuests));
      }
    }
  }

  void _onGuestRemoved(
    CheckinGuestRemoved event,
    Emitter<CheckinState> emit,
  ) {
    final currentState = state;
    if (currentState is CheckinLoaded) {
      final newGuests = List<GuestEntity>.from(currentState.guests);
      if (event.index >= 0 && event.index < newGuests.length) {
        // No se puede eliminar el titular
        if (!newGuests[event.index].isPrimary) {
          newGuests.removeAt(event.index);
          emit(currentState.copyWith(guests: newGuests));
        }
      }
    }
  }

  Future<void> _onGuestSaved(
    CheckinGuestSaved event,
    Emitter<CheckinState> emit,
  ) async {
    final currentState = state;
    if (currentState is CheckinLoaded) {
      try {
        // Guardar en la base de datos
        final savedGuest = await _repository.saveGuest(
          bookingId: currentState.bookingData.bookingId,
          guest: event.guest,
        );

        // Actualizar la lista local
        final newGuests = List<GuestEntity>.from(currentState.guests);
        if (event.index >= 0 && event.index < newGuests.length) {
          newGuests[event.index] = savedGuest;
        }

        emit(currentState.copyWith(guests: newGuests));
      } catch (e) {
        emit(CheckinError('Error al guardar huésped: $e'));
      }
    }
  }

  Future<void> _onDocumentUploaded(
    CheckinDocumentUploaded event,
    Emitter<CheckinState> emit,
  ) async {
    final currentState = state;
    if (currentState is CheckinLoaded) {
      try {
        final guest = currentState.guests[event.guestIndex];

        // Subir documento
        await _repository.uploadDocument(
          bookingId: currentState.bookingData.bookingId,
          guestId: guest.id ?? '',
          docKind: event.docKind,
          bytes: event.bytes,
          mimeType: event.mimeType,
        );

        // Aquí podrías actualizar el estado del documento en el huésped
        // Por ahora solo confirmamos la subida
      } catch (e) {
        emit(CheckinError('Error al subir documento: $e'));
      }
    }
  }

  /// Actualiza el documento del huésped (tipo, número e imagen)
  Future<void> _onGuestDocumentUpdated(
    CheckinGuestDocumentUpdated event,
    Emitter<CheckinState> emit,
  ) async {
    final currentState = state;
    if (currentState is CheckinLoaded) {
      try {
        var guest = currentState.guests[event.guestIndex];

        // Actualizar el huésped con los datos del documento primero
        guest = guest.copyWith(
          documentType: event.documentType,
          documentNumber: event.documentNumber,
        );

        // Si el huésped no tiene ID, guardarlo primero para obtener uno
        if (guest.id == null) {
          debugPrint('💾 [CheckinBloc] Guardando huésped antes de subir documento...');
          guest = await _repository.saveGuest(
            bookingId: currentState.bookingData.bookingId,
            guest: guest,
          );
          debugPrint('✅ [CheckinBloc] Huésped guardado con ID: ${guest.id}');
        }

        // Subir cada cara con su doc_kind correspondiente. Se suben de forma
        // independiente: si falla una, la otra ya subida se conserva.
        var hasFront = guest.hasDocumentFront;
        var hasBack = guest.hasDocumentBack;

        if (guest.id == null) {
          debugPrint('⚠️ [CheckinBloc] No se puede subir documento: el huésped no tiene ID');
        } else {
          if (event.frontBytes != null) {
            debugPrint('📤 [CheckinBloc] Subiendo anverso al storage...');
            await _repository.uploadDocument(
              bookingId: currentState.bookingData.bookingId,
              guestId: guest.id!,
              docKind: event.documentType.frontDocKind,
              bytes: event.frontBytes!,
              mimeType: 'image/jpeg',
            );
            hasFront = true;
            debugPrint('✅ [CheckinBloc] Anverso subido correctamente');
          }

          final backDocKind = event.documentType.backDocKind;
          if (event.backBytes != null && backDocKind != null) {
            debugPrint('📤 [CheckinBloc] Subiendo reverso al storage...');
            await _repository.uploadDocument(
              bookingId: currentState.bookingData.bookingId,
              guestId: guest.id!,
              docKind: backDocKind,
              bytes: event.backBytes!,
              mimeType: 'image/jpeg',
            );
            hasBack = true;
            debugPrint('✅ [CheckinBloc] Reverso subido correctamente');
          }

          // Si el huésped ha cambiado de tipo de documento, retirar las caras
          // que ya no le corresponden (p. ej. el reverso del DNI al pasar a
          // pasaporte) para que el admin no vea fotos de más.
          //
          // Sólo se limpia cuando acaba de subir la cara frontal del tipo
          // nuevo: así nunca se le borra la única foto que tenía.
          if (event.frontBytes != null) {
            await _repository.deleteObsoleteDocuments(
              bookingId: currentState.bookingData.bookingId,
              guestId: guest.id!,
              keepDocKinds: [
                event.documentType.frontDocKind,
                if (backDocKind != null) backDocKind,
              ],
            );

            // Un pasaporte no tiene reverso: si lo había, se acaba de retirar
            if (backDocKind == null) hasBack = false;
          }
        }

        // Actualizar el huésped con el estado de cada cara
        guest = guest.copyWith(
          hasDocumentFront: hasFront,
          hasDocumentBack: hasBack,
        );

        // Actualizar la lista de huéspedes
        final newGuests = List<GuestEntity>.from(currentState.guests);
        newGuests[event.guestIndex] = guest;

        emit(currentState.copyWith(guests: newGuests));
      } catch (e, s) {
        debugPrint('❌ [CheckinBloc] Error al actualizar documento: $e');
        debugPrint('❌ [CheckinBloc] StackTrace: $s');
        // Emitir error sin perder el estado cargado: el usuario sigue en el mismo paso
        emit(CheckinDocumentUploadError(
          bookingData: currentState.bookingData,
          guests: currentState.guests,
          currentStep: currentState.currentStep,
          completedSteps: currentState.completedSteps,
          signatureSvg: currentState.signatureSvg,
          errorMessage: 'Error al subir documento. Inténtalo de nuevo.',
        ));
      }
    }
  }

  void _onSignatureSaved(
    CheckinSignatureSaved event,
    Emitter<CheckinState> emit,
  ) {
    final currentState = state;
    if (currentState is CheckinLoaded) {
      emit(currentState.copyWith(signatureSvg: event.signatureSvg));
    }
  }

  Future<void> _onSubmitted(
    CheckinSubmitted event,
    Emitter<CheckinState> emit,
  ) async {
    final currentState = state;
    if (currentState is CheckinLoaded) {
      // Validar firma
      if (currentState.signatureSvg == null) {
        emit(const CheckinError('Falta la firma del titular'));
        return;
      }

      // Validar que todos los huéspedes que necesitan documento tengan foto
      for (var i = 0; i < currentState.guests.length; i++) {
        final guest = currentState.guests[i];
        if (guest.needsDocument && !guest.isReadOnly) {
          if (guest.documentNumber == null || guest.documentNumber!.isEmpty) {
            emit(CheckinError('Falta el documento de ${guest.fullName.isEmpty ? "huésped ${i + 1}" : guest.fullName}'));
            return;
          }
          final guestLabel = guest.fullName.isEmpty ? 'huésped ${i + 1}' : guest.fullName;
          if (!guest.hasDocumentFront) {
            emit(CheckinError('Falta la foto del documento de $guestLabel'));
            return;
          }
          if ((guest.documentType?.requiresBackSide ?? true) && !guest.hasDocumentBack) {
            emit(CheckinError('Falta la foto del reverso del documento de $guestLabel'));
            return;
          }
        }
      }

      emit(const CheckinSubmitting());

      try {
        // Guardar todos los huéspedes primero
        for (var i = 0; i < currentState.guests.length; i++) {
          final guest = currentState.guests[i];
          if (!guest.isReadOnly) {
            await _repository.saveGuest(
              bookingId: currentState.bookingData.bookingId,
              guest: guest,
            );
          }
        }

        // Guardar el perfil del titular para futuras reservas
        final primaryGuest = currentState.guests.firstWhere(
          (g) => g.isPrimary,
          orElse: () => currentState.guests.first,
        );
        if (primaryGuest.email != null && primaryGuest.email!.isNotEmpty && primaryGuest.documentNumber != null) {
          debugPrint('💾 [CheckinBloc] Guardando perfil del titular...');
          await _repository.saveProfile(ProfileData(
            email: primaryGuest.email!,
            fullName: primaryGuest.fullName,
            phone: primaryGuest.phone,
            documentType: primaryGuest.documentType?.dbValue,
            documentNumber: primaryGuest.documentNumber,
            nationality: primaryGuest.nationality,
            birthDate: primaryGuest.birthDate,
          ));
        }

        // Enviar el check-in
        await _repository.submitCheckin(
          bookingId: currentState.bookingData.bookingId,
          signatureSvg: currentState.signatureSvg!,
        );

        // El aviso al admin (in-app + push, "pendiente" o "validado
        // automáticamente") lo genera el servidor con el trigger
        // trg_checkin_submitted_notify_admins.
        if (currentState.bookingData.propertyId.isNotEmpty) {
          // Enviar email de notificación de check-in completado
          debugPrint('📧 [CheckinBloc] Enviando email de notificación...');
          await NotificationService().sendCheckinCompletedEmail(
            bookingId: currentState.bookingData.bookingId,
            guestName: currentState.bookingData.guestFullName,
            propertyName: currentState.bookingData.propertyName,
            bookingCode: currentState.bookingData.bookingCode,
            checkInDate: currentState.bookingData.checkInDate,
            checkOutDate: currentState.bookingData.checkOutDate,
          );
          debugPrint('✅ [CheckinBloc] Email de notificación enviado');
        }

        emit(const CheckinSuccess());
      } catch (e) {
        // El servidor rechaza el envío si faltan documentos (submit_guest_checkin).
        if (e.toString().contains('missing_guest_documents')) {
          emit(const CheckinError(
            'Faltan documentos de algún huésped. Desliza hacia abajo para '
            'recargar y sube los que falten.',
          ));
          return;
        }
        emit(CheckinError('Error al enviar check-in: $e'));
      }
    }
  }

  void _onRetry(
    CheckinRetry event,
    Emitter<CheckinState> emit,
  ) {
    // Volver al estado anterior si hay error
    if (state is CheckinError) {
      emit(const CheckinInitial());
    }
  }

  /// Combina los huéspedes guardados en DB con los esperados según la reserva.
  /// Si hay menos huéspedes guardados que los que indica la reserva, añade
  /// placeholders para los que faltan (sin perder los datos ya guardados).
  List<GuestEntity> _mergeGuestsWithBooking({
    required List<GuestEntity> existing,
    required CheckinBookingData bookingData,
  }) {
    final expectedTotal = bookingData.numAdults + bookingData.numChildren;

    // Si ya tenemos todos los huéspedes, no hay nada que completar
    if (existing.length >= expectedTotal) {
      debugPrint('✅ [_mergeGuests] ${existing.length} huéspedes guardados, coincide con $expectedTotal esperados');
      return existing;
    }

    debugPrint('⚠️ [_mergeGuests] ${existing.length} huéspedes guardados, esperados $expectedTotal — completando placeholders');

    final merged = List<GuestEntity>.from(existing);

    // Contar cuántos adultos y niños ya tenemos
    final savedAdults = existing.where((g) => g.type == GuestType.adult).length;
    final savedChildren = existing.where((g) => g.type == GuestType.child).length;

    // Añadir adultos que faltan
    for (var i = savedAdults; i < bookingData.numAdults; i++) {
      merged.add(GuestEntity(
        fullName: '',
        type: GuestType.adult,
        isPrimary: false,
      ));
    }

    // Añadir niños que faltan, usando las edades de la reserva
    for (var i = savedChildren; i < bookingData.childrenAges.length; i++) {
      final age = bookingData.childrenAges[i];
      final isUnder14 = age < 14;
      merged.add(GuestEntity(
        fullName: isUnder14 ? 'Niño ${i + 1} ($age años)' : '',
        type: GuestType.child,
        age: age,
        isPrimary: false,
        isReadOnly: isUnder14,
      ));
    }

    debugPrint('✅ [_mergeGuests] Total tras merge: ${merged.length} huéspedes');
    return merged;
  }

  /// Combina la lista local con la guardada en BD tras un refresco.
  ///
  /// Antes se sustituía la lista local por la de BD: los huéspedes aún sin
  /// guardar (sin id) desaparecían, `allDocumentsComplete` daba true y se
  /// podía enviar el check-in con documentos de menos (BF-K2H5-QD7L).
  ///
  /// - Huésped local ya guardado → se toma la versión de BD (más reciente).
  /// - Huésped local sin guardar → se conserva tal cual (progreso del usuario).
  /// - Huésped en BD que no está en local → se añade.
  /// - Si aún faltan plazas según la reserva → se completan con huecos vacíos.
  @visibleForTesting
  List<GuestEntity> refreshGuests({
    required List<GuestEntity> local,
    required List<GuestEntity> saved,
    required CheckinBookingData bookingData,
  }) {
    final savedById = {
      for (final g in saved)
        if (g.id != null) g.id!: g,
    };
    final usedIds = <String>{};

    final combined = <GuestEntity>[];
    for (final guest in local) {
      final dbGuest = guest.id != null ? savedById[guest.id] : null;
      if (dbGuest != null) {
        combined.add(dbGuest);
        usedIds.add(dbGuest.id!);
      } else if (guest.id == null) {
        combined.add(guest);
      }
    }
    combined.addAll(
      saved.where((g) => g.id == null || !usedIds.contains(g.id)),
    );

    return _mergeGuestsWithBooking(existing: combined, bookingData: bookingData);
  }

  /// Convierte string a DocumentType
  DocumentType? _parseDocumentType(String? value) {
    if (value == null) return null;
    return DocumentTypeExtension.fromDbValue(value);
  }

  /// Maneja el evento de refresh (pull-to-refresh)
  Future<void> _onRefreshRequested(
    CheckinRefreshRequested event,
    Emitter<CheckinState> emit,
  ) async {
    debugPrint('🔄 [CheckinBloc] Refresh solicitado...');
    final currentState = state;

    if (currentState is CheckinAlreadyCompleted) {
      // Si estamos en estado completado, recargar el estado del check-in
      final bookingData = await _repository.getBookingForCheckin(event.bookingId);
      final existingGuests = await _repository.getBookingGuests(event.bookingId);
      final newStatus = await _repository.getCheckinStatus(event.bookingId);

      emit(CheckinAlreadyCompleted(
        bookingData: bookingData,
        guests: existingGuests,
        checkinStatus: newStatus,
      ));
      debugPrint('✅ [CheckinBloc] Estado actualizado: $newStatus');
    } else if (currentState is CheckinLoaded) {
      // Si estamos en el flujo de check-in, recargar datos sin perder el progreso
      final bookingData = await _repository.getBookingForCheckin(event.bookingId);
      final existingGuests = await _repository.getBookingGuests(event.bookingId);

      emit(currentState.copyWith(
        bookingData: bookingData,
        guests: refreshGuests(
          local: currentState.guests,
          saved: existingGuests,
          bookingData: bookingData,
        ),
      ));
      debugPrint('✅ [CheckinBloc] Datos refrescados');
    }
  }

  /// Maneja el evento de verificación de estado (desde Realtime o notificación)
  Future<void> _onStatusCheckRequested(
    CheckinStatusCheckRequested event,
    Emitter<CheckinState> emit,
  ) async {
    debugPrint('🔄 [CheckinBloc] Verificando estado del check-in...');
    final currentStatus = await _repository.getCheckinStatus(event.bookingId);

    final currentState = state;

    // Reaccionar cuando el huésped está esperando la validación: ya sea tras
    // enviar el check-in (CheckinSuccess) o al reabrir uno ya enviado
    // (CheckinAlreadyCompleted). Antes solo se contemplaba el segundo caso, por
    // lo que si el admin validaba justo tras el envío la vista no se refrescaba.
    final isWaitingForValidation =
        currentState is CheckinAlreadyCompleted || currentState is CheckinSuccess;
    if (!isWaitingForValidation) return;

    if (currentStatus == CheckinStatus.validated) {
      // Si cambió a validado, recargar y mostrar la vista actualizada
      final bookingData = await _repository.getBookingForCheckin(event.bookingId);
      final existingGuests = await _repository.getBookingGuests(event.bookingId);

      emit(CheckinAlreadyCompleted(
        bookingData: bookingData,
        guests: existingGuests,
        checkinStatus: CheckinStatus.validated,
      ));
      debugPrint('✅ [CheckinBloc] Check-in validado!');
    } else if (currentStatus == CheckinStatus.rejected) {
      // Si fue rechazado, mostrar error
      emit(const CheckinError('Tu check-in ha sido rechazado. Por favor, contacta con recepción.'));
    }
  }

  @override
  Future<void> close() {
    _statusSubscription?.cancel();
    return super.close();
  }
}
