import 'package:flutter/material.dart';
import '../services/promo_banner_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:async';

/// Internal Promo Banner Carousel - Shows app promotions to premium/lister users
/// Auto-rotates banners with smooth animations
class PromoBannerCarousel extends StatefulWidget {
  final String? audience; // 'premium', 'lister', or null for all
  final Duration rotationInterval;
  final double height;

  const PromoBannerCarousel({
    Key? key,
    this.audience,
    this.rotationInterval = const Duration(seconds: 4),
    this.height = 120,
  }) : super(key: key);

  @override
  State<PromoBannerCarousel> createState() => _PromoBannerCarouselState();
}

class _PromoBannerCarouselState extends State<PromoBannerCarousel> {
  final PromoBannerService _bannerService = PromoBannerService();
  List<PromoBanner> _banners = [];
  int _currentIndex = 0;
  Timer? _rotationTimer;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBanners();
  }

  @override
  void dispose() {
    _rotationTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadBanners() async {
    final banners = await _bannerService.getBanners(audience: widget.audience);
    if (mounted) {
      setState(() {
        _banners = banners;
        _isLoading = false;
      });
      if (_banners.isNotEmpty) {
        _startRotation();
      }
    }
  }

  void _startRotation() {
    _rotationTimer = Timer.periodic(widget.rotationInterval, (timer) {
      if (mounted && _banners.isNotEmpty) {
        setState(() {
          _currentIndex = (_currentIndex + 1) % _banners.length;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: Colors.grey[800],
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_banners.isEmpty) {
      return const SizedBox.shrink();
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      child: _buildBanner(_banners[_currentIndex]),
    );
  }

  Widget _buildBanner(PromoBanner banner) {
    return Container(
      key: ValueKey(banner.id),
      height: widget.height,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            // Background image
            if (banner.image.isNotEmpty)
              Positioned.fill(
                child: CachedNetworkImage(
                  imageUrl: banner.image,
                  fit: BoxFit.cover,
                ),
              ),
            // Dark overlay for better text readability (matching original)
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Colors.black.withOpacity(0.4),
              ),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    banner.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    banner.subtitle,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: 14,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
