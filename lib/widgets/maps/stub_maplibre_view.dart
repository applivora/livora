import 'package:flutter/material.dart';
import 'maplibre_models.dart';

Widget buildMapLibreView({
  Key? key,
  required MapCoordinates initialCenter,
  required double initialZoom,
  required bool isPicker,
  required List<MapMarkerData> markers,
  required MapCircleData? circle,
  required ValueChanged<String>? onMarkerTap,
  required ValueChanged<MapCoordinates>? onLocationPicked,
}) {
  return const SizedBox.shrink();
}
