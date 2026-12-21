import 'package:bf_stay/features/guest/checkin/domain/entities/guest_entity.dart';
import 'package:bf_stay/features/guest/checkin/domain/repositories/checkin_repository.dart';
import 'package:bf_stay/features/guest/checkin/presentation/bloc/checkin_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// `refreshGuests` no toca el repositorio; basta con un fake vacío.
class _FakeCheckinRepository implements CheckinRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CheckinBookingData _booking({int adults = 4, List<int> childrenAges = const []}) {
  return CheckinBookingData(
    bookingId: 'b1',
    bookingCode: 'BF-TEST-0001',
    unitName: 'Unidad',
    propertyName: 'Propiedad',
    propertyId: 'p1',
    checkInDate: DateTime(2026, 12, 5),
    checkOutDate: DateTime(2026, 12, 7),
    numAdults: adults,
    numChildren: childrenAges.length,
    childrenAges: childrenAges,
    guestFirstName: 'Titular',
    guestLastName: 'Prueba',
    guestEmail: 'titular@example.com',
  );
}

GuestEntity _saved(String id, {bool primary = false, String name = 'X'}) {
  return GuestEntity(
    id: id,
    fullName: name,
    type: GuestType.adult,
    isPrimary: primary,
    documentType: DocumentType.dni,
    documentNumber: '12345678Z',
    hasDocumentFront: true,
    hasDocumentBack: true,
  );
}

void main() {
  late CheckinBloc bloc;

  setUp(() => bloc = CheckinBloc(repository: _FakeCheckinRepository()));
  tearDown(() => bloc.close());

  group('refreshGuests', () {
    test('caso BF-K2H5-QD7L: 4 adultos, 2 guardados → no se pierden los 2 pendientes', () {
      final local = [
        _saved('g1', primary: true),
        _saved('g2'),
        const GuestEntity(fullName: '', type: GuestType.adult),
        const GuestEntity(fullName: '', type: GuestType.adult),
      ];

      final result = bloc.refreshGuests(
        local: local,
        saved: [_saved('g1', primary: true), _saved('g2')],
        bookingData: _booking(),
      );

      expect(result, hasLength(4));
      expect(result.where((g) => g.id == null), hasLength(2));
      expect(result.where((g) => g.needsDocument && (g.documentNumber ?? '').isEmpty), hasLength(2));
    });

    test('conserva los datos escritos en un huésped aún sin guardar', () {
      final local = [
        _saved('g1', primary: true),
        const GuestEntity(fullName: 'ANA LÓPEZ', type: GuestType.adult),
      ];

      final result = bloc.refreshGuests(
        local: local,
        saved: [_saved('g1', primary: true)],
        bookingData: _booking(adults: 2),
      );

      expect(result, hasLength(2));
      expect(result[1].fullName, 'ANA LÓPEZ');
    });

    test('los huéspedes guardados toman la versión de BD', () {
      final local = [_saved('g1', primary: true, name: 'VIEJO')];

      final result = bloc.refreshGuests(
        local: local,
        saved: [_saved('g1', primary: true, name: 'NUEVO')],
        bookingData: _booking(adults: 1),
      );

      expect(result.single.fullName, 'NUEVO');
    });

    test('añade huéspedes que existen en BD pero no en local, sin duplicar', () {
      final local = [
        _saved('g1', primary: true),
        const GuestEntity(fullName: '', type: GuestType.adult),
      ];

      final result = bloc.refreshGuests(
        local: local,
        saved: [_saved('g1', primary: true), _saved('g3')],
        bookingData: _booking(adults: 3),
      );

      expect(result, hasLength(3));
      expect(result.where((g) => g.id == 'g3'), hasLength(1));
    });

    test('rellena huecos si la lista local estaba incompleta', () {
      final result = bloc.refreshGuests(
        local: [_saved('g1', primary: true)],
        saved: [_saved('g1', primary: true)],
        bookingData: _booking(adults: 2, childrenAges: [8]),
      );

      expect(result, hasLength(3));
      expect(result.last.isReadOnly, isTrue); // niño < 14 no necesita documento
    });
  });
}
