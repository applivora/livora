import 'package:flutter/material.dart';

/// Icon and colour that identify a kind of listing everywhere in the app.
class CategoryStyle {
  final IconData icon;
  final String label;

  /// Behind white text, in both themes.
  final Color fill;
  final Color _onDark;

  const CategoryStyle(this.icon, this.label, this.fill, this._onDark);

  static const room = CategoryStyle(
    Icons.bed_outlined,
    'Rooms',
    Color(0xFF2563D9),
    Color(0xFF7FB0FF),
  );
  static const hostel = CategoryStyle(
    Icons.apartment_outlined,
    'PGs & Hostels',
    Color(0xFF7446BF),
    Color(0xFFC6A8FF),
  );
  static const service = CategoryStyle(
    Icons.storefront_outlined,
    'Services',
    Color(0xFF0B7567),
    Color(0xFF5AD1BE),
  );
  static const flatmate = CategoryStyle(
    Icons.people_alt_outlined,
    'Flatmates',
    Color(0xFFB5431F),
    Color(0xFFFF9A7B),
  );

  static CategoryStyle of(String category) => switch (category) {
    'hostel' => hostel,
    'service' => service,
    'flatmate' => flatmate,
    _ => room,
  };

  /// For text and icons.
  Color accent(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _onDark : fill;

  /// Quiet background behind [accent].
  Color tint(BuildContext context) => accent(context).withValues(alpha: 0.08);
}

IconData serviceIcon(String type) => switch (type) {
  'Mess' => Icons.restaurant_outlined,
  'Laundry' => Icons.local_laundry_service_outlined,
  'Cleaning' => Icons.cleaning_services_outlined,
  'Library' => Icons.menu_book_outlined,
  'Café' || 'Cafe' => Icons.local_cafe_outlined,
  'Repairs' => Icons.build_outlined,
  _ => Icons.storefront_outlined,
};
