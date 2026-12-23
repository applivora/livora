import 'package:flutter/material.dart';
import 'package:buddy/widgets/listing/listing_detail_page.dart';

class PropertyDetailsScreen extends StatelessWidget {
  final String propertyId;

  /// Unsaved answers to show before posting.
  final Map<String, dynamic>? previewData;

  const PropertyDetailsScreen({
    super.key,
    required this.propertyId,
    this.previewData,
  });

  @override
  Widget build(BuildContext context) => ListingDetailPage(
    category: 'room',
    listingId: propertyId,
    data: previewData,
    preview: previewData != null,
    bookmarkField: 'bookmarkedProperties',
    showAd: true,
  );
}
