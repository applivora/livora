import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// The signed-in user's contact details. Other members can read the user
/// document, so these live in a private one beside it.
class ContactService {
  static DocumentReference<Map<String, dynamic>>? _ref() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('private')
        .doc('contact');
  }

  static Future<({String email, String phone})> load() async {
    final data = (await _ref()?.get())?.data();
    return (
      email: '${data?['email'] ?? ''}',
      phone: '${data?['phone'] ?? ''}',
    );
  }

  /// Leaves out what is not given.
  static Future<void> save({String? email, String? phone}) async {
    if (email == null && phone == null) return;
    await _ref()?.set({
      if (email != null) 'email': email,
      if (phone != null) 'phone': phone,
    }, SetOptions(merge: true));
  }
}
