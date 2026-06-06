import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

// ─── Color Palette ────────────────────────────────────────────────────────────
const Color kNavy       = Color(0xFF1A2B6D);
const Color kBlue       = Color(0xFF2563EB);
const Color kBlueLight  = Color(0xFFDBEAFE);
const Color kPink       = Color(0xFFEC4899);
const Color kBackground = Color(0xFFF5F7FF);
const Color kCardWhite  = Color(0xFFFFFFFF);
const Color kTextDark   = Color(0xFF1A2B6D);
const Color kTextMuted  = Color(0xFF6B7280);
// ─────────────────────────────────────────────────────────────────────────────

class _Place {
  final LatLng point;
  final String name;
  final String type; // 'hospital' | 'pharmacy' | 'police'
  const _Place({required this.point, required this.name, required this.type});
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();

  LatLng? _currentPosition;
  List<_Place> _places = [];
  bool _loadingPlaces = false;
  String _activeFilter = 'all'; // all | hospital | pharmacy | police

  @override
  void initState() {
    super.initState();
    _getLiveLocation();
  }

  Future<void> _getLiveLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    if (permission == LocationPermission.deniedForever) return;

    // Get initial position first
    final pos = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    if (!mounted) return;
    setState(() => _currentPosition = LatLng(pos.latitude, pos.longitude));
    _mapController.move(_currentPosition!, 15);
    _fetchNearbyPlaces(_currentPosition!);

