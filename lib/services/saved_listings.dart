import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:buddy/services/user_doc.dart';

/// Ids this person saved, newest first, live from their user document.
class SavedListings {
  static const _fields = [
    'bookmarkedProperties',
    'bookmarkedServices',
    'bookmarkedHostels', // Older versions
  ];

  /// Null until loaded.
  static final ids = ValueNotifier<List<String>?>(null);
  static StreamSubscription<User?>? _auth;
  static StreamSubscription<Object?>? _doc;

  static void start() {
    _auth ??= FirebaseAuth.instance.authStateChanges().listen((user) {
      _doc?.cancel();
      ids.value = null;
      if (user == null) return;
      _doc = watchUserDoc().listen(
        (data) =>
            ids.value =
                {
                  for (final field in _fields)
                    if (data?[field] is List)
                      for (final id in (data![field] as List).reversed) '$id',
                }.toList(),
        onError: (Object e) => debugPrint('Could not read saved listings: $e'),
      );
    });
  }

  static bool has(String id) => ids.value?.contains(id) ?? false;

  /// The list updates at once and goes back if saving fails.
  static Future<void> toggle(String category, String id) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final add = !has(id);
    final field =
        category == 'service' ? 'bookmarkedServices' : 'bookmarkedProperties';
    await FirebaseFirestore.instance.collection('users').doc(uid).set({
      if (add)
        field: FieldValue.arrayUnion([id])
      else
        for (final f in _fields) f: FieldValue.arrayRemove([id]),
    }, SetOptions(merge: true));
  }
}
