import 'package:buddy/models/listing_view.dart' show asDate;

/// A banner an admin placed, usually paid for by a brand.
class BrandBanner {
  final String id;
  final String title;
  final String subtitle;
  final String image;

  /// Brand name. Empty for Livora's own banners, which are not ads.
  final String sponsor;
  final Uri? link;

  /// home or living.
  final String placement;
  final bool active;
  final DateTime? startsAt;
  final DateTime? endsAt;

  const BrandBanner({
    required this.id,
    this.title = '',
    this.subtitle = '',
    this.image = '',
    this.sponsor = '',
    this.link,
    this.placement = 'home',
    this.active = true,
    this.startsAt,
    this.endsAt,
  });

  factory BrandBanner.fromMap(String id, Map<String, dynamic> d) {
    String text(String key) => '${d[key] ?? ''}'.trim();
    return BrandBanner(
      id: id,
      title: text('title'),
      subtitle: text('subtitle'),
      image: text('image'),
      sponsor: text('sponsor'),
      link: bannerLink(text('link')),
      placement: d['placement'] == 'living' ? 'living' : 'home',
      active: d['active'] != false,
      startsAt: asDate(d['startsAt']),
      endsAt: asDate(d['endsAt']),
    );
  }

  bool isLive(DateTime now) =>
      active &&
      (image.isNotEmpty || title.isNotEmpty) &&
      (startsAt == null || !now.isBefore(startsAt!)) &&
      (endsAt == null || now.isBefore(endsAt!));
}

/// Only https links are opened.
Uri? bannerLink(String text) {
  final uri = Uri.tryParse(text.trim());
  return uri != null && uri.scheme == 'https' && uri.host.contains('.')
      ? uri
      : null;
}
