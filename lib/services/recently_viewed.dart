import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Places opened on this phone, newest first. Kept per account, never uploaded.
class RecentlyViewed {
  static const _max = 8;
  static final changes = ValueNotifier(0);

  static String? get _key {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null ? null : 'recently_viewed_$uid';
  }

  static Future<void> add(String category, String id) async {
    final key = _key;
    if (key == null || id.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final entry = '$category|$id';
    final old = prefs.getStringList(key) ?? const [];
    await prefs.setStringList(key, [
      entry,
      ...old.where((e) => e != entry).take(_max - 1),
    ]);
    changes.value++;
  }

  /// The ones that can still be opened.
  static Future<List<(String, Map<String, dynamic>)>> load() async {
    final key = _key;
    if (key == null) return const [];
    final prefs = await SharedPreferences.getInstance();
    final found = await Future.wait([
      for (final entry in prefs.getStringList(key) ?? const <String>[])
        _get(entry.split('|').first, entry.split('|').last),
    ]);
    return [
      for (final f in found)
        if (f != null) f,
    ];
  }

  static Future<(String, Map<String, dynamic>)?> _get(
    String category,
    String id,
  ) async {
    try {
      final doc =
          await FirebaseFirestore.instance.collection('listings').doc(id).get();
      final data = doc.data();
      if (data == null || data['visibility'] != true) return null;
      return (category, {...data, 'id': id});
    } catch (_) {
      return null; // Hidden since
    }
  }
}
