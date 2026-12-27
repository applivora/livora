import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// The user's self-declared age, kept private.
class AgeService {
  static DocumentReference<Map<String, dynamic>>? _ref() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('private')
        .doc('age');
  }

  static Future<int?> age() async => (await _ref()?.get())?.data()?['age'];

  static Future<void> setAge(int age) async {
    await _ref()?.set({'age': age, 'updatedAt': FieldValue.serverTimestamp()});
  }
}
