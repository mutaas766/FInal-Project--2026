import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../safe zones/models/safe_zone_model.dart';
import '../../safe zones/data/hargeisa_safe_zones.dart';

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

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();

  LatLng? _currentPosition;
  bool _loading = true;
  bool _locationError = false;
  String _locationErrorMessage = '';

  // 'all' | one of SafeZoneType.name
  String _activeFilter = 'all';

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    setState(() => _loading = true);

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() {
        _locationError = true;
        _locationErrorMessage = 'Location services are turned off. Enable GPS to sort by distance.';
        _loading = false;
      });
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() {
          _locationError = true;
          _locationErrorMessage = 'Location permission denied. Showing all places (unsorted).';
          _loading = false;
        });
        return;
      }
    }
    if (permission == LocationPermission.deniedForever) {
      setState(() {
        _locationError = true;
        _locationErrorMessage = 'Location permission permanently denied. Enable it in device Settings.';
        _loading = false;
      });
      return;
    }

    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 12));

      if (!mounted) return;
      setState(() {
        _currentPosition = LatLng(pos.latitude, pos.longitude);
        _locationError = false;
        _loading = false;
      });
      _mapController.move(_currentPosition!, 15);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _locationError = true;
        _locationErrorMessage = 'Could not get your location: $e';
        _loading = false;
      });
    }
  }

  double? _distanceTo(LatLng point) {
    if (_currentPosition == null) return null;
    return Geolocator.distanceBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      point.latitude,
      point.longitude,
    );
  }

  String _formatDistance(double? meters) {
    if (meters == null) return '';
    if (meters < 1000) return '${meters.round()} m away';
    return '${(meters / 1000).toStringAsFixed(1)} km away';
  }

  List<SafeZone> get _filteredPlaces {
    final filtered = _activeFilter == 'all'
        ? List<SafeZone>.from(hargeisaSafeZones)
        : hargeisaSafeZones.where((p) => p.type.name == _activeFilter).toList();

    if (_currentPosition != null) {
      filtered.sort((a, b) {
        final da = _distanceTo(a.location) ?? double.infinity;
        final db = _distanceTo(b.location) ?? double.infinity;
        return da.compareTo(db);
      });
    }

    return filtered;
  }

  Color _colorFor(SafeZoneType type) {
    switch (type) {
      case SafeZoneType.hospital:
        return Colors.red;
      case SafeZoneType.clinic:
        return Colors.green;
      case SafeZoneType.pharmacy:
        return kBlue;
      case SafeZoneType.police:
        return Colors.indigo;
    }
  }

  IconData _iconFor(SafeZoneType type) {
    switch (type) {
      case SafeZoneType.hospital:
        return Icons.local_hospital;
      case SafeZoneType.clinic:
        return Icons.medical_services;
      case SafeZoneType.pharmacy:
        return Icons.local_pharmacy;
      case SafeZoneType.police:
        return Icons.local_police;
    }
  }

  String _labelFor(SafeZoneType type) {
    switch (type) {
      case SafeZoneType.hospital:
        return 'Hospital';
      case SafeZoneType.clinic:
        return 'Clinic';
      case SafeZoneType.pharmacy:
        return 'Pharmacy';
      case SafeZoneType.police:
        return 'Police';
    }
  }

  void _moveTo(LatLng point) {
    _mapController.move(point, 17);
  }

  Future<void> _startNavigation(SafeZone zone) async {
    final lat = zone.location.latitude;
    final lng = zone.location.longitude;

    final googleNavUri = Uri.parse('google.navigation:q=$lat,$lng&mode=d');
    final webUri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
    );

    try {
      if (await canLaunchUrl(googleNavUri)) {
        await launchUrl(googleNavUri);
      } else {
        await launchUrl(webUri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open Google Maps: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final center = _currentPosition ?? const LatLng(9.5624, 44.0771);

    return Scaffold(
      backgroundColor: kBackground,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(initialCenter: center, initialZoom: 15),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.bsafe',
                    ),
                    MarkerLayer(
                      markers: [
                        if (_currentPosition != null)
                          Marker(
                            point: _currentPosition!,
                            width: 50,
                            height: 50,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: kBlue.withValues(alpha: 0.2),
                                border: Border.all(color: kBlue, width: 2),
                              ),
                              child: const Icon(Icons.person_pin_circle, color: kBlue, size: 30),
                            ),
                          ),
                        ..._filteredPlaces.map((p) => Marker(
                              point: p.location,
                              width: 44,
                              height: 44,
                              child: GestureDetector(
                                onTap: () => _showPlaceInfo(p),
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _colorFor(p.type).withValues(alpha: 0.15),
                                    border: Border.all(color: _colorFor(p.type), width: 2),
                                  ),
                                  child: Icon(_iconFor(p.type), color: _colorFor(p.type), size: 22),
                                ),
                              ),
                            )),
                      ],
                    ),
                  ],
                ),

                if (_loading)
                  Container(
                    color: Colors.white.withValues(alpha: 0.7),
                    child: const Center(
                      child: CircularProgressIndicator(color: kBlue),
                    ),
                  ),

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
              ],
            ),
          ),

          _buildFilterChips(),
          if (_locationError) _buildLocationErrorBanner(),

          Expanded(
            flex: 3,
            child: _buildPlaceList(),
          ),
        ],
      ),
    );
  }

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
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.shield_rounded, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Safe Zones',
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              Text(
                '${_filteredPlaces.length} places nearby',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLocationErrorBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_locationErrorMessage,
                style: TextStyle(color: Colors.orange.shade800, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    final filters = [
      {'key': 'all', 'label': 'All', 'icon': Icons.place},
      {'key': SafeZoneType.hospital.name, 'label': 'Hospital', 'icon': Icons.local_hospital},
      {'key': SafeZoneType.clinic.name, 'label': 'Clinic', 'icon': Icons.medical_services},
      {'key': SafeZoneType.pharmacy.name, 'label': 'Pharmacy', 'icon': Icons.local_pharmacy},
      {'key': SafeZoneType.police.name, 'label': 'Police', 'icon': Icons.local_police},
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
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: active ? kBlue : kBackground,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: active ? kBlue : kBlue.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      Icon(f['icon'] as IconData, size: 14, color: active ? Colors.white : kTextMuted),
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

  Widget _buildPlaceList() {
    final places = _filteredPlaces;

    if (places.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, color: kTextMuted.withValues(alpha: 0.4), size: 40),
            const SizedBox(height: 8),
            const Text('No places found', style: TextStyle(color: kTextMuted, fontSize: 13)),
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
          onTap: () => _moveTo(p.location),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kCardWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _colorFor(p.type).withValues(alpha: 0.15)),
              boxShadow: [
                BoxShadow(color: kNavy.withValues(alpha: 0.05), blurRadius: 6, offset: const Offset(0, 2)),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _colorFor(p.type).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(_iconFor(p.type), color: _colorFor(p.type), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name,
                          style: const TextStyle(color: kTextDark, fontWeight: FontWeight.w600, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(_labelFor(p.type),
                              style: TextStyle(color: _colorFor(p.type), fontSize: 11, fontWeight: FontWeight.w500)),
                          if (_currentPosition != null) ...[
                            const SizedBox(width: 6),
                            Text('•', style: TextStyle(color: kTextMuted.withValues(alpha: 0.4), fontSize: 11)),
                            const SizedBox(width: 6),
                            Text(_formatDistance(_distanceTo(p.location)),
                                style: TextStyle(color: kTextMuted, fontSize: 11)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: kTextMuted.withValues(alpha: 0.5)),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showPlaceInfo(SafeZone p) {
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
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: _colorFor(p.type).withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(_iconFor(p.type), color: _colorFor(p.type), size: 32),
            ),
            const SizedBox(height: 14),
            Text(p.name,
                style: const TextStyle(color: kTextDark, fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(_labelFor(p.type), style: TextStyle(color: _colorFor(p.type), fontSize: 13)),
            if (p.address != null) ...[
              const SizedBox(height: 6),
              Text(p.address!, style: const TextStyle(color: kTextMuted, fontSize: 12), textAlign: TextAlign.center),
            ],
            if (p.phone != null) ...[
              const SizedBox(height: 4),
              Text(p.phone!, style: const TextStyle(color: kTextMuted, fontSize: 12)),
            ],
            if (_currentPosition != null) ...[
              const SizedBox(height: 4),
              Text(_formatDistance(_distanceTo(p.location)), style: const TextStyle(color: kTextMuted, fontSize: 12)),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPink,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  _startNavigation(p);
                },
                icon: const Icon(Icons.navigation, color: Colors.white),
                label: const Text('Navigate', style: TextStyle(color: Colors.white)),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}