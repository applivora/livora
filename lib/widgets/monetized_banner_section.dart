import 'package:flutter/material.dart';
import '../services/monetization_resolver.dart';
import '../widgets/rotating_ad_banner.dart';
import '../widgets/promo_banner_carousel.dart';

/// Monetized Banner Section - Shows ads for free users, promo banners for premium/lister
class MonetizedBannerSection extends StatelessWidget {
  final double height;

  const MonetizedBannerSection({Key? key, this.height = 120}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final monetization = MonetizationResolver();

    if (monetization.shouldShowAds) {
      // Free user → Show Google Ads
      return RotatingAdBanner(
        adUnitIds: AdConfig.getRotationAdUnits(),
        rotationInterval: const Duration(seconds: 12),
      );
    } else if (monetization.shouldShowInternalBanners) {
      // Premium/Lister → Show internal promo banners
      return PromoBannerCarousel(
        audience: monetization.userRole == 'premium' ? 'premium' : 'lister',
        height: height,
      );
    } else {
      // No banners (fallback)
      return const SizedBox.shrink();
    }
  }
}
