import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import '../models/chat_message.dart';

class OptimizedChatService {
  static final OptimizedChatService _instance =
      OptimizedChatService._internal();
  factory OptimizedChatService() => _instance;
  OptimizedChatService._internal();

  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Stream management
  final Map<String, StreamSubscription> _activeSubscriptions = {};
  final Map<String, StreamController<List<ChatMessage>>> _messageControllers =
      {};

  // Cache for chat rooms
  final Map<String, List<ChatMessage>> _messageCache = {};
  static const int _minInitialMessages = 20;

  // Partition management
  final Map<String, String> _currentLoadingPartition =
      {}; // chatRoomId -> partition
  final Map<String, List<ChatMessage>> _historicalMessages =
      {}; // chatRoomId -> messages

  // Helper to get current partition (YYYY_MM)
  String _getCurrentPartition() {
    final now = DateTime.now();
    return '${now.year}_${now.month.toString().padLeft(2, '0')}';
  }

  // Helper to get previous partition
  String _getPreviousPartition(String currentPartition) {
    try {
      final parts = currentPartition.split('_');
      int year = int.parse(parts[0]);
      int month = int.parse(parts[1]);

      month--;
      if (month == 0) {
        month = 12;
        year--;
      }

      return '${year}_${month.toString().padLeft(2, '0')}';
    } catch (e) {
      return currentPartition;
    }
  }

  // Current user tracking
  String? get currentUserId => _auth.currentUser?.uid;

  /// Chat room ID for two users (sorted so both sides compute the same ID).
  static String chatRoomIdFor(String uidA, String uidB) {
    final ids = [uidA, uidB]..sort();
    return ids.join('_');
  }

  /// Send a chat message with proper error handling
  Future<void> sendMessage({
    required String receiverId,
    required String content,
  }) async {
    try {
      final senderId = currentUserId;
      if (senderId == null) {
        throw Exception('User not authenticated');
      }

      final now = DateTime.now();
      await _deliverMessage(
        ChatMessage(
          id: now.millisecondsSinceEpoch.toString(),
          senderId: senderId,
          receiverId: receiverId,
          content: content,
          timestamp: now,
        ),
        notificationText: content,
      );
    } catch (e) {
      debugPrint('Error sending message: $e');
      rethrow;
    }
  }

  /// Send an image message
  Future<void> sendImageMessage({
    required String receiverId,
    required String imageUrl,
    String caption = '',
  }) async {
    try {
      final senderId = currentUserId;
      if (senderId == null) {
        throw Exception('User not authenticated');
      }

      final now = DateTime.now();
      await _deliverMessage(
        ChatMessage(
          id: now.millisecondsSinceEpoch.toString(),
          senderId: senderId,
          receiverId: receiverId,
          content: caption.isNotEmpty ? caption : '📷 Photo',
          timestamp: now,
          imageUrl: imageUrl,
          messageType: 'image',
        ),
        notificationText: '📷 Photo',
      );
    } catch (e) {
      debugPrint('Error sending image message: $e');
      rethrow;
    }
  }

  /// Write the message, the room metadata and both users' chat-list entries
  /// in one atomic update, then notify the receiver.
  Future<void> _deliverMessage(
    ChatMessage message, {
    required String notificationText,
  }) async {
    final senderId = message.senderId;
    final receiverId = message.receiverId;
    final chatRoomId = chatRoomIdFor(senderId, receiverId);
    final roomPath = 'chat_rooms/$chatRoomId';
    final partitionPath = '$roomPath/messages/${_getCurrentPartition()}';
    final messageKey = _database.child(partitionPath).push().key!;

    final participants = {senderId: true, receiverId: true};
    final summary = {
      'lastMessage': message.content,
      'lastMessageTime': message.timestamp.millisecondsSinceEpoch,
      'lastSenderId': senderId,
    };

    await _database.update({
      '$roomPath/participants': participants,
      '$roomPath/metadata': {
        ...summary,
        'participants': participants,
        'lastMessageId': messageKey,
      },
      '$partitionPath/$messageKey': message.toMap(),
      'user_chats/$senderId/$chatRoomId': {
        ...summary,
        'otherUserId': receiverId,
      },
      'user_chats/$receiverId/$chatRoomId': {
        ...summary,
        'otherUserId': senderId,
      },
    });

    // Trigger server-side notification (skip on web)
    if (!kIsWeb) {
      await _triggerServerNotification(
        receiverId,
        notificationText,
        chatRoomId,
      );
    }
  }

