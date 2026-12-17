import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// User profile cache entry
class _ProfileCacheEntry {
  final Map<String, dynamic> data;
  final DateTime timestamp;

  _ProfileCacheEntry({required this.data, required this.timestamp});

  bool get isExpired =>
      DateTime.now().difference(timestamp) > const Duration(minutes: 10);
}

/// Unified User Repository with caching
/// Combines user data fetching, online status, and profile caching
class UserRepository {
  static final UserRepository _instance = UserRepository._internal();
  factory UserRepository() => _instance;
  UserRepository._internal();

  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Cache configuration
  static const int _maxCacheSize = 100;
  static const Duration _cacheDuration = Duration(minutes: 10);

  // Memory cache
  final Map<String, _ProfileCacheEntry> _profileCache = {};

  // Statistics
  int _cacheHits = 0;
  int _cacheMisses = 0;

  /// Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;

  /// Get user data by ID with caching
  Future<Map<String, dynamic>?> getUserData(String userId) async {
    // Check cache first
    final cached = _getFromCache(userId);
    if (cached != null) {
      _cacheHits++;
      debugPrint('User profile cache hit for $userId');
      return cached.data;
    }

    _cacheMisses++;

    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (!doc.exists) {
        return null;
      }

      final data = doc.data() as Map<String, dynamic>;
      data['userId'] = userId;

      // Save to cache
      _saveToCache(userId, data);

      return data;
    } catch (e) {
      debugPrint('Error fetching user data from Firestore: $e');
      return null;
    }
  }

  /// Get current user data
  Future<Map<String, dynamic>?> getCurrentUserData() async {
    final userId = currentUserId;
    if (userId == null) return null;
    return await getUserData(userId);
  }

  /// Get multiple user profiles efficiently
  Future<Map<String, Map<String, dynamic>>> getUserProfiles(
    List<String> userIds,
  ) async {
    final Map<String, Map<String, dynamic>> results = {};
    final List<String> uncachedIds = [];

    // Check cache first
    for (final userId in userIds) {
      final cached = _getFromCache(userId);
      if (cached != null) {
        results[userId] = cached.data;
        _cacheHits++;
      } else {
        uncachedIds.add(userId);
      }
    }

    // Fetch uncached profiles
    if (uncachedIds.isNotEmpty) {
      _cacheMisses += uncachedIds.length;

      try {
        // Firestore allows max 10 items in 'in' query
        final batches = <List<String>>[];
        for (var i = 0; i < uncachedIds.length; i += 10) {
          batches.add(
            uncachedIds.sublist(
              i,
              i + 10 > uncachedIds.length ? uncachedIds.length : i + 10,
            ),
          );
        }

        for (final batch in batches) {
          final snapshot =
              await _firestore
                  .collection('users')
                  .where(FieldPath.documentId, whereIn: batch)
                  .get();

          for (final doc in snapshot.docs) {
            final data = doc.data();
            data['userId'] = doc.id;
            results[doc.id] = data;
            _saveToCache(doc.id, data);
          }
        }
      } catch (e) {
        debugPrint('Error fetching user profiles in batch: $e');
      }
    }

    return results;
  }

  /// Update user data in Realtime Database
  Future<void> updateUserData(String userId, Map<String, dynamic> data) async {
    try {
      await _database.child('users').child(userId).update(data);
      // Invalidate cache
      invalidateUser(userId);
    } catch (e) {
      debugPrint('Error updating user data: $e');
      rethrow;
    }
  }

  /// Update current user data
  Future<void> updateCurrentUserData(Map<String, dynamic> data) async {
    final userId = currentUserId;
    if (userId == null) return;
    await updateUserData(userId, data);
  }

  /// Get user's online status
  Stream<bool> getUserOnlineStatus(String userId) {
    return _database.child('users').child(userId).child('online').onValue.map((
      event,
    ) {
      if (event.snapshot.value == null) return false;
      return event.snapshot.value as bool;
    });
  }

  /// Set current user's online status
  Future<void> setOnlineStatus(bool isOnline) async {
    final userId = currentUserId;
    if (userId == null) return;

    try {
      await _database
          .child('users')
          .child(userId)
          .child('online')
          .set(isOnline);

      // Set last seen timestamp when going offline
      if (!isOnline) {
        await _database
            .child('users')
            .child(userId)
            .child('lastSeen')
            .set(DateTime.now().millisecondsSinceEpoch);
      }
    } catch (e) {
      debugPrint('Error setting online status: $e');
    }
  }

  /// Get user's last seen timestamp
  Future<DateTime?> getLastSeen(String userId) async {
    try {
      final snapshot =
          await _database.child('users').child(userId).child('lastSeen').get();
      if (snapshot.value != null) {
        final timestamp = snapshot.value as int;
        return DateTime.fromMillisecondsSinceEpoch(timestamp);
      }
      return null;
    } catch (e) {
      debugPrint('Error fetching last seen: $e');
      return null;
    }
  }

  /// Search users by username — uses Firestore for scalable server-side search
  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    try {
      if (query.trim().isEmpty) return [];

      final queryLower = query.toLowerCase().trim();

      // Use Firestore prefix search (scalable, server-side filtering)
      final snapshot =
          await FirebaseFirestore.instance
              .collection('users')
              .where('username', isGreaterThanOrEqualTo: queryLower)
              .where('username', isLessThan: '$queryLower\uf8ff')
              .limit(20)
              .get();

      if (snapshot.docs.isNotEmpty) {
        return snapshot.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return data;
        }).toList();
      }

      // Fallback: try RTDB with limited scope if Firestore returns nothing
      final rtdbSnapshot =
          await _database
              .child('users')
              .orderByChild('username')
              .startAt(queryLower)
              .endAt('$queryLower\uf8ff')
              .limitToFirst(20)
              .get();

      if (rtdbSnapshot.value == null) return [];

      final Map<dynamic, dynamic> usersMap =
          rtdbSnapshot.value as Map<dynamic, dynamic>;

      final List<Map<String, dynamic>> results = [];
      usersMap.forEach((key, value) {
        if (value is Map) {
          final userData = Map<String, dynamic>.from(value);
          userData['id'] = key.toString();
          results.add(userData);
        }
      });

      return results;
    } catch (e) {
      debugPrint('Error searching users: $e');
      return [];
    }
  }

  /// Check if current user has any active premium plan for chats, calls, and premium features
  static Future<bool> hasActivePlan() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return false;

      // Admin bypass: full access
      if (user.email?.toLowerCase() == 'livora.app@gmail.com') {
        return true;
      }

      final now = DateTime.now();

      // Helper to safely parse expiry dates (Timestamp, String, int, DateTime)
      DateTime? parseExpiry(dynamic expiry) {
        if (expiry == null) return null;
        if (expiry is Timestamp) return expiry.toDate();
        if (expiry is DateTime) return expiry;
        if (expiry is String) return DateTime.tryParse(expiry);
        if (expiry is int) return DateTime.fromMillisecondsSinceEpoch(expiry);
        return null;
      }

      // 1. Check subscriptions subcollection (primary source for active purchased plans)
      try {
        final subSnap =
            await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .collection('subscriptions')
                .get();

        for (final doc in subSnap.docs) {
          final data = doc.data();
          final status = (data['status'] as String?)?.toLowerCase();
          // Skip explicitly cancelled, expired, or failed subscriptions
          if (status == 'cancelled' ||
              status == 'expired' ||
              status == 'failed') {
            continue;
          }

          final expiryDate = parseExpiry(data['expiresAt']);
          // If no expiry date is specified or expiry date is in the future, it is active
          if (expiryDate == null || expiryDate.isAfter(now)) {
            return true;
          }
        }
      } catch (e) {
        debugPrint('Error checking subscriptions subcollection: $e');
      }

      // 2. Check user document fields (accountStatus, isPremium, and legacy plans array)
      try {
        final userDoc =
            await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .get();

        if (userDoc.exists && userDoc.data() != null) {
          final userData = userDoc.data()!;

          if (userData['accountStatus'] == 'admin') {
            return true;
          }

          if (userData['isPremium'] == true) {
            return true;
          }

          // Legacy plans array
          if (userData.containsKey('plans') && userData['plans'] is List) {
            final plansRaw = userData['plans'] as List;
            for (final plan in plansRaw) {
              if (plan is Map) {
                final expiryDate = parseExpiry(plan['expiresAt']);
                if (expiryDate != null && expiryDate.isAfter(now)) {
                  return true;
                }
              }
            }
          }
        }
      } catch (e) {
        debugPrint('Error checking user document for active plan: $e');
      }

      return false;
    } catch (e) {
      debugPrint('Error in UserRepository.hasActivePlan: $e');
      return false;
    }
  }

  /// Check if current user has any active listing (not expired)
  static Future<bool> hasActiveListing() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    final uid = user.uid;
    final now = DateTime.now();

    // Helper to check expiry
    bool isActive(dynamic expiry) {
      if (expiry == null) return true; // If no expiry, treat as active (legacy)
      if (expiry is Timestamp) return expiry.toDate().isAfter(now);
      if (expiry is String) {
        final dt = DateTime.tryParse(expiry);
        if (dt == null) return true;
        return dt.isAfter(now);
      }
      return true;
    }

    // PERFORMANCE FIX: Single query instead of 4 separate type-filtered queries.
    // The unified 'listings' collection stores all types, so we only need userId filter.
    try {
      final snap =
          await FirebaseFirestore.instance
              .collection('listings')
              .where('userId', isEqualTo: uid)
              .where('visibility', isEqualTo: true)
              .limit(
                10,
              ) // Small limit since we only need to find one active listing
              .get();

      for (final doc in snap.docs) {
        final data = doc.data();
        if (isActive(data['expiryDate'])) {
          return true;
        }
      }
    } catch (e) {
      debugPrint('Error checking active listings: $e');
    }

    return false;
  }

  // Cache management methods

  /// Invalidate cache for a specific user
  void invalidateUser(String userId) {
    _profileCache.remove(userId);
  }

  /// Clear all cache
  void clearAllCache() {
    _profileCache.clear();
    _cacheHits = 0;
    _cacheMisses = 0;
  }

  /// Clear expired cache entries
  void clearExpiredCache() {
    _profileCache.removeWhere((key, entry) => entry.isExpired);
  }

  /// Get cache statistics
  Map<String, dynamic> getCacheStats() {
    final totalRequests = _cacheHits + _cacheMisses;
    final hitRate = totalRequests > 0 ? (_cacheHits / totalRequests * 100) : 0;

    return {
      'cachedProfiles': _profileCache.length,
      'cacheHits': _cacheHits,
      'cacheMisses': _cacheMisses,
      'totalRequests': totalRequests,
      'hitRatePercentage': hitRate.toStringAsFixed(2),
      'maxCacheSize': _maxCacheSize,
      'cacheDurationMinutes': _cacheDuration.inMinutes,
    };
  }

  // Private methods

  _ProfileCacheEntry? _getFromCache(String userId) {
    final entry = _profileCache[userId];
    if (entry != null && !entry.isExpired) {
      return entry;
    }
    if (entry != null && entry.isExpired) {
      _profileCache.remove(userId);
    }
    return null;
  }

  void _saveToCache(String userId, Map<String, dynamic> data) {
    // Maintain cache size limit (LRU eviction)
    if (_profileCache.length >= _maxCacheSize) {
      // Remove oldest entry
      final oldestKey = _profileCache.keys.first;
      _profileCache.remove(oldestKey);
    }

    _profileCache[userId] = _ProfileCacheEntry(
      data: data,
      timestamp: DateTime.now(),
    );
  }
}
