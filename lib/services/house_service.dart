import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:buddy/models/house.dart';

/// Shared homes. Only members can read one; the code lets a person join.
class HouseService {
  static final _houses = FirebaseFirestore.instance.collection('houses');

  static String get _me => FirebaseAuth.instance.currentUser!.uid;

  static DocumentReference<Map<String, dynamic>> _doc(House h) =>
      _houses.doc(h.id);

  /// The home this person is in, or null.
  static Stream<House?> mine() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return Stream.value(null);
    return _houses
        .where('memberIds', arrayContains: uid)
        .limit(1)
        .snapshots()
        .map((s) {
          final doc = s.docs.firstOrNull;
          return doc == null ? null : House.fromMap(doc.id, doc.data());
        });
  }

  static Stream<List<Expense>> expenses(House h) => _doc(h)
      .collection('expenses')
      .orderBy('at', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) Expense.fromMap(d.id, d.data())]);

  static Stream<List<Chore>> chores(House h) => _doc(h)
      .collection('chores')
      .orderBy('title')
      .snapshots()
      .map((s) => [for (final d in s.docs) Chore.fromMap(d.id, d.data())]);

  /// Easy to read aloud: no 0, O, 1, I or L.
  static String _code() {
    const letters = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    return [
      for (var i = 0; i < 8; i++) letters[random.nextInt(letters.length)],
    ].join();
  }

  static Map<String, dynamic> _rent(int? amount, int? day) => {
    'rentAmount': amount,
    'rentDay': day,
  };

  static Future<void> create({
    required String name,
    required String myName,
    int? rentAmount,
    int? rentDay,
  }) => _houses.doc(_code()).set({
    'name': name,
    'memberIds': [_me],
    'names': {_me: myName},
    ..._rent(rentAmount, rentDay),
    'rentFrom': rentDay == null ? '' : rentStart(rentDay, DateTime.now()),
    'createdAt': FieldValue.serverTimestamp(),
  });

  static Future<void> edit(
    House h, {
    required String name,
    int? rentAmount,
    int? rentDay,
  }) => _doc(h).update({
    'name': name,
    ..._rent(rentAmount, rentDay),
    if (rentDay != null && h.rentDay == null)
      'rentFrom': rentStart(rentDay, DateTime.now()),
  });

  static Future<void> join(String code, String myName) =>
      _houses.doc(code.trim().toUpperCase()).update({
        'memberIds': FieldValue.arrayUnion([_me]),
        'names.$_me': myName,
      });

  static Future<void> leave(House h) => _doc(h).update({
    'memberIds': FieldValue.arrayRemove([_me]),
  });

  static Future<void> setRentPaid(House h, String month, bool paid) =>
      _doc(h).update({
        'rentPaid.$month':
            paid ? FieldValue.arrayUnion([_me]) : FieldValue.arrayRemove([_me]),
      });

  static Future<void> addExpense(House h, Expense e) => _doc(h)
      .collection('expenses')
      .add({...e.toMap(), 'addedBy': _me, 'at': FieldValue.serverTimestamp()});

  static Future<void> deleteExpense(House h, Expense e) =>
      _doc(h).collection('expenses').doc(e.id).delete();

  static Future<void> addChore(House h, String title) =>
      _doc(h).collection('chores').add({'title': title, 'turn': 0});

  /// Done by this person, and on to the one after whoever was next.
  static Future<void> finishChore(House h, Chore c) =>
      _doc(h).collection('chores').doc(c.id).update({
        'turn': (c.turn + 1) % h.memberIds.length,
        'doneAt': FieldValue.serverTimestamp(),
        'doneBy': _me,
      });

  static Future<void> deleteChore(House h, Chore c) =>
      _doc(h).collection('chores').doc(c.id).delete();
}