  /// Add a room created before `user_chats` existed to the current user's
  /// chat list. Does nothing for new rooms or rooms already listed.
  Future<void> ensureChatListed(String otherUserId) async {
    final uid = currentUserId;
    if (uid == null) return;

    try {
      final chatRoomId = chatRoomIdFor(uid, otherUserId);
      final entryRef = _database.child('user_chats/$uid/$chatRoomId');
      if ((await entryRef.get()).exists) return;

      final metadata =
          (await _database.child('chat_rooms/$chatRoomId/metadata').get())
              .value;
      if (metadata is! Map) return;

      await entryRef.set({
        'otherUserId': otherUserId,
        'lastMessage': metadata['lastMessage'] ?? '',
        'lastMessageTime': metadata['lastMessageTime'] ?? 0,
        'lastSenderId': metadata['lastSenderId'] ?? '',
      });
    } catch (e) {
      debugPrint('Error adding chat to list: $e');
    }
  }

  /// Get messages stream for a specific chat with proper stream management
  Stream<List<ChatMessage>> getMessages(String otherUserId) {
    if (currentUserId == null) return Stream.value([]);

    try {
      final List<String> ids = [currentUserId!, otherUserId];
      ids.sort();
      final String chatRoomId = ids.join('_');

      // Check if we already have an active stream for this chat
      if (_messageControllers.containsKey(chatRoomId)) {
        return _messageControllers[chatRoomId]!.stream;
      }

      // Create new stream controller
      final controller = StreamController<List<ChatMessage>>();
      _messageControllers[chatRoomId] = controller;

      // Set up the stream subscription
      // Listen to current monthly partition
      final partition = _getCurrentPartition();
      final subscription = _database
          .child('chat_rooms')
          .child(chatRoomId)
          .child('messages')
          .child(partition)
          .orderByChild('timestamp')
          .onValue
          .handleError((error) {
            debugPrint('Error getting messages: $error');
            controller.addError(error);
          })
          .listen((event) {
            final isFirstEvent = !_messageCache.containsKey(chatRoomId);
            final messages = _parseMessages(event.snapshot.value);
            _messageCache[chatRoomId] = messages;
            _emitMessages(chatRoomId);

            // Early in a month there may be too few messages to scroll, so
            // fetch the previous month up front.
            if (isFirstEvent && messages.length < _minInitialMessages) {
              loadMoreMessages(chatRoomId);
            }
          });

      // Store the subscription for cleanup
      _activeSubscriptions[chatRoomId] = subscription;

      return controller.stream;
    } catch (e) {
      debugPrint('Error setting up messages stream: $e');
      return Stream.value([]);
    }
  }

  List<ChatMessage> _parseMessages(Object? value) {
    if (value is! Map) return [];

    final messages = <ChatMessage>[];
    value.forEach((key, data) {
      if (data is Map) {
        try {
          final messageData = Map<String, dynamic>.from(data);
          messageData['id'] = key.toString();
          messages.add(ChatMessage.fromRealtimeDatabase(messageData));
        } catch (e) {
          debugPrint('Error parsing message: $e');
        }
      }
    });
    return messages;
  }

