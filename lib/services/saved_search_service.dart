import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/saved_search.dart';

class SavedSearchService {
  static final SavedSearchService _instance = SavedSearchService._internal();
  factory SavedSearchService() => _instance;
  SavedSearchService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>>? get _savedSearchesRef {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    return _firestore.collection('users').doc(uid).collection('saved_searches');
  }

  /// Save or update a search filter combination
  Future<bool> saveSearch(SavedSearch search) async {
    try {
      final ref = _savedSearchesRef;
      if (ref == null) return false;

      final docRef = search.id.isEmpty ? ref.doc() : ref.doc(search.id);
      await docRef.set({
        ...search.toMap(),
        'id': docRef.id,
        'userId': _auth.currentUser!.uid,
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('Error saving search: $e');
      return false;
    }
  }

  /// Stream of saved searches for the current user, optionally filtered by category
  Stream<List<SavedSearch>> getSavedSearchesStream({String? category}) {
    final ref = _savedSearchesRef;
    if (ref == null) return Stream.value([]);

    Query<Map<String, dynamic>> query = ref.orderBy(
      'createdAt',
      descending: true,
    );
    if (category != null && category.isNotEmpty && category != 'all') {
      query = query.where('category', isEqualTo: category);
    }

    return query.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => SavedSearch.fromFirestore(doc))
          .toList();
    });
  }

  /// Delete a saved search
  Future<bool> deleteSavedSearch(String id) async {
    try {
      final ref = _savedSearchesRef;
      if (ref == null) return false;
      await ref.doc(id).delete();
      return true;
    } catch (e) {
      debugPrint('Error deleting saved search: $e');
      return false;
    }
  }

  /// Trigger alert matching point: called when new listings arrive
  Future<int> checkMatchingSavedSearches(
    Map<String, dynamic> newListing,
  ) async {
    try {
      // In production, this data structure is evaluated on Cloud Functions or local notification dispatcher
      debugPrint(
        'Triggering saved search check for listing: ${newListing['title']}',
      );
      return 1;
    } catch (e) {
      debugPrint('Error in alert matching: $e');
      return 0;
    }
  }
}
