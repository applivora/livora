/// Canonical amenity names, the same ones the filters use.
const roomAmenities = [
  'WiFi',
  'Attached Washroom',
  'Air Conditioner',
  'Geyser',
  'Washing Machine',
  'Refrigerator',
  'Kitchen Access',
  'RO Water',
  'Power Backup',
  'Parking',
  'Balcony',
  'Gym',
];

const pgAmenities = [
  'WiFi',
  'Attached Washroom',
  'Air Conditioner',
  'Geyser',
  'Laundry',
  'Housekeeping',
  'RO Water',
  'Power Backup',
  'CCTV Security',
  'Study Table',
  'Cupboard',
  'Lift',
  'Parking',
];

/// Names written by older versions of the forms.
const _aliases = {
  'ac': 'Air Conditioner',
  'air conditioning': 'Air Conditioner',
  'cctv': 'CCTV Security',
  'attached bathroom': 'Attached Washroom',
  'wi-fi': 'WiFi',
  'fridge': 'Refrigerator',
};

String canonicalAmenity(String name) =>
    _aliases[name.trim().toLowerCase()] ?? name.trim();

/// Amenities a listing has. Accepts a list, or a map where false means absent.
Set<String> amenitiesOf(dynamic facilities) => {
  if (facilities is Map)
    for (final e in facilities.entries)
      if (e.value == true) canonicalAmenity('${e.key}'),
  if (facilities is List)
    for (final name in facilities) canonicalAmenity('$name'),
};
