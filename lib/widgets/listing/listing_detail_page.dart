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
  bool _saved = false;
  int _photo = 0;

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
      final collapsed = _scroll.offset > (_isPerson ? 170 : _photoHeight - 60);
      if (collapsed != _collapsed) setState(() => _collapsed = collapsed);
    });
    if (!widget.preview && widget.bookmarkField != null) _loadSaved();
  }

  double get _photoHeight => _view?.photos.isEmpty ?? true ? 180 : 300;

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

  DocumentReference<Map<String, dynamic>>? get _user =>
      _me == null
          ? null
          : FirebaseFirestore.instance.collection('users').doc(_me);

  Future<void> _loadSaved() async {
    try {
      final data = (await _user?.get())?.data();
      final saved = data?[widget.bookmarkField];
      if (mounted && saved is List) {
        setState(() => _saved = saved.contains(widget.listingId));
      }
    } catch (e) {
      debugPrint('Could not read saved listings: $e');
    }
  }

  Future<void> _toggleSaved() async {
    HapticFeedback.lightImpact();
    final save = !_saved;
    setState(() => _saved = save);
    try {
      await _user?.set({
        widget.bookmarkField!:
            save
                ? FieldValue.arrayUnion([widget.listingId])
                : FieldValue.arrayRemove([widget.listingId]),
      }, SetOptions(merge: true));
      _say(save ? 'Saved to your wishlist' : 'Removed from your wishlist');
    } catch (e) {
      debugPrint('Could not update wishlist: $e');
      if (mounted) setState(() => _saved = !save);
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
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          _appBar(view),
          SliverPadding(
            padding: const EdgeInsets.all(LivoraTokens.space16),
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
                ),
                if (!widget.preview) _similar(view),
                if (widget.showAd &&
                    !widget.preview &&
                    MonetizationResolver().shouldShowAds) ...[
                  const SizedBox(height: LivoraTokens.space24),
                  const PropertyDetailsAdCard(),
                ],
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

  Widget _appBar(ListingView view) {
    final t = context.tokens;
    final photos = _isPerson ? const <String>[] : view.photos;
    Widget round(IconData icon, String label, VoidCallback onPressed) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Center(
            child: IconButton(
              icon: Icon(icon),
              tooltip: label,
              onPressed: onPressed,
              style: IconButton.styleFrom(
                backgroundColor: t.surface.withValues(alpha: 0.9),
                foregroundColor: t.textPrimary,
                fixedSize: const Size.square(44),
                minimumSize: const Size.square(44),
                padding: EdgeInsets.zero,
              ),
            ),
          ),
        );
    return SliverAppBar(
      pinned: true,
      expandedHeight: _isPerson ? null : _photoHeight,
      title: AnimatedOpacity(
        opacity: _collapsed ? 1 : 0,
        duration: context.motion(LivoraTokens.tapMotion),
        child: ExcludeSemantics(
          excluding: !_collapsed,
          child: Text(
            view.title,
            style: t.heading,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      backgroundColor: t.bg,
      foregroundColor: t.textPrimary,
      automaticallyImplyLeading: false,
      leading: round(
        Icons.arrow_back,
        'Back',
        () => Navigator.maybePop(context),
      ),
      actions:
          widget.preview
              ? null
              : [
                if (widget.bookmarkField != null)
                  round(
                    _saved ? Icons.bookmark : Icons.bookmark_border,
                    _saved ? 'Remove from wishlist' : 'Save to wishlist',
                    _toggleSaved,
                  ),
                if (!_isPerson)
                  round(
                    Icons.share_outlined,
                    'Share',
                    () => shareListing(view),
                  ),
                if (widget.listingId.isNotEmpty)
                  round(
                    Icons.flag_outlined,
                    'Report',
                    () =>
                        showReportDialog(context, 'listing', widget.listingId),
                  ),
              ],
      flexibleSpace:
          _isPerson
              ? null
              : photos.isEmpty
              ? FlexibleSpaceBar(
                background: ListingPhoto(url: null, category: widget.category),
              )
              : FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    PageView.builder(
                      itemCount: photos.length,
                      onPageChanged: (i) => setState(() => _photo = i),
                      itemBuilder:
                          (context, i) => Semantics(
                            image: true,
                            button: true,
                            label: 'Photo ${i + 1} of ${photos.length}',
                            child: GestureDetector(
                              onTap:
                                  () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (_) => FullScreenImageGallery(
                                            images: photos,
                                            initialIndex: i,
                                          ),
                                    ),
                                  ),
                              child: ListingPhoto(
                                url: photos[i],
                                category: widget.category,
                                cacheWidth: 1200,
                              ),
                            ),
                          ),
                    ),
                    if (photos.length > 1)
                      Positioned(
                        right: LivoraTokens.space16,
                        bottom: LivoraTokens.space16,
                        child: ExcludeSemantics(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: t.surface.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(
                                LivoraTokens.radiusPill,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: LivoraTokens.space12,
                                vertical: LivoraTokens.space4,
                              ),
                              child: Text(
                                '${_photo + 1} / ${photos.length}',
                                style: t.label.copyWith(color: t.textPrimary),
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
