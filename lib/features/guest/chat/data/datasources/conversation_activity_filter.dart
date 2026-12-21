/// Filtro de actividad reciente para la lista de conversaciones.
library;

/// Expresión para `.or(...)` de PostgREST: conversaciones con un mensaje o
/// creadas desde [since].
///
/// Se usa `created_at` además de `last_message_at` para que una conversación
/// recién creada y todavía sin mensajes no quede oculta como archivada.
///
/// La fecha va en UTC (sufijo `Z`) para no meter un `+hh:mm` en la URL, que
/// PostgREST leería como un espacio.
String recentActivityOrFilter(DateTime since) {
  final iso = since.toUtc().toIso8601String();
  return 'last_message_at.gte.$iso,created_at.gte.$iso';
}
