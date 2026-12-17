import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:io' show Platform;
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Rotating Ad Banner Widget - Policy-safe banner ad container
/// Complies with Google AdMob policy (uses native SDK refresh rate instead of custom code timers)
class RotatingAdBanner extends StatefulWidget {
  final Duration rotationInterval;
  final List<String>? adUnitIds;

  const RotatingAdBanner({
    Key? key,
    this.rotationInterval = const Duration(seconds: 30),
    this.adUnitIds,
  }) : super(key: key);

  @override
  State<RotatingAdBanner> createState() => _RotatingAdBannerState();
}

class _RotatingAdBannerState extends State<RotatingAdBanner>
    with WidgetsBindingObserver {
  BannerAd? _currentAd;
  bool _isAdLoaded = false;
  bool _isLoadingAd = false;
  bool _hasFailedToLoad = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadBannerAd();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeCurrentAd();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_isAdLoaded && !_isLoadingAd) {
      _loadBannerAd();
    }
  }

  /// Load policy-compliant banner ad
  void _loadBannerAd() {
    if (kIsWeb || _isLoadingAd || _isAdLoaded) return;

    _isLoadingAd = true;
    _hasFailedToLoad = false;
    final adUnitId =
        (widget.adUnitIds != null && widget.adUnitIds!.isNotEmpty)
            ? widget.adUnitIds!.first
            : AdConfig.bannerAdUnitId;

    debugPrint('RotatingAdBanner: Loading banner ad with ID $adUnitId');

    final ad = BannerAd(
      adUnitId: adUnitId,
      size: AdSize.banner, // Standard banner (320x50)
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (Ad ad) {
          debugPrint('RotatingAdBanner: Banner ad loaded successfully');
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _currentAd = ad as BannerAd;
            _isAdLoaded = true;
            _isLoadingAd = false;
            _hasFailedToLoad = false;
          });
        },
        onAdFailedToLoad: (Ad ad, LoadAdError error) {
          debugPrint(
            'RotatingAdBanner: Banner ad failed to load: ${error.message}',
          );
          ad.dispose();
          if (!mounted) return;
          setState(() {
            _currentAd = null;
            _isLoadingAd = false;
            _isAdLoaded = false;
            _hasFailedToLoad = true;
          });
        },
        onAdOpened: (Ad ad) {
          debugPrint('RotatingAdBanner: Ad opened');
        },
        onAdClosed: (Ad ad) {
          debugPrint('RotatingAdBanner: Ad closed');
        },
      ),
    );

    ad.load();
  }

  void _disposeCurrentAd() {
    _currentAd?.dispose();
    _currentAd = null;
    _isAdLoaded = false;
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || _hasFailedToLoad) {
      return const SizedBox.shrink();
    }

    if (!_isAdLoaded || _currentAd == null) {
      return _buildPlaceholder();
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Ad label (Google policy requirement)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              color: Colors.grey[300],
              child: Text(
                'Ad',
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            // Ad widget
            SizedBox(
              width: _currentAd!.size.width.toDouble(),
              height: _currentAd!.size.height.toDouble(),
              child: AdWidget(ad: _currentAd!),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      height: 60,
      margin: const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.grey[200],
      ),
      child: const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

/// Ad Configuration - Centralized ad unit management
class AdConfig {
  // App ID
  static const String appId = 'ca-app-pub-6425198390990278~4885455505';

  /// Banner Ad Unit ID (Test ID in Debug mode, Production ID in Release)
  static String get bannerAdUnitId {
    if (kDebugMode) {
      if (!kIsWeb && Platform.isIOS) {
        return 'ca-app-pub-3940256099942544/2934735716'; // iOS Test Banner ID
      }
      return 'ca-app-pub-3940256099942544/6300978111'; // Android Test Banner ID
    }
    return 'ca-app-pub-6425198390990278/6062805804';
  }

  /// Native Ad Unit ID for custom sponsored cards
  static String get nativeAdUnitId {
    if (kDebugMode) {
      if (!kIsWeb && Platform.isIOS) {
        return 'ca-app-pub-3940256099942544/3986624511'; // iOS Test Native ID
      }
      return 'ca-app-pub-3940256099942544/2247696110'; // Android Test Native ID
    }
    return 'ca-app-pub-6425198390990278/6062805804';
  }

  /// Native Ad Unit ID for property details page
  static String get propertyDetailsNativeAdUnitId {
    if (kDebugMode) {
      if (!kIsWeb && Platform.isIOS) {
        return 'ca-app-pub-3940256099942544/3986624511'; // iOS Test Native ID
      }
      return 'ca-app-pub-3940256099942544/2247696110'; // Android Test Native ID
    }
    return 'ca-app-pub-6425198390990278/7245310366';
  }

  /// Get ad unit IDs for rotation (convenience getter)
  static List<String> getRotationAdUnits() {
    return [bannerAdUnitId];
  }
}
