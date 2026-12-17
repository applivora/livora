import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  final String id;
  final String senderId;
  final String receiverId;
  final String content;
  final DateTime timestamp;
  final bool isRead;
  final String? imageUrl;
  final String messageType; // 'text' | 'image'
  final DateTime? readAt;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.content,
    required this.timestamp,
    this.isRead = false,
    this.imageUrl,
    this.messageType = 'text',
    this.readAt,
  });

  bool get isImage =>
      messageType == 'image' || (imageUrl != null && imageUrl!.isNotEmpty);

  factory ChatMessage.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ChatMessage(
      id: doc.id,
      senderId: data['senderId'] ?? '',
      receiverId: data['receiverId'] ?? '',
      content: data['content'] ?? '',
      timestamp:
          data['timestamp'] is Timestamp
              ? (data['timestamp'] as Timestamp).toDate()
              : DateTime.now(),
      isRead: data['isRead'] ?? false,
      imageUrl: data['imageUrl'],
      messageType:
          data['messageType'] ?? (data['imageUrl'] != null ? 'image' : 'text'),
      readAt:
          data['readAt'] is Timestamp
              ? (data['readAt'] as Timestamp).toDate()
              : null,
    );
  }

  factory ChatMessage.fromRealtimeDatabase(Map<String, dynamic> data) {
    return ChatMessage(
      id: data['id'] ?? '',
      senderId: data['senderId'] ?? '',
      receiverId: data['receiverId'] ?? '',
      content: data['content'] ?? '',
      timestamp: DateTime.fromMillisecondsSinceEpoch(data['timestamp'] ?? 0),
      isRead: data['isRead'] ?? false,
      imageUrl: data['imageUrl'],
      messageType: data['messageType'] ?? 'text',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'senderId': senderId,
      'receiverId': receiverId,
      'content': content,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'isRead': isRead,
      if (imageUrl != null) 'imageUrl': imageUrl,
      'messageType': messageType,
    };
  }

  Map<String, dynamic> toFirestoreMap() {
    return {
      'senderId': senderId,
      'receiverId': receiverId,
      'content': content,
      'timestamp': Timestamp.fromDate(timestamp),
      'isRead': isRead,
      if (imageUrl != null) 'imageUrl': imageUrl,
      'messageType': messageType,
      if (readAt != null) 'readAt': Timestamp.fromDate(readAt!),
    };
  }
}
