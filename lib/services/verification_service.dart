import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:buddy/services/server.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show Uint8List, debugPrint;
import 'package:buddy/services/contact_service.dart';

class VerificationStatus {
  final bool emailVerified;
  final bool phoneVerified;
  final bool idVerified;
  final String idStatus; // 'none', 'pending', 'verified', 'rejected'

  /// True once an admin has looked at the ID document.
  final bool idReviewed;

  const VerificationStatus({
    this.emailVerified = false,
    this.phoneVerified = false,
    this.idVerified = false,
    this.idStatus = 'none',
    this.idReviewed = false,
  });

  bool get isVerified => emailVerified || phoneVerified || idVerified;

  /// What the badge is actually based on.
  String get badgeBasis {
    if (idVerified) return idReviewed ? 'ID reviewed' : 'ID uploaded';
    if (emailVerified) return 'Email verified';
    if (phoneVerified) return 'Phone verified';
    return 'Not verified';
  }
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
        phoneVerified: data['phoneVerified'] == true,
        idVerified: data['idVerified'] == true,
        idStatus: data['idStatus'] ?? 'none',
        idReviewed: data['idReviewedAt'] != null,
      );
    });
  }

  /// Records email verification only if Firebase Auth confirms it.
  /// Returns false when the link has not been opened yet.
  Future<bool> markEmailVerified() async {
    await _auth.currentUser?.reload();
    final user = _auth.currentUser;
    if (user == null || !user.emailVerified) return false;
    await user.getIdToken(true); // Rules check the token's email_verified
    await _firestore.collection('users').doc(user.uid).set({
      'emailVerified': true,
      'verifiedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return true;
  }

  /// Emails a 6-digit code. [email] is only used when the account has none.
  /// Returns true when the email turned out to be verified already.
  Future<bool> requestEmailCode(String email) async {
    final result = await callServer<Map<Object?, Object?>>('requestEmailOtp', {
      'email': email,
    });
    if (result.data['verified'] != true) return false;
    await _refreshUser();
    return true;
  }

  Future<void> verifyEmailCode(String code) async {
    await callServer<void>('verifyEmailOtp', {'code': code});
    await _refreshUser();
  }

  Future<void> _refreshUser() async {
    try {
      await _auth.currentUser?.reload();
      await _auth.currentUser?.getIdToken(true);
    } catch (e) {
      debugPrint('Could not refresh the account: $e');
    }
  }

  /// Free backup for the code: a link sent by Firebase.
  Future<void> sendEmailLink(String email) async {
    final user = _auth.currentUser;
    if (user == null) return;
    if (user.email?.isNotEmpty == true) {
      await user.sendEmailVerification();
    } else {
      await user.verifyBeforeUpdateEmail(email);
    }
  }

  /// Texts a code to [phone]. Returns the ID to check it with, or null when
  /// Android confirmed the number by itself.
  Future<String?> requestPhoneCode(String phone) {
    final result = Completer<String?>();
    void fail(Object e) {
      if (!result.isCompleted) result.completeError(e);
    }

    _auth
        .verifyPhoneNumber(
          phoneNumber: phone,
          verificationCompleted: (credential) async {
            if (result.isCompleted) return; // The code is being typed in
            try {
              await _linkPhone(credential);
              if (!result.isCompleted) result.complete(null);
            } catch (e) {
              fail(e);
            }
          },
          verificationFailed: fail,
          codeSent: (id, _) {
            if (!result.isCompleted) result.complete(id);
          },
          codeAutoRetrievalTimeout: (_) {},
        )
        .catchError(fail);
    return result.future;
  }

  Future<void> verifyPhoneCode(String verificationId, String code) =>
      _linkPhone(
        PhoneAuthProvider.credential(
          verificationId: verificationId,
          smsCode: code,
        ),
      );

  /// Adds the number to this account. Signing in with it instead would switch
  /// to another account.
  Future<void> _linkPhone(PhoneAuthCredential credential) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Not signed in');
    await user.linkWithCredential(credential);
    await user.reload();
    await _auth.currentUser?.getIdToken(true); // Rules check the phone number
    await _firestore.collection('users').doc(user.uid).set({
      'phoneVerified': true,
    }, SetOptions(merge: true));
    await ContactService.save(phone: _auth.currentUser?.phoneNumber);
  }

  /// Queues an ID document for admin review. It is kept in a private
  /// subcollection because other users can read the user document, and as a
  /// path because anyone holding a download link can open it.
  Future<void> submitIdVerification(String idType, String documentPath) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final userRef = _firestore.collection('users').doc(user.uid);
    final batch =
        _firestore.batch()
          ..set(userRef.collection('private').doc('verification'), {
            'idType': idType,
            'documentPath': documentPath,
            'submittedAt': FieldValue.serverTimestamp(),
          })
          ..set(userRef, {'idStatus': 'pending'}, SetOptions(merge: true));
    await batch.commit();
  }

  /// The photo of [submission], read through the storage rules.
  Future<Uint8List?> idPhoto(String uid, Map<String, dynamic>? submission) async {
    final path = submission?['documentPath'];
    final link = submission?['documentUrl']; // Older submissions
    final Reference ref;
    if (path is String) {
      // Users write this field, so it must not point at someone else's ID
      if (!path.startsWith('id_documents/$uid/')) return null;
      ref = FirebaseStorage.instance.ref(path);
    } else if (link is String) {
      ref = FirebaseStorage.instance.refFromURL(link);
    } else {
      return null;
    }
    return ref.getData(10 * 1024 * 1024);
  }

  /// Admin only: users waiting for an ID review.
  Stream<QuerySnapshot<Map<String, dynamic>>> pendingIdReviews() =>
      _firestore
          .collection('users')
          .where('idStatus', isEqualTo: 'pending')
          .limit(50)
          .snapshots();

  /// Only the user and admins can read this.
  Future<Map<String, dynamic>?> idSubmission([String? uid]) async {
    final id = uid ?? _auth.currentUser?.uid;
    if (id == null) return null;
    return (await _firestore
            .collection('users')
            .doc(id)
            .collection('private')
            .doc('verification')
            .get())
        .data();
  }

  /// Admin only.
  /// The reason for a rejection stays private to the user. `method` leaves room
  /// for DigiLocker later.
  Future<void> reviewId(String uid, {String? rejectReason}) {
    final user = _firestore.collection('users').doc(uid);
    final batch =
        _firestore.batch()
          ..update(
            user,
            rejectReason == null
                ? {
                  'idStatus': 'verified',
                  'idVerified': true,
                  'idReviewedAt': FieldValue.serverTimestamp(),
                }
                : {'idStatus': 'rejected', 'idVerified': false},
          )
          ..set(user.collection('private').doc('verification'), {
            'method': 'manual',
            'rejectReason': rejectReason,
            'reviewedAt': FieldValue.serverTimestamp(),
            'reviewedBy': _auth.currentUser?.uid,
          }, SetOptions(merge: true));
    return batch.commit();
  }
}
