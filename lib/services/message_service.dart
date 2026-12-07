import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/conversation_model.dart';
import '../models/message_model.dart';

class MessageService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _conversations =>
      _firestore.collection('conversations');

  // Create a conversation or return the existing one.
  Future<String> createOrGetConversation({
    required String currentUserId,
    required String otherUserId,
  }) async {
    if (currentUserId == otherUserId) {
      throw ArgumentError('You cannot start a conversation with yourself.');
    }

    final participants = [currentUserId, otherUserId]..sort();
    final conversationId = participants.join('__');

    final document = _conversations.doc(conversationId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(document);

      if (!snapshot.exists) {
        final conversation = ConversationModel(
          id: conversationId,
          participants: participants,
          createdAt: DateTime.now(),
          unreadCounts: {
            currentUserId: 0,
            otherUserId: 0,
          },
        );

        transaction.set(document, conversation.toMap());
      }
    });

    return conversationId;
  }

  // Send a message and update the conversation preview.
  Future<String> sendMessage({
    required String conversationId,
    required String senderId,
    required String receiverId,
    required String message,
    String messageType = 'text',
    String? mediaUrl,
  }) async {
    if (message.trim().isEmpty && mediaUrl == null) {
      throw ArgumentError('A message or media attachment is required.');
    }

    final conversationReference =
        _conversations.doc(conversationId);

    final messageReference =
        conversationReference.collection('messages').doc();

    await _firestore.runTransaction((transaction) async {
      final conversationSnapshot =
          await transaction.get(conversationReference);

      if (!conversationSnapshot.exists) {
        throw Exception('Conversation not found.');
      }

      final data = conversationSnapshot.data()!;

      final participants =
          List<String>.from(data['participants'] ?? []);

      if (!participants.contains(senderId) ||
          !participants.contains(receiverId) ||
          senderId == receiverId) {
        throw Exception('Invalid conversation participants.');
      }

      final unreadCounts = Map<String, dynamic>.from(
        data['unreadCounts'] ?? {},
      );

      final currentUnreadCount =
          (unreadCounts[receiverId] as num?)?.toInt() ?? 0;

      transaction.set(messageReference, {
        'id': messageReference.id,
        'conversationId': conversationId,
        'senderId': senderId,
        'receiverId': receiverId,
        'message': message.trim(),
        'messageType': messageType,
        'mediaUrl': mediaUrl,
        'sentAt': FieldValue.serverTimestamp(),
        'isRead': false,
      });

      transaction.update(conversationReference, {
        'lastMessage': message.trim().isNotEmpty
            ? message.trim()
            : 'Media attachment',
        'lastMessageSenderId': senderId,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'unreadCounts.$receiverId': currentUnreadCount + 1,
      });
    });

    return messageReference.id;
  }

  // Get conversations belonging to a user.
  Stream<List<ConversationModel>> getMyConversations(
    String uid,
  ) {
    return _conversations
        .where('participants', arrayContains: uid)
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((document) =>
              ConversationModel.fromMap(document.data()))
          .toList();
    });
  }

  // Get messages from a conversation.
  Stream<List<MessageModel>> getMessages(
    String conversationId,
  ) {
    return _conversations
        .doc(conversationId)
        .collection('messages')
        .orderBy('sentAt')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((document) =>
              MessageModel.fromMap(document.data()))
          .toList();
    });
  }

  // Mark messages received by the current user as read.
  Future<void> markConversationAsRead({
    required String conversationId,
    required String currentUserId,
  }) async {
    final conversationReference =
        _conversations.doc(conversationId);

    final messagesReference =
        conversationReference.collection('messages');

    final unreadMessages = await messagesReference
        .where('receiverId', isEqualTo: currentUserId)
        .where('isRead', isEqualTo: false)
        .get();

    final batch = _firestore.batch();

    for (final document in unreadMessages.docs) {
      batch.update(document.reference, {
        'isRead': true,
      });
    }

    batch.update(conversationReference, {
      'unreadCounts.$currentUserId': 0,
    });

    await batch.commit();
  }
}



