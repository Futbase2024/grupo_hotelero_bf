import '../datasources/chat_datasource.dart';
import '../../domain/entities/conversation_entity.dart';
import '../../domain/entities/message_change.dart';
import '../../domain/entities/message_entity.dart';
import '../../domain/repositories/chat_repository.dart';

/// Implementación del repositorio de Chat
class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl({ChatDatasource? datasource})
      : _datasource = datasource ?? ChatDatasource();

  final ChatDatasource _datasource;

  @override
  Future<ConversationEntity> getOrCreateConversation({
    required String propertyId,
    String? bookingId,
    required String guestUserId,
    required String guestName,
  }) async {
    return await _datasource.getOrCreateConversation(
      propertyId: propertyId,
      bookingId: bookingId,
      guestUserId: guestUserId,
      guestName: guestName,
    );
  }

  @override
  Future<ConversationEntity?> getConversation(String conversationId) async {
    return await _datasource.getConversation(conversationId);
  }

  @override
  Future<List<ConversationEntity>> getConversationsByProperty({
    required String propertyId,
    Duration? activeWithin,
  }) async {
    return await _datasource.getConversationsByProperty(
      propertyId: propertyId,
      activeWithin: activeWithin,
    );
  }

  @override
  Future<List<ConversationEntity>> getConversationsForUser({
    required String userId,
    String? propertyId,
    Duration? activeWithin,
  }) async {
    return await _datasource.getConversationsForUser(
      userId: userId,
      propertyId: propertyId,
      activeWithin: activeWithin,
    );
  }

  @override
  Future<ConversationEntity?> getActiveConversation({
    required String userId,
    required String propertyId,
  }) async {
    // Por ahora retorna null, se implementa con el datasource
    return null;
  }

  @override
  Future<List<MessageEntity>> getMessages({
    required String conversationId,
    int limit = 50,
    DateTime? before,
  }) async {
    return await _datasource.getMessages(
      conversationId: conversationId,
      limit: limit,
      before: before,
    );
  }

  @override
  Future<MessageEntity> sendTextMessage({
    required String conversationId,
    required String senderUserId,
    required String content,
  }) async {
    return await _datasource.sendTextMessage(
      conversationId: conversationId,
      senderUserId: senderUserId,
      content: content,
    );
  }

  @override
  Future<MessageEntity> sendImageMessage({
    required String conversationId,
    required String senderUserId,
    required String imagePath,
    String? mimeType,
    int? fileSize,
  }) async {
    return await _datasource.sendImageMessage(
      conversationId: conversationId,
      senderUserId: senderUserId,
      imagePath: imagePath,
      mimeType: mimeType,
      fileSize: fileSize,
    );
  }

  @override
  Future<MessageEntity> sendFileMessage({
    required String conversationId,
    required String senderUserId,
    required String filePath,
    required String fileName,
    required int fileSize,
    required String mimeType,
  }) async {
    return await _datasource.sendFileMessage(
      conversationId: conversationId,
      senderUserId: senderUserId,
      filePath: filePath,
      fileName: fileName,
      fileSize: fileSize,
      mimeType: mimeType,
    );
  }

  @override
  Stream<MessageChange> watchMessages(String conversationId) {
    return _datasource.watchMessages(conversationId);
  }

  @override
  Future<void> markAsRead({
    required String conversationId,
    required String userId,
  }) async {
    return await _datasource.markAsRead(
      conversationId: conversationId,
      userId: userId,
    );
  }

  @override
  Future<int> getUnreadCount({
    required String conversationId,
    required String userId,
  }) async {
    return await _datasource.getUnreadCount(
      conversationId: conversationId,
      userId: userId,
    );
  }

  @override
  Stream<List<ConversationEntity>> watchUserConversations({
    required String userId,
    String? propertyId,
    Duration? activeWithin,
  }) {
    return _datasource.watchUserConversations(
      userId: userId,
      propertyId: propertyId,
      activeWithin: activeWithin,
    );
  }

  @override
  Future<void> deleteConversation({
    required String conversationId,
  }) async {
    return await _datasource.deleteConversation(
      conversationId: conversationId,
    );
  }

  @override
  Future<void> deleteMessage({
    required String messageId,
    String? attachmentPath,
  }) async {
    return await _datasource.deleteMessage(
      messageId: messageId,
      attachmentPath: attachmentPath,
    );
  }

  @override
  void dispose() {
    _datasource.dispose();
  }
}