    // Then stream updates
    Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 50,
      ),
    ).listen((position) {
      if (!mounted) return;
      setState(
          () => _currentPosition = LatLng(position.latitude, position.longitude));
    });
  }

  Future<void> _fetchNearbyPlaces(LatLng center) async {
    setState(() => _loadingPlaces = true);

    // 2km radius around user
    final double radius = 2000;
    final double lat = center.latitude;
    final double lon = center.longitude;

    // Overpass API query — finds hospitals, pharmacies, police stations
    final query = '''
[out:json][timeout:25];
(
  node["amenity"="hospital"](around:$radius,$lat,$lon);
  way["amenity"="hospital"](around:$radius,$lat,$lon);
  node["amenity"="pharmacy"](around:$radius,$lat,$lon);
  way["amenity"="pharmacy"](around:$radius,$lat,$lon);
  node["amenity"="police"](around:$radius,$lat,$lon);
  way["amenity"="police"](around:$radius,$lat,$lon);
  node["amenity"="clinic"](around:$radius,$lat,$lon);
  way["amenity"="clinic"](around:$radius,$lat,$lon);
);
out center;
''';

    try {
      final response = await http.post(
        Uri.parse('https://overpass-api.de/api/interpreter'),
        body: query,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final elements = data['elements'] as List;

        final List<_Place> fetched = [];

        for (final el in elements) {
          double? lat;
          double? lon;

          if (el['type'] == 'node') {
            lat = el['lat']?.toDouble();
            lon = el['lon']?.toDouble();
          } else if (el['type'] == 'way' && el['center'] != null) {
            lat = el['center']['lat']?.toDouble();
            lon = el['center']['lon']?.toDouble();
          }

          if (lat == null || lon == null) continue;

          final tags = el['tags'] ?? {};
          final amenity = tags['amenity'] ?? '';
          final name = tags['name'] ??
              tags['name:en'] ??
              _defaultName(amenity);

          String type;
          if (amenity == 'hospital' || amenity == 'clinic') {
            type = 'hospital';
          } else if (amenity == 'pharmacy') {
            type = 'pharmacy';
          } else if (amenity == 'police') {
            type = 'police';
          } else {
            continue;
          }

          fetched.add(_Place(
            point: LatLng(lat, lon),
            name: name,
            type: type,
          ));
        }

        if (!mounted) return;
        setState(() => _places = fetched);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load nearby places: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingPlaces = false);
    }
  }

  String _defaultName(String amenity) {
    switch (amenity) {
      case 'hospital': return 'Hospital';
      case 'clinic':   return 'Clinic';
      case 'pharmacy': return 'Pharmacy';
      case 'police':   return 'Police Station';
      default:         return 'Place';
    }
  }

  List<_Place> get _filteredPlaces {
    if (_activeFilter == 'all') return _places;
    return _places.where((p) => p.type == _activeFilter).toList();
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'hospital': return Colors.red;
      case 'pharmacy': return Colors.green;
      case 'police':   return Colors.indigo;
      default:         return kBlue;
    }
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'hospital': return Icons.local_hospital;
      case 'pharmacy': return Icons.local_pharmacy;
      case 'police':   return Icons.local_police;
      default:         return Icons.place;
    }
  }

  void _moveTo(LatLng point) {
    _mapController.move(point, 17);
  }

  @override
  Widget build(BuildContext context) {
    final center = _currentPosition ?? const LatLng(9.5624, 44.0771);

    return Scaffold(
      backgroundColor: kBackground,
      body: Column(
        children: [
          // ── Header ──────────────────────────────────────────────────────
          _buildHeader(),

          // ── Map ──────────────────────────────────────────────────────────
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: 15,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.bsafe',
                    ),

                    // ── Route roads are shown by OSM tiles automatically ──

                    MarkerLayer(
                      markers: [
                        // My location
                        if (_currentPosition != null)
                          Marker(
                            point: _currentPosition!,
                            width: 50,
                            height: 50,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: kBlue.withOpacity(0.2),
                                border: Border.all(color: kBlue, width: 2),
                              ),
                              child: const Icon(Icons.person_pin_circle,
                                  color: kBlue, size: 30),
                            ),
                          ),

                        // Nearby places
                        ..._filteredPlaces.map((p) => Marker(
                              point: p.point,
                              width: 44,
                              height: 44,
                              child: GestureDetector(
                                onTap: () => _showPlaceInfo(p),
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _colorFor(p.type).withOpacity(0.15),
                                    border: Border.all(
                                        color: _colorFor(p.type), width: 2),
                                  ),
                                  child: Icon(_iconFor(p.type),
                                      color: _colorFor(p.type), size: 22),
                                ),
                              ),
                            )),
                      ],
                    ),
                  ],
                ),

                // ── Loading indicator ──────────────────────────────────
                if (_loadingPlaces)
                  Positioned(
                    top: 12,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: kCardWhite,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                                color: kNavy.withOpacity(0.1),
                                blurRadius: 8)
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: kBlue),
                            ),
                            SizedBox(width: 8),
                            Text('Finding nearby places...',
                                style: TextStyle(
                                    color: kTextDark,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                    ),
                  ),

                // ── My location FAB ────────────────────────────────────
                Positioned(
                  top: 12,
                  right: 12,
                  child: FloatingActionButton.small(
                    heroTag: 'locate',
                    backgroundColor: kCardWhite,
                    onPressed: () {
                      if (_currentPosition != null) {
                        _mapController.move(_currentPosition!, 15);
                      }
                    },
                    child: const Icon(Icons.my_location, color: kBlue),
                  ),
                ),

                // ── Refresh FAB ────────────────────────────────────────
                Positioned(
                  top: 60,
                  right: 12,
                  child: FloatingActionButton.small(
                    heroTag: 'refresh',
                    backgroundColor: kCardWhite,
                    onPressed: () {
                      if (_currentPosition != null) {
                        _fetchNearbyPlaces(_currentPosition!);
                      }
                    },
                    child: const Icon(Icons.refresh, color: kPink),
                  ),
                ),
              ],
            ),
          ),

          // ── Filter Chips ─────────────────────────────────────────────────
          _buildFilterChips(),

          // ── Place List ───────────────────────────────────────────────────
          Expanded(
            flex: 3,
            child: _buildPlaceList(),
          ),
        ],
      ),
    );
  }

  // ─── Header ───────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 52, 20, 20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [kNavy, Color(0xFF3B4FD8), Color(0xFFBE3A8E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft:  Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.shield_rounded,
                color: Colors.white, size: 24),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Safe Zones',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
              Text(
                _places.isEmpty
                    ? 'Finding nearby places...'
                    : '${_places.length} places found nearby',
                style: TextStyle(
                    color: Colors.white.withOpacity(0.75), fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── Filter Chips ─────────────────────────────────────────────────────────
  Widget _buildFilterChips() {
    final filters = [
      {'key': 'all',      'label': 'All',      'icon': Icons.place},
      {'key': 'hospital', 'label': 'Hospital', 'icon': Icons.local_hospital},
      {'key': 'pharmacy', 'label': 'Pharmacy', 'icon': Icons.local_pharmacy},
      {'key': 'police',   'label': 'Police',   'icon': Icons.local_police},
    ];

    return Container(
      color: kCardWhite,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: filters.map((f) {
            final active = _activeFilter == f['key'];
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => setState(() => _activeFilter = f['key'] as String),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: active ? kBlue : kBackground,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: active ? kBlue : kBlue.withOpacity(0.2)),
                  ),
                  child: Row(
                    children: [
                      Icon(f['icon'] as IconData,
                          size: 14,
                          color: active ? Colors.white : kTextMuted),
                      const SizedBox(width: 6),
                      Text(f['label'] as String,
                          style: TextStyle(
                              color: active ? Colors.white : kTextMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ─── Place List ───────────────────────────────────────────────────────────
  Widget _buildPlaceList() {
    final places = _filteredPlaces;

    if (_loadingPlaces) {
      return const Center(
          child: CircularProgressIndicator(color: kBlue));
    }

    if (places.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, color: kTextMuted.withOpacity(0.4), size: 40),
            const SizedBox(height: 8),
            const Text('No places found nearby',
                style: TextStyle(color: kTextMuted, fontSize: 13)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      itemCount: places.length,
      itemBuilder: (context, i) {
        final p = places[i];
        return GestureDetector(
          onTap: () => _moveTo(p.point),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kCardWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: _colorFor(p.type).withOpacity(0.15)),
              boxShadow: [
                BoxShadow(
                    color: kNavy.withOpacity(0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2)),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _colorFor(p.type).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(_iconFor(p.type),
                      color: _colorFor(p.type), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name,
                          style: const TextStyle(
                              color: kTextDark,
                              fontWeight: FontWeight.w600,
                              fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(
                        p.type[0].toUpperCase() + p.type.substring(1),
                        style: TextStyle(
                            color: _colorFor(p.type),
                            fontSize: 11,
                            fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right,
                    color: kTextMuted.withOpacity(0.5)),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─── Place Info Bottom Sheet ───────────────────────────────────────────────
  void _showPlaceInfo(_Place p) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: kCardWhite,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _colorFor(p.type).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(_iconFor(p.type),
                  color: _colorFor(p.type), size: 32),
            ),
            const SizedBox(height: 14),
            Text(p.name,
                style: const TextStyle(
                    color: kTextDark,
                    fontSize: 18,
                    fontWeight: FontWeight.bold),
                textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              p.type[0].toUpperCase() + p.type.substring(1),
              style: TextStyle(color: _colorFor(p.type), fontSize: 13),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBlue,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  _moveTo(p.point);
                },
                icon: const Icon(Icons.navigation, color: Colors.white),
                label: const Text('Show on Map',
                    style: TextStyle(color: Colors.white)),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}