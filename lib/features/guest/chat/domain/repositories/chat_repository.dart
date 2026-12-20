import '../entities/conversation_entity.dart';
import '../entities/message_change.dart';
import '../entities/message_entity.dart';

/// Contrato del repositorio de Chat
/// La implementación está en data/repositories/chat_repository_impl.dart
abstract class ChatRepository {
  /// Obtiene o crea una conversación para un booking específico
  Future<ConversationEntity> getOrCreateConversation({
    required String propertyId,
    String? bookingId,
    required String guestUserId,
    required String guestName,
  });

  /// Obtiene una conversación por ID
  Future<ConversationEntity?> getConversation(String conversationId);

  /// Obtiene todas las conversaciones de una propiedad (para admin/staff)
  ///
  /// Con [activeWithin], solo las que han tenido actividad en ese periodo.
  Future<List<ConversationEntity>> getConversationsByProperty({
    required String propertyId,
    Duration? activeWithin,
  });

  /// Obtiene todas las conversaciones donde el usuario es participante
  ///
  /// Con [activeWithin], solo las que han tenido actividad en ese periodo.
  Future<List<ConversationEntity>> getConversationsForUser({
    required String userId,
    String? propertyId,
    Duration? activeWithin,
  });

  /// Obtiene la conversación activa para el usuario actual
  Future<ConversationEntity?> getActiveConversation({
    required String userId,
    required String propertyId,
  });

  /// Obtiene los mensajes de una conversación
  Future<List<MessageEntity>> getMessages({
    required String conversationId,
    int limit = 50,
    DateTime? before,
  });

  /// Envía un mensaje de texto
  Future<MessageEntity> sendTextMessage({
    required String conversationId,
    required String senderUserId,
    required String content,
  });

  /// Envía un mensaje con imagen.
  ///
  /// [imagePath] es la ruta del objeto en el bucket `chat-media`, no una URL.
  Future<MessageEntity> sendImageMessage({
    required String conversationId,
    required String senderUserId,
    required String imagePath,
    String? mimeType,
    int? fileSize,
  });

  /// Envía un mensaje con un documento adjunto.
  ///
  /// [filePath] es la ruta del objeto en el bucket `chat-media`.
  Future<MessageEntity> sendFileMessage({
    required String conversationId,
    required String senderUserId,
    required String filePath,
    required String fileName,
    required int fileSize,
    required String mimeType,
  });

  /// Suscribe a cambios de mensajes en tiempo real (altas y borrados)
  /// Emite [MessageAdded] al llegar un mensaje nuevo y [MessageDeleted] cuando
  /// un mensaje existente es eliminado.
  Stream<MessageChange> watchMessages(String conversationId);

  /// Marca mensajes como leídos
  Future<void> markAsRead({
    required String conversationId,
    required String userId,
  });

  /// Suscribe a cambios en las conversaciones del usuario en tiempo real
  /// Incluye actualización de unread_count y último mensaje
  Stream<List<ConversationEntity>> watchUserConversations({
    required String userId,
    String? propertyId,
    Duration? activeWithin,
  });

  /// Obtiene el conteo de mensajes no leídos
  Future<int> getUnreadCount({
    required String conversationId,
    required String userId,
  });

  /// Elimina una conversación completa (mensajes, participantes y conversación)
  /// Solo disponible para admin/staff
  Future<void> deleteConversation({
    required String conversationId,
  });

  /// Elimina de forma permanente un mensaje concreto.
  /// Cada usuario solo puede eliminar los mensajes que él mismo envió (RLS).
  ///
  /// [attachmentPath] borra además el archivo del bucket `chat-media`.
  Future<void> deleteMessage({
    required String messageId,
    String? attachmentPath,
  });

  /// Dispose de recursos (cancelar suscripciones)
  void dispose();
}
