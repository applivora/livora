import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/free_listing_config.dart';

/// Free Listing Service - Handles free trial listing creation
class FreeListingService {
  static final FreeListingService _instance = FreeListingService._internal();
  factory FreeListingService() => _instance;
  FreeListingService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Create a free trial listing
  /// Returns listing ID on success, null on failure
  Future<String?> createFreeListing({
    required String type, // 'room', 'hostel', 'service', 'flatmate'
    required String title,
    required String description,
    required String location,
    required Map<String, dynamic> typeData, // Type-specific data
    List<String>? media,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Check eligibility
      final isEligible = await FreeListingConfig.isEligibleForFreeListing(
        user.uid,
      );
      if (!isEligible) {
        throw Exception('User already has an active free listing');
      }

      // Calculate expiry date (24 hours from now)
      final now = DateTime.now();
      final expiryDate = now.add(
        const Duration(hours: FreeListingConfig.freeTrialDurationHours),
      );

      // Prepare listing data
      final listingData = {
        'userId': user.uid,
        'type': type,
        'title': title,
        'description': description,
        'location': location,
        'typeData': typeData,
        'media': media ?? [],

        // Free trial specific fields
        'isFreeTrial': true,
        'freeTrialExpiry': Timestamp.fromDate(expiryDate),

        // Standard fields
        'visibility': true,
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'expiryDate': Timestamp.fromDate(expiryDate),

        // No payment fields for free listings
        'paymentStatus': 'free_trial',
        'promotion': {'isPromoted': false, 'level': 0},
      };

      // Create listing
      final docRef = await _firestore.collection('listings').add(listingData);

      return docRef.id;
    } catch (e) {
      debugPrint('Error creating free listing: $e');
      return null;
    }
  }

  /// Extend free listing (upgrade to paid)
  Future<bool> upgradeToPaid({
    required String listingId,
    required String planId,
  }) async {
    try {
      final now = DateTime.now();
      final planDays = _getPlanDays(planId);
      final newExpiry = now.add(Duration(days: planDays));

      await _firestore.collection('listings').doc(listingId).update({
        'isFreeTrial': false,
        'freeTrialExpiry': FieldValue.delete(),
        'expiryDate': Timestamp.fromDate(newExpiry),
        'paymentStatus': 'completed',
        'promotion': {
          'isPromoted': true,
          'level': 1,
          'until': Timestamp.fromDate(newExpiry),
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      debugPrint('Error upgrading listing: $e');
      return false;
    }
  }

  /// Get user's free listings
  Future<List<Map<String, dynamic>>> getUserFreeListings(String userId) async {
    try {
      final snapshot =
          await _firestore
              .collection('listings')
              .where('userId', isEqualTo: userId)
              .where('isFreeTrial', isEqualTo: true)
              .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      debugPrint('Error getting free listings: $e');
      return [];
    }
  }

  /// Check if listing is about to expire (less than 2 hours remaining)
  bool isAboutToExpire(Timestamp expiryDate) {
    final now = DateTime.now();
    final expiry = expiryDate.toDate();
    final difference = expiry.difference(now);
    return difference.inHours < 2 && difference.inHours >= 0;
  }

  int _getPlanDays(String planId) {
    if (planId.contains('30') || planId.contains('Month')) return 30;
    if (planId.contains('15')) return 15;
    if (planId.contains('7')) return 7;
    if (planId.contains('1')) return 1;
    return 30; // default
  }
}