  /// Emit current-month and loaded historical messages together, newest first.
  void _emitMessages(String chatRoomId) {
    final controller = _messageControllers[chatRoomId];
    if (controller == null || controller.isClosed) return;

    final byId = <String, ChatMessage>{
      for (final message in [
        ...?_historicalMessages[chatRoomId],
        ...?_messageCache[chatRoomId],
      ])
        message.id: message,
    };
    controller.add(
      byId.values.toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp)),
    );
  }

  /// Load historical messages from previous partition
  Future<void> loadMoreMessages(String chatRoomId) async {
    if (currentUserId == null) return;

    try {
      // Determine next partition to load
      String partitionToLoad;
      if (_currentLoadingPartition.containsKey(chatRoomId)) {
        partitionToLoad = _getPreviousPartition(
          _currentLoadingPartition[chatRoomId]!,
        );
      } else {
        partitionToLoad = _getPreviousPartition(_getCurrentPartition());
      }

      // Stop if we go back too far (e.g. before 2024)
      if (int.parse(partitionToLoad.substring(0, 4)) < 2024) return;

      debugPrint('Loading history for $chatRoomId from $partitionToLoad');

      final snapshot =
          await _database
              .child('chat_rooms')
              .child(chatRoomId)
              .child('messages')
              .child(partitionToLoad)
              .orderByChild('timestamp')
              .limitToLast(50)
              .get();

      _historicalMessages
          .putIfAbsent(chatRoomId, () => [])
          .addAll(_parseMessages(snapshot.value));
      _emitMessages(chatRoomId);

      // Update loading pointer
      _currentLoadingPartition[chatRoomId] = partitionToLoad;
    } catch (e) {
      debugPrint('Error loading history: $e');
    }
  }

  /// Get the current user's chats, newest first.
  ///
  /// Reads the per-user index at `user_chats/{uid}`. `/chat_rooms` itself must
  /// not be queried: its rules only grant access to individual rooms.
  Stream<List<Map<String, dynamic>>> getChatRooms({int limit = 100}) {
    final uid = currentUserId;
    if (uid == null) return Stream.value([]);

    return _database
        .child('user_chats')
        .child(uid)
        .orderByChild('lastMessageTime')
        .limitToLast(limit)
        .onValue
        .asyncMap((event) async {
          final value = event.snapshot.value;
          if (value is! Map) return <Map<String, dynamic>>[];

          final entries = <String, Map<dynamic, dynamic>>{};
          value.forEach((chatRoomId, entry) {
            if (entry is Map && entry['otherUserId'] is String) {
              entries[chatRoomId.toString()] = entry;
            }
          });

          final userProfiles = await _batchFetchUserProfiles(
            entries.values.map((e) => e['otherUserId'] as String).toList(),
          );

          final chatRooms =
              entries.entries.map((e) {
                final otherUserId = e.value['otherUserId'] as String;
                final profile = userProfiles[otherUserId];
                return <String, dynamic>{
                  'id': e.key,
                  'chatRoomId': e.key,
                  'otherUserId': otherUserId,
                  'otherUsername': profile?['username'] ?? otherUserId,
                  'profileImageUrl': profile?['profileImageUrl'] ?? '',
                  'lastMessage': e.value['lastMessage'] ?? '',
                  'lastMessageTime': e.value['lastMessageTime'] ?? 0,
                  'lastSenderId': e.value['lastSenderId'] ?? '',
                  'unreadCount': _getUnreadCount(e.key),
                };
              }).toList();

          chatRooms.sort(
            (a, b) => (b['lastMessageTime'] as int).compareTo(
              a['lastMessageTime'] as int,
            ),
          );
          return chatRooms;
        });
  }

  /// Mark messages as read
  Future<void> markMessagesAsRead(String chatRoomId) async {
    try {
      if (currentUserId == null) return;

      final partition = _getCurrentPartition();
      final messagesRef = _database
          .child('chat_rooms')
          .child(chatRoomId)
          .child('messages')
          .child(partition);

      final messagesSnapshot = await messagesRef.get();

      if (messagesSnapshot.value != null) {
        final Map<dynamic, dynamic> messagesMap =
            messagesSnapshot.value as Map<dynamic, dynamic>;

        final batch = _database
            .child('chat_rooms')
            .child(chatRoomId)
            .child('messages')
            .child(partition);

        for (final entry in messagesMap.entries) {
          final messageData = entry.value as Map<dynamic, dynamic>;
          if (messageData['receiverId'] == currentUserId &&
              (messageData['isRead'] != true)) {
            await batch.child(entry.key).update({'isRead': true});
          }
        }
      }
    } catch (e) {
      debugPrint('Error marking messages as read: $e');
    }
  }

  /// Get unread message count for a chat room
  int _getUnreadCount(String chatRoomId) {
    final messages = _messageCache[chatRoomId];
    if (messages == null) return 0;

    return messages
        .where(
          (message) => message.receiverId == currentUserId && !message.isRead,
        )
        .length;
  }

  /// Trigger server notification
  Future<void> _triggerServerNotification(
    String receiverId,
    String message,
    String chatRoomId,
  ) async {
    try {
      final functions = FirebaseFunctions.instance;
      await functions.httpsCallable('sendChatNotification').call({
        'receiverId': receiverId,
        'senderId': currentUserId,
        'senderName': _auth.currentUser?.displayName ?? 'User',
        'message': message,
        'chatRoomId': chatRoomId,
      });
    } catch (e) {
      debugPrint('Error triggering server notification: $e');
    }
  }

  /// Dispose of all active streams and clean up resources
  void dispose() {
    // Cancel all active subscriptions
    for (final subscription in _activeSubscriptions.values) {
      subscription.cancel();
    }
    _activeSubscriptions.clear();

    // Close all stream controllers
    for (final controller in _messageControllers.values) {
      controller.close();
    }
    _messageControllers.clear();

    // Clear message cache
    _messageCache.clear();
    _historicalMessages.clear();
    _currentLoadingPartition.clear();
  }

  /// Dispose of a specific chat room
  void disposeChatRoom(String chatRoomId) {
    // Cancel subscription
    final subscription = _activeSubscriptions[chatRoomId];
    if (subscription != null) {
      subscription.cancel();
      _activeSubscriptions.remove(chatRoomId);
    }

    // Close controller
    final controller = _messageControllers[chatRoomId];
    if (controller != null) {
      controller.close();
      _messageControllers.remove(chatRoomId);
    }

    // Remove from cache
    _messageCache.remove(chatRoomId);
    _historicalMessages.remove(chatRoomId);
    _currentLoadingPartition.remove(chatRoomId);
  }

  /// Get cached messages for a chat room
  List<ChatMessage> getCachedMessages(String chatRoomId) {
    return _messageCache[chatRoomId] ?? [];
  }

  /// Clear all caches
  void clearCache() {
    _messageCache.clear();
  }

  /// Get cache statistics
  Map<String, dynamic> getCacheStats() {
    return {
      'activeSubscriptions': _activeSubscriptions.length,
      'messageControllers': _messageControllers.length,
      'cachedChatRooms': _messageCache.length,
      'totalCachedMessages': _messageCache.values
          .map((messages) => messages.length)
          .fold(0, (sum, length) => sum + length),
    };
  }
}

/// Extension on OptimizedChatService for batch user profile fetching
extension _BatchFetch on OptimizedChatService {
  /// Batch-fetch user profiles using Firestore whereIn (max 10 per batch)
  Future<Map<String, Map<String, dynamic>?>> _batchFetchUserProfiles(
    List<String> userIds,
  ) async {
    final Map<String, Map<String, dynamic>?> results = {};
    if (userIds.isEmpty) return results;

    // Deduplicate
    final uniqueIds = userIds.toSet().toList();

    try {
      // Firestore allows max 10 items in 'whereIn' query
      for (var i = 0; i < uniqueIds.length; i += 10) {
        final batch = uniqueIds.sublist(
          i,
          i + 10 > uniqueIds.length ? uniqueIds.length : i + 10,
        );

        final snapshot =
            await FirebaseFirestore.instance
                .collection('users')
                .where(FieldPath.documentId, whereIn: batch)
                .get();

        for (final doc in snapshot.docs) {
          results[doc.id] = doc.data();
        }
      }

      // Fill in nulls for users not found
      for (final id in uniqueIds) {
        results.putIfAbsent(id, () => null);
      }
    } catch (e) {
      debugPrint('Error batch fetching user profiles: $e');
    }

    return results;
  }
}
