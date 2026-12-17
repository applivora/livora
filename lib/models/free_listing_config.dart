import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Configuration for free tier listings
class FreeListingConfig {
  static const int freeTrialDurationHours = 24;
  static const int maxFreeListingsPerUser = 1;
  static const String freeListingPrefix = 'FREE_';

  /// Check if user is eligible for free listing
  static Future<bool> isEligibleForFreeListing(String userId) async {
    try {
      final firestore = FirebaseFirestore.instance;

      // Check if user has any active free listings
      final activeFreeListings =
          await firestore
              .collection('listings')
              .where('userId', isEqualTo: userId)
              .where('isFreeTrial', isEqualTo: true)
              .where('visibility', isEqualTo: true)
              .get();

      // User can only have one active free listing at a time
      return activeFreeListings.docs.isEmpty;
    } catch (e) {
      debugPrint('Error checking free listing eligibility: $e');
      return false;
    }
  }

  /// Get remaining free trial time in hours
  static int getRemainingHours(Timestamp expiryDate) {
    final now = DateTime.now();
    final expiry = expiryDate.toDate();
    final difference = expiry.difference(now);

    return difference.inHours.clamp(0, freeTrialDurationHours);
  }

  /// Check if listing is expired
  static bool isExpired(Timestamp expiryDate) {
    return DateTime.now().isAfter(expiryDate.toDate());
  }

  /// Format remaining time for display
  static String formatRemainingTime(Timestamp expiryDate) {
    final hours = getRemainingHours(expiryDate);

    if (hours <= 0) {
      return 'Expired';
    } else if (hours == 1) {
      return '1 hour remaining';
    } else if (hours < 24) {
      return '$hours hours remaining';
    } else {
      return '24 hours remaining';
    }
  }
}
