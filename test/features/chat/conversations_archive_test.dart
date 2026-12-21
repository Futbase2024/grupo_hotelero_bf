// Tests de «Ver archivadas» en la lista de conversaciones del admin:
// por defecto solo se piden las recientes (kConversationsRecentWindow) y el
// botón alterna entre recientes y todas.
//
// Como el resto de tests del proyecto, sin mocktail: fake manual del
// ChatRepository vía noSuchMethod.

import 'dart:async';

import 'package:bf_stay/features/admin/chat/domain/bloc/conversations_bloc.dart';
import 'package:bf_stay/features/admin/chat/presentation/widgets/conversations_archive_bar.dart';
import 'package:bf_stay/features/guest/chat/data/datasources/conversation_activity_filter.dart';
import 'package:bf_stay/features/guest/chat/domain/entities/conversation_entity.dart';
import 'package:bf_stay/features/guest/chat/domain/repositories/chat_repository.dart';
import 'package:bf_stay/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Guarda la ventana con la que se pide cada carga y cada suscripción.
class _RecordingChatRepository implements ChatRepository {
  final List<Duration?> userLoads = [];
  final List<Duration?> propertyLoads = [];
  final List<Duration?> watches = [];
  bool failNextLoad = false;

  ConversationEntity _conversation(String id) => ConversationEntity(
        id: id,
        propertyId: 'prop-1',
        createdAt: DateTime(2026, 1, 1),
      );

  @override
  Future<List<ConversationEntity>> getConversationsForUser({
    required String userId,
    String? propertyId,
    Duration? activeWithin,
  }) async {
    userLoads.add(activeWithin);
    if (failNextLoad) {
      failNextLoad = false;
      throw Exception('fallo de red');
    }
    // Con todas, una más (la archivada).
    return [
      _conversation('reciente'),
      if (activeWithin == null) _conversation('archivada'),
    ];
  }

  @override
  Future<List<ConversationEntity>> getConversationsByProperty({
    required String propertyId,
    Duration? activeWithin,
  }) async {
    propertyLoads.add(activeWithin);
    return [_conversation('reciente')];
  }

