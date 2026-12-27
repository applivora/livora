import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/listing_filter.dart' show listingCity;
import 'package:buddy/models/listing_view.dart';
import 'package:buddy/models/onboarding_draft.dart';
import 'package:buddy/services/membership_service.dart';
import 'package:buddy/services/monetization_resolver.dart';
import 'package:buddy/services/recently_viewed.dart';
import 'package:buddy/services/saved_listings.dart';
import 'package:buddy/widgets/common/full_screen_image_gallery.dart';
import 'package:buddy/widgets/common/listing_bottom_action_bar.dart';
import 'package:buddy/widgets/listing/listing_detail_body.dart';
import 'package:buddy/widgets/listing/listing_photo.dart';
import 'package:buddy/widgets/listing/nearby_listings.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_empty_state.dart';
import 'package:buddy/widgets/livora/lv_skeleton.dart';
import 'package:buddy/widgets/premium_plan_prompt_sheet.dart';
import 'package:buddy/widgets/property_details_ad_card.dart';
import 'package:buddy/widgets/report_dialog.dart';

const _storeLink =
    'https://play.google.com/store/apps/details?id=com.livora.app';

Future<void> shareListing(ListingView view) => Share.share(
  [
    view.title,
    if (view.price != null) view.price!,
    if (view.location.isNotEmpty) view.location,
    'Find it on Livora: $_storeLink',
  ].join('\n'),
  subject: view.title,
);

/// Detail page shared by every kind of listing.
class ListingDetailPage extends StatefulWidget {
  final String category;
  final String listingId;

  /// Shown as is instead of loading [listingId].
  final Map<String, dynamic>? data;

  /// A look before posting: no saving, sharing, reporting or contact.
  final bool preview;

  /// Field on the user document that lists saved ids.
  final String? bookmarkField;

  /// Placed under the header, such as a vibe match.
  final Widget? Function(ListingView view)? extra;
  final bool showAd;

  const ListingDetailPage({
    super.key,
    required this.category,
    required this.listingId,
    this.data,
    this.preview = false,
    this.bookmarkField,
    this.extra,
    this.showAd = false,
  });

  @override
  State<ListingDetailPage> createState() => _ListingDetailPageState();
}

class _ListingDetailPageState extends State<ListingDetailPage> {
  ListingView? _view;
  Map<String, dynamic> _data = const {};
  String? _sharing;
  final _scroll = ScrollController();
  bool _collapsed = false;
  String? _problem;
  bool _canRetry = false;

  String? get _me => FirebaseAuth.instance.currentUser?.uid;
  bool get _isPerson => widget.category == 'flatmate';

  @override
  void initState() {
    super.initState();
    final data = widget.data;
    if (data != null) {
      _use(data);
    } else {
      _load();
    }
    _scroll.addListener(() {
      final collapsed = _scroll.offset > (_isPerson ? 210 : _photoHeight - 80);
      if (collapsed != _collapsed) setState(() => _collapsed = collapsed);
    });
    if (!widget.preview && widget.bookmarkField != null) {
      SavedListings.start();
    }
  }

  double get _photoHeight => _view?.photos.isEmpty ?? true ? 220 : 372;

