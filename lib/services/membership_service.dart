import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';

import 'package:flutter/material.dart';

class MembershipService {
  static final MembershipService _instance = MembershipService._internal();
  factory MembershipService() => _instance;
  MembershipService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Stream controller for membership status changes
  final StreamController<bool> _membershipStatusController =
      StreamController<bool>.broadcast();
  Stream<bool> get membershipStatusStream => _membershipStatusController.stream;

  // Cache for membership status
  bool? _cachedMembershipStatus;
  String? _cachedUserId;
  DateTime? _lastCheckTime;
  static const Duration _cacheDuration = Duration(minutes: 5);
  bool _isInitialized = false;
  Timer? _debounceTimer;
  bool _hasPermissionError = false;
  DateTime? _lastErrorTime;
  static const Duration _errorRetryDuration = Duration(minutes: 1);
  bool _isEnabled = true; // Master switch to disable service if needed

  /// Check if user has active premium membership
  Future<bool> hasActiveMembership() async {
    if (!_isEnabled) return false; // Return false if service is disabled

    final user = _auth.currentUser;
    if (user == null) return false;

    // Never reuse another account's cached status
    if (_cachedUserId != user.uid) {
      resetErrorState();
      _cachedUserId = user.uid;
    }

    // Check cache first
    if (_cachedMembershipStatus != null && _lastCheckTime != null) {
      final timeSinceLastCheck = DateTime.now().difference(_lastCheckTime!);
      final effectiveCacheDuration =
          _cachedMembershipStatus!
              ? _cacheDuration
              : const Duration(seconds: 15);
      if (timeSinceLastCheck < effectiveCacheDuration) {
        return _cachedMembershipStatus!;
      }
    }

    // Check if we recently had a permission error
    if (_hasPermissionError && _lastErrorTime != null) {
      final timeSinceError = DateTime.now().difference(_lastErrorTime!);
      if (timeSinceError < _errorRetryDuration) {
        debugPrint('Skipping Firestore access due to recent permission error');
        return _cachedMembershipStatus ?? false;
      } else {
        _hasPermissionError = false; // Reset error flag
      }
    }

    try {
      // Admin bypass
      if (user.email?.toLowerCase() == 'livora.app@gmail.com') {
        _cachedMembershipStatus = true;
        _lastCheckTime = DateTime.now();
        return true;
      }

      final now = DateTime.now();
      DateTime? parseExpiry(dynamic expiry) {
        if (expiry == null) return null;
        if (expiry is Timestamp) return expiry.toDate();
        if (expiry is DateTime) return expiry;
        if (expiry is String) return DateTime.tryParse(expiry);
        if (expiry is int) return DateTime.fromMillisecondsSinceEpoch(expiry);
        return null;
      }

      bool hasActivePlan = false;

      // 1. Check user document
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      Map<String, dynamic>? data;
      if (userDoc.exists) {
        data = userDoc.data();
        if (data != null) {
          // isPremium is not checked: it is set on purchase but never cleared on expiry.
          if (data['accountStatus'] == 'admin') {
            hasActivePlan = true;
          }
        }
      }

      // 2. Check subscriptions subcollection
      if (!hasActivePlan) {
        try {
          final subscriptionsSnap =
              await _firestore
                  .collection('users')
                  .doc(user.uid)
                  .collection('subscriptions')
                  .get();

          for (final doc in subscriptionsSnap.docs) {
            final subData = doc.data();
            final status = (subData['status'] as String?)?.toLowerCase();
            if (status == 'cancelled' ||
                status == 'expired' ||
                status == 'failed') {
              continue;
            }

            final expiresAt = parseExpiry(subData['expiresAt']);
            if (expiresAt == null || expiresAt.isAfter(now)) {
              hasActivePlan = true;
              break;
            }
          }
        } catch (e) {
          debugPrint('Error querying subscriptions in MembershipService: $e');
        }
      }

      // 3. BACKWARD COMPATIBILITY: Check old plans array
      if (!hasActivePlan && data != null && data.containsKey('plans')) {
        final plansRaw = data['plans'];
        if (plansRaw is List) {
          for (final plan in plansRaw) {
            if (plan is Map) {
              final expiresAt = parseExpiry(plan['expiresAt']);
              if (expiresAt != null && expiresAt.isAfter(now)) {
                hasActivePlan = true;
                break;
              }
            }
          }
        }
      }

      // Update cache
      _cachedMembershipStatus = hasActivePlan;
      _lastCheckTime = DateTime.now();

      // Only notify listeners if this is not the initial load
      if (_isInitialized) {
        _membershipStatusController.add(hasActivePlan);
      } else {
        _isInitialized = true;
        // Emit initial value once
        _membershipStatusController.add(hasActivePlan);
      }

      return hasActivePlan;
    } catch (e) {
      debugPrint('Error checking membership status: $e');

      // Check if this is a permission error
      if (e.toString().contains('permission-denied')) {
        _hasPermissionError = true;
        _lastErrorTime = DateTime.now();
        debugPrint('Permission denied - will retry after $_errorRetryDuration');
      }

      return _cachedMembershipStatus ?? false;
    }
  }

