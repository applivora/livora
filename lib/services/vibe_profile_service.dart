import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:buddy/services/vibe_match_service.dart';

/// Reads and writes `vibe_profiles/{uid}`, cached for the session.
class VibeProfileService {
  static final _instance = VibeProfileService._();
  factory VibeProfileService() => _instance;
  VibeProfileService._();

  final Map<String, VibeProfile?> _cache = {};

  /// Bumped when the signed-in user's vibe changes.
  final ValueNotifier<int> changes = ValueNotifier(0);

  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('vibe_profiles');

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  Future<VibeProfile?> mine() async {
    final uid = _uid;
    if (uid == null) return null;
    return (await fetchMany([uid]))[uid];
  }

  Future<Map<String, VibeProfile?>> fetchMany(Iterable<String> uids) async {
    final missing =
        uids
            .where((u) => u.isNotEmpty && !_cache.containsKey(u))
            .toSet()
            .toList();
    for (var i = 0; i < missing.length; i += 10) {
      final batch = missing.skip(i).take(10).toList();
      final result =
          await _col.where(FieldPath.documentId, whereIn: batch).get();
      for (final uid in batch) {
        _cache[uid] = null;
      }
      for (final doc in result.docs) {
        _cache[doc.id] = VibeProfile.fromMap(doc.data());
      }
    }
    return {for (final u in uids) u: _cache[u]};
  }

  Future<void> save(Map<String, int> answers, List<String> dealbreakers) async {
    final uid = _uid;
    if (uid == null) throw StateError('Not signed in');
    await _col.doc(uid).set({
      'v': 1,
      'answers': answers,
      'dealbreakers': dealbreakers,
      'tags': vibeFilterTags(answers),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    _cache[uid] = VibeProfile(answers: answers, dealbreakers: dealbreakers);
    changes.value++;
  }

  Future<void> delete() async {
    final uid = _uid;
    if (uid == null) return;
    await _col.doc(uid).delete();
    _cache[uid] = null;
    changes.value++;
  }

  /// Tags to copy onto a new flatmate post.
  Future<List<String>> myTags() async {
    final profile = await mine();
    return profile == null ? const [] : vibeFilterTags(profile.answers);
  }

  /// Coarse match band for analytics, never the answers themselves.
  Future<String?> bandWith(String otherUid) async {
    final me = await mine();
    final other = (await fetchMany([otherUid]))[otherUid];
    if (me == null || other == null) return null;
    final score = vibeScore(me, other);
    return score == null ? null : vibeLabel(score).substring(2).trim();
  }
}
