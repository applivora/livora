import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'bundle_service.dart';

// Cache entry class
class _CacheEntry {
  final List<Map<String, dynamic>> data;
  final DateTime timestamp;
  final String? lastDocumentId;

  _CacheEntry({
    required this.data,
    required this.timestamp,
    this.lastDocumentId,
  });

  bool get isExpired =>
      DateTime.now().difference(timestamp) > const Duration(minutes: 5);
}

class OptimizedDataService {
  static final OptimizedDataService _instance =
      OptimizedDataService._internal();
  factory OptimizedDataService() => _instance;
  OptimizedDataService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final BundleService _bundleService = BundleService();

  // Cache configuration
  static const int _maxCacheSize = 50; // Limit memory usage
  static const int _defaultPageSize = 20;

  // Memory cache
  final Map<String, _CacheEntry> _memoryCache = {};

  /// Get rooms with optimized pagination
  Future<PaginatedResult<Map<String, dynamic>>> getRoomsPaginated({
    int pageSize = _defaultPageSize,
    DocumentSnapshot? lastDocument,
    Map<String, dynamic>? filters,
  }) async {
    final cacheKey =
        'rooms_${pageSize}_${lastDocument?.id ?? 'first'}_${_hashFilters(filters)}';

    // Check cache first
    final cached = _getFromCache(cacheKey);
    if (cached != null) {
      return PaginatedResult(
        data: cached.data,
        hasMore: cached.data.length >= pageSize,
        lastDocument:
            cached.lastDocumentId != null
                ? await _getDocumentById('listings', cached.lastDocumentId!)
                : null,
      );
    }

    // Try bundle service for first page with no filters
    if (lastDocument == null && (filters == null || _isEmptyFilters(filters))) {
      try {
        final bundleData = await _bundleService.getRoomsFromBundle(
          limit: pageSize,
        );

        if (bundleData.isNotEmpty) {
          debugPrint('Loaded ${bundleData.length} rooms from bundle');
          _saveToCache(cacheKey, bundleData, bundleData.last['id']);
          return PaginatedResult(
            data: bundleData,
            hasMore: bundleData.length >= pageSize,
            lastDocument: null,
          );
        }
      } catch (e) {
        debugPrint('Bundle service failed, falling back to direct query: $e');
      }
    }

    try {
      // Build optimized query
      Query query = _firestore
          .collection('listings')
          .where('type', isEqualTo: 'room')
          .where('visibility', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(pageSize + 1); // Get one extra to check if there's more

      // Apply filters if provided
      if (filters != null) {
        if (filters['location'] != null &&
            filters['location'] != 'All Cities') {
          query = query.where('location', isEqualTo: filters['location']);
        }
        if (filters['minRent'] != null) {
          query = query.where(
            'rent',
            isGreaterThanOrEqualTo: filters['minRent'],
          );
        }
        if (filters['maxRent'] != null) {
          query = query.where('rent', isLessThan: filters['maxRent']);
        }
        if (filters['roomType'] != null && filters['roomType'] != 'All Types') {
          query = query.where('roomType', isEqualTo: filters['roomType']);
        }
      }

      // Apply pagination
      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument);
      }

      final querySnapshot = await query.get();
      final docs = querySnapshot.docs;

      // Check if there are more documents
      final hasMore = docs.length > pageSize;
      final data =
          docs.take(pageSize).map((doc) {
            final roomData = Map<String, dynamic>.from(
              doc.data() as Map<String, dynamic>,
            );
            roomData['id'] = doc.id;
            roomData['key'] = doc.id;
            return roomData;
          }).toList();

      // Get last document for next page
      DocumentSnapshot? nextLastDocument;
      if (docs.isNotEmpty) {
        // Not docs.last: that is the extra row fetched to detect more pages
        nextLastDocument = docs[(hasMore ? pageSize : docs.length) - 1];
      }

      // Cache the result
      _saveToCache(cacheKey, data, nextLastDocument?.id);

      return PaginatedResult(
        data: data,
        hasMore: hasMore,
        lastDocument: nextLastDocument,
      );
    } catch (e) {
      debugPrint('Error fetching rooms: $e');
      // Return empty result with error flag instead of throwing
      return PaginatedResult(
        data: [],
        hasMore: false,
        lastDocument: null,
        error:
            'Unable to load listings. Please check your connection and try again.',
      );
    }
  }

  /// Get hostels with optimized pagination
  Future<PaginatedResult<Map<String, dynamic>>> getHostelsPaginated({
    int pageSize = _defaultPageSize,
    DocumentSnapshot? lastDocument,
    Map<String, dynamic>? filters,
  }) async {
    final cacheKey =
        'hostels_${pageSize}_${lastDocument?.id ?? 'first'}_${_hashFilters(filters)}';

    // Check cache first
    final cached = _getFromCache(cacheKey);
    if (cached != null) {
      return PaginatedResult(
        data: cached.data,
        hasMore: cached.data.length >= pageSize,
        lastDocument:
            cached.lastDocumentId != null
                ? await _getDocumentById('listings', cached.lastDocumentId!)
                : null,
      );
    }

    // Try bundle service for first page with no filters
    if (lastDocument == null && (filters == null || _isEmptyFilters(filters))) {
      try {
        final bundleData = await _bundleService.getHostelsFromBundle(
          limit: pageSize,
        );

        if (bundleData.isNotEmpty) {
          debugPrint('Loaded ${bundleData.length} hostels from bundle');
          _saveToCache(cacheKey, bundleData, bundleData.last['key']);
          return PaginatedResult(
            data: bundleData,
            hasMore: bundleData.length >= pageSize,
            lastDocument: null,
          );
        }
      } catch (e) {
        debugPrint('Bundle service failed for hostels: $e');
      }
    }

    try {
      Query query = _firestore
          .collection('listings')
          .where('type', isEqualTo: 'hostel')
          .where('visibility', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(pageSize + 1);

      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument);
      }

      final querySnapshot = await query.get();
      final docs = querySnapshot.docs;

      final hasMore = docs.length > pageSize;
      final data =
          docs.take(pageSize).map((doc) {
            final hostelData = Map<String, dynamic>.from(
              doc.data() as Map<String, dynamic>,
            );
            hostelData['key'] = doc.id;
            hostelData['location'] = hostelData['address'] ?? '';
            hostelData['type'] = hostelData['hostelType'] ?? '';
            hostelData['amenities'] = hostelData['facilities'] ?? [];
            hostelData['imageUrl'] = _extractHostelImageUrl(
              hostelData['uploadedPhotos'],
            );
            return hostelData;
          }).toList();

      DocumentSnapshot? nextLastDocument;
      if (docs.isNotEmpty) {
        // Not docs.last: that is the extra row fetched to detect more pages
        nextLastDocument = docs[(hasMore ? pageSize : docs.length) - 1];
      }

      _saveToCache(cacheKey, data, nextLastDocument?.id);

      return PaginatedResult(
        data: data,
        hasMore: hasMore,
        lastDocument: nextLastDocument,
      );
    } catch (e) {
      debugPrint('Error fetching hostels: $e');
      rethrow;
    }
  }

  /// Get services with optimized pagination
  Future<PaginatedResult<Map<String, dynamic>>> getServicesPaginated({
    int pageSize = _defaultPageSize,
    DocumentSnapshot? lastDocument,
    Map<String, dynamic>? filters,
  }) async {
    final cacheKey =
        'services_${pageSize}_${lastDocument?.id ?? 'first'}_${_hashFilters(filters)}';

    final cached = _getFromCache(cacheKey);
    if (cached != null) {
      return PaginatedResult(
        data: cached.data,
        hasMore: cached.data.length >= pageSize,
        lastDocument:
            cached.lastDocumentId != null
                ? await _getDocumentById('listings', cached.lastDocumentId!)
                : null,
      );
    }

    // Try bundle service for first page with no filters
    if (lastDocument == null && (filters == null || _isEmptyFilters(filters))) {
      try {
        final bundleData = await _bundleService.getServicesFromBundle(
          limit: pageSize,
        );

        if (bundleData.isNotEmpty) {
          debugPrint('Loaded ${bundleData.length} services from bundle');
          _saveToCache(cacheKey, bundleData, bundleData.last['key']);
          return PaginatedResult(
            data: bundleData,
            hasMore: bundleData.length >= pageSize,
            lastDocument: null,
          );
        }
      } catch (e) {
        debugPrint('Bundle service failed for services: $e');
      }
    }

    try {
      Query query = _firestore
          .collection('listings')
          .where('type', isEqualTo: 'service')
          .where('visibility', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(pageSize + 1);

      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument);
      }

      final querySnapshot = await query.get();
      final docs = querySnapshot.docs;

      final hasMore = docs.length > pageSize;
      final data =
          docs.take(pageSize).map((doc) {
            final serviceData = Map<String, dynamic>.from(
              doc.data() as Map<String, dynamic>,
            );
            serviceData['key'] = doc.id;
            serviceData['imageUrl'] =
                serviceData['coverPhoto'] ??
                (serviceData['additionalPhotos'] is List &&
                        (serviceData['additionalPhotos'] as List).isNotEmpty
                    ? serviceData['additionalPhotos'][0]
                    : (serviceData['imageUrl'] ?? ''));
            return serviceData;
          }).toList();

      DocumentSnapshot? nextLastDocument;
      if (docs.isNotEmpty) {
        // Not docs.last: that is the extra row fetched to detect more pages
        nextLastDocument = docs[(hasMore ? pageSize : docs.length) - 1];
      }

      _saveToCache(cacheKey, data, nextLastDocument?.id);

      return PaginatedResult(
        data: data,
        hasMore: hasMore,
        lastDocument: nextLastDocument,
      );
    } catch (e) {
      debugPrint('Error fetching services: $e');
      rethrow;
    }
  }

  /// Get flatmates with optimized pagination
  Future<PaginatedResult<Map<String, dynamic>>> getFlatmatesPaginated({
    int pageSize = _defaultPageSize,
    DocumentSnapshot? lastDocument,
    Map<String, dynamic>? filters,
  }) async {
    final cacheKey =
        'flatmates_${pageSize}_${lastDocument?.id ?? 'first'}_${_hashFilters(filters)}';

    final cached = _getFromCache(cacheKey);
    if (cached != null) {
      return PaginatedResult(
        data: cached.data,
        hasMore: cached.data.length >= pageSize,
        lastDocument:
            cached.lastDocumentId != null
                ? await _getDocumentById('listings', cached.lastDocumentId!)
                : null,
      );
    }

    // Try bundle service for first page with no filters
    if (lastDocument == null && (filters == null || _isEmptyFilters(filters))) {
      try {
        final bundleData = await _bundleService.getFlatmatesFromBundle(
          limit: pageSize,
        );

        if (bundleData.isNotEmpty) {
          debugPrint('Loaded ${bundleData.length} flatmates from bundle');
          _saveToCache(cacheKey, bundleData, bundleData.last['key']);
          return PaginatedResult(
            data: bundleData,
            hasMore: bundleData.length >= pageSize,
            lastDocument: null,
          );
        }
      } catch (e) {
        debugPrint('Bundle service failed for flatmates: $e');
      }
    }

    try {
      Query query = _firestore
          .collection('listings')
          .where('type', isEqualTo: 'flatmate')
          .where('visibility', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(pageSize + 1);

      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument);
      }

      final querySnapshot = await query.get();
      final docs = querySnapshot.docs;

      final hasMore = docs.length > pageSize;
      final data =
          docs.take(pageSize).map((doc) {
            final flatmateData = Map<String, dynamic>.from(
              doc.data() as Map<String, dynamic>,
            );
            flatmateData['key'] = doc.id;
            return flatmateData;
          }).toList();

      DocumentSnapshot? nextLastDocument;
      if (docs.isNotEmpty) {
        // Not docs.last: that is the extra row fetched to detect more pages
        nextLastDocument = docs[(hasMore ? pageSize : docs.length) - 1];
      }

      _saveToCache(cacheKey, data, nextLastDocument?.id);

      return PaginatedResult(
        data: data,
        hasMore: hasMore,
        lastDocument: nextLastDocument,
      );
    } catch (e) {
      debugPrint('Error fetching flatmates: $e');
      rethrow;
    }
  }

  /// Clear expired listings (background cleanup)
  /// DEPRECATED: Handled by Cloud Functions now.
  Future<void> cleanupExpiredListings() async {
    // No-op: Cleanup is now handled server-side for security and reliability.
    // _clearExpiredCache(); // Optional: keep cache clearing if needed
    _clearExpiredCache();
  }

  /// Clear all cache
  void clearAllCache() {
    _memoryCache.clear();
  }

  // Private helper methods

  String? _extractHostelImageUrl(dynamic uploadedPhotos) {
    if (uploadedPhotos is List && uploadedPhotos.isNotEmpty) {
      return uploadedPhotos[0];
    }
    return null;
  }

  bool _isEmptyFilters(Map<String, dynamic>? filters) {
    if (filters == null) return true;
    return filters.values.every(
      (value) =>
          value == null ||
          value == 'All Cities' ||
          value == 'All Prices' ||
          value == 'All Types',
    );
  }

  String _hashFilters(Map<String, dynamic>? filters) {
    if (filters == null) return 'no_filters';
    return filters.entries
        .where(
          (e) =>
              e.value != null &&
              e.value != 'All Cities' &&
              e.value != 'All Prices' &&
              e.value != 'All Types',
        )
        .map((e) => '${e.key}:${e.value}')
        .join('_');
  }

  _CacheEntry? _getFromCache(String key) {
    final entry = _memoryCache[key];
    if (entry != null && !entry.isExpired) {
      return entry;
    }
    if (entry != null && entry.isExpired) {
      _memoryCache.remove(key);
    }
    return null;
  }

  void _saveToCache(
    String key,
    List<Map<String, dynamic>> data,
    String? lastDocumentId,
  ) {
    // Maintain cache size limit
    if (_memoryCache.length >= _maxCacheSize) {
      final oldestKey = _memoryCache.keys.first;
      _memoryCache.remove(oldestKey);
    }

    _memoryCache[key] = _CacheEntry(
      data: data,
      timestamp: DateTime.now(),
      lastDocumentId: lastDocumentId,
    );
  }

  void _clearExpiredCache() {
    _memoryCache.removeWhere((key, entry) => entry.isExpired);
  }

  /// Clear cache for specific collection - called after payment success
  void clearCollectionCache(String collectionPrefix) {
    _memoryCache.removeWhere((key, _) => key.startsWith(collectionPrefix));
  }

  Future<DocumentSnapshot?> _getDocumentById(
    String collection,
    String id,
  ) async {
    try {
      return await _firestore.collection(collection).doc(id).get();
    } catch (e) {
      debugPrint('Error getting document by ID: $e');
      return null;
    }
  }
}

/// Paginated result class
class PaginatedResult<T> {
  final List<T> data;
  final bool hasMore;
  final DocumentSnapshot? lastDocument;
  final String? error;

  PaginatedResult({
    required this.data,
    required this.hasMore,
    this.lastDocument,
    this.error,
  });

  bool get isEmpty => data.isEmpty;
  int get length => data.length;
  bool get hasError => error != null;
}
