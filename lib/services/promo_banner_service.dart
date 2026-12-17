import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

/// Promo Banner Model
class PromoBanner {
  final String id;
  final String title;
  final String subtitle;
  final String image;
  final String? audience; // 'premium', 'lister', null = all
  final bool active;
  final int priority;

  PromoBanner({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.image,
    this.audience,
    this.active = true,
    this.priority = 0,
  });

  factory PromoBanner.fromFirestore(String id, Map<String, dynamic> data) {
    return PromoBanner(
      id: id,
      title: data['title'] ?? '',
      subtitle: data['subtitle'] ?? '',
      image: data['image'] ?? '',
      audience: data['audience'],
      active: data['active'] ?? true,
      priority: data['priority'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'image': image,
    'audience': audience,
    'active': active,
    'priority': priority,
  };

  factory PromoBanner.fromJson(Map<String, dynamic> json) {
    return PromoBanner(
      id: json['id'],
      title: json['title'],
      subtitle: json['subtitle'],
      image: json['image'],
      audience: json['audience'],
      active: json['active'],
      priority: json['priority'],
    );
  }
}

/// Promo Banner Service - Handles internal promotional banners
/// Read-only for clients, admin-only writes
class PromoBannerService {
  static final PromoBannerService _instance = PromoBannerService._internal();
  factory PromoBannerService() => _instance;
  PromoBannerService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const String _cacheKey = 'cached_promo_banners';
  static const String _cacheTimeKey = 'promo_banners_cache_time';
  static const Duration _cacheValidity = Duration(hours: 24);

  List<PromoBanner>? _cachedBanners;
  DateTime? _cacheTime;

  /// Get promo banners with 24-hour caching
  Future<List<PromoBanner>> getBanners({String? audience}) async {
    // Check memory cache first
    if (_cachedBanners != null && _isCacheValid()) {
      return _filterByAudience(_cachedBanners!, audience);
    }

    // Check SharedPreferences cache
    final cached = await _loadFromCache();
    if (cached != null && _isCacheValid()) {
      _cachedBanners = cached;
      return _filterByAudience(cached, audience);
    }

    // Fetch from Firestore
    final banners = await _fetchFromFirestore();

    if (banners.isNotEmpty) {
      await _saveToCache(banners);
      _cachedBanners = banners;
      _cacheTime = DateTime.now();
      return _filterByAudience(banners, audience);
    }

    // Fallback to hardcoded banners
    final fallback = _getHardcodedBanners();
    _cachedBanners = fallback;
    return _filterByAudience(fallback, audience);
  }

  /// Fetch banners from Firestore
  Future<List<PromoBanner>> _fetchFromFirestore() async {
    try {
      final snapshot =
          await _firestore
              .collection('promo_banners')
              .where('active', isEqualTo: true)
              .orderBy('priority', descending: true)
              .get();

      return snapshot.docs
          .map((doc) => PromoBanner.fromFirestore(doc.id, doc.data()))
          .toList();
    } catch (e) {
      debugPrint('Error fetching promo banners: $e');
      return [];
    }
  }

  /// Filter banners by audience
  List<PromoBanner> _filterByAudience(
    List<PromoBanner> banners,
    String? audience,
  ) {
    if (audience == null) {
      // Show banners with no audience restriction
      return banners.where((b) => b.audience == null).toList();
    }

    return banners
        .where((b) => b.audience == null || b.audience == audience)
        .toList();
  }

  /// Load banners from SharedPreferences cache
  Future<List<PromoBanner>?> _loadFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(_cacheKey);
      final cacheTime = prefs.getInt(_cacheTimeKey);

      if (cached != null && cacheTime != null) {
        _cacheTime = DateTime.fromMillisecondsSinceEpoch(cacheTime);
        final List<dynamic> decoded = json.decode(cached);
        return decoded.map((item) => PromoBanner.fromJson(item)).toList();
      }
    } catch (e) {
      debugPrint('Error loading banners from cache: $e');
    }
    return null;
  }

  /// Save banners to SharedPreferences cache
  Future<void> _saveToCache(List<PromoBanner> banners) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = json.encode(banners.map((b) => b.toJson()).toList());
      await prefs.setString(_cacheKey, encoded);
      await prefs.setInt(_cacheTimeKey, DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      debugPrint('Error saving banners to cache: $e');
    }
  }

  /// Check if cache is still valid
  bool _isCacheValid() {
    if (_cacheTime == null) return false;
    final age = DateTime.now().difference(_cacheTime!);
    return age < _cacheValidity;
  }

  /// Get hardcoded fallback banners
  List<PromoBanner> _getHardcodedBanners() {
    return [
      PromoBanner(
        id: 'fallback_1',
        title: 'HOSTEL & PGs',
        subtitle: 'Find Your Perfect Accommodation',
        image:
            'https://images.unsplash.com/photo-1522708323590-d24dbb6b0267?auto=format&fit=crop&w=400&q=80',
        audience: 'premium',
      ),
      PromoBanner(
        id: 'fallback_2',
        title: 'NEEDY SERVICES',
        subtitle: 'Get Connected with Local Services',
        image:
            'https://images.unsplash.com/photo-1582735689369-4fe89db7114c?auto=format&fit=crop&w=400&q=80',
        audience: 'lister',
      ),
      PromoBanner(
        id: 'fallback_3',
        title: 'FLATMATES FINDER',
        subtitle: 'Connect With Perfect Roommates',
        image:
            'https://images.unsplash.com/photo-1522202176988-66273c2fd55f?auto=format&fit=crop&w=400&q=80',
      ),
      PromoBanner(
        id: 'fallback_4',
        title: 'ROOM FINDER',
        subtitle: 'Discover Your Ideal Space',
        image:
            'https://images.unsplash.com/photo-1586023492125-27b2c045efd7?auto=format&fit=crop&w=400&q=80',
      ),
    ];
  }

  /// Clear cache (for admin/testing)
  Future<void> clearCache() async {
    _cachedBanners = null;
    _cacheTime = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cacheKey);
    await prefs.remove(_cacheTimeKey);
  }

  /// Force refresh from Firestore
  Future<List<PromoBanner>> forceRefresh({String? audience}) async {
    await clearCache();
    return getBanners(audience: audience);
  }
}
