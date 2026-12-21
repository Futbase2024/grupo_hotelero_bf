import 'dart:io';

import 'package:bf_stay/features/guest/alojamientos/presentation/screens/alojamientos_screen.dart';
import 'package:bf_stay/shared/utils/unit_image_helper.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nombres de los apartamentos tal como están en la base de datos
/// (private.units, comprobado el 2026-12-21).
const _nombresEnBaseDeDatos = [
  'Apartamento Bandera',
  'Apartamento BF Jacuzzi Jerez',
  'Apartamento BF Jerez',
  'Ático Jerez',
  'Estudio Bf Jacuzzi Jerez',
];

void main() {
  group('Imagen local de cada apartamento', () {
    for (final nombre in _nombresEnBaseDeDatos) {
      test('home y "Mi alojamiento": "$nombre" tiene imagen y el fichero existe', () {
        final path = UnitImageHelper.getLocalImagePath(nombre);

        expect(path, isNotNull);
        expect(File(path!).existsSync(), isTrue, reason: path);
      });

      test('"Nuestros alojamientos": "$nombre" tiene imagen y el fichero existe', () {
        final path = alojamientosUnitImageMap[nombre];

        expect(path, isNotNull);
        expect(File(path!).existsSync(), isTrue, reason: path);
      });
    }

    test('el BF Jacuzzi usa su foto en las dos pantallas', () {
      const jacuzzi = 'assets/alojamientos/ApartamentoBFJacuzzi.jpeg';

      expect(UnitImageHelper.getLocalImagePath('Apartamento BF Jacuzzi Jerez'), jacuzzi);
      expect(alojamientosUnitImageMap['Apartamento BF Jacuzzi Jerez'], jacuzzi);
    });

    test('las dos pantallas usan la misma imagen para cada nombre', () {
      for (final entry in alojamientosUnitImageMap.entries) {
        expect(UnitImageHelper.unitImageMap[entry.key], entry.value, reason: entry.key);
      }
    });

    test('las habitaciones del hotel usan la imagen del hotel', () {
      expect(
        UnitImageHelper.getLocalImagePath('HAB 101'),
        'assets/alojamientos/HotelBoutique.jpeg',
      );
    });

    test('sin nombre o con un nombre desconocido no hay imagen', () {
      expect(UnitImageHelper.getLocalImagePath(null), isNull);
      expect(UnitImageHelper.getLocalImagePath(''), isNull);
      expect(UnitImageHelper.getLocalImagePath('Otro'), isNull);
    });
  });
}