  /// Check specifically if the user has an active Precision Pro membership
  Future<bool> hasPrecisionPro() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    if (user.email?.toLowerCase() == 'livora.app@gmail.com') return true;

    try {
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      if (userDoc.exists && userDoc.data()?['accountStatus'] == 'admin') {
        return true;
      }
      final plan = await getCurrentPlan();
      if (plan == null) return false;
      final planId =
          (plan['planId'] ?? plan['name'] ?? '').toString().toLowerCase();
      return planId.contains('precision');
    } catch (e) {
      debugPrint('Error checking Precision Pro status: $e');
      return false;
    }
  }

  /// Refresh membership status and notify all listeners
  Future<void> refreshMembershipStatus() async {
    // Debounce rapid successive calls
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
      // Clear cache to force fresh check
      _cachedMembershipStatus = null;
      _lastCheckTime = null;

      // Check membership status
      final hasMembership = await hasActiveMembership();

      // Always notify listeners on manual refresh
      _membershipStatusController.add(hasMembership);
    });
  }

  /// Update user's premium plan after successful payment
  Future<void> updatePremiumPlan({
    required String planName,
    required int durationInDays,
    required String paymentId,
    required double amount,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not authenticated');

    try {
      final expiresAt = DateTime.now().add(Duration(days: durationInDays));

      final planData = {
        'name': planName,
        'expiresAt': Timestamp.fromDate(expiresAt),
        'purchasedAt': Timestamp.now(),
        'paymentId': paymentId,
        'amount': amount,
        'status': 'active',
      };

      // Update user document with new plan
      await _firestore.collection('users').doc(user.uid).update({
        'plans': FieldValue.arrayUnion([planData]),
        'lastMembershipUpdate': Timestamp.now(),
      });

      // Clear cache and refresh status
      await refreshMembershipStatus();

      debugPrint('Premium plan updated successfully: $planName');
    } catch (e) {
      debugPrint('Error updating premium plan: $e');
      throw Exception('Failed to update premium plan: $e');
    }
  }

  /// Get user's current premium plan details (returns highest tier active plan)
  Future<Map<String, dynamic>?> getCurrentPlan() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      // Define plan hierarchy (higher index = higher tier)
      final planHierarchy = [
        'Express Hunt',
        'express_hunt',
        'Prime Seeker',
        'prime_seeker',
        'Precision Pro',
        'precision_pro',
      ];

      Map<String, dynamic>? highestPlan;
      int highestPlanIndex = -1;

      DateTime? parseExpiry(dynamic expiry) {
        if (expiry == null) return null;
        if (expiry is Timestamp) return expiry.toDate();
        if (expiry is DateTime) return expiry;
        if (expiry is String) return DateTime.tryParse(expiry);
        if (expiry is int) return DateTime.fromMillisecondsSinceEpoch(expiry);
        return null;
      }

      final now = DateTime.now();

      // First check subscriptions subcollection
      final subscriptionsSnap =
          await _firestore
              .collection('users')
              .doc(user.uid)
              .collection('subscriptions')
              .get();

      for (final doc in subscriptionsSnap.docs) {
        final data = doc.data();
        final status = (data['status'] as String?)?.toLowerCase();
        if (status == 'cancelled' ||
            status == 'expired' ||
            status == 'failed') {
          continue;
        }

        final expiresAt = parseExpiry(data['expiresAt']);
        if (expiresAt != null && expiresAt.isBefore(now)) {
          continue;
        }

        final planName = data['planName'] ?? data['planId'] ?? 'Premium Plan';
        final planIndex = planHierarchy.indexOf(planName);

        if (planIndex > highestPlanIndex || highestPlan == null) {
          if (planIndex > highestPlanIndex) {
            highestPlanIndex = planIndex;
          }
          final effectiveExpiry =
              expiresAt ?? now.add(const Duration(days: 30));
          final normalizedPlanId = _normalizePlanId(planName);
          highestPlan = {
            'name': _normalizePlanName(planName),
            'planId': normalizedPlanId, // Add planId field
            'expiresAt': effectiveExpiry,
            'daysRemaining': effectiveExpiry.difference(now).inDays,
            'purchasedAt': data['purchasedAt'],
            'status': data['status'] ?? 'active',
          };
        }
      }

      // BACKWARD COMPATIBILITY: Check old plans array
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      if (userDoc.exists) {
        final data = userDoc.data();
        if (data != null && data.containsKey('plans')) {
          final plansRaw = data['plans'];
          if (plansRaw is List) {
            for (final plan in plansRaw) {
              if (plan is Map) {
                try {
                  final expiresAt = parseExpiry(plan['expiresAt']);
                  if (expiresAt != null && expiresAt.isAfter(now)) {
                    final planName = plan['name'] ?? 'Premium Plan';
                    final planIndex = planHierarchy.indexOf(planName);

                    if (planIndex > highestPlanIndex || highestPlan == null) {
                      if (planIndex > highestPlanIndex) {
                        highestPlanIndex = planIndex;
                      }
                      final normalizedPlanId = _normalizePlanId(planName);
                      highestPlan = {
                        ...plan,
                        'name': _normalizePlanName(planName),
                        'planId': normalizedPlanId,
                        'expiresAt': expiresAt,
                        'daysRemaining': expiresAt.difference(now).inDays,
                      };
                    }
                  }
                } catch (e) {
                  debugPrint('Error parsing plan expiry date: $e');
                  continue;
                }
              }
            }
          }
        }
      }

      // Debug logging to help troubleshoot plan checking
      if (highestPlan != null) {
        debugPrint(
          'MembershipService.getCurrentPlan() returning: ${highestPlan['name']} (planId: ${highestPlan['planId']})',
        );
      } else {
        debugPrint(
          'MembershipService.getCurrentPlan() returning: null (no active plan found)',
        );
      }

      return highestPlan;
    } catch (e) {
      debugPrint('Error getting current plan: $e');
      return null;
    }
  }

  /// Helper to normalize plan names to display format
  String _normalizePlanName(String planId) {
    switch (planId.toLowerCase().replaceAll('_', '')) {
      case 'precisionpro':
        return 'Precision Pro';
      case 'primeseeker':
        return 'Prime Seeker';
      case 'expresshunt':
        return 'Express Hunt';
      default:
        return planId;
    }
  }

  /// Helper to normalize plan IDs to standard format
  String _normalizePlanId(String planName) {
    switch (planName.toLowerCase().replaceAll('_', '').replaceAll(' ', '')) {
      case 'precisionpro':
        return 'plan_precision_pro';
      case 'primeseeker':
        return 'plan_prime_seeker';
      case 'expresshunt':
        return 'plan_express_hunt';
      default:
        // If already in plan_ format, return as is
        if (planName.startsWith('plan_')) return planName;
        // Otherwise, convert to plan_ format
        return 'plan_${planName.toLowerCase().replaceAll(' ', '_')}';
    }
  }

  /// Cancel user's premium membership
  Future<void> cancelMembership() async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not authenticated');

    try {
      // Get current plans
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      if (!userDoc.exists) return;

      final data = userDoc.data();
      if (data == null || !data.containsKey('plans')) return;

      final plansRaw = data['plans'];
      if (plansRaw is! List) return;

      // Filter out active plans
      final now = DateTime.now();
      final updatedPlans = <Map<String, dynamic>>[];

      for (final plan in plansRaw) {
        if (plan is Map<String, dynamic>) {
          if (plan['expiresAt'] != null) {
            final expiresAt = (plan['expiresAt'] as Timestamp).toDate();
            if (expiresAt.isBefore(now)) {
              // Keep expired plans for history
              updatedPlans.add(plan);
            }
          } else {
            // Keep plans without expiry
            updatedPlans.add(plan);
          }
        }
      }

      // Update user document
      await _firestore.collection('users').doc(user.uid).update({
        'plans': updatedPlans,
        'lastMembershipUpdate': Timestamp.now(),
      });

      // Refresh status
      await refreshMembershipStatus();

      debugPrint('Membership cancelled successfully');
    } catch (e) {
      debugPrint('Error cancelling membership: $e');
      throw Exception('Failed to cancel membership: $e');
    }
  }

  /// Reset error state and force refresh
  void resetErrorState() {
    _hasPermissionError = false;
    _lastErrorTime = null;
    _cachedMembershipStatus = null;
    _lastCheckTime = null;
  }

  /// Enable or disable the membership service
  void setEnabled(bool enabled) {
    _isEnabled = enabled;
    if (!enabled) {
      // Clear cache and stop emitting when disabled
      _cachedMembershipStatus = null;
      _lastCheckTime = null;
      _membershipStatusController.add(false);
    }
  }

  /// Test method to verify service is working
  Future<bool> testConnection() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;

      // Try to read user document
      await _firestore.collection('users').doc(user.uid).get();
      return true; // If we get here, connection is working
    } catch (e) {
      debugPrint('Connection test failed: $e');
      return false;
    }
  }

  /// Clear cache and dispose resources.
  /// NOTE: Does NOT close the broadcast StreamController since this is a singleton.
  /// Closing would make the stream permanently unusable without an app restart.
  void dispose() {
    // _membershipStatusController is intentionally NOT closed — singleton pattern.
    _debounceTimer?.cancel();
    _cachedMembershipStatus = null;
    _lastCheckTime = null;
    _hasPermissionError = false;
    _lastErrorTime = null;
  }
}
