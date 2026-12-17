// Platform-agnostic map models for Livora
class MapCoordinates {
  final double latitude;
  final double longitude;

  const MapCoordinates(this.latitude, this.longitude);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MapCoordinates &&
          runtimeType == other.runtimeType &&
          latitude == other.latitude &&
          longitude == other.longitude;

  @override
  int get hashCode => latitude.hashCode ^ longitude.hashCode;

  @override
  String toString() => 'MapCoordinates($latitude, $longitude)';
}

class MapMarkerData {
  final String id;
  final MapCoordinates position;
  final String title;
  final String type;
  final String colorHex;
  final Map<String, dynamic>? data;

  const MapMarkerData({
    required this.id,
    required this.position,
    required this.title,
    required this.type,
    required this.colorHex,
    this.data,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'lat': position.latitude,
    'lng': position.longitude,
    'title': title,
    'type': type,
    'color': colorHex,
  };
}

class MapCircleData {
  final MapCoordinates center;
  final double radiusMeters;
  final String fillColorHex;
  final String strokeColorHex;

  const MapCircleData({
    required this.center,
    required this.radiusMeters,
    this.fillColorHex = '#3B82F6',
    this.strokeColorHex = '#2563EB',
  });
}