  void _use(Map<String, dynamic> data) {
    _data = data;
    _view = ListingView.of(widget.category, data);
    if (widget.category == 'hostel') {
      final options = pricedSharing(data);
      if (options.isNotEmpty) {
        // Starts on the cheapest, the price people came for
        _sharing = options.reduce((a, b) => b.$2 < a.$2 ? b : a).$1.id;
      }
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _problem = null;
      _canRetry = false;
    });
    try {
      final doc =
          widget.listingId.isEmpty
              ? null
              : await FirebaseFirestore.instance
                  .collection('listings')
                  .doc(widget.listingId)
                  .get();
      if (!mounted) return;
      final data = doc?.data();
      setState(() {
        if (data == null) {
          _problem = 'This listing is no longer available.';
        } else {
          _use(data);
        }
      });
      if (data != null) {
        await RecentlyViewed.add(widget.category, widget.listingId);
      }
    } catch (e) {
      debugPrint('Could not load listing: $e');
      if (!mounted) return;
      setState(() {
        _problem = 'Check your connection and try again.';
        _canRetry = true;
      });
    }
  }

  Future<void> _toggleSaved() async {
    HapticFeedback.lightImpact();
    try {
      await SavedListings.toggle(widget.category, widget.listingId);
    } catch (e) {
      debugPrint('Could not update wishlist: $e');
      _say('Could not update your wishlist. Try again.');
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openMap(ListingView view) async {
    if (!await MembershipService().hasActiveMembership()) {
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const PremiumPlanPromptSheet(),
      );
      return;
    }
    final query =
        view.lat != null && view.lng != null
            ? '${view.lat},${view.lng}'
            : view.location;
    try {
      final opened = await launchUrl(
        Uri.https('www.google.com', '/maps/search/', {
          'api': '1',
          'query': query,
        }),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) _say('Could not open maps.');
    } catch (e) {
      debugPrint('Could not open maps: $e');
      _say('Could not open maps.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final view = _view;
    if (view == null) {
      return Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(backgroundColor: t.bg, foregroundColor: t.textPrimary),
        body:
            _problem == null
                ? const Padding(
                  padding: EdgeInsets.all(LivoraTokens.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LvSkeleton(height: 220),
                      SizedBox(height: LivoraTokens.space16),
                      LvSkeleton(height: 24, width: 220),
                      SizedBox(height: LivoraTokens.space8),
                      LvSkeleton(),
                    ],
                  ),
                )
                : LvEmptyState(
                  icon: Icons.search_off,
                  title: 'Could not open this',
                  message: _problem!,
                  action:
                      _canRetry
                          ? LvButton(label: 'Try again', onPressed: _load)
                          : null,
                ),
      );
    }

    final chosen =
        pricedSharing(_data).where((o) => o.$1.id == _sharing).firstOrNull;
    final mine = view.ownerId.isNotEmpty && view.ownerId == _me;
    return Scaffold(
      backgroundColor: t.bg,
      extendBodyBehindAppBar: _isPerson,
      appBar: _isPerson ? _personBar(view) : null,
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          if (_isPerson)
            SliverToBoxAdapter(child: PersonHero(data: _data, view: view))
          else
            _photoBar(view),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              LivoraTokens.space16,
              0,
              LivoraTokens.space16,
              LivoraTokens.space32,
            ),
            sliver: SliverList.list(
              children: [
                if (widget.preview)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: LivoraTokens.space16,
                    ),
                    child: Text(
                      'Preview. This is how people will see it.',
                      style: t.label,
                    ),
                  ),
                ListingDetailBody(
                  category: widget.category,
                  data: _data,
                  view: view,
                  sharing: _sharing,
                  onSharing: (id) => setState(() => _sharing = id),
                  onMap: widget.preview ? null : () => _openMap(view),
                  extra: widget.extra?.call(view),
                  more: [
                    if (!widget.preview) _similar(view),
                    if (widget.showAd &&
                        !widget.preview &&
                        MonetizationResolver().shouldShowAds)
                      const Padding(
                        padding: EdgeInsets.only(top: LivoraTokens.space24),
                        child: PropertyDetailsAdCard(),
                      ),
                  ],
                  onReport:
                      widget.preview || mine || widget.listingId.isEmpty
                          ? null
                          : () => showReportDialog(
                            context,
                            'listing',
                            widget.listingId,
                          ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar:
          widget.preview || mine
              ? null
              : ListingBottomActionBar(
                category: widget.category,
                price:
                    chosen == null
                        ? view.price
                        : '${rupees(chosen.$2)} per month',
                priceNote: chosen?.$1.label,
                phone: view.phone,
                otherUserId: view.ownerId,
                otherUserName: view.ownerName.isEmpty ? 'User' : view.ownerName,
              ),
    );
  }

  /// Others of the same kind nearby.
  Widget _similar(ListingView view) {
    final city = listingCity(_data);
    final unknown = city.isEmpty || city == 'other';
    if (_isPerson || (view.lat == null && unknown)) {
      return const SizedBox.shrink();
    }
    return NearbyListings(
      category: widget.category,
      prefs: OnboardingDraft(
        lat: view.lat,
        lng: view.lng,
        cityId: unknown ? 'unknown' : city,
      ),
      title: 'More like this nearby',
      useBudget: false,
      hideWhenEmpty: true,
      where:
          (d) =>
              '${d['key'] ?? d['id']}' != widget.listingId &&
              (widget.category != 'service' ||
                  d['serviceType'] == _data['serviceType']),
    );
  }

  /// Buttons on glass, one pill per side.
  Widget _glass(List<(IconData, String, VoidCallback, bool)> buttons) {
    final t = context.tokens;
    return Center(
      child: Material(
        color: t.surface.withValues(alpha: 0.8),
        clipBehavior: Clip.antiAlias,
        shape: const StadiumBorder(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (icon, label, onPressed, on) in buttons)
              IconButton(
                icon: Icon(icon, size: 22),
                tooltip: label,
                onPressed: onPressed,
                style: IconButton.styleFrom(
                  foregroundColor: on ? t.primaryText : t.textPrimary,
                  fixedSize: const Size.square(44),
                  minimumSize: const Size.square(44),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _back() => _glass([
    (
      Icons.arrow_back_ios_new,
      'Back',
      () => Navigator.maybePop(context),
      false,
    ),
  ]);

  Widget _barTitle(ListingView view) => AnimatedOpacity(
    opacity: _collapsed ? 1 : 0,
    duration: context.motion(LivoraTokens.tapMotion),
    child: ExcludeSemantics(
      child: Text(
        view.title,
        style: context.tokens.heading,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );

  /// A hairline under the bar once the page has scrolled beneath it.
  Border? get _barLine =>
      _collapsed
          ? Border(bottom: BorderSide(color: context.tokens.border, width: 0.5))
          : null;

  PreferredSizeWidget _personBar(ListingView view) => AppBar(
    backgroundColor: context.tokens.bg.withValues(alpha: _collapsed ? 0.94 : 0),
    shape: _barLine,
    scrolledUnderElevation: 0,
    surfaceTintColor: Colors.transparent,
    automaticallyImplyLeading: false,
    centerTitle: true,
    leadingWidth: 68,
    leading: _back(),
    title: _barTitle(view),
    actions: const [SizedBox(width: 68)], // Keeps the title centred
  );

  Widget _photoBar(ListingView view) {
    final t = context.tokens;
    return SliverAppBar(
      pinned: true,
      expandedHeight: _photoHeight,
      shape: _barLine,
      backgroundColor: t.bg,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      centerTitle: true,
      leadingWidth: 68,
      leading: _back(),
      title: _barTitle(view),
      actions:
          widget.preview
              ? null
              : [
                ValueListenableBuilder(
                  valueListenable: SavedListings.ids,
                  builder: (context, _, __) {
                    final saved = SavedListings.has(widget.listingId);
                    return _glass([
                      if (widget.bookmarkField != null)
                        (
                          saved ? Icons.bookmark : Icons.bookmark_border,
                          saved ? 'Remove from wishlist' : 'Save to wishlist',
                          _toggleSaved,
                          saved,
                        ),
                      (
                        Icons.ios_share,
                        'Share',
                        () => shareListing(view),
                        false,
                      ),
                    ]);
                  },
                ),
                const SizedBox(width: LivoraTokens.space12),
              ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        background: Stack(
          fit: StackFit.expand,
          children: [
            PhotoSwiper(
              photos: view.photos,
              category: widget.category,
              cacheWidth: 1200,
              dotsBottom: 40,
              onTap:
                  (i) => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => FullScreenImageGallery(
                            images: view.photos,
                            initialIndex: i,
                          ),
                    ),
                  ),
            ),
            // The page slides over the photo with rounded corners
            Positioned(
              left: 0,
              right: 0,
              bottom: -1,
              height: 28,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: t.bg,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
