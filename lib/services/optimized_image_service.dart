import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

// Image cache entry class
class _ImageCacheEntry {
  final String optimizedUrl;
  final DateTime timestamp;
  final int width;
  final int height;

  _ImageCacheEntry({
    required this.optimizedUrl,
    required this.timestamp,
    required this.width,
    required this.height,
  });

  bool get isExpired =>
      DateTime.now().difference(timestamp) > const Duration(hours: 24);
}

class OptimizedImageService {
  static final OptimizedImageService _instance =
      OptimizedImageService._internal();
  factory OptimizedImageService() => _instance;
  OptimizedImageService._internal();

  // Image cache configuration
  static const int _maxCacheSize = 100; // Maximum number of cached images
  static const Duration _cacheExpiry = Duration(hours: 24);

  // Memory cache for image URLs and their optimized versions
  final Map<String, _ImageCacheEntry> _imageCache = {};

  /// Get optimized image URL with proper sizing
  String getOptimizedImageUrl(
    String originalUrl,
    BuildContext context, {
    double? targetWidth,
    double? targetHeight,
  }) {
    if (originalUrl.isEmpty) return '';

    // Use device pixel ratio for proper sizing
    final devicePixelRatio = MediaQuery.of(context).devicePixelRatio;
    final width = targetWidth ?? 300.0;
    final height = targetHeight ?? 200.0;

    // Create cache key
    final cacheKey = '${originalUrl}_${width.round()}_${height.round()}';

    // Check cache first
    final cached = _imageCache[cacheKey];
    if (cached != null && !cached.isExpired) {
      return cached.optimizedUrl;
    }

    // Generate optimized URL based on image source
    String optimizedUrl = originalUrl;

    // Firebase Storage optimization
    if (originalUrl.contains('firebasestorage.googleapis.com')) {
      if (!originalUrl.contains('alt=media')) {
        final separator = originalUrl.contains('?') ? '&' : '?';
        optimizedUrl = '$originalUrl${separator}alt=media';
      }

      // Add size parameters for Firebase Storage
      if (width > 0 && height > 0) {
        final sizeParam = '&w=${width.round()}&h=${height.round()}';
        optimizedUrl = '$optimizedUrl$sizeParam';
      }
    }
    // Cloudinary optimization with modern parameters
    else if (originalUrl.contains('cloudinary.com')) {
      try {
        // Add transformation parameters for Cloudinary
        // Use q_auto for automatic quality, f_auto for format, w_ for width
        final parts = originalUrl.split('/upload/');
        if (parts.length == 2) {
          final transformation =
              'q_auto,f_auto,w_${width.round()},h_${height.round()},c_limit';
          optimizedUrl = '${parts[0]}/upload/$transformation/${parts[1]}';
        }
      } catch (e) {
        debugPrint('Error optimizing Cloudinary URL: $e');
        // Fallback to original URL
      }
    }
    // Generic image optimization
    else if (originalUrl.contains('unsplash.com') ||
        originalUrl.contains('pexels.com') ||
        originalUrl.contains('pixabay.com')) {
      // Add size parameters for stock photo services
      final separator = originalUrl.contains('?') ? '&' : '?';
      optimizedUrl =
          '$originalUrl${separator}w=${width.round()}&h=${height.round()}&fit=crop&q=80';
    }

    // Cache the optimized URL
    _saveToCache(cacheKey, optimizedUrl, width.round(), height.round());

    return optimizedUrl;
  }

  /// Build optimized CachedNetworkImage with proper error handling
  Widget buildOptimizedImage({
    required String imageUrl,
    required double width,
    required double height,
    required BuildContext context,
    BoxFit fit = BoxFit.cover,
    BorderRadius? borderRadius,
    Widget? placeholder,
    Widget? errorWidget,
    Color? placeholderColor,
    Color? errorColor,
  }) {
    if (imageUrl.isEmpty) {
      return _buildPlaceholder(
        width: width,
        height: height,
        color: errorColor ?? Colors.grey[300]!,
        borderRadius: borderRadius,
      );
    }

    // Get optimized URL
    final optimizedUrl = getOptimizedImageUrl(
      imageUrl,
      context,
      targetWidth: width,
      targetHeight: height,
    );

    // Calculate memory cache dimensions
    final devicePixelRatio = MediaQuery.of(context).devicePixelRatio;
    final memCacheWidth = (width * devicePixelRatio).round();
    final memCacheHeight = (height * devicePixelRatio).round();

    Widget imageWidget = CachedNetworkImage(
      imageUrl: optimizedUrl,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: memCacheWidth,
      memCacheHeight: memCacheHeight,
      maxWidthDiskCache: memCacheWidth,
      maxHeightDiskCache: memCacheHeight,
      placeholder:
          (context, url) =>
              placeholder ??
              _buildShimmerPlaceholder(
                width: width,
                height: height,
                color: placeholderColor ?? Colors.grey[200]!,
                borderRadius: borderRadius,
              ),
      errorWidget:
          (context, url, error) =>
              errorWidget ??
              _buildErrorWidget(
                width: width,
                height: height,
                color: errorColor ?? Colors.grey[300]!,
                borderRadius: borderRadius,
              ),
      fadeInDuration: const Duration(milliseconds: 300),
      fadeOutDuration: const Duration(milliseconds: 300),
    );

    // Apply border radius if specified
    if (borderRadius != null) {
      imageWidget = ClipRRect(borderRadius: borderRadius, child: imageWidget);
    }

    return imageWidget;
  }