  @override
  Stream<List<ConversationEntity>> watchUserConversations({
    required String userId,
    String? propertyId,
    Duration? activeWithin,
  }) {
    watches.add(activeWithin);
    return const Stream<List<ConversationEntity>>.empty();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Espera a que el bloc procese los eventos pendientes.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('ConversationsBloc · archivadas', () {
    late _RecordingChatRepository repository;
    late ConversationsBloc bloc;

    setUp(() {
      repository = _RecordingChatRepository();
      bloc = ConversationsBloc(chatRepository: repository);
    });

    tearDown(() => bloc.close());

    test('la ventana de recientes es de 90 días', () {
      expect(kConversationsRecentWindow, const Duration(days: 90));
    });

    test('por defecto carga y escucha solo las recientes', () async {
      bloc.add(const ConversationsLoadForUser(userId: 'admin'));
      await _settle();

      expect(repository.userLoads, [kConversationsRecentWindow]);
      expect(repository.watches, [kConversationsRecentWindow]);

      final state = bloc.state as ConversationsLoaded;
      expect(state.showArchived, isFalse);
      expect(state.conversations.map((c) => c.id), ['reciente']);
    });

    test('por propiedad también pide solo las recientes', () async {
      bloc.add(const ConversationsStarted(propertyId: 'prop-1'));
      await _settle();

      expect(repository.propertyLoads, [kConversationsRecentWindow]);
      expect((bloc.state as ConversationsLoaded).showArchived, isFalse);
    });

    test('«Ver archivadas» recarga todas y reinicia el realtime', () async {
      bloc.add(const ConversationsLoadForUser(userId: 'admin'));
      await _settle();

      bloc.add(const ConversationsArchivedToggled());
      await _settle();

      expect(repository.userLoads, [kConversationsRecentWindow, null]);
      expect(repository.watches, [kConversationsRecentWindow, null]);

      final state = bloc.state as ConversationsLoaded;
      expect(state.showArchived, isTrue);
      expect(state.isRefreshing, isFalse);
      expect(state.conversations.map((c) => c.id), ['reciente', 'archivada']);
    });

    test('«Ocultar archivadas» vuelve a las recientes', () async {
      bloc.add(const ConversationsLoadForUser(userId: 'admin'));
      await _settle();
      bloc.add(const ConversationsArchivedToggled());
      await _settle();
      bloc.add(const ConversationsArchivedToggled());
      await _settle();

      expect(
        repository.userLoads,
        [kConversationsRecentWindow, null, kConversationsRecentWindow],
      );
      expect((bloc.state as ConversationsLoaded).showArchived, isFalse);
    });

    test('mientras recarga, el estado conserva el modo nuevo', () async {
      bloc.add(const ConversationsLoadForUser(userId: 'admin'));
      await _settle();

      final emitted = <ConversationsState>[];
      final sub = bloc.stream.listen(emitted.add);
      bloc.add(const ConversationsArchivedToggled());
      await _settle();
      await sub.cancel();

      final refreshing = emitted.first as ConversationsLoaded;
      expect(refreshing.isRefreshing, isTrue);
      expect(refreshing.showArchived, isTrue);
    });

    test('el modo sobrevive a un error y al reintento', () async {
      bloc.add(const ConversationsLoadForUser(userId: 'admin'));
      await _settle();

      repository.failNextLoad = true;
      bloc.add(const ConversationsArchivedToggled());
      await _settle();
      expect(bloc.state, isA<ConversationsError>());

      // Reintentar (lo que hace el botón de la pantalla de error).
      bloc.add(const ConversationsLoadForUser(userId: 'admin'));
      await _settle();

      expect(repository.userLoads.last, isNull);
      expect((bloc.state as ConversationsLoaded).showArchived, isTrue);
    });

    test('ignora el cambio si aún no hay lista cargada', () async {
      bloc.add(const ConversationsArchivedToggled());
      await _settle();

      expect(bloc.state, isA<ConversationsInitial>());
      expect(repository.userLoads, isEmpty);
    });

    test('showArchived forma parte de la igualdad del estado', () {
      final recientes = ConversationsLoaded(
        conversations: const [],
        propertyId: '',
      );
      final todas = ConversationsLoaded(
        conversations: const [],
        propertyId: '',
        showArchived: true,
      );
      expect(recientes, isNot(equals(todas)));
    });
  });

  group('recentActivityOrFilter', () {
    test('filtra por último mensaje o por creación, en UTC', () {
      final since = DateTime.utc(2026, 9, 21, 8, 30);
      expect(
        recentActivityOrFilter(since),
        'last_message_at.gte.2026-09-21T08:30:00.000Z,'
        'created_at.gte.2026-09-21T08:30:00.000Z',
      );
    });

    test('convierte una hora local a UTC (sin «+hh:mm» en la URL)', () {
      final local = DateTime(2026, 9, 21, 10);
      final filter = recentActivityOrFilter(local);
      final iso = local.toUtc().toIso8601String();

      expect(filter, 'last_message_at.gte.$iso,created_at.gte.$iso');
      expect(filter, isNot(contains('+')));
    });
  });

  group('ConversationsArchiveBar', () {
    Future<void> pump(
      WidgetTester tester, {
      required bool showArchived,
      bool isBusy = false,
      VoidCallback? onToggle,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          locale: const Locale('es'),
          localizationsDelegates: S.localizationsDelegates,
          supportedLocales: S.supportedLocales,
          home: Scaffold(
            body: ConversationsArchiveBar(
              showArchived: showArchived,
              recentDays: 90,
              isBusy: isBusy,
              onToggle: onToggle ?? () {},
            ),
          ),
        ),
      );
    }

    testWidgets('en recientes indica los días y ofrece ver archivadas',
        (tester) async {
      var toggles = 0;
      await pump(tester, showArchived: false, onToggle: () => toggles++);

      expect(find.text('Últimos 90 días'), findsOneWidget);
      await tester.tap(find.text('Ver archivadas'));
      expect(toggles, 1);
    });

    testWidgets('con todas ofrece ocultar archivadas', (tester) async {
      await pump(tester, showArchived: true);

      expect(find.text('Todas, incluidas las archivadas'), findsOneWidget);
      expect(find.text('Ocultar archivadas'), findsOneWidget);
    });

    testWidgets('mientras recarga, el botón está desactivado', (tester) async {
      var toggles = 0;
      await pump(
        tester,
        showArchived: false,
        isBusy: true,
        onToggle: () => toggles++,
      );

      await tester.tap(find.text('Ver archivadas'));
      expect(toggles, 0);
    });
  });
}
