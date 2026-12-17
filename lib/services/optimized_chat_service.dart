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
  static const int _maxCacheSize = 20; // Limit memory usage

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

  /// Send a chat message with proper error handling
  Future<void> sendMessage({
    required String receiverId,
    required String content,
  }) async {
    try {
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      final message = ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        senderId: currentUserId!,
        receiverId: receiverId,
        content: content,
        timestamp: DateTime.now(),
      );

      // Create a chat room ID (sorted to ensure consistency)
      final List<String> ids = [currentUserId!, receiverId];
      ids.sort();
      final String chatRoomId = ids.join('_');

      final chatRoomRef = _database.child('chat_rooms').child(chatRoomId);
      final metadataRef = chatRoomRef.child('metadata');
      final metadataSnapshot = await metadataRef.get();

      // Always set participants at the root for query support
      await chatRoomRef.update({
        'participants': {currentUserId: true, receiverId: true},
      });

      if (metadataSnapshot.value == null) {
        // First message: create metadata with participants
        await metadataRef.set({
          'participants': {currentUserId: true, receiverId: true},
          'lastMessage': content,
          'lastMessageTime': message.timestamp.millisecondsSinceEpoch,
          'lastSenderId': currentUserId,
          'lastMessageId': '', // will update after message is sent
        });
      }

      // Add message to chat room partition
      final partition = _getCurrentPartition();
      final messageRef = chatRoomRef.child('messages').child(partition).push();
      await messageRef.set(message.toMap());

      // Update chat room metadata with last message info (do NOT overwrite participants)
      await metadataRef.update({
        'lastMessage': content,
        'lastMessageTime': message.timestamp.millisecondsSinceEpoch,
        'lastSenderId': currentUserId,
        'lastMessageId': messageRef.key,
      });

      // Trigger server-side notification (skip on web)
      if (!kIsWeb) {
        await _triggerServerNotification(receiverId, content, chatRoomId);
      }

      // Update local cache
      _updateMessageCache(chatRoomId, message);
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
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      final message = ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        senderId: currentUserId!,
        receiverId: receiverId,
        content: caption.isNotEmpty ? caption : '📷 Photo',
        timestamp: DateTime.now(),
        imageUrl: imageUrl,
        messageType: 'image',
      );

      final List<String> ids = [currentUserId!, receiverId];
      ids.sort();
      final String chatRoomId = ids.join('_');

      final chatRoomRef = _database.child('chat_rooms').child(chatRoomId);
      final metadataRef = chatRoomRef.child('metadata');
      final metadataSnapshot = await metadataRef.get();

      await chatRoomRef.update({
        'participants': {currentUserId: true, receiverId: true},
      });

      if (metadataSnapshot.value == null) {
        await metadataRef.set({
          'participants': {currentUserId: true, receiverId: true},
          'lastMessage': caption.isNotEmpty ? caption : '📷 Photo',
          'lastMessageTime': message.timestamp.millisecondsSinceEpoch,
          'lastSenderId': currentUserId,
          'lastMessageId': '',
        });
      }

      final partition = _getCurrentPartition();
      final messageRef = chatRoomRef.child('messages').child(partition).push();
      await messageRef.set(message.toMap());

      await metadataRef.update({
        'lastMessage': caption.isNotEmpty ? caption : '📷 Photo',
        'lastMessageTime': message.timestamp.millisecondsSinceEpoch,
        'lastSenderId': currentUserId,
        'lastMessageId': messageRef.key,
      });

      if (!kIsWeb) {
        await _triggerServerNotification(receiverId, '📷 Photo', chatRoomId);
      }

      _updateMessageCache(chatRoomId, message);
    } catch (e) {
      debugPrint('Error sending image message: $e');
      rethrow;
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
            if (event.snapshot.value == null) {
              controller.add([]);
              return;
            }

            final Map<dynamic, dynamic> messagesMap =
                event.snapshot.value as Map<dynamic, dynamic>;

            final List<ChatMessage> messages = [];
            messagesMap.forEach((key, value) {
              if (value is Map) {
                try {
                  final messageData = Map<String, dynamic>.from(value);
                  messageData['id'] = key.toString();
                  messages.add(ChatMessage.fromRealtimeDatabase(messageData));
                } catch (e) {
                  debugPrint('Error parsing message: $e');
                }
              }
            });

            // Sort by timestamp (newest first)
            messages.sort((a, b) => b.timestamp.compareTo(a.timestamp));

            // Update cache
            _messageCache[chatRoomId] = messages;

            // Emit messages
            controller.add(messages);
          });

      // Store the subscription for cleanup
      _activeSubscriptions[chatRoomId] = subscription;

      return controller.stream;
    } catch (e) {
      debugPrint('Error setting up messages stream: $e');
      return Stream.value([]);
    }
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

      if (snapshot.value != null && snapshot.value is Map) {
        final Map<dynamic, dynamic> messagesMap =
            snapshot.value as Map<dynamic, dynamic>;
        final List<ChatMessage> history = [];

        messagesMap.forEach((key, value) {
          if (value is Map) {
            try {
              final messageData = Map<String, dynamic>.from(value);
              messageData['id'] = key.toString();
              history.add(ChatMessage.fromRealtimeDatabase(messageData));
            } catch (e) {
              debugPrint('Error parsing history message: $e');
            }
          }
        });

        history.sort((a, b) => b.timestamp.compareTo(a.timestamp));

        // Add to historical cache
        if (!_historicalMessages.containsKey(chatRoomId)) {
          _historicalMessages[chatRoomId] = [];
        }
        _historicalMessages[chatRoomId]!.addAll(history);

        // Update controller with combined messages (Current + History)
        final controller = _messageControllers[chatRoomId];
        if (controller != null && _messageCache.containsKey(chatRoomId)) {
          final allMessages = [
            ..._messageCache[chatRoomId]!,
            ..._historicalMessages[chatRoomId]!,
          ];
          // Sort again to be safe
          allMessages.sort((a, b) => b.timestamp.compareTo(a.timestamp));

          // Remove duplicates
          final uniqueMessages = <String, ChatMessage>{};
          for (var msg in allMessages) {
            uniqueMessages.putIfAbsent(msg.id, () => msg);
          }

          controller.add(uniqueMessages.values.toList());
        }
      }

      // Update loading pointer
      _currentLoadingPartition[chatRoomId] = partitionToLoad;
    } catch (e) {
      debugPrint('Error loading history: $e');
    }
  }

  /// Get all chat rooms for current user with pagination
  Stream<List<Map<String, dynamic>>> getChatRooms({int limit = 20}) {
    if (currentUserId == null) return Stream.value([]);

    try {
      return _database
          .child('chat_rooms')
          .orderByChild('metadata/participants/$currentUserId')
          .equalTo(true)
          .onValue
          .handleError((error) {
            debugPrint('Error getting chat rooms: $error');
            return <Map<String, dynamic>>[];
          })
          .asyncMap((event) async {
            if (event.snapshot.value == null) return <Map<String, dynamic>>[];

            final Map<dynamic, dynamic> chatRoomsMap =
                event.snapshot.value as Map<dynamic, dynamic>;

            // First pass: collect all chat room metadata and other user IDs
            final List<_ChatRoomEntry> entries = [];

            for (final entry in chatRoomsMap.entries) {
              final chatRoomId = entry.key;
              final chatRoomData = entry.value;

              if (chatRoomData is Map) {
                final metadata =
                    chatRoomData['metadata'] as Map<dynamic, dynamic>?;
                if (metadata != null) {
                  final participants =
                      metadata['participants'] as Map<dynamic, dynamic>?;
                  if (participants != null &&
                      participants[currentUserId] == true) {
                    final otherUserId =
                        participants.keys
                            .where((id) => id != currentUserId)
                            .firstOrNull;

                    if (otherUserId != null) {
                      entries.add(
                        _ChatRoomEntry(
                          chatRoomId: chatRoomId.toString(),
                          otherUserId: otherUserId.toString(),
                          metadata: metadata,
                          participants: participants,
                        ),
                      );
                    }
                  }
                }
              }
            }

            // PERFORMANCE FIX: Batch-fetch all user profiles at once instead of N+1
            final otherUserIds = entries.map((e) => e.otherUserId).toList();
            final userProfiles = await _batchFetchUserProfiles(otherUserIds);

            // Second pass: build chat room list with fetched profiles
            final List<Map<String, dynamic>> chatRooms = [];
            for (final entry in entries) {
              final profile = userProfiles[entry.otherUserId];
              chatRooms.add({
                'id': entry.chatRoomId,
                'chatRoomId': entry.chatRoomId,
                'otherUserId': entry.otherUserId,
                'otherUsername': profile?['username'] ?? entry.otherUserId,
                'profileImageUrl': profile?['profileImageUrl'] ?? '',
                'lastMessage': entry.metadata['lastMessage'] ?? '',
                'lastMessageTime': entry.metadata['lastMessageTime'] ?? 0,
                'lastSenderId': entry.metadata['lastSenderId'] ?? '',
                'unreadCount': _getUnreadCount(entry.chatRoomId),
                'participants': entry.participants,
              });
            }

            // Sort by last message time (newest first)
            chatRooms.sort(
              (a, b) => (b['lastMessageTime'] as int).compareTo(
                a['lastMessageTime'] as int,
              ),
            );

            return chatRooms;
          });
    } catch (e) {
      debugPrint('Error setting up chat rooms stream: $e');
      return Stream.value([]);
    }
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

  /// Update message cache
  void _updateMessageCache(String chatRoomId, ChatMessage message) {
    if (!_messageCache.containsKey(chatRoomId)) {
      _messageCache[chatRoomId] = [];
    }

    _messageCache[chatRoomId]!.insert(0, message);

    // Maintain cache size limit
    if (_messageCache[chatRoomId]!.length > _maxCacheSize) {
      _messageCache[chatRoomId] =
          _messageCache[chatRoomId]!.take(_maxCacheSize).toList();
    }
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

/// Helper class for two-pass chat room processing
class _ChatRoomEntry {
  final String chatRoomId;
  final String otherUserId;
  final Map<dynamic, dynamic> metadata;
  final Map<dynamic, dynamic> participants;

  _ChatRoomEntry({
    required this.chatRoomId,
    required this.otherUserId,
    required this.metadata,
    required this.participants,
  });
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
