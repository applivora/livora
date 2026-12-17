import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Service to download and load Firestore bundles
/// Reduces Firestore read costs by caching query results
class BundleService {
  static final BundleService _instance = BundleService._internal();
  factory BundleService() => _instance;
  BundleService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Bundle configuration
  static const String _bundleUrl =
      'https://storage.googleapis.com/application-livora.appspot.com/bundles/homepage_bundle.json';
  static const String _bundleCacheKey = 'homepage_bundle_timestamp';
  static const Duration _bundleCacheDuration = Duration(hours: 6);

  bool _bundleLoaded = false;
  DateTime? _lastBundleLoad;

  /// Check if bundle needs refresh
  Future<bool> _shouldRefreshBundle() async {
    if (!_bundleLoaded || _lastBundleLoad == null) return true;

    final prefs = await SharedPreferences.getInstance();
    final lastLoadTimestamp = prefs.getInt(_bundleCacheKey) ?? 0;
    final lastLoad = DateTime.fromMillisecondsSinceEpoch(lastLoadTimestamp);

    return DateTime.now().difference(lastLoad) > _bundleCacheDuration;
  }

  /// Load bundle from Cloud Storage
  Future<bool> loadHomepageBundle() async {
    try {
      // Check if we need to refresh
      if (!await _shouldRefreshBundle()) {
        debugPrint('Bundle still fresh, skipping download');
        return true;
      }

      debugPrint('Downloading bundle from: $_bundleUrl');

      // Download bundle from Cloud Storage
      final response = await http
          .get(Uri.parse(_bundleUrl), headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        debugPrint('Failed to download bundle: ${response.statusCode}');
        return false;
      }

      // Load bundle into Firestore SDK
      final bundleData = response.bodyBytes;
      final loadBundleTask = _firestore.loadBundle(bundleData);

      // Wait for bundle to load
      await loadBundleTask.stream.last;

      // Update cache timestamp
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        _bundleCacheKey,
        DateTime.now().millisecondsSinceEpoch,
      );

      _bundleLoaded = true;
      _lastBundleLoad = DateTime.now();

      debugPrint('Bundle loaded successfully');
      return true;
    } catch (e) {
      debugPrint('Error loading bundle: $e');
      return false;
    }
  }

  /// Get rooms from bundle with fallback to direct query
  Future<List<Map<String, dynamic>>> getRoomsFromBundle({
    int limit = 20,
  }) async {
    try {
      // Try to load bundle first
      await loadHomepageBundle();

      // Query from cache (bundle-loaded data)
      final query = await _firestore
          .collection('listings')
          .where('type', isEqualTo: 'room')
          .where('visibility', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get(const GetOptions(source: Source.cache));

      if (query.docs.isNotEmpty) {
        debugPrint(
          'Rooms loaded from bundle cache (${query.docs.length} items)',
        );
        return query.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          data['key'] = doc.id;
          return data;
        }).toList();
      }

      // Fallback to server query
      debugPrint('Bundle cache miss, falling back to server query');
      return await _getFallbackQuery('room', limit);
    } catch (e) {
      debugPrint('Error getting rooms from bundle: $e');
      return await _getFallbackQuery('room', limit);
    }
  }

  /// Get hostels from bundle with fallback
  Future<List<Map<String, dynamic>>> getHostelsFromBundle({
    int limit = 20,
  }) async {
    try {
      await loadHomepageBundle();

      final query = await _firestore
          .collection('listings')
          .where('type', isEqualTo: 'hostel')
          .where('visibility', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get(const GetOptions(source: Source.cache));

      if (query.docs.isNotEmpty) {
        debugPrint(
          'Hostels loaded from bundle cache (${query.docs.length} items)',
        );
        return query.docs.map((doc) {
          final data = doc.data();
          data['key'] = doc.id;
          return data;
        }).toList();
      }

      return await _getFallbackQuery('hostel', limit);
    } catch (e) {
      debugPrint('Error getting hostels from bundle: $e');
      return await _getFallbackQuery('hostel', limit);
    }
  }

  /// Get services from bundle with fallback
  Future<List<Map<String, dynamic>>> getServicesFromBundle({
    int limit = 20,
  }) async {
    try {
      await loadHomepageBundle();

      final query = await _firestore
          .collection('listings')
          .where('type', isEqualTo: 'service')
          .where('visibility', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get(const GetOptions(source: Source.cache));

      if (query.docs.isNotEmpty) {
        debugPrint(
          'Services loaded from bundle cache (${query.docs.length} items)',
        );
        return query.docs.map((doc) {
          final data = doc.data();
          data['key'] = doc.id;
          return data;
        }).toList();
      }

      return await _getFallbackQuery('service', limit);
    } catch (e) {
      debugPrint('Error getting services from bundle: $e');
      return await _getFallbackQuery('service', limit);
    }
  }

  /// Get flatmates from bundle with fallback
  Future<List<Map<String, dynamic>>> getFlatmatesFromBundle({
    int limit = 20,
  }) async {
    try {
      await loadHomepageBundle();

      final query = await _firestore
          .collection('listings')
          .where('type', isEqualTo: 'flatmate')
          .where('visibility', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get(const GetOptions(source: Source.cache));

      if (query.docs.isNotEmpty) {
        debugPrint(
          'Flatmates loaded from bundle cache (${query.docs.length} items)',
        );
        return query.docs.map((doc) {
          final data = doc.data();
          data['key'] = doc.id;
          return data;
        }).toList();
      }

      return await _getFallbackQuery('flatmate', limit);
    } catch (e) {
      debugPrint('Error getting flatmates from bundle: $e');
      return await _getFallbackQuery('flatmate', limit);
    }
  }

  /// Fallback to direct Firestore query
  Future<List<Map<String, dynamic>>> _getFallbackQuery(
    String type,
    int limit,
  ) async {
    debugPrint('Executing fallback query for $type');
    final query =
        await _firestore
            .collection('listings')
            .where('type', isEqualTo: type)
            .where('visibility', isEqualTo: true)
            .orderBy('createdAt', descending: true)
            .limit(limit)
            .get();

    return query.docs.map((doc) {
      final data = doc.data();
      data['id'] = doc.id;
      data['key'] = doc.id;
      return data;
    }).toList();
  }

  /// Force refresh bundle
  Future<bool> forceRefreshBundle() async {
    _bundleLoaded = false;
    _lastBundleLoad = null;
    return await loadHomepageBundle();
  }

  /// Clear bundle cache
  Future<void> clearBundleCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_bundleCacheKey);
    _bundleLoaded = false;
    _lastBundleLoad = null;
  }

  /// Get bundle statistics
  Map<String, dynamic> getBundleStats() {
    return {
      'bundleLoaded': _bundleLoaded,
      'lastBundleLoad': _lastBundleLoad?.toIso8601String() ?? 'Never',
      'cacheAge':
          _lastBundleLoad != null
              ? DateTime.now().difference(_lastBundleLoad!).inMinutes
              : null,
    };
  }
}
