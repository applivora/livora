import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:buddy/services/server.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:buddy/models/chat_quota.dart';
import 'package:buddy/services/analytics_service.dart';
import 'package:buddy/services/optimized_chat_service.dart';
import 'package:buddy/services/user_repository.dart';

class ChatAccess {
  /// No message has ever been sent between these two people.
  final bool isNew;

  /// Free chats left this month, or null when the limit does not apply.
  final int? remaining;
  final bool allowed;

  const ChatAccess({required this.isNew, this.remaining, this.allowed = true});
}

/// Decides who may start a conversation. Reading and replying are always free.
///
/// [check] is only for showing the limit. [start] is what decides.
class ChatAccessService {
  static DocumentReference<Map<String, dynamic>> _quotaRef(String uid) =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('private')
          .doc('chat_quota');

  static Future<ChatAccess> check(String otherUid) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const ChatAccess(isNew: true, allowed: false);

    final room = OptimizedChatService.chatRoomIdFor(uid, otherUid);
    final metadata =
        await FirebaseDatabase.instance.ref('chat_rooms/$room/metadata').get();
    if (metadata.exists) return const ChatAccess(isNew: false);

    if (await UserRepository.hasActivePlan() ||
        await UserRepository.hasActiveListing()) {
      return const ChatAccess(isNew: true);
    }
    final quota = ChatQuota.read(
      (await _quotaRef(uid).get()).data(),
      DateTime.now(),
    );
    return ChatAccess(
      isNew: true,
      remaining: quota.remaining,
      allowed: quota.canStart(otherUid),
    );
  }

  /// Asks the server to open the conversation. It counts new ones, and the
  /// chat rules refuse messages in a conversation it has not opened.
  static Future<ChatAccess> start(String otherUid) async {
    try {
      final result = await callServer<Map<Object?, Object?>>('startChat', {
        'otherUserId': otherUid,
      });
      final remaining = (result.data['remaining'] as num?)?.toInt();
      if (remaining != null) {
        AnalyticsService.log('free_chat_used', {'remaining': remaining});
      }
      return ChatAccess(
        isNew: result.data['isNew'] == true,
        remaining: remaining,
      );
    } on FirebaseFunctionsException catch (e) {
      if (e.code != 'resource-exhausted') rethrow;
      return const ChatAccess(isNew: true, remaining: 0, allowed: false);
    }
  }
}
