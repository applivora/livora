import 'package:cloud_firestore/cloud_firestore.dart';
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
/// This is a soft limit: the count lives in a document its owner can write.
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

  /// Call once the first message of a counted conversation has been sent.
  static Future<void> recordStart(String otherUid) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final ref = _quotaRef(uid);
    final remaining = await FirebaseFirestore.instance.runTransaction((
      tx,
    ) async {
      final quota = ChatQuota.read(
        (await tx.get(ref)).data(),
        DateTime.now(),
      ).started(otherUid);
      tx.set(ref, quota.toMap());
      return quota.remaining;
    });
    await AnalyticsService.log('free_chat_used', {'remaining': remaining});
  }
}
