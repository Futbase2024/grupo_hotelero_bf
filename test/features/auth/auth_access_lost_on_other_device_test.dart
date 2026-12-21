// Tests del aviso "reserva abierta en otro dispositivo" en AuthBloc (1.0.56).
//
// Cuando la sesión de huésped se cierra porque la reserva se canjeó en otro
// móvil, AuthBloc emite AuthUnauthenticated(accessLostOnOtherDevice: true) una
// sola vez; la pantalla de acceso lo muestra y lo marca como visto.
//
// El proyecto no usa mocktail/bloc_test: fake manual del AuthRepository.

import 'dart:async';

import 'package:bf_stay/features/auth/domain/bloc/auth_bloc.dart';
import 'package:bf_stay/features/auth/domain/entities/user_entity.dart';
import 'package:bf_stay/features/auth/domain/repositories/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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

  Future<AuthState> checkSession() async {
    bloc.add(const AuthCheckRequested());
    return bloc.stream.firstWhere((s) => s is! AuthLoading);
  }

  test('sin sesión y sin aviso pendiente → AuthUnauthenticated sin aviso', () async {
    final state = await checkSession();

    expect(state, const AuthUnauthenticated());
    expect(repository.consumeCalls, 1);
  });

  test('con aviso pendiente → AuthUnauthenticated con accessLostOnOtherDevice', () async {
    repository.pendingNotice = true;

    final state = await checkSession();

    expect(state, const AuthUnauthenticated(accessLostOnOtherDevice: true));
  });

  test('el aviso se consume: la siguiente verificación ya no lo trae', () async {
    repository.pendingNotice = true;
    await checkSession();

    final second = await checkSession();

    expect(second, const AuthUnauthenticated());
  });

  test('AuthAccessLostNoticeShown quita el aviso del estado', () async {
    repository.pendingNotice = true;
    await checkSession();

    bloc.add(const AuthAccessLostNoticeShown());
    final state = await bloc.stream.first;

    expect(state, const AuthUnauthenticated());
  });

  test('AuthAccessLostNoticeShown sin aviso no emite nada', () async {
    await checkSession();
    final emitted = <AuthState>[];
    final sub = bloc.stream.listen(emitted.add);

    bloc.add(const AuthAccessLostNoticeShown());
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();

    expect(emitted, isEmpty);
  });

  test('con usuario autenticado no se consulta el aviso', () async {
    repository.currentUser = const UserEntity(
      id: 'guest-1',
      email: '',
      role: UserRole.guest,
      bookingId: 'booking-1',
    );

    final state = await checkSession();

    expect(state, isA<AuthAuthenticated>());
    expect(repository.consumeCalls, 0);
  });

  test('los dos estados no autenticados son distintos (Equatable)', () {
    expect(
      const AuthUnauthenticated(),
      isNot(const AuthUnauthenticated(accessLostOnOtherDevice: true)),
    );
  });
}

class _FakeAuthRepository implements AuthRepository {
  UserEntity? currentUser;
  bool pendingNotice = false;
  int consumeCalls = 0;

  final StreamController<void> _sessionChanges =
      StreamController<void>.broadcast();

  @override
  Future<UserEntity?> getCurrentUser() async => currentUser;

  @override
  Future<bool> consumeGuestAccessLostNotice() async {
    consumeCalls++;
    final pending = pendingNotice;
    pendingNotice = false;
    return pending;
  }

  @override
  Stream<void> get sessionChanges => _sessionChanges.stream;

  Future<void> dispose() => _sessionChanges.close();

  // El resto del contrato (login, logout...) no se usa en estos tests.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
