import 'package:buddy/config/launch_cities.dart';
import 'package:buddy/models/amenities.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/models/listing_view.dart';
import 'package:buddy/models/service_types.dart';
import 'package:buddy/utils/gender_match.dart';

/// Lowest and highest monthly price, or null when unknown.
(num, num)? priceRangeOf(String category, Map<String, dynamic> d) {
  final low = asNumber(switch (category) {
    'hostel' => d['startingAt'] ?? d['rent'],
    'flatmate' => d['budgetMin'] ?? d['rent'] ?? d['budget'],
    _ => d['rent'] ?? d['price'],
  });
  if (low == null || low <= 0) return null;
  var high = low;
  if (category == 'flatmate') high = asNumber(d['budgetMax']) ?? low;
  if (category == 'hostel' && d['sharingPrices'] is Map) {
    for (final v in (d['sharingPrices'] as Map).values) {
      final price = asNumber(v);
      if (price != null && price > high) high = price;
    }
  }
  return (low, high < low ? low : high);
}

String listingPlace(Map<String, dynamic> d) =>
    [
      d['location'],
      d['address'],
      d['city'],
    ].where((v) => v != null).join(', ');

String listingCity(Map<String, dynamic> d) =>
    d['cityId'] is String
        ? d['cityId'] as String
        : cityIdFor(
          listingPlace(d),
          asNumber(d['latitude'])?.toDouble(),
          asNumber(d['longitude'])?.toDouble(),
        );

/// Every word of [query] must appear somewhere in the listing.
bool matchesSearch(Map<String, dynamic> d, String query) {
  final words = query.toLowerCase().split(RegExp(r'[\s,]+'))
    ..removeWhere((w) => w.isEmpty);
  if (words.isEmpty) return true;
  final kind =
      serviceKinds.where((k) => k.value == d['serviceType']).firstOrNull;
  final text =
      [
        for (final key in const [
          'title',
          'serviceName',
          'name',
          'serviceType',
          'serviceTypeOther',
          'landmark',
          'description',
        ])
          d[key] ?? '',
        listingPlace(d),
        kind?.label ?? '',
        ...amenitiesOf(d['facilities']),
      ].join(' ').toLowerCase();
  return words.every(text.contains);
}

bool matchesCriteria(
  String category,
  Map<String, dynamic> d,
  FilterCriteria c,
) {
  final range = priceRangeOf(category, d);
  if (category != 'service' && range != null) {
    final (low, high) = range;
    if (high < c.minBudget) return false;
    // The top of the slider means "or more"
    if (c.maxBudget < FilterCriteria.budgetLimit && low > c.maxBudget) {
      return false;
    }
  }

  final place = c.locality;
  if (place != null) {
    final city = launchCities.where((x) => x.name == place).firstOrNull;
    final here =
        city != null
            ? listingCity(d) == city.id
            : listingPlace(d).toLowerCase().contains(place.toLowerCase());
    if (!here) return false;
  }

  if (category != 'service') {
    final gender = switch (category) {
      'flatmate' => d['gender'],
      'hostel' => d['hostelFor'],
      _ => d['lookingFor'] ?? d['genderComposition'] ?? d['gender'],
    };
    if (!matchesGenderFilter(c.gender, gender?.toString())) return false;
  }

  if (c.roomType != 'All') {
    final types = d['roomTypes'];
    final matches = switch (category) {
      'service' => d['serviceType'] == c.roomType,
      'hostel' =>
        types is Map
            ? types[c.roomType] == true
            : types is List && types.contains(c.roomType),
      _ => '${d['roomType'] ?? ''}'.toLowerCase().contains(
        c.roomType.toLowerCase(),
      ),
    };
    if (!matches) return false;
  }

  if (category == 'room') {
    if (c.flatSize != 'All' &&
        !'${d['flatSize'] ?? ''}'.toLowerCase().contains(
          c.flatSize.toLowerCase(),
        )) {
      return false;
    }
    final from = asDate(d['availableFromDate']);
    if (c.moveInDate != null && from != null && from.isAfter(c.moveInDate!)) {
      return false;
    }
  }

  if (c.amenities.isNotEmpty && (category == 'room' || category == 'hostel')) {
    final has = {
      ...amenitiesOf(d['facilities']),
      // Older rooms keep this one in its own field
      if (d['hasAttachedBathroom'] == true) 'Attached Washroom',
    };
    if (!c.amenities.any((a) => has.contains(canonicalAmenity(a)))) {
      return false;
    }
  }

  if (c.lifestyleTags.isNotEmpty && category == 'flatmate') {
    final tags = d['lifestyle'] ?? d['habits'];
    final has = {
      if (tags is List)
        for (final t in tags) '$t'.toLowerCase(),
    };
    if (!c.lifestyleTags.any((t) => has.contains(t.toLowerCase()))) {
      return false;
    }
  }
  return true;
}

/// Listings that suit saved preferences, nearest first.
List<Map<String, dynamic>> matchingListings(
  String category,
  List<Map<String, dynamic>> all, {
  double? lat,
  double? lng,
  String? cityId,
  int? budgetMax,
  double withinKm = 10,
}) {
  final found = <(double, Map<String, dynamic>)>[];
  for (final d in all) {
    final range = priceRangeOf(category, d);
    if (budgetMax != null && range != null && range.$1 > budgetMax) continue;
    final dLat = asNumber(d['latitude'])?.toDouble();
    final dLng = asNumber(d['longitude'])?.toDouble();
    if (lat != null && lng != null && dLat != null && dLng != null) {
      final km = distanceKm(lat, lng, dLat, dLng);
      if (km <= withinKm) found.add((km, d));
    } else if (cityId == null || listingCity(d) == cityId) {
      found.add((withinKm, d)); // Same city, distance unknown
    }
  }
  final order = {for (final (i, f) in found.indexed) f.$2: i};
  found.sort((a, b) {
    final byDistance = a.$1.compareTo(b.$1);
    return byDistance != 0
        ? byDistance
        : order[a.$2]!.compareTo(order[b.$2]!);
  });
  return [for (final f in found) f.$2];
}
