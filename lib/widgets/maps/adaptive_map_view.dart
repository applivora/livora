import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmap;
import 'maplibre_models.dart';
import 'maplibre_view_factory.dart';

class AdaptiveMapView extends StatefulWidget {
  final MapCoordinates initialCenter;
  final double initialZoom;
  final bool isPicker;
  final List<MapMarkerData> markers;
  final MapCircleData? circle;
  final ValueChanged<String>? onMarkerTap;
  final ValueChanged<MapCoordinates>? onLocationPicked;

  const AdaptiveMapView({
    super.key,
    required this.initialCenter,
    this.initialZoom = 12.0,
    this.isPicker = false,
    this.markers = const [],
    this.circle,
    this.onMarkerTap,
    this.onLocationPicked,
  });

  @override
  State<AdaptiveMapView> createState() => _AdaptiveMapViewState();
}

class _AdaptiveMapViewState extends State<AdaptiveMapView> {
  MapCoordinates? _pickedLocation;

  @override
  void initState() {
    super.initState();
    if (widget.isPicker) {
      _pickedLocation = widget.initialCenter;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return buildPlatformMapLibreView(
        key: widget.key,
        initialCenter: widget.initialCenter,
        initialZoom: widget.initialZoom,
        isPicker: widget.isPicker,
        markers: widget.markers,
        circle: widget.circle,
        onMarkerTap: widget.onMarkerTap,
        onLocationPicked: (coords) {
          setState(() {
            _pickedLocation = coords;
          });
          widget.onLocationPicked?.call(coords);
        },
      );
    }

    // Native Mobile (Android / iOS): Google Maps
    return gmap.GoogleMap(
      initialCameraPosition: gmap.CameraPosition(
        target: gmap.LatLng(
          widget.initialCenter.latitude,
          widget.initialCenter.longitude,
        ),
        zoom: widget.initialZoom,
      ),
      myLocationEnabled: false,
      myLocationButtonEnabled: false,
      onTap:
          widget.isPicker
              ? (latLng) {
                final coords = MapCoordinates(
                  latLng.latitude,
                  latLng.longitude,
                );
                setState(() {
                  _pickedLocation = coords;
                });
                widget.onLocationPicked?.call(coords);
              }
              : null,
      markers: _buildGoogleMarkers(),
      circles: _buildGoogleCircles(),
    );
  }

  Set<gmap.Marker> _buildGoogleMarkers() {
    final Set<gmap.Marker> result = {};

    if (widget.isPicker && _pickedLocation != null) {
      result.add(
        gmap.Marker(
          markerId: const gmap.MarkerId('picked'),
          position: gmap.LatLng(
            _pickedLocation!.latitude,
            _pickedLocation!.longitude,
          ),
          draggable: true,
          onDragEnd: (newPos) {
            final coords = MapCoordinates(newPos.latitude, newPos.longitude);
            setState(() {
              _pickedLocation = coords;
            });
            widget.onLocationPicked?.call(coords);
          },
        ),
      );
      return result;
    }

    for (final m in widget.markers) {
      gmap.BitmapDescriptor icon;
      switch (m.type) {
        case 'Room':
          icon = gmap.BitmapDescriptor.defaultMarkerWithHue(
            gmap.BitmapDescriptor.hueAzure,
          );
          break;
        case 'Hostel/PG':
          icon = gmap.BitmapDescriptor.defaultMarkerWithHue(
            gmap.BitmapDescriptor.hueViolet,
          );
          break;
        case 'Service':
          icon = gmap.BitmapDescriptor.defaultMarkerWithHue(
            gmap.BitmapDescriptor.hueGreen,
          );
          break;
        default:
          icon = gmap.BitmapDescriptor.defaultMarkerWithHue(
            gmap.BitmapDescriptor.hueRed,
          );
      }

      result.add(
        gmap.Marker(
          markerId: gmap.MarkerId(m.id),
          position: gmap.LatLng(m.position.latitude, m.position.longitude),
          icon: icon,
          infoWindow: gmap.InfoWindow(title: m.title, snippet: m.type),
          onTap: () => widget.onMarkerTap?.call(m.id),
        ),
      );
    }
    return result;
  }

  Set<gmap.Circle> _buildGoogleCircles() {
    if (widget.circle == null) return {};
    final c = widget.circle!;
    return {
      gmap.Circle(
        circleId: const gmap.CircleId('search_radius'),
        center: gmap.LatLng(c.center.latitude, c.center.longitude),
        radius: c.radiusMeters,
        fillColor: Colors.blue.withOpacity(0.12),
        strokeColor: Colors.blue,
        strokeWidth: 2,
      ),
    };
  }
}
