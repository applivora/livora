import 'package:buddy/services/server.dart';

/// Everyone gets one free listing per verified phone number. The server
/// decides who still has it and starts the listing.
class FreeListingOffer {
  final bool available;

  /// The account has no phone number confirmed by SMS yet.
  final bool needsPhone;
  final int days;

  const FreeListingOffer({
    this.available = false,
    this.needsPhone = false,
    this.days = 0,
  });

  bool get isShown => available || needsPhone;
}

class FreeListingService {
  static Future<FreeListingOffer> offer() async {
    final result = await callServer<Map<Object?, Object?>>(
      'getFreeListingStatus',
    );
    return FreeListingOffer(
      available: result.data['available'] == true,
      needsPhone: result.data['needsPhone'] == true,
      days: (result.data['days'] as num?)?.toInt() ?? 0,
    );
  }

  static Future<void> claim(String listingId) =>
      callServer<void>('claimFreeListing', {'listingId': listingId});
}
