import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/listing_view.dart';
import 'package:buddy/screens/details/flatmate_details.dart';
import 'package:buddy/screens/details/hostelpg_details.dart';
import 'package:buddy/screens/details/property_details.dart';
import 'package:buddy/screens/details/service_details.dart';
import 'package:buddy/services/saved_listings.dart';
import 'package:buddy/widgets/common/verification_badge.dart';
import 'package:buddy/widgets/listing/listing_facts.dart';
import 'package:buddy/widgets/listing/listing_photo.dart';

void openListing(
  BuildContext context,
  String category,
  Map<String, dynamic> data,
) {
  final id = '${data['key'] ?? data['id'] ?? ''}';
  Navigator.push(
    context,
    MaterialPageRoute(
      builder:
          (_) => switch (category) {
            'hostel' => HostelDetailsScreen(propertyId: id),
            'service' => ServiceDetailsScreen(serviceId: id),
            'flatmate' => FlatmateDetailsPage(
              flatmateData: {...data, 'id': id},
            ),
            _ => PropertyDetailsScreen(propertyId: id),
          },
    ),
  );
}

/// "₹9,000" large, "per month" small.
class PriceText extends StatelessWidget {
  final String price;
  final TextStyle? style;

  const PriceText(this.price, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cut = price.indexOf(' per ');
    final main = style ?? t.heading;
    return Text.rich(
      TextSpan(
        text: cut < 0 ? price : price.substring(0, cut),
        style: main.copyWith(fontWeight: FontWeight.w700),
        children: [
          if (cut >= 0)
            TextSpan(
              text: price.substring(cut),
              style: t.label.copyWith(fontWeight: FontWeight.w400),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Added in the last week.
bool isNewListing(Map<String, dynamic> data, DateTime now) {
  final at = asDate(data['createdAt']);
  return at != null && now.difference(at).inDays < 7;
}

/// Text on dark glass over a photo.
class _Chip extends StatelessWidget {
  final String text;

  /// Dot before the text, for open or closed.
  final Color? dot;

  const _Chip(this.text, {this.dot});

  @override
  Widget build(BuildContext context) {
    const over = LivoraTokens.dark;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: LivoraTokens.space12,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: over.surface.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(LivoraTokens.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Icon(Icons.circle, size: 9, color: dot),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              text,
              style: over.label.copyWith(
                color: over.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Saves a listing from its card.
class SaveButton extends StatefulWidget {
  final String category;
  final String id;

  const SaveButton({super.key, required this.category, required this.id});

  @override
  State<SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends State<SaveButton> {
  @override
  void initState() {
    super.initState();
    SavedListings.start();
  }

  Future<void> _toggle() async {
    HapticFeedback.lightImpact();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await SavedListings.toggle(widget.category, widget.id);
    } catch (e) {
      debugPrint('Could not update wishlist: $e');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not update your wishlist. Try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const over = LivoraTokens.dark;
    return ValueListenableBuilder(
      valueListenable: SavedListings.ids,
      builder: (context, _, __) {
        final saved = SavedListings.has(widget.id);
        return IconButton(
          onPressed: _toggle,
          icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, size: 20),
          tooltip: saved ? 'Remove from wishlist' : 'Save to wishlist',
          style: IconButton.styleFrom(
            backgroundColor: over.surface.withValues(alpha: 0.75),
            foregroundColor: saved ? over.primaryText : over.textPrimary,
            fixedSize: const Size.square(40),
            minimumSize: const Size.square(40),
            padding: EdgeInsets.zero,
          ),
        );
      },
    );
  }
}

/// One listing: a photo or person, the name and price, then four facts that
/// are always in the same place.
class ListingCard extends StatelessWidget {
  static const double smallWidth = 276;

  final String category;
  final Map<String, dynamic> data;

  /// Extra line, such as a vibe match.
  final Widget? badge;

  /// Fixed-width version for horizontal rows. All of them are equally tall.
  final bool small;

  const ListingCard({
    super.key,
    required this.category,
    required this.data,
    this.badge,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    final view = ListingView.of(category, data);
    final card = Material(
      color: context.tokens.surface,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(LivoraTokens.radiusListing),
      child: InkWell(
        onTap: () => openListing(context, category, data),
        child:
            category == 'flatmate'
                ? _person(context, view)
                : _place(context, view),
      ),
    );
    return small ? SizedBox(width: smallWidth, child: card) : card;
  }

  String _area(ListingView view) =>
      view.location.split(',').take(2).map((p) => p.trim()).join(', ');

  Widget _facts(BuildContext context) {
    final facts = factsOf(category, data);
    return Column(
      children: [
        Divider(height: 29, thickness: 1, color: context.tokens.border),
        ListingFacts(small ? facts.take(3).toList() : facts),
      ],
    );
  }

  Widget _name(BuildContext context, ListingView view, TextStyle style) => Row(
    children: [
      Flexible(
        child: Text(
          view.title.isEmpty ? ' ' : view.title,
          style: style,
          // Business names are long, and small cards must stay level
          maxLines:
              !small && (category == 'hostel' || category == 'service') ? 2 : 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      if (view.ownerId.isNotEmpty && !small) ...[
        const SizedBox(width: LivoraTokens.space4),
        VerificationBadge(userId: view.ownerId),
      ],
    ],
  );

  Widget _place(BuildContext context, ListingView view) {
    final t = context.tokens;
    final id = '${data['key'] ?? data['id'] ?? ''}';
    final spots = category == 'room' ? spotsOf(data) : null;
    final open = spots == null ? 0 : spots.most - spots.living;
    final business = category == 'hostel' || category == 'service';
    final status =
        category == 'service' ? openStatus(data, DateTime.now()) : null;
    final has = [
      for (final s in view.sections)
        if (s.title == 'What it has') ...s.chips,
    ];
    final chip =
        status != null
            ? status.text
            : open > 0
            ? '$open ${open == 1 ? 'spot' : 'spots'} open'
            : isNewListing(data, DateTime.now())
            ? 'New'
            : null;
    final price = view.price ?? 'Ask';
    final cut = price.indexOf(' per ');
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    Widget line(String text, TextStyle style) => Text(
      text.isEmpty ? ' ' : text,
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final names = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _name(context, view, t.heading),
        line(
          [
            if (business) businessType(category, data),
            _area(view),
          ].where((s) => s.isNotEmpty).join(' · '),
          t.label.copyWith(fontWeight: FontWeight.w400),
        ),
      ],
    );
    final cost = Column(
      crossAxisAlignment:
          large ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        line(cut < 0 ? price : price.substring(0, cut), t.heading),
        line(
          cut < 0 ? '' : price.substring(cut + 1),
          t.label.copyWith(fontWeight: FontWeight.w400),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: small ? 150 : 214,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // A sideways row already uses the swipe
              if (small)
                ListingPhoto(url: view.photos.firstOrNull, category: category)
              else
                PhotoSwiper(photos: view.photos, category: category),
              if (chip != null)
                Positioned(
                  left: 12,
                  right: 56, // Clear of the save button
                  top: 13,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _Chip(
                      chip,
                      dot:
                          status == null
                              ? null
                              : status.open
                              ? LivoraTokens.dark.success
                              : LivoraTokens.dark.danger,
                    ),
                  ),
                ),
              if (id.isNotEmpty)
                Positioned(
                  right: 6,
                  top: 6,
                  child: SaveButton(category: category, id: id),
                ),
            ],
          ),
        ),
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (large) ...[
                  names,
                  cost,
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (business && !small) ...[
                        BusinessMark(
                          category: category,
                          name: view.title,
                          type: '${data['serviceType'] ?? ''}',
                        ),
                        const SizedBox(width: LivoraTokens.space12),
                      ],
                      Expanded(child: names),
                      const SizedBox(width: LivoraTokens.space12),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: small ? 120 : 160,
                        ),
                        child: cost,
                      ),
                    ],
                  ),
                if (badge != null) badge!,
                _facts(context),
                if (business && !small && has.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: LivoraTokens.space12),
                    child: Text(
                      [
                        ...has.take(3),
                        if (has.length > 3) '${has.length - 3} more',
                      ].join(' · '),
                      style: t.label.copyWith(fontWeight: FontWeight.w400),
                      maxLines: large ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _person(BuildContext context, ListingView view) {
    final t = context.tokens;
    final moveIn = flatmateMoveIn(data);
    final about = view.tags.where((tag) => tag != moveIn).join(' · ');
    final bio = '${data['bio'] ?? ''}'.trim();
    Widget line(String text) => Text(
      text.isEmpty ? ' ' : text,
      style: t.body.copyWith(color: t.textSecondary, height: 1.33),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(LivoraTokens.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                PersonAvatar(
                  url: view.photos.firstOrNull,
                  name: view.title,
                  size: 64,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _name(context, view, t.section),
                      // In a row the match says more than the age
                      if (small && badge != null)
                        badge!
                      else if (small || about.isNotEmpty)
                        line(about),
                      if (small || view.location.isNotEmpty) line(_area(view)),
                    ],
                  ),
                ),
              ],
            ),
            if (!small && bio.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: LivoraTokens.space12),
                child: Text(
                  bio,
                  style: t.body.copyWith(height: 1.33),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (!small && badge != null)
              Padding(
                padding: const EdgeInsets.only(top: LivoraTokens.space12),
                child: badge!,
              ),
            _facts(context),
          ],
        ),
      ),
    );
  }
}

/// One line version, used over the map.
class ListingRow extends StatelessWidget {
  final String category;
  final Map<String, dynamic> data;

  const ListingRow({super.key, required this.category, required this.data});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final view = ListingView.of(category, data);
    return Material(
      color: t.surface,
      elevation: 4,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(LivoraTokens.radiusListing),
      child: InkWell(
        onTap: () => openListing(context, category, data),
        child: Padding(
          padding: const EdgeInsets.all(LivoraTokens.space12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(LivoraTokens.radiusInput),
                child: SizedBox.square(
                  dimension: 84,
                  child: ListingPhoto(
                    url: view.photos.firstOrNull,
                    category: category,
                    cacheWidth: 300,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      view.title,
                      style: t.heading,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      view.location,
                      style: t.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: LivoraTokens.space4),
                    PriceText(view.price ?? 'Ask for price'),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: t.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
