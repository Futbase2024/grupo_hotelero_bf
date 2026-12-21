/// Consultas con filtros `in.(...)` partidas en tandas.
///
/// PostgREST recibe los filtros en la URL. Con una lista de ids que crece con
/// el histórico (p. ej. todas las conversaciones del admin), la URL acaba
/// teniendo decenas de KB y la pasarela de la API la rechaza con un
/// `400 Bad Request` en texto plano antes de llegar a la base de datos.
/// Partiendo la lista en tandas cada petición tiene un tamaño acotado.
library;

/// Máximo de ids por filtro `in.(...)` (≈4 KB de URL con UUIDs).
const int kInFilterChunkSize = 100;

/// Divide [items] en sublistas consecutivas de como máximo [size] elementos.
List<List<T>> chunkList<T>(List<T> items, int size) {
  if (size <= 0) {
    throw ArgumentError.value(size, 'size', 'debe ser mayor que 0');
  }
  return [
    for (var i = 0; i < items.length; i += size)
      items.sublist(i, i + size > items.length ? items.length : i + size),
  ];
}

/// Ejecuta [fetchChunk] por cada tanda de [ids] (sin duplicados) en paralelo y
/// concatena los resultados en el orden de las tandas.
///
/// Si cualquier tanda falla, el error se propaga (igual que una consulta
/// única). Con [ids] vacío no se hace ninguna petición.
Future<List<dynamic>> fetchInChunks<T>(
  List<T> ids,
  Future<List<dynamic>> Function(List<T> chunk) fetchChunk, {
  int chunkSize = kInFilterChunkSize,
}) async {
  if (ids.isEmpty) return const [];
  final chunks = chunkList(ids.toSet().toList(), chunkSize);
  final results = await Future.wait(chunks.map(fetchChunk));
  return [for (final rows in results) ...rows];
}
