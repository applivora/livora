import 'package:flutter/material.dart';
import 'package:buddy/config/category_style.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/listing_view.dart';
import 'package:buddy/screens/details/flatmate_details.dart';
import 'package:buddy/screens/details/hostelpg_details.dart';
import 'package:buddy/screens/details/property_details.dart';
import 'package:buddy/screens/details/service_details.dart';
import 'package:buddy/widgets/common/verification_badge.dart';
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

/// One listing. Every line has a fixed place, so cards beside each other line
/// up even when a listing leaves something out.
class ListingCard extends StatelessWidget {
  static const double smallWidth = 232;

  final String category;
  final Map<String, dynamic> data;

  /// Extra line, such as a vibe match.
  final Widget? badge;

  /// Fixed-width version for horizontal rows.
  final bool small;

  const ListingCard({
    super.key,
    required this.category,
    required this.data,
    this.badge,
    this.small = false,
  });

  /// One line. Without text it still takes its height.
  Widget _line(BuildContext context, String text, {IconData? icon}) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: LivoraTokens.space4),
      child: Row(
        children: [
          if (icon != null && text.isNotEmpty) ...[
            Icon(icon, size: 15, color: t.textSecondary),
            const SizedBox(width: LivoraTokens.space4),
          ],
          Expanded(
            child:
                text.isEmpty
                    ? ExcludeSemantics(child: Text(' ', style: t.label))
                    : Text(
                      text,
                      style: t.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final view = ListingView.of(category, data);
    final card = Material(
      color: t.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LivoraTokens.radiusCard),
        side: BorderSide(color: t.border),
      ),
      child: InkWell(
        onTap: () => openListing(context, category, data),
        child:
            category == 'flatmate'
                ? _person(context, view)
                : _place(context, view),
      ),
    );
    return MergeSemantics(
      child: small ? SizedBox(width: smallWidth, child: card) : card,
    );
  }

  Widget _place(BuildContext context, ListingView view) {
    final t = context.tokens;
    final area = view.location.split(',').take(small ? 2 : 3).join(',');
    final chip =
        isNewListing(data, DateTime.now())
            ? 'New'
            : view.availability == 'Available now'
            ? 'Available now'
            : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: small ? 3 / 2 : 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ListingPhoto(url: view.photos.firstOrNull, category: category),
              if (chip != null)
                Align(
                  alignment: Alignment.topLeft,
                  child: Container(
                    margin: const EdgeInsets.all(LivoraTokens.space8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: LivoraTokens.space8,
                      vertical: LivoraTokens.space4,
                    ),
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(LivoraTokens.space8),
                    ),
                    child: Text(
                      chip,
                      style: t.label.copyWith(
                        fontSize: 12,
                        color: t.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.all(
            small ? LivoraTokens.space12 : LivoraTokens.space16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PriceText(view.price ?? 'Ask for price'),
              const SizedBox(height: LivoraTokens.space4),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      view.title.isEmpty ? ' ' : view.title,
                      style: t.body.copyWith(fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (view.ownerId.isNotEmpty && !small) ...[
                    const SizedBox(width: LivoraTokens.space4),
                    VerificationBadge(userId: view.ownerId),
                  ],
                ],
              ),
              _line(context, area, icon: Icons.location_on_outlined),
              _line(context, view.tags.join('  ·  ')),
              if (badge != null) badge!,
            ],
          ),
        ),
      ],
    );
  }

  Widget _person(BuildContext context, ListingView view) {
    final t = context.tokens;
    final area = view.location.split(',').take(2).join(',');
    final moveIn = flatmateMoveIn(data);
    return Padding(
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
                color: CategoryStyle.flatmate.fill,
              ),
              const SizedBox(width: LivoraTokens.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            view.title,
                            style: t.heading,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (view.ownerId.isNotEmpty && !small) ...[
                          const SizedBox(width: LivoraTokens.space4),
                          VerificationBadge(userId: view.ownerId),
                        ],
                      ],
                    ),
                    if (small && badge != null)
                      badge!
                    else
                      _line(
                        context,
                        view.tags.where((tag) => tag != moveIn).join('  ·  '),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: LivoraTokens.space12),
          PriceText(view.price ?? 'Budget not shared', style: t.body),
          _line(context, area, icon: Icons.location_on_outlined),
          _line(
            context,
            moveIn == null ? '' : 'Move-in: ${moveIn.toLowerCase()}',
            icon: Icons.event_outlined,
          ),
          if (!small && badge != null)
            Padding(
              padding: const EdgeInsets.only(top: LivoraTokens.space12),
              child: badge!,
            ),
        ],
      ),
    );
  }
}
