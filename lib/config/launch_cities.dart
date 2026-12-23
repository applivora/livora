import 'dart:math' as math;

class LaunchCity {
  final String id;
  final String name;
  final double lat;
  final double lng;
  final List<String> aliases;

  const LaunchCity(this.id, this.name, this.lat, this.lng, this.aliases);
}

const launchCities = <LaunchCity>[
  LaunchCity('mumbai', 'Mumbai', 19.076, 72.8777, [
    'mumbai',
    'bombay',
    'thane',
  ]),
  LaunchCity('delhi_ncr', 'Delhi NCR', 28.6139, 77.209, [
    'delhi',
    'gurugram',
    'gurgaon',
    'noida',
    'ghaziabad',
    'faridabad',
  ]),
  LaunchCity('bengaluru', 'Bengaluru', 12.9716, 77.5946, [
    'bengaluru',
    'bangalore',
  ]),
  LaunchCity('hyderabad', 'Hyderabad', 17.385, 78.4867, [
    'hyderabad',
    'secunderabad',
  ]),
  LaunchCity('chennai', 'Chennai', 13.0827, 80.2707, ['chennai', 'madras']),
  LaunchCity('kolkata', 'Kolkata', 22.5726, 88.3639, ['kolkata', 'calcutta']),
  LaunchCity('pune', 'Pune', 18.5204, 73.8567, ['pune', 'pimpri', 'chinchwad']),
  LaunchCity('ahmedabad', 'Ahmedabad', 23.0225, 72.5714, ['ahmedabad']),
];

const otherCityId = 'other';

/// The launch city for a place: by name first, then the nearest centre within
/// 60 km, else [otherCityId].
String cityIdFor(String? address, double? lat, double? lng) {
  // Later parts of an address name the city; earlier parts are often roads
  // such as "Old Mumbai Highway".
  final parts = (address ?? '').toLowerCase().split(',').reversed;
  for (final part in parts) {
    for (final city in launchCities) {
      for (final alias in city.aliases) {
        if (RegExp('\\b$alias\\b').hasMatch(part)) return city.id;
      }
    }
  }
  if (lat == null || lng == null) return otherCityId;
  var best = otherCityId;
  var bestKm = 60.0;
  for (final city in launchCities) {
    final km = distanceKm(lat, lng, city.lat, city.lng);
    if (km <= bestKm) {
      bestKm = km;
      best = city.id;
    }
  }
  return best;
}

double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  const rad = math.pi / 180;
  final a =
      math.pow(math.sin((lat2 - lat1) * rad / 2), 2) +
      math.cos(lat1 * rad) *
          math.cos(lat2 * rad) *
          math.pow(math.sin((lng2 - lng1) * rad / 2), 2);
  return 12742 * math.asin(math.sqrt(a));
}
