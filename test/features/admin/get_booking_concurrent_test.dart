import 'dart:async';

import 'package:bf_stay/features/admin/data/repositories/admin_panel_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fila de `admin_bookings_dashboard` (solo lo necesario para el test)
Map<String, dynamic> _bookingRow() => {
      'booking_id': 'b1',
      'booking_code': 'BF-TEST-0001',
      'unit_id': 'u1',
      'unit_name': 'Apartamento BF Jerez',
      'property_id': 'p1',
      'checkin_date': '2026-12-21',
      'checkout_date': '2026-12-23',
      'status': 'confirmed',
    };

/// Respuesta de `booking_units` con `units` incrustado
List<Map<String, dynamic>> _bookingUnitsResponse() => [
      {
        'id': 'bu1',
        'unit_id': 'u1',
        'units': {
          'id': 'u1',
          'name': 'Apartamento BF Jerez',
          'unit_type': 'apartment',
          'wifi_network': 'red',
          'wifi_password': 'clave-wifi',
          'box_code': 'cajetin',
          'access_instructions': 'instrucciones',
        },
      },
    ];

void main() {
  group('getBooking: reserva y unidades a la vez', () {
    test('lanza las dos consultas antes de que responda ninguna', () async {
      final booking = Completer<Map<String, dynamic>?>();
      final units = Completer<List<Map<String, dynamic>>>();
      var bookingStarted = false;
      var unitsStarted = false;

      final result = AdminPanelRepositoryImpl.loadBookingConcurrently(
        fetchBooking: () {
          bookingStarted = true;
          return booking.future;
        },
        fetchUnits: () {
          unitsStarted = true;
          return units.future;
        },
      );

      // Ninguna ha respondido todavía y las dos están ya en marcha
      expect(bookingStarted, isTrue);
      expect(unitsStarted, isTrue);

      // Las unidades pueden responder antes que la reserva
      units.complete(AdminPanelRepositoryImpl.bookingUnitsFromResponse(_bookingUnitsResponse()));
      booking.complete(_bookingRow());

      final entity = await result;
      expect(entity, isNotNull);
      expect(entity!.id, 'b1');
      expect(entity.unitName, 'Apartamento BF Jerez');
      expect(entity.units, hasLength(1));
      expect(entity.totalUnits, 1);
    });

    test('el resultado es el mismo que cargando en secuencia', () async {
      final unitsData = AdminPanelRepositoryImpl.bookingUnitsFromResponse(_bookingUnitsResponse());

      final concurrent = await AdminPanelRepositoryImpl.loadBookingConcurrently(
        fetchBooking: () async => _bookingRow(),
        fetchUnits: () async => unitsData,
      );

      final unit = concurrent!.units.single;
      expect(unit.id, 'bu1');
      expect(unit.unitId, 'u1');
      expect(unit.name, 'Apartamento BF Jerez');
      expect(unit.unitType, 'apartment');
      expect(unit.wifiNetwork, 'red');
      expect(unit.wifiPassword, 'clave-wifi');
      expect(unit.boxCode, 'cajetin');
      expect(unit.accessInstructions, 'instrucciones');
    });

    test('si fallan las unidades, la reserva se devuelve sin unidades', () async {
      final entity = await AdminPanelRepositoryImpl.loadBookingConcurrently(
        fetchBooking: () async => _bookingRow(),
        fetchUnits: () async => throw Exception('fallo de red'),
      );

      expect(entity, isNotNull);
      expect(entity!.id, 'b1');
      expect(entity.units, isEmpty);
      expect(entity.totalUnits, 0);
    });

    test('si la reserva no existe devuelve null aunque fallen las unidades', () async {
      final entity = await AdminPanelRepositoryImpl.loadBookingConcurrently(
        fetchBooking: () async => null,
        fetchUnits: () async => throw Exception('fallo de red'),
      );

      expect(entity, isNull);
    });

    test('si falla la reserva, el error se propaga', () async {
      expect(
        AdminPanelRepositoryImpl.loadBookingConcurrently(
          fetchBooking: () async => throw StateError('fallo de la vista'),
          fetchUnits: () async => const [],
        ),
        throwsStateError,
      );
    });

    test('no modifica la fila recibida de la vista', () async {
      final row = _bookingRow();

      await AdminPanelRepositoryImpl.loadBookingConcurrently(
        fetchBooking: () async => row,
        fetchUnits: () async => const [],
      );

      expect(row.containsKey('units'), isFalse);
      expect(row.containsKey('total_units'), isFalse);
    });
  });

  group('bookingUnitsFromResponse', () {
    test('acepta units como objeto, como lista o vacío', () {
      final result = AdminPanelRepositoryImpl.bookingUnitsFromResponse([
        {
          'id': 'bu1',
          'unit_id': 'u1',
          'units': {'name': 'Uno'},
        },
        {
          'id': 'bu2',
          'unit_id': 'u2',
          'units': [
            {'name': 'Dos'},
          ],
        },
        {'id': 'bu3', 'unit_id': 'u3', 'units': null},
        {'id': 'bu4', 'unit_id': 'u4', 'units': <dynamic>[]},
      ]);

      expect(result.map((u) => u['name']), ['Uno', 'Dos']);
      expect(result.map((u) => u['id']), ['bu1', 'bu2']);
    });
  });
}
