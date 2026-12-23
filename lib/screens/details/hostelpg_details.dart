import 'package:flutter/material.dart';
import 'package:buddy/widgets/listing/listing_detail_page.dart';

class HostelDetailsScreen extends StatelessWidget {
  final String propertyId;

  /// Unsaved answers to show before posting.
  final Map<String, dynamic>? previewData;

  const HostelDetailsScreen({
    super.key,
    required this.propertyId,
    this.previewData,
  });

  @override
  Widget build(BuildContext context) => ListingDetailPage(
    category: 'hostel',
    listingId: propertyId,
    data: previewData,
    preview: previewData != null,
    bookmarkField: 'bookmarkedProperties',
  );
}
