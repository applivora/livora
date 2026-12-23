import 'package:flutter/material.dart';
import 'package:buddy/widgets/listing/listing_detail_page.dart';

class ServiceDetailsScreen extends StatelessWidget {
  final String serviceId;

  /// Unsaved answers to show before posting.
  final Map<String, dynamic>? previewData;

  const ServiceDetailsScreen({
    super.key,
    required this.serviceId,
    this.previewData,
  });

  @override
  Widget build(BuildContext context) => ListingDetailPage(
    category: 'service',
    listingId: serviceId,
    data: previewData,
    preview: previewData != null,
    bookmarkField: 'bookmarkedServices',
  );
}
