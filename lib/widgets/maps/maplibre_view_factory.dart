import 'stub_maplibre_view.dart'
    if (dart.library.js_interop) 'web_maplibre_view.dart'
    as impl;

import 'package:flutter/material.dart';
import 'maplibre_models.dart';

Widget buildPlatformMapLibreView({
  Key? key,
  required MapCoordinates initialCenter,
  required double initialZoom,
  required bool isPicker,
  required List<MapMarkerData> markers,
  required MapCircleData? circle,
  required ValueChanged<String>? onMarkerTap,
  required ValueChanged<MapCoordinates>? onLocationPicked,
}) {
  return impl.buildMapLibreView(
    key: key,
    initialCenter: initialCenter,
    initialZoom: initialZoom,
    isPicker: isPicker,
    markers: markers,
    circle: circle,
    onMarkerTap: onMarkerTap,
    onLocationPicked: onLocationPicked,
  );
}
