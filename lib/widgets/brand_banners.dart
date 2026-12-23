import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/brand_banner.dart';
import 'package:buddy/services/analytics_service.dart';
import 'package:buddy/widgets/listing/listing_photo.dart';

/// Live banners for one [placement]. Takes no space when there are none.
class BrandBanners extends StatefulWidget {
  final String placement;

  const BrandBanners({super.key, required this.placement});

  @override
  State<BrandBanners> createState() => _BrandBannersState();
}

class _BrandBannersState extends State<BrandBanners> {
  static final _counted = <String>{}; // One view per banner per app start
  List<BrandBanner> _banners = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final result =
          await FirebaseFirestore.instance.collection('promo_banners').get();
      final now = DateTime.now();
      final live = [
        for (final d in result.docs)
          if (BrandBanner.fromMap(d.id, d.data()) case final b
              when b.placement == widget.placement && b.isLive(now))
            b,
      ];
      if (mounted) setState(() => _banners = live);
    } catch (e) {
      debugPrint('Could not load banners: $e');
    }
  }

  Map<String, Object?> _about(BrandBanner b) => {
    'banner': b.id,
    'sponsor': b.sponsor.isEmpty ? 'livora' : b.sponsor,
    'placement': b.placement,
  };

  @override
  Widget build(BuildContext context) =>
      _banners.isEmpty
          ? const SizedBox.shrink()
          : Padding(
            padding: const EdgeInsets.only(top: LivoraTokens.space16),
            child: BrandBannerCarousel(
              banners: _banners,
              onShown: (b) {
                if (_counted.add(b.id)) {
                  AnalyticsService.log('banner_view', _about(b));
                }
              },
              onTap: (b) async {
                AnalyticsService.log('banner_click', _about(b));
                try {
                  await launchUrl(
                    b.link!,
                    mode: LaunchMode.externalApplication,
                  );
                } catch (e) {
                  debugPrint('Could not open banner link: $e');
                }
              },
            ),
          );
}

/// Moves on by itself, and stops while touched, hidden, or when the phone asks
/// for less motion or uses a screen reader.
class BrandBannerCarousel extends StatefulWidget {
  final List<BrandBanner> banners;
  final ValueChanged<BrandBanner> onShown;
  final ValueChanged<BrandBanner> onTap;

  const BrandBannerCarousel({
    super.key,
    required this.banners,
    required this.onShown,
    required this.onTap,
  });

  @override
  State<BrandBannerCarousel> createState() => _BrandBannerCarouselState();
}

class _BrandBannerCarouselState extends State<BrandBannerCarousel> {
  final _pages = PageController();
  Timer? _timer;
  int _index = 0;
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    widget.onShown(widget.banners.first);
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _next());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (!mounted || _touched || widget.banners.length < 2) return;
    if (!_pages.hasClients || !TickerMode.of(context)) return;
    final media = MediaQuery.of(context);
    if (media.disableAnimations || media.accessibleNavigation) return;
    _pages.animateToPage(
      (_index + 1) % widget.banners.length,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final banners = widget.banners;
    return Column(
      children: [
        SizedBox(
          height: 104 + MediaQuery.textScalerOf(context).scale(44),
          child: Listener(
            onPointerDown: (_) => _touched = true,
            onPointerUp: (_) => _touched = false,
            onPointerCancel: (_) => _touched = false,
            child: PageView.builder(
              controller: _pages,
              itemCount: banners.length,
              onPageChanged: (i) {
                setState(() => _index = i);
                widget.onShown(banners[i]);
              },
              itemBuilder: (context, i) => _banner(banners[i]),
            ),
          ),
        ),
        if (banners.length > 1)
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(top: LivoraTokens.space8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < banners.length; i++)
                    AnimatedContainer(
                      duration: context.motion(LivoraTokens.pageMotion),
                      width: i == _index ? 18 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: i == _index ? t.primaryText : t.border,
                        borderRadius: BorderRadius.circular(
                          LivoraTokens.radiusPill,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _banner(BrandBanner b) {
    // Dark in both themes: the text sits on a photo
    const d = LivoraTokens.dark;
    return MergeSemantics(
      child: Semantics(
        button: b.link != null,
        child: Material(
          color: d.surface,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(LivoraTokens.radiusCard),
          child: InkWell(
            onTap: b.link == null ? null : () => widget.onTap(b),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (b.image.isNotEmpty)
                  ListingPhoto(url: b.image, category: 'service'),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomLeft,
                      end: Alignment.topRight,
                      colors: [
                        d.bg.withValues(alpha: 0.92),
                        d.bg.withValues(alpha: 0.72),
                        d.bg.withValues(alpha: 0.1),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(LivoraTokens.space16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (b.sponsor.isNotEmpty)
                              Text(
                                'Sponsored · ${b.sponsor}',
                                style: d.label.copyWith(fontSize: 12),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            Text(
                              b.title,
                              style: d.section,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (b.subtitle.isNotEmpty)
                              Text(
                                b.subtitle,
                                style: d.label.copyWith(color: d.textPrimary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      if (b.link != null)
                        Container(
                          margin: const EdgeInsets.only(
                            left: LivoraTokens.space12,
                          ),
                          padding: const EdgeInsets.all(LivoraTokens.space8),
                          decoration: BoxDecoration(
                            color: d.textPrimary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.arrow_forward,
                            color: d.bg,
                            size: 18,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
