import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:buddy/widgets/listing/listing_detail_page.dart';
import 'package:buddy/widgets/vibe/vibe_match_badge.dart';

class FlatmateDetailsPage extends StatelessWidget {
  final Map<String, dynamic> flatmateData;
  final bool isPreview;

  const FlatmateDetailsPage({
    super.key,
    required this.flatmateData,
    this.isPreview = false,
  });

  @override
  Widget build(BuildContext context) => ListingDetailPage(
    category: 'flatmate',
    listingId: '${flatmateData['id'] ?? flatmateData['key'] ?? ''}',
    data: flatmateData,
    preview: isPreview,
    extra: (view) {
      if (isPreview || view.ownerId.isEmpty) return null;
      if (view.ownerId == FirebaseAuth.instance.currentUser?.uid) return null;
      return VibeMatchSection(otherUid: view.ownerId);
    },
  );
}
