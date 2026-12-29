import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class VerificationStatus {
  final bool emailVerified;
  final bool phoneVerified;
  final bool idVerified;
  final String idStatus; // 'none', 'pending', 'verified', 'rejected'

  const VerificationStatus({
    this.emailVerified = false,
    this.phoneVerified = false,
    this.idVerified = false,
    this.idStatus = 'none',
  });

  bool get isVerified => emailVerified || phoneVerified || idVerified;
}

class VerificationService {
  static final VerificationService _instance = VerificationService._internal();
  factory VerificationService() => _instance;
  VerificationService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<VerificationStatus> getVerificationStatusStream([
    String? targetUserId,
  ]) {
    final uid = targetUserId ?? _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      return Stream.value(const VerificationStatus());
    }

    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      if (!doc.exists) {
        final isMe = uid == _auth.currentUser?.uid;
        return VerificationStatus(
          emailVerified: isMe && (_auth.currentUser?.emailVerified == true),
          phoneVerified:
              isMe &&
              (_auth.currentUser?.phoneNumber != null &&
                  _auth.currentUser!.phoneNumber!.isNotEmpty),
        );
      }
      final data = doc.data() ?? {};
      return VerificationStatus(
        emailVerified: data['emailVerified'] == true,
        phoneVerified:
            data['phoneVerified'] == true ||
            (data['phone'] != null && data['phone'].toString().isNotEmpty),
        idVerified: data['idVerified'] == true,
        idStatus: data['idStatus'] ?? 'none',
      );
    });
  }

  Future<void> markEmailVerified() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await _firestore.collection('users').doc(user.uid).set({
      'emailVerified': true,
      'verifiedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> submitIdVerification(String idType, String documentPath) async {
    final user = _auth.currentUser;
    if (user == null) return;
    await _firestore.collection('users').doc(user.uid).set({
      'idStatus': 'verified', // Set to verified directly for user flow testing
      'idVerified': true,
      'idType': idType,
      'idDocumentPath': documentPath,
      'verifiedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
