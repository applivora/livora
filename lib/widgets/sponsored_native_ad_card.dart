import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'rotating_ad_banner.dart';

class SponsoredNativeAdCard extends StatefulWidget {
  const SponsoredNativeAdCard({super.key});

  @override
  State<SponsoredNativeAdCard> createState() => _SponsoredNativeAdCardState();
}

class _SponsoredNativeAdCardState extends State<SponsoredNativeAdCard>
    with WidgetsBindingObserver {
  NativeAd? _nativeAd;

  bool _isAdLoaded = false;
  bool _hasLoadedOnce = false;
  bool _hasFailedToLoad = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _loadAd();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _nativeAd?.dispose();
    _nativeAd = null;

    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // APP LIFECYCLE
  // ---------------------------------------------------------------------------

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _hasLoadedOnce) {
      debugPrint('SponsoredNativeAd: App resumed, refreshing ad');

      _refreshAd();
    }
  }

  // ---------------------------------------------------------------------------
  // LOAD NATIVE AD
  // ---------------------------------------------------------------------------

  void _loadAd() {
    if (kIsWeb) {
      return;
    }

    // Prevent duplicate loads.
    if (_isLoading || _isAdLoaded || _nativeAd != null) {
      return;
    }

    _isLoading = true;
    _hasFailedToLoad = false;

    debugPrint('📢 SponsoredNativeAd: Loading native ad');
    debugPrint('📢 Ad Unit ID: ${AdConfig.nativeAdUnitId}');

    final NativeAd nativeAd = NativeAd(
      adUnitId: AdConfig.nativeAdUnitId,

      request: const AdRequest(),

      listener: NativeAdListener(
        // ---------------------------------------------------------------------
        // AD LOADED
        // ---------------------------------------------------------------------
        onAdLoaded: (Ad ad) {
          debugPrint('✅ SponsoredNativeAd: Native ad loaded successfully');

          _isLoading = false;

          if (!mounted) {
            ad.dispose();
            return;
          }

          setState(() {
            _nativeAd = ad as NativeAd;
            _isAdLoaded = true;
            _hasLoadedOnce = true;
            _hasFailedToLoad = false;
          });
        },

        // ---------------------------------------------------------------------
        // AD FAILED
        // ---------------------------------------------------------------------
        onAdFailedToLoad: (Ad ad, LoadAdError error) {
          debugPrint('❌ SponsoredNativeAd: Failed to load');

          debugPrint('Error code: ${error.code}');

          debugPrint('Error message: ${error.message}');

          debugPrint('Error domain: ${error.domain}');

          _isLoading = false;

          ad.dispose();

          if (!mounted) {
            return;
          }

          setState(() {
            _nativeAd = null;
            _isAdLoaded = false;
            _hasFailedToLoad = true;
          });
        },

        // ---------------------------------------------------------------------
        // AD CLICKED
        // ---------------------------------------------------------------------
        onAdClicked: (Ad ad) {
          debugPrint('👆 SponsoredNativeAd: Ad clicked');
        },

        // ---------------------------------------------------------------------
        // IMPRESSION
        // ---------------------------------------------------------------------
        onAdImpression: (Ad ad) {
          debugPrint('👁️ SponsoredNativeAd: Ad impression recorded');
        },

        // ---------------------------------------------------------------------
        // AD OPENED
        // ---------------------------------------------------------------------
        onAdOpened: (Ad ad) {
          debugPrint('🔓 SponsoredNativeAd: Ad opened');
        },

        // ---------------------------------------------------------------------
        // AD CLOSED
        // ---------------------------------------------------------------------
        onAdClosed: (Ad ad) {
          debugPrint('🔒 SponsoredNativeAd: Ad closed');
        },
      ),

      // -----------------------------------------------------------------------
      // GOOGLE BUILT-IN NATIVE TEMPLATE
      // -----------------------------------------------------------------------
      //
      // SMALL is better suited for an in-feed advertisement such as:
      //
      // Search Nearby
      // Listing
      // Listing
      // Native Ad
      // Listing
      //
      // This avoids the problem caused by using the MEDIUM template inside
      // a 200px-high container.
      //
      // -----------------------------------------------------------------------
      nativeTemplateStyle: NativeTemplateStyle(
        templateType: TemplateType.small,

        // Livora dark-card background.
        mainBackgroundColor: const Color(0xFF2C2F38),

        // Rounded native-ad container.
        cornerRadius: 12.0,

        // CTA button.
        callToActionTextStyle: NativeTemplateTextStyle(
          textColor: Colors.black,
          backgroundColor: const Color(0xFFFFC107),
          style: NativeTemplateFontStyle.bold,
          size: 14.0,
        ),

        // Primary text such as headline.
        primaryTextStyle: NativeTemplateTextStyle(
          textColor: Colors.white,
          style: NativeTemplateFontStyle.bold,
          size: 16.0,
        ),

        // Secondary text such as advertiser/body.
        secondaryTextStyle: NativeTemplateTextStyle(
          textColor: Colors.white70,
          style: NativeTemplateFontStyle.normal,
          size: 14.0,
        ),
      ),
    );

    _nativeAd = nativeAd;

    nativeAd.load();
  }

  // ---------------------------------------------------------------------------
  // REFRESH AD
  // ---------------------------------------------------------------------------

  void _refreshAd() {
    if (kIsWeb) {
      return;
    }

    debugPrint('🔄 SponsoredNativeAd: Refreshing native ad');

    _isLoading = false;

    // Dispose previous ad.
    _nativeAd?.dispose();

    _nativeAd = null;

    if (mounted) {
      setState(() {
        _isAdLoaded = false;
        _hasFailedToLoad = false;
      });

      Future.delayed(const Duration(milliseconds: 500), () {
        if (!mounted) {
          return;
        }

        _loadAd();
      });
    }
  }

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Native ads aren't supported on Web through this implementation.
    if (kIsWeb) {
      return const SizedBox.shrink();
    }

    // Don't display anything if loading failed.
    if (_hasFailedToLoad) {
      return const SizedBox.shrink();
    }

    // Display loading placeholder while ad is loading.
    if (!_isAdLoaded || _nativeAd == null) {
      return _buildPlaceholder();
    }

    return _buildNativeAd();
  }

  // ---------------------------------------------------------------------------
  // NATIVE AD WIDGET
  // ---------------------------------------------------------------------------

  Widget _buildNativeAd() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2F38),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.20),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),

      // IMPORTANT:
      //
      // Do not put another Flutter widget around individual native-ad
      // assets. AdWidget represents the complete NativeAdView generated
      // by Google's NativeTemplateStyle.
      //
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: double.infinity,

          // Small native template.
          //
          // Giving it enough vertical space prevents native assets such as
          // advertiser attribution from extending outside NativeAdView.
          height: 120,

          child: AdWidget(ad: _nativeAd!),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // LOADING PLACEHOLDER
  // ---------------------------------------------------------------------------

  Widget _buildPlaceholder() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      height: 120,
      decoration: BoxDecoration(
        color: const Color(0xFF2C2F38),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.20),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: Colors.amber,
          ),
        ),
      ),
    );
  }
}
