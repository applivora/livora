// Web implementation of MapLibre GL JS Map
// ignore_for_file: avoid_web_libraries_in_flutter

import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;
import '../../config/map_config.dart';
import 'maplibre_models.dart';

@JS('LivoraMapLibre')
external LivoraMapLibreJs? get _livoraMapLibre;

@JS()
extension type LivoraMapLibreJs._(JSObject _) implements JSObject {
  external void initMap(String containerId, JSObject options);
  external void setCircle(
    String containerId,
    JSArray<JSNumber> center,
    num radiusMeters,
    String? fillColor,
    String? strokeColor,
  );
  external void setMarkers(String containerId, JSArray<JSObject> markers);
  external void flyTo(String containerId, num lat, num lng, num? zoom);
  external void destroy(String containerId);
  external set onLocationPicked(JSFunction? fn);
  external set onMarkerClick(JSFunction? fn);
}

@JS()
@anonymous
extension type MapLibreOptions._(JSObject _) implements JSObject {
  external factory MapLibreOptions({
    String? apiKey,
    String? style,
    JSArray<JSNumber>? center,
    num? zoom,
    bool? isPicker,
  });
}

@JS()
@anonymous
extension type MarkerJs._(JSObject _) implements JSObject {
  external factory MarkerJs({
    String id,
    num lat,
    num lng,
    String title,
    String type,
    String color,
  });
}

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
  return WebMapLibreView(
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

class WebMapLibreView extends StatefulWidget {
  final MapCoordinates initialCenter;
  final double initialZoom;
  final bool isPicker;
  final List<MapMarkerData> markers;
  final MapCircleData? circle;
  final ValueChanged<String>? onMarkerTap;
  final ValueChanged<MapCoordinates>? onLocationPicked;

  const WebMapLibreView({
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
  State<WebMapLibreView> createState() => _WebMapLibreViewState();
}

class _WebMapLibreViewState extends State<WebMapLibreView> {
  static int _nextViewId = 0;
  late final String _viewType;
  late final String _containerId;
  Timer? _initTimer;
  bool _isMapInitialized = false;

  LivoraMapLibreJs? get _bridge {
    try {
      return _livoraMapLibre;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    final id = _nextViewId++;
    _viewType = 'maplibre-view-$id';
    _containerId = 'maplibre-container-$id';

    // Register view factory for Flutter Web platform view
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final div = web.document.createElement('div') as web.HTMLDivElement;
      div.id = _containerId;
      div.style.width = '100%';
      div.style.height = '100%';
      div.style.position = 'relative';
      return div;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pollForContainerAndInit();
    });
  }

  void _pollForContainerAndInit() {
    _initTimer?.cancel();
    _initTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (web.document.getElementById(_containerId) != null) {
        timer.cancel();
        _initMap();
      } else if (timer.tick > 40) {
        timer.cancel();
      }
    });
  }

  void _initMap() {
    if (!mounted || _isMapInitialized) return;
    final bridge = _bridge;
    if (bridge == null) return;

    _isMapInitialized = true;

    // Set event callbacks
    bridge.onMarkerClick =
        ((String containerId, String markerId) {
          if (containerId == _containerId) {
            widget.onMarkerTap?.call(markerId);
          }
        }).toJS;

    bridge.onLocationPicked =
        ((String containerId, num lat, num lng) {
          if (containerId == _containerId) {
            widget.onLocationPicked?.call(
              MapCoordinates(lat.toDouble(), lng.toDouble()),
            );
          }
        }).toJS;

    final centerArray =
        [
          widget.initialCenter.latitude.toJS,
          widget.initialCenter.longitude.toJS,
        ].toJS;

    final options = MapLibreOptions(
      apiKey: MapConfig.mapTilerApiKey,
      style:
          MapConfig.mapTilerStyleUrl.isNotEmpty
              ? MapConfig.mapTilerStyleUrl
              : null,
      center: centerArray,
      zoom: widget.initialZoom,
      isPicker: widget.isPicker,
    );

    bridge.initMap(_containerId, options);

    if (widget.circle != null) {
      _applyCircle(widget.circle!);
    }
    if (widget.markers.isNotEmpty) {
      _applyMarkers(widget.markers);
    }
  }

  void _applyCircle(MapCircleData circle) {
    final bridge = _bridge;
    if (bridge == null) return;

    final centerArray =
        [circle.center.latitude.toJS, circle.center.longitude.toJS].toJS;

    bridge.setCircle(
      _containerId,
      centerArray,
      circle.radiusMeters,
      circle.fillColorHex,
      circle.strokeColorHex,
    );
  }

  void _applyMarkers(List<MapMarkerData> markers) {
    final bridge = _bridge;
    if (bridge == null) return;

    final jsMarkers =
        markers
            .map(
              (m) => MarkerJs(
                id: m.id,
                lat: m.position.latitude,
                lng: m.position.longitude,
                title: m.title,
                type: m.type,
                color: m.colorHex,
              ),
            )
            .toList()
            .toJS;

    bridge.setMarkers(_containerId, jsMarkers);
  }

  @override
  void didUpdateWidget(WebMapLibreView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isMapInitialized) {
      if (oldWidget.circle != widget.circle && widget.circle != null) {
        _applyCircle(widget.circle!);
      }
      if (oldWidget.markers != widget.markers) {
        _applyMarkers(widget.markers);
      }
    }
  }

  @override
  void dispose() {
    _initTimer?.cancel();
    if (_isMapInitialized) {
      _bridge?.destroy(_containerId);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
