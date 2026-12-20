import 'package:bf_stay/features/guest/chat/data/datasources/chunked_in_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('chunkList', () {
    test('lista vacía → sin tandas', () {
      expect(chunkList<int>([], 3), isEmpty);
    });

    test('divide en tandas del tamaño indicado y la última con el resto', () {
      expect(chunkList([1, 2, 3, 4, 5, 6, 7], 3), [
        [1, 2, 3],
        [4, 5, 6],
        [7],
      ]);
    });

    test('tamaño exacto múltiplo → sin tanda vacía al final', () {
      expect(chunkList([1, 2, 3, 4], 2), [
        [1, 2],
        [3, 4],
      ]);
    });

    test('lista menor que el tamaño → una sola tanda', () {
      expect(chunkList(['a', 'b'], 100), [
        ['a', 'b'],
      ]);
    });

    test('tamaño 0 o negativo → ArgumentError', () {
      expect(() => chunkList([1], 0), throwsArgumentError);
      expect(() => chunkList([1], -1), throwsArgumentError);
    });
  });

  group('fetchInChunks', () {
    test('ids vacíos → no hace ninguna petición', () async {
      var calls = 0;
      final result = await fetchInChunks<String>([], (chunk) async {
        calls++;
        return [];
      });
      expect(result, isEmpty);
      expect(calls, 0);
    });

    test('547 ids (caso real del admin) → tandas de 100 como máximo', () async {
      final ids = List.generate(547, (i) => 'id-$i');
      final sizes = <int>[];
      final result = await fetchInChunks<String>(ids, (chunk) async {
        sizes.add(chunk.length);
        return chunk.map((id) => {'id': id}).toList();
      });

      expect(sizes.length, 6);
      expect(sizes.every((s) => s <= kInFilterChunkSize), isTrue);
      expect(sizes.reduce((a, b) => a + b), 547);
      expect(result.map((r) => r['id']).toSet(), ids.toSet());
    });

    test('elimina ids duplicados antes de partir', () async {
      final seen = <String>[];
      await fetchInChunks<String>(['a', 'b', 'a', 'c', 'b'], (chunk) async {
        seen.addAll(chunk);
        return [];
      }, chunkSize: 2);
      expect(seen, ['a', 'b', 'c']);
    });

    test('concatena los resultados en el orden de las tandas', () async {
      final result = await fetchInChunks<int>(
        [1, 2, 3, 4, 5],
        (chunk) async {
          // La primera tanda tarda más: el orden no debe depender de quién
          // termina antes.
          if (chunk.first == 1) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
          return chunk.map((n) => n * 10).toList();
        },
        chunkSize: 2,
      );
      expect(result, [10, 20, 30, 40, 50]);
    });

    test('lanza las tandas en paralelo', () async {
      var inFlight = 0;
      var maxInFlight = 0;
      await fetchInChunks<int>(
        List.generate(30, (i) => i),
        (chunk) async {
          inFlight++;
          if (inFlight > maxInFlight) maxInFlight = inFlight;
          await Future<void>.delayed(const Duration(milliseconds: 10));
          inFlight--;
          return [];
        },
        chunkSize: 10,
      );
      expect(maxInFlight, 3);
    });

    test('si una tanda falla, propaga el error', () async {
      expect(
        fetchInChunks<int>([1, 2, 3, 4], (chunk) async {
          if (chunk.contains(3)) throw StateError('400 Bad Request');
          return chunk;
        }, chunkSize: 2),
        throwsA(isA<StateError>()),
      );
    });
  });
}
