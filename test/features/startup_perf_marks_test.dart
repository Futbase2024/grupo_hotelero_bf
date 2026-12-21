// Marcas de medida del arranque del huésped (PerfTimer, solo fuera de release):
// sesión validada → inicio de la home → home con la reserva.
//
// Sin mocktail, como el resto del proyecto: fakes manuales.

import 'dart:async';

import 'package:bf_stay/core/utils/perf_timer.dart';
import 'package:bf_stay/features/admin/domain/entities/admin_entities.dart';
import 'package:bf_stay/features/admin/domain/repositories/admin_panel_repository.dart';
import 'package:bf_stay/features/auth/domain/bloc/auth_bloc.dart';
import 'package:bf_stay/features/auth/domain/entities/user_entity.dart';
import 'package:bf_stay/features/auth/domain/repositories/auth_repository.dart';
import 'package:bf_stay/features/guest/home/domain/bloc/guest_home_bloc.dart';
import 'package:bf_stay/features/guest/home/domain/bloc/guest_home_event.dart';
import 'package:bf_stay/features/guest/home/domain/bloc/guest_home_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const _guest = UserEntity(
  id: 'guest-1',
  email: '',
  role: UserRole.guest,
  bookingId: 'b1',
);

const _staff = UserEntity(id: 'staff-1', email: 'staff@example.com', role: UserRole.admin);

void main() {
  late List<String> lines;

  List<String> marks() => lines
      .map((l) => l.replaceFirst('${PerfTimer.logPrefix} ', '').split(':').first)
      .toList();

  setUp(() {
    lines = [];
    PerfTimer.output = lines.add;
    PerfTimer.enabled = true;
    PerfTimer.markAppStart();
  });

  tearDown(() {
    PerfTimer.output = debugPrint;
    PerfTimer.enabled = !kReleaseMode;
  });

  group('AuthBloc: sesión validada', () {
    late _FakeAuthRepository repository;
    late AuthBloc bloc;

    setUp(() {
      repository = _FakeAuthRepository();
      bloc = AuthBloc(authRepository: repository);
    });

    tearDown(() async {
      await bloc.close();
      await repository.dispose();
    });

    Future<void> checkSession() async {
      bloc.add(const AuthCheckRequested());
      await bloc.stream.firstWhere((s) => s is! AuthLoading);
    }

    test('con sesión de huésped anota la marca una vez', () async {
      repository.currentUser = _guest;

      await checkSession();

      expect(marks(), [PerfTimer.sessionValidatedMark]);
    });

    test('las revalidaciones posteriores no la repiten', () async {
      repository.currentUser = _guest;
      await checkSession();

      // Revalidación (p. ej. al volver de segundo plano): sin cambios de estado
      bloc.add(const AuthCheckRequested());
      await Future<void>.delayed(Duration.zero);

      expect(marks(), [PerfTimer.sessionValidatedMark]);
    });

    test('con sesión de staff no se anota', () async {
      repository.currentUser = _staff;

      await checkSession();

      expect(marks(), isEmpty);
    });

    test('sin sesión no se anota', () async {
      await checkSession();

      expect(marks(), isEmpty);
    });

    test('en release (PerfTimer desactivado) no se anota nada', () async {
      PerfTimer.enabled = false;
      repository.currentUser = _guest;

      await checkSession();

      expect(lines, isEmpty);
    });
  });

  group('GuestHomeBloc: inicio de la home y home con la reserva', () {
    late _FakeAdminPanelRepository repository;
    late GuestHomeBloc bloc;

    setUp(() {
      repository = _FakeAdminPanelRepository();
      bloc = GuestHomeBloc(repository: repository);
    });

    tearDown(() => bloc.close());

    test('anota el inicio antes de cargar y la home al terminar, en orden', () async {
      bloc.add(const GuestHomeLoadBooking('b1'));
      await bloc.stream.firstWhere((s) => s is GuestHomeLoaded);

      expect(repository.getBookingCalls, 1);
      expect(marks(), [
        PerfTimer.homeStartMark,
        'carga_reserva',
        PerfTimer.homeLoadedMark,
      ]);
    });

    test('sin reserva no anota nada del arranque', () async {
      bloc.add(const GuestHomeLoadBooking(''));
      await bloc.stream.firstWhere((s) => s is GuestHomeNoBooking);

      expect(marks(), isEmpty);
      expect(repository.getBookingCalls, 0);
    });
  });
}

class _FakeAuthRepository implements AuthRepository {
  UserEntity? currentUser;

  final StreamController<void> _sessionChanges = StreamController<void>.broadcast();

  @override
  Future<UserEntity?> getCurrentUser() async => currentUser;

  @override
  Future<bool> consumeGuestAccessLostNotice() async => false;

  @override
  Stream<void> get sessionChanges => _sessionChanges.stream;

  Future<void> dispose() => _sessionChanges.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAdminPanelRepository implements AdminPanelRepository {
  int getBookingCalls = 0;

  @override
  Future<AdminBookingEntity?> getBooking(String bookingId) async {
    getBookingCalls++;
    return AdminBookingEntity.fromJson({
      'booking_id': bookingId,
      'booking_code': 'BF-TEST-0001',
      'unit_name': 'Apartamento BF Jerez',
      'checkin_date': '2026-12-21',
      'checkout_date': '2026-12-23',
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
