import 'dart:typed_data';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

// Global navigator key for handling notification navigation
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class FirebaseApi {
  final _firebaseMessaging = FirebaseMessaging.instance;
  final _localNotifications = FlutterLocalNotificationsPlugin();
  final _database = FirebaseDatabase.instance.ref();
  final _auth = FirebaseAuth.instance;

  // Current chat room tracking
  String? _currentChatRoomId;
  bool _isInChatScreen = false;

  // Notification channels
  static const String _chatChannelId = 'chat_notifications';
  static const String _chatChannelName = 'Chat Messages';
  static const String _chatChannelDescription =
      'Notifications for new chat messages';

  static const String _generalChannelId = 'general_notifications';
  static const String _generalChannelName = 'General Notifications';
  static const String _generalChannelDescription = 'General app notifications';

  // Notification IDs
  static const int _chatNotificationId = 1000;
  static const int _generalNotificationId = 2000;

  // Singleton pattern
  static final FirebaseApi _instance = FirebaseApi._internal();
  factory FirebaseApi() => _instance;
  FirebaseApi._internal();

  // Getters for external access
  static FirebaseApi get instance => _instance;

  // Methods to track chat state
  void setCurrentChatRoom(String? chatRoomId) {
    _currentChatRoomId = chatRoomId;
    _isInChatScreen = chatRoomId != null;
    _updateUserOnlineStatus(chatRoomId);
  }

  void setChatScreenState(bool isInChat) {
    _isInChatScreen = isInChat;
    if (!isInChat) {
      _updateUserOnlineStatus(null);
    }
  }

  // Update user's online status in Firestore
  Future<void> _updateUserOnlineStatus(String? chatRoomId) async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({
              'isOnline': chatRoomId != null,
              'currentChatRoom': chatRoomId,
              'lastSeen': FieldValue.serverTimestamp(),
            });
      }
    } catch (e) {
      debugPrint('Error updating user online status: $e');
    }
  }

  // Method to check if notifications are initialized
  bool _notificationsInitialized = false;
  bool get notificationsInitialized => _notificationsInitialized;

  // Method to reinitialize notifications if needed
  Future<void> reinitializeNotifications() async {
    debugPrint('Reinitializing notifications...');
    _notificationsInitialized = false;
    await initNotifications();
  }

  Future<void> initNotifications() async {
    try {
      debugPrint('Initializing notifications...');

      // Skip mobile-specific features on web
      if (kIsWeb) {
        debugPrint(
          'Running on web - skipping mobile-specific notification features',
        );
        _notificationsInitialized = true;
        return;
      }

      // Request permissions with timeout
      final settings = await _firebaseMessaging
          .requestPermission(
            alert: true,
            badge: true,
            sound: true,
            provisional: false,
          )
          .timeout(const Duration(seconds: 5));

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        debugPrint('User granted permission');
      } else {
        debugPrint('User declined or has not accepted permission');
      }

      // Get FCM token with timeout
      String? fCMToken;
      try {
        fCMToken = await _firebaseMessaging.getToken().timeout(
          const Duration(seconds: 10),
        );
        debugPrint('FCM Token obtained successfully');
      } catch (e) {
        debugPrint('Error getting FCM token: $e');
        fCMToken = null;
      }

      // Save FCM token to user's profile (non-blocking)
      if (fCMToken != null && _auth.currentUser != null) {
        _saveFCMToken(fCMToken).catchError((e) {
          debugPrint('Error saving FCM token: $e');
        });
      }

      // Create notification channels (non-blocking)
      _createNotificationChannels().catchError((e) {
        debugPrint('Error creating notification channels: $e');
      });

      // Initialize local notifications (non-blocking)
      _initializeLocalNotifications().catchError((e) {
        debugPrint('Error initializing local notifications: $e');
      });

      // Set up message handlers (non-blocking)
      _setupMessageHandlers();

      // Listen for token refresh
      _firebaseMessaging.onTokenRefresh.listen(_saveFCMToken);

      // Listen for authentication state changes
      _auth.authStateChanges().listen(_handleAuthStateChange);

      // Set up chat message listeners if user is already authenticated
      if (_auth.currentUser != null) {
        _setupChatMessageListeners();
      }

      debugPrint('Notifications initialized successfully');
      _notificationsInitialized = true;
    } catch (e) {
      debugPrint('Error initializing notifications: $e');
      _notificationsInitialized = false;
      // Don't rethrow - let the app continue without notifications
    }
  }

  Future<void> _createNotificationChannels() async {
    try {
      // Skip on web platform
      if (kIsWeb) {
        debugPrint('Skipping notification channel creation on web');
        return;
      }

      // Chat notifications channel (high priority)
      final androidChatChannel = AndroidNotificationChannel(
        _chatChannelId,
        _chatChannelName,
        description: _chatChannelDescription,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 250, 250, 250]),
        showBadge: true,
      );

      // General notifications channel
      final androidGeneralChannel = AndroidNotificationChannel(
        _generalChannelId,
        _generalChannelName,
        description: _generalChannelDescription,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
        showBadge: true,
      );

      // Create channels
      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(androidChatChannel);

      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(androidGeneralChannel);

      debugPrint('Notification channels created successfully');
    } catch (e) {
      debugPrint('Error creating notification channels: $e');
    }
  }

  Future<void> _initializeLocalNotifications() async {
    try {
      // Skip on web platform
      if (kIsWeb) {
        debugPrint('Skipping local notifications initialization on web');
        return;
      }

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const initializationSettings = InitializationSettings(
        android: androidInit,
        iOS: iosInit,
      );

      await _localNotifications.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      debugPrint('Local notifications initialized successfully');
    } catch (e) {
      debugPrint('Error initializing local notifications: $e');
    }
  }

  Future<void> _saveFCMToken(String token) async {
    try {
      // Skip FCM token saving on web platform
      if (kIsWeb) {
        debugPrint('Skipping FCM token saving on web');
        return;
      }

      final user = _auth.currentUser;
      if (user != null) {
        // Save to Realtime Database with timeout
        await _database
            .child('users')
            .child(user.uid)
            .update({
              'fcmToken': token,
              'lastTokenUpdate': DateTime.now().millisecondsSinceEpoch,
            })
            .timeout(const Duration(seconds: 5));

        // Save to Firestore for Cloud Functions
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'fcmToken': token,
          'lastTokenUpdate': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        // Save to SharedPreferences for offline access
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('fcm_token', token);

        debugPrint('FCM token saved successfully');
      }
    } catch (e) {
      debugPrint('Error saving FCM token: $e');
      // Don't rethrow - this is not critical for app functionality
    }
  }

  void _setupMessageHandlers() {
    try {
      // Skip on web platform
      if (kIsWeb) {
        debugPrint('Skipping message handlers setup on web');
        return;
      }

      // Handle foreground messages
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

      // Handle background message taps
      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

      // Handle notification taps when app is terminated
      FirebaseMessaging.instance
          .getInitialMessage()
          .then((initialMessage) {
            if (initialMessage != null) {
              _handleNotificationTap(initialMessage);
            }
          })
          .catchError((e) {
            debugPrint('Error getting initial message: $e');
          });

      debugPrint('Message handlers set up successfully');
    } catch (e) {
      debugPrint('Error setting up message handlers: $e');
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('Got a message whilst in the foreground!');
    debugPrint('Message data: ${message.data}');

    if (message.notification != null) {
      debugPrint(
        'Message also contained a notification: ${message.notification}',
      );
    }

    // Handle chat messages specifically
    if (message.data['type'] == 'chat_message') {
      _handleChatMessageNotification(message);
    } else {
      _showGeneralNotification(message);
    }
  }

  void _handleChatMessageNotification(RemoteMessage message) {
    final data = message.data;
    final senderId = data['senderId'];
    final senderName = data['senderName'] ?? 'Unknown User';
    final messageContent = data['message'] ?? 'New message';
    final chatRoomId = data['chatRoomId'];

    // Don't show notification if user is in the same chat
    if (_isUserInChat(chatRoomId)) {
      return;
    }

    // Check user notification settings
    _checkAndShowNotification(
      senderId: senderId,
      senderName: senderName,
      message: messageContent,
      chatRoomId: chatRoomId,
    );
  }

  void _showGeneralNotification(RemoteMessage message) {
    final notification = message.notification;
    if (notification != null) {
      _localNotifications.show(
        _generalNotificationId + notification.hashCode,
        notification.title,
        notification.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _generalChannelId,
            _generalChannelName,
            channelDescription: _generalChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: json.encode(message.data),
      );
    }
  }

  void _handleNotificationTap(RemoteMessage message) {
    debugPrint('Notification tapped: ${message.data}');

    final data = message.data;
    if (data['type'] == 'chat_message') {
      _navigateToChat(data);
    }
    // Add other navigation logic here
  }

  void _onNotificationTapped(NotificationResponse response) {
    debugPrint('Local notification tapped: ${response.payload}');

    if (response.payload != null) {
      final data = json.decode(response.payload!);
      if (data['type'] == 'chat_message') {
        _navigateToChat(data);
      }
    }
  }

  void _navigateToChat(Map<String, dynamic> data) {
    final senderId = data['senderId'];
    final senderName = data['senderName'] ?? 'User';

    if (senderId != null && navigatorKey.currentState != null) {
      // Navigate to chat screen
      navigatorKey.currentState!.pushNamed(
        '/chat',
        arguments: {'otherUserId': senderId, 'otherUserName': senderName},
      );
    }
  }

  bool _isUserInChat(String? chatRoomId) {
    // Check if user is currently in the chat room
    return _isInChatScreen && _currentChatRoomId == chatRoomId;
  }

  Future<void> _checkAndShowNotification({
    required String? senderId,
    required String senderName,
    required String message,
    required String? chatRoomId,
  }) async {
    try {
      // Get user notification settings
      final settings = await getUserNotificationSettings();
      if (!settings['chatNotifications']) {
        return; // User has disabled chat notifications
      }

      // Show notification
      _localNotifications.show(
        _chatNotificationId + (senderId?.hashCode ?? 0),
        senderName,
        message,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _chatChannelId,
            _chatChannelName,
            channelDescription: _chatChannelDescription,
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            color: const Color(0xFF3B82F6),
            enableVibration: settings['vibrationEnabled'],
            vibrationPattern:
                settings['vibrationEnabled']
                    ? Int64List.fromList([0, 250, 250, 250])
                    : null,
            category: AndroidNotificationCategory.message,
            styleInformation: BigTextStyleInformation(message),
            groupKey: 'chat_messages',
            groupAlertBehavior: GroupAlertBehavior.all,
            autoCancel: true,
            ongoing: false,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: settings['soundEnabled'],
            categoryIdentifier: 'chat_message',
          ),
        ),
        payload: json.encode({
          'type': 'chat_message',
          'senderId': senderId,
          'senderName': senderName,
          'chatRoomId': chatRoomId,
          'message': message,
        }),
      );
    } catch (e) {
      debugPrint('Error showing notification: $e');
    }
  }

  void _setupChatMessageListeners() {
    try {
      // Skip on web platform
      if (kIsWeb) {
        debugPrint('Skipping chat message listeners setup on web');
        return;
      }

      final user = _auth.currentUser;
      if (user == null) return;

      // PERFORMANCE FIX: Listen only to chat rooms where this user is a participant
      // instead of downloading the entire chat_rooms node
      _database
          .child('chat_rooms')
          .orderByChild('metadata/participants/${user.uid}')
          .equalTo(true)
          .onValue
          .listen(
            (event) async {
              if (event.snapshot.value != null) {
                final chatRooms = event.snapshot.value as Map<dynamic, dynamic>;
                for (final entry in chatRooms.entries) {
                  final chatRoomId = entry.key;
                  final chatRoomData = entry.value;
                  if (chatRoomData is Map) {
                    final metadata =
                        chatRoomData['metadata'] as Map<dynamic, dynamic>?;
                    if (metadata != null) {
                      final participants = Map<String, dynamic>.from(
                        metadata['participants'] ?? {},
                      );
                      if (participants[user.uid] == true) {
                        final lastSenderId =
                            metadata['lastSenderId'] as String?;
                        final lastMessage = metadata['lastMessage'] as String?;
                        final lastMessageTime =
                            metadata['lastMessageTime'] as int?;

                        // Only show notification if:
                        // 1. Last sender is not the current user (not our own message)
                        // 2. Message is recent (within last 10 seconds)
                        // 3. User is not currently in this chat
                        if (lastSenderId != null &&
                            lastSenderId != user.uid &&
                            lastMessageTime != null &&
                            DateTime.now().millisecondsSinceEpoch -
                                    lastMessageTime <
                                10000 &&
                            !_isUserInChat(chatRoomId.toString())) {
                          // Fetch sender's username from Firestore
                          String senderName = 'User';
                          try {
                            final doc =
                                await FirebaseFirestore.instance
                                    .collection('users')
                                    .doc(lastSenderId)
                                    .get();
                            if (doc.exists) {
                              final data = doc.data();
                              senderName =
                                  data?['username'] ??
                                  data?['displayName'] ??
                                  'User';
                            }
                          } catch (_) {}

                          debugPrint(
                            'Showing notification for message in $chatRoomId',
                          );
                          _checkAndShowNotification(
                            senderId: lastSenderId,
                            senderName: senderName,
                            message: lastMessage ?? 'New message',
                            chatRoomId: chatRoomId.toString(),
                          );
                        }
                      }
                    }
                  }
                }
              }
            },
            onError: (error) {
              debugPrint('Error listening to chat rooms: $error');
            },
          );

      debugPrint('Chat message listeners set up successfully');
    } catch (e) {
      debugPrint('Error setting up chat message listeners: $e');
    }
  }

  void _handleAuthStateChange(User? user) {
    if (user != null) {
      // User signed in
      debugPrint('User signed in: ${user.uid}');
      // Get and save FCM token for the new user
      _firebaseMessaging.getToken().then((token) {
        if (token != null) {
          _saveFCMToken(token);
        }
      });
    } else {
      // User signed out
      debugPrint('User signed out');
      setCurrentChatRoom(null);
      setChatScreenState(false);
      clearAllNotifications();
    }
  }

  // Public methods for external use
  Future<void> sendChatNotification({
    required String receiverId,
    required String senderName,
    required String message,
    required String chatRoomId,
  }) async {
    try {
      debugPrint('Sending chat notification to $receiverId');

      // Send notification directly via Cloud Function without saving to Firestore
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('sendChatNotification');

      await callable.call({
        'receiverId': receiverId,
        'senderId': _auth.currentUser?.uid,
        'senderName': senderName,
        'message': message,
        'chatRoomId': chatRoomId,
      });

      debugPrint('Chat notification sent successfully');
    } catch (e) {
      debugPrint('Error in sendChatNotification: $e');
    }
  }

  Future<void> updateUserNotificationSettings({
    required bool chatNotifications,
    required bool soundEnabled,
    required bool vibrationEnabled,
  }) async {
    final user = _auth.currentUser;
    if (user != null) {
      // Write to Firestore user_settings
      await FirebaseFirestore.instance
          .collection('user_settings')
          .doc(user.uid)
          .set({
            'notifications_enabled': chatNotifications,
            'sound_enabled': soundEnabled,
            'vibration_enabled': vibrationEnabled,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    }
  }

  Future<Map<String, dynamic>> getUserNotificationSettings() async {
    final user = _auth.currentUser;
    if (user != null) {
      final doc =
          await FirebaseFirestore.instance
              .collection('user_settings')
              .doc(user.uid)
              .get();
      if (doc.exists) {
        final data = doc.data();
        return {
          'chatNotifications': data?['notifications_enabled'] ?? true,
          'soundEnabled': data?['sound_enabled'] ?? true,
          'vibrationEnabled': data?['vibration_enabled'] ?? true,
        };
      }
    }
    return {
      'chatNotifications': true,
      'soundEnabled': true,
      'vibrationEnabled': true,
    };
  }

  // Method to clear all notifications
  Future<void> clearAllNotifications() async {
    // Skip on web platform
    if (kIsWeb) {
      debugPrint('Skipping clear all notifications on web');
      return;
    }

    await _localNotifications.cancelAll();
  }

  // Method to clear specific chat notifications
  Future<void> clearChatNotifications(String senderId) async {
    // Skip on web platform
    if (kIsWeb) {
      debugPrint('Skipping clear chat notifications on web');
      return;
    }

    await _localNotifications.cancel(_chatNotificationId + senderId.hashCode);
  }

  // Method to get notification badge count
  Future<int> getNotificationBadgeCount() async {
    // This would need to be implemented based on your app's requirements
    return 0;
  }

  // Method to update notification badge count
  Future<void> updateNotificationBadgeCount(int count) async {
    // This would need to be implemented based on your app's requirements
  }

  /// Sends a local test notification to verify notification permissions and channel settings.
  Future<void> showTestNotification() async {
    if (kIsWeb) {
      debugPrint('Local notifications not supported on web platform');
      return;
    }

    await _localNotifications.show(
      9999,
      'Test Notification',
      'This is a test notification from Livora!',
      NotificationDetails(
        android: AndroidNotificationDetails(
          _generalChannelId,
          _generalChannelName,
          channelDescription: _generalChannelDescription,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }
}
