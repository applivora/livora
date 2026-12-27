import 'package:flutter/material.dart';
import 'package:buddy/widgets/listing/listing_card.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geoflutterfire2/geoflutterfire2.dart';
import '../../widgets/maps/adaptive_map_view.dart';
import '../../widgets/maps/maplibre_models.dart';

class FeaturesMapSearchPage extends StatefulWidget {
  final LatLng center;
  final double radiusKm;
  const FeaturesMapSearchPage({
    super.key,
    required this.center,
    required this.radiusKm,
  });

  @override
  State<FeaturesMapSearchPage> createState() => _FeaturesMapSearchPageState();
}

class _FeaturesMapSearchPageState extends State<FeaturesMapSearchPage> {
  List<MapMarkerData> _mapMarkers = [];
  List<Map<String, dynamic>> _results = [];
  bool _loading = true;
  Map<String, dynamic>? _selectedProperty;

  @override
  void initState() {
    super.initState();
    _fetchNearbyProperties();
  }

  Future<void> _fetchNearbyProperties() async {
    setState(() {
      _loading = true;
      _selectedProperty = null;
    });
    final geo = GeoFlutterFire();
    final centerGeo = geo.point(
      latitude: widget.center.latitude,
      longitude: widget.center.longitude,
    );
    final firestore = FirebaseFirestore.instance;
    final double radius = widget.radiusKm;
    final List<Map<String, dynamic>> allResults = [];
    final List<MapMarkerData> allMapMarkers = [];

    // Helper for adding markers
    void addMarker({
      required String id,
      required LatLng pos,
      required String type,
      required String title,
      required Map<String, dynamic> data,
    }) {
      String colorHex;
      switch (type) {
        case 'Room':
          colorHex = '#0284C7';
          break;
        case 'Hostel/PG':
          colorHex = '#9333EA';
          break;
        case 'Service':
          colorHex = '#16A34A';
          break;
        default:
          colorHex = '#EF4444';
      }
      allMapMarkers.add(
        MapMarkerData(
          id: id,
          position: MapCoordinates(pos.latitude, pos.longitude),
          title: title,
          type: type,
          colorHex: colorHex,
          data: data,
        ),
      );
    }

    // Query rooms
    final roomStream = geo
        .collection(
          collectionRef: firestore
              .collection('listings')
              .where('type', isEqualTo: 'room'),
        )
        .within(
          center: centerGeo,
          radius: radius,
          field: 'position',
          strictMode: true,
        );
    final roomDocs = await roomStream.first;
    for (final doc in roomDocs) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['visibility'] != true) continue; // Unpaid or hidden
      // Filter out expired listings
      final expiryDateRaw = data['expiryDate'];
      DateTime? expiryDate;
      if (expiryDateRaw is Timestamp) {
        expiryDate = expiryDateRaw.toDate();
      } else if (expiryDateRaw is String) {
        try {
          expiryDate = DateTime.parse(expiryDateRaw);
        } catch (e) {
          debugPrint('Date parse error: $e');
        }
      }
      if (expiryDate != null && expiryDate.isBefore(DateTime.now())) {
        continue; // Skip expired
      }
      if (data['position'] != null && data['position']['geopoint'] != null) {
        final pos = data['position']['geopoint'];
        addMarker(
          id: doc.id,
          pos: LatLng(pos.latitude, pos.longitude),
          type: 'Room',
          title: data['title'] ?? 'Room',
          data: data,
        );
        allResults.add({...data, 'type': 'Room', 'id': doc.id});
      }
    }
    // Query hostels
    final hostelStream = geo
        .collection(
          collectionRef: firestore
              .collection('listings')
              .where('type', isEqualTo: 'hostel'),
        )
        .within(
          center: centerGeo,
          radius: radius,
          field: 'position',
          strictMode: true,
        );
    final hostelDocs = await hostelStream.first;
    for (final doc in hostelDocs) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['visibility'] != true) continue; // Unpaid or hidden
      // Filter out expired listings
      final expiryDateRaw = data['expiryDate'];
      DateTime? expiryDate;
      if (expiryDateRaw is Timestamp) {
        expiryDate = expiryDateRaw.toDate();
      } else if (expiryDateRaw is String) {
        try {
          expiryDate = DateTime.parse(expiryDateRaw);
        } catch (e) {
          debugPrint('Date parse error: $e');
        }
      }
      if (expiryDate != null && expiryDate.isBefore(DateTime.now())) {
        continue; // Skip expired
      }
      if (data['position'] != null && data['position']['geopoint'] != null) {
        final pos = data['position']['geopoint'];
        addMarker(
          id: doc.id,
          pos: LatLng(pos.latitude, pos.longitude),
          type: 'Hostel/PG',
          title: data['title'] ?? 'Hostel/PG',
          data: data,
        );
        allResults.add({...data, 'type': 'Hostel/PG', 'id': doc.id});
      }
    }
    // Query services
    final serviceStream = geo
        .collection(
          collectionRef: firestore
              .collection('listings')
              .where('type', isEqualTo: 'service'),
        )
        .within(
          center: centerGeo,
          radius: radius,
          field: 'position',
          strictMode: true,
        );
    final serviceDocs = await serviceStream.first;
    for (final doc in serviceDocs) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['visibility'] != true) continue; // Unpaid or hidden
      // Filter out expired listings
      final expiryDateRaw = data['expiryDate'];
      DateTime? expiryDate;
      if (expiryDateRaw is Timestamp) {
        expiryDate = expiryDateRaw.toDate();
      } else if (expiryDateRaw is String) {
        try {
          expiryDate = DateTime.parse(expiryDateRaw);
        } catch (e) {
          debugPrint('Date parse error: $e');
        }
      }
      if (expiryDate != null && expiryDate.isBefore(DateTime.now())) {
        continue; // Skip expired
      }
      if (data['position'] != null && data['position']['geopoint'] != null) {
        final pos = data['position']['geopoint'];
        addMarker(
          id: doc.id,
          pos: LatLng(pos.latitude, pos.longitude),
          type: 'Service',
          title: data['serviceName'] ?? 'Service',
          data: data,
        );
        allResults.add({...data, 'type': 'Service', 'id': doc.id});
      }
    }
    setState(() {
      _mapMarkers = allMapMarkers;
      _results = allResults;
      _loading = false;
    });
  }

  Widget _buildPropertyCard(Map<String, dynamic> item) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: ListingRow(
        category: switch (item['type']) {
          'Hostel/PG' => 'hostel',
          'Service' => 'service',
          _ => 'room',
        },
        data: item,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nearby Properties')),
      body: Stack(
        children: [
          AdaptiveMapView(
            initialCenter: MapCoordinates(
              widget.center.latitude,
              widget.center.longitude,
            ),
            initialZoom: 14,
            markers: _mapMarkers,
            circle: MapCircleData(
              center: MapCoordinates(
                widget.center.latitude,
                widget.center.longitude,
              ),
              radiusMeters: widget.radiusKm * 1000,
            ),
            onMarkerTap: (id) {
              final match = _results.firstWhere(
                (item) => item['id'] == id,
                orElse: () => <String, dynamic>{},
              );
              if (match.isNotEmpty) {
                setState(() {
                  _selectedProperty = match;
                });
              }
            },
          ),
          if (_loading) const Center(child: CircularProgressIndicator()),
          Positioned(
            top: 16,
            right: 16,
            child: Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.home_rounded, color: Colors.blue, size: 20),
                    const SizedBox(width: 4),
                    const Text('Room', style: TextStyle(color: Colors.black)),
                    const SizedBox(width: 12),
                    Icon(
                      Icons.apartment_rounded,
                      color: Colors.purple,
                      size: 20,
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'Hostel/PG',
                      style: TextStyle(color: Colors.black),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      Icons.miscellaneous_services_rounded,
                      color: Colors.green,
                      size: 20,
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'Service',
                      style: TextStyle(color: Colors.black),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_selectedProperty != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: _buildPropertyCard(_selectedProperty!),
            ),
        ],
      ),
    );
  }
}
