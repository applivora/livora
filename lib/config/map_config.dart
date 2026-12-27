// Map configuration for Livora
class MapConfig {
  /// MapTiler API Key loaded via compile-time environment define:
  /// flutter run -d chrome --dart-define=MAPTILER_API_KEY=your_key_here
  static const String mapTilerApiKey = String.fromEnvironment(
    'MAPTILER_API_KEY',
    defaultValue: '',
  );

  /// MapTiler vector map style URL (Streets v2)
  static String get mapTilerStyleUrl => styleUrlFor(mapTilerApiKey);

  static String styleUrlFor(String key) =>
      key.trim().isEmpty
          ? ''
          : 'https://api.maptiler.com/maps/streets-v2/style.json?key=${key.trim()}';

  /// Default center coordinates (Pune, India)
  static const double defaultLatitude = 18.5204;
  static const double defaultLongitude = 73.8567;

  /// Default zoom levels
  static const double defaultSearchZoom = 13.0;
  static const double defaultPickerZoom = 12.0;
}