  /// Build optimized image for list items with lazy loading
  Widget buildListImage({
    required String imageUrl,
    required double width,
    required double height,
    required BuildContext context,
    BoxFit fit = BoxFit.cover,
    BorderRadius? borderRadius,
    bool isPriority = false,
  }) {
    if (imageUrl.isEmpty) {
      return _buildPlaceholder(
        width: width,
        height: height,
        color: Colors.grey[300]!,
        borderRadius: borderRadius,
      );
    }

    // Use lower quality for list items to improve performance
    final listWidth = isPriority ? width : width * 0.8;
    final listHeight = isPriority ? height : height * 0.8;

    return buildOptimizedImage(
      imageUrl: imageUrl,
      width: listWidth,
      height: listHeight,
      context: context,
      fit: fit,
      borderRadius: borderRadius,
      placeholderColor: Colors.grey[200]!,
      errorColor: Colors.grey[300]!,
    );
  }

  /// Build profile image with fallback
  Widget buildProfileImage({
    required String? imageUrl,
    required double size,
    required BuildContext context,
    Widget? fallbackIcon,
  }) {
    if (imageUrl == null || imageUrl.isEmpty) {
      return _buildProfilePlaceholder(size: size, fallbackIcon: fallbackIcon);
    }

    return ClipOval(
      child: buildOptimizedImage(
        imageUrl: imageUrl,
        width: size,
        height: size,
        context: context,
        fit: BoxFit.cover,
        placeholderColor: Colors.grey[200]!,
        errorColor: Colors.grey[300]!,
      ),
    );
  }

  /// Preload images for better user experience
  Future<void> preloadImages(
    List<String> imageUrls,
    BuildContext context,
  ) async {
    for (final url in imageUrls.take(5)) {
      // Limit to 5 images to avoid memory issues
      if (url.isNotEmpty) {
        final optimizedUrl = getOptimizedImageUrl(url, context);
        try {
          await precacheImage(
            CachedNetworkImageProvider(optimizedUrl),
            context,
          );
        } catch (e) {
          debugPrint('Failed to preload image: $e');
        }
      }
    }
  }

  /// Clear image cache
  void clearImageCache() {
    _imageCache.clear();
    // Clear Flutter's image cache
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }

  /// Get cache statistics
  Map<String, dynamic> getCacheStats() {
    final now = DateTime.now();
    final expiredEntries =
        _imageCache.values.where((entry) => entry.isExpired).length;

    return {
      'totalEntries': _imageCache.length,
      'expiredEntries': expiredEntries,
      'activeEntries': _imageCache.length - expiredEntries,
      'cacheSize': _maxCacheSize,
    };
  }

  // Private helper methods

  Widget _buildShimmerPlaceholder({
    required double width,
    required double height,
    required Color color,
    BorderRadius? borderRadius,
  }) {
    Widget placeholder = Container(width: width, height: height, color: color);

    if (borderRadius != null) {
      placeholder = ClipRRect(borderRadius: borderRadius, child: placeholder);
    }

    return Shimmer.fromColors(
      baseColor: color,
      highlightColor: Colors.grey[100]!,
      child: placeholder,
    );
  }

  Widget _buildPlaceholder({
    required double width,
    required double height,
    required Color color,
    BorderRadius? borderRadius,
  }) {
    Widget placeholder = Container(
      width: width,
      height: height,
      color: color,
      child: Icon(
        Icons.image_not_supported_outlined,
        color: Colors.grey[400],
        size: width * 0.2,
      ),
    );

    if (borderRadius != null) {
      placeholder = ClipRRect(borderRadius: borderRadius, child: placeholder);
    }

    return placeholder;
  }

  Widget _buildErrorWidget({
    required double width,
    required double height,
    required Color color,
    BorderRadius? borderRadius,
  }) {
    Widget errorWidget = Container(
      width: width,
      height: height,
      color: color,
      child: Icon(
        Icons.broken_image,
        color: Colors.grey[400],
        size: width * 0.2,
      ),
    );

    if (borderRadius != null) {
      errorWidget = ClipRRect(borderRadius: borderRadius, child: errorWidget);
    }

    return errorWidget;
  }

  Widget _buildProfilePlaceholder({
    required double size,
    Widget? fallbackIcon,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        shape: BoxShape.circle,
      ),
      child:
          fallbackIcon ??
          Icon(Icons.person_outline, color: Colors.grey[400], size: size * 0.4),
    );
  }

  void _saveToCache(String key, String optimizedUrl, int width, int height) {
    // Maintain cache size limit
    if (_imageCache.length >= _maxCacheSize) {
      final oldestKey = _imageCache.keys.first;
      _imageCache.remove(oldestKey);
    }

    _imageCache[key] = _ImageCacheEntry(
      optimizedUrl: optimizedUrl,
      timestamp: DateTime.now(),
      width: width,
      height: height,
    );
  }

  /// Clean up expired cache entries
  void _cleanupExpiredCache() {
    _imageCache.removeWhere((key, entry) => entry.isExpired);
  }
}
