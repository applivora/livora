import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';

/// Monetization Resolver - Centralized service for ad eligibility decisions
/// Determines whether user sees Google Ads or internal promo banners
class MonetizationResolver extends ChangeNotifier {
  static final MonetizationResolver _instance =
      MonetizationResolver._internal();
  factory MonetizationResolver() => _instance;
  MonetizationResolver._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Cached decisions
  bool? _cachedShouldShowAds;
  bool? _cachedShouldShowInternalBanners;
  String? _userRole; // 'free', 'premium', 'lister', 'admin'

  bool _isInitialized = false; // Guard against duplicate initialization
  StreamSubscription? _authSubscription;

  /// Check if user should see Google Ads
  /// TRUE = Free user → Show ads
  /// FALSE = Premium/Lister/Admin → No ads
  bool get shouldShowAds => _cachedShouldShowAds ?? false;

  /// Check if user should see internal promo banners
  /// TRUE = Premium/Lister → Show internal banners
  /// FALSE = Free user → Show ads instead
  bool get shouldShowInternalBanners =>
      _cachedShouldShowInternalBanners ?? false;

  /// Get user role for debugging
  String get userRole => _userRole ?? 'unknown';

  /// Initialize monetization resolver
  Future<void> initialize() async {
    // CRITICAL: Skip if already initialized to prevent duplicate Firestore reads
    if (_isInitialized) {
      debugPrint('⚡ MonetizationResolver: Already initialized, skipping');
      return;
    }

    debugPrint('🔄 MonetizationResolver: Initializing...');
    await _loadCache();
    await _evaluateMonetization();
    _isInitialized = true;

    // Listen for auth state changes
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        _evaluateMonetization();
      } else {
        _clearCache();
      }
    });

    debugPrint('✅ MonetizationResolver: Initialization complete');
  }

  /// Force re-evaluation (call when user upgrades/downgrades)
  Future<void> refresh() async {
    await _evaluateMonetization();
  }

  /// Evaluate monetization eligibility
  Future<void> _evaluateMonetization() async {
    try {
      final user = _auth.currentUser;

      if (user == null) {
        // Not logged in → Show ads by default
        debugPrint('🟢 MonetizationResolver: User not logged in → SHOW ADS');
        _updateCache(
          shouldShowAds: true,
          shouldShowInternalBanners: false,
          role: 'free',
        );
        return;
      }

      debugPrint('🔍 MonetizationResolver: Evaluating for user ${user.email}');

      // Fetch user data
      final userDoc = await _firestore.collection('users').doc(user.uid).get();

      if (!userDoc.exists) {
        // New user → Free tier
        debugPrint('🟢 MonetizationResolver: New user → SHOW ADS');
        _updateCache(
          shouldShowAds: true,
          shouldShowInternalBanners: false,
          role: 'free',
        );
        return;
      }

      final userData = userDoc.data()!;

      // Check if admin (from Firestore accountStatus, not hardcoded emails)
      final accountStatus = userData['accountStatus'] as String?;
      if (accountStatus == 'admin') {
        debugPrint('MonetizationResolver: Admin user - NO ADS');
        _updateCache(
          shouldShowAds: false,
          shouldShowInternalBanners: true,
          role: 'admin',
        );
        return;
      }

      // Check if lister (has active listing)
      final hasActiveListing = await _checkHasActiveListing(user.uid);
      if (hasActiveListing) {
        debugPrint('🔴 MonetizationResolver: Has active listing → NO ADS');
        _updateCache(
          shouldShowAds: false,
          shouldShowInternalBanners: true,
          role: 'lister',
        );
        return;
      }

      // Check if premium (has active subscription)
      final hasPremium = await _checkHasPremiumSubscription(userData);
      if (hasPremium) {
        debugPrint('🔴 MonetizationResolver: Premium user → NO ADS');
        _updateCache(
          shouldShowAds: false,
          shouldShowInternalBanners: true,
          role: 'premium',
        );
        return;
      }

      // Free user → Show ads
      debugPrint('🟢 MonetizationResolver: Free user → SHOW ADS');
      _updateCache(
        shouldShowAds: true,
        shouldShowInternalBanners: false,
        role: 'free',
      );
    } catch (e) {
      debugPrint('❌ Error evaluating monetization: $e');
      // Fallback to showing ads on error
      _updateCache(
        shouldShowAds: true,
        shouldShowInternalBanners: false,
        role: 'free',
      );
    }
  }

  /// Check if user has active listing
  Future<bool> _checkHasActiveListing(String userId) async {
    try {
      final snapshot =
          await _firestore
              .collection('listings')
              .where('userId', isEqualTo: userId)
              .where('visibility', isEqualTo: true)
              .where('status', isEqualTo: 'active')
              .limit(1)
              .get();

      return snapshot.docs.isNotEmpty;
    } catch (e) {
      debugPrint('Error checking active listings: $e');
      return false;
    }
  }

  /// Check if user has premium subscription
  Future<bool> _checkHasPremiumSubscription(
    Map<String, dynamic> userData,
  ) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;

      // Direct check: isPremium field
      if (userData['isPremium'] == true) {
        return true;
      }

      DateTime? parseExpiry(dynamic expiry) {
        if (expiry == null) return null;
        if (expiry is Timestamp) return expiry.toDate();
        if (expiry is DateTime) return expiry;
        if (expiry is String) return DateTime.tryParse(expiry);
        if (expiry is int) return DateTime.fromMillisecondsSinceEpoch(expiry);
        return null;
      }

      final now = DateTime.now();

      // Check subscriptions subcollection (new structure)
      final subscriptionsSnapshot =
          await _firestore
              .collection('users')
              .doc(user.uid)
              .collection('subscriptions')
              .get();

      for (final doc in subscriptionsSnapshot.docs) {
        final data = doc.data();
        final status = (data['status'] as String?)?.toLowerCase();
        if (status == 'cancelled' ||
            status == 'expired' ||
            status == 'failed') {
          continue;
        }

        final expiry = parseExpiry(data['expiresAt']);
        if (expiry == null || expiry.isAfter(now)) {
          return true;
        }
      }

      // Fallback: Check legacy plans array
      if (userData.containsKey('plans')) {
        final plansRaw = userData['plans'];
        if (plansRaw is List) {
          for (final plan in plansRaw) {
            if (plan is Map && plan['expiresAt'] != null) {
              final expiry = parseExpiry(plan['expiresAt']);
              if (expiry != null && expiry.isAfter(now)) {
                return true;
              }
            }
          }
        }
      }

      return false;
    } catch (e) {
      debugPrint('Error checking premium subscription: $e');
      return false;
    }
  }

  /// Update cache in memory and SharedPreferences
  void _updateCache({
    required bool shouldShowAds,
    required bool shouldShowInternalBanners,
    required String role,
  }) {
    _cachedShouldShowAds = shouldShowAds;
    _cachedShouldShowInternalBanners = shouldShowInternalBanners;
    _userRole = role;

    notifyListeners();

    // Persist to SharedPreferences
    SharedPreferences.getInstance().then((prefs) {
      prefs.setBool('shouldShowAds', shouldShowAds);
      prefs.setBool('shouldShowInternalBanners', shouldShowInternalBanners);
      prefs.setString('userRole', role);
      prefs.setInt(
        'monetizationCacheTime',
        DateTime.now().millisecondsSinceEpoch,
      );
    });
  }

  /// Load cache from SharedPreferences
  Future<void> _loadCache() async {
    final prefs = await SharedPreferences.getInstance();
    _cachedShouldShowAds = prefs.getBool('shouldShowAds');
    _cachedShouldShowInternalBanners = prefs.getBool(
      'shouldShowInternalBanners',
    );
    _userRole = prefs.getString('userRole');
    notifyListeners();

    // Check cache expiry (24 hours)
    final cacheTime = prefs.getInt('monetizationCacheTime');
    if (cacheTime != null) {
      final cacheAge = DateTime.now().millisecondsSinceEpoch - cacheTime;
      if (cacheAge > Duration(hours: 24).inMilliseconds) {
        // Cache expired, re-evaluate
        await _evaluateMonetization();
      }
    }
  }

  /// Clear cache
  void _clearCache() {
    _cachedShouldShowAds = null;
    _cachedShouldShowInternalBanners = null;
    _userRole = null;
    notifyListeners();

    SharedPreferences.getInstance().then((prefs) {
      prefs.remove('shouldShowAds');
      prefs.remove('shouldShowInternalBanners');
      prefs.remove('userRole');
      prefs.remove('monetizationCacheTime');
    });
  }

  /// Dispose resources
  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
