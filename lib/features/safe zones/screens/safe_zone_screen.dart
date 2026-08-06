import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/safe_zone_model.dart';
import '../services/safe_zone_service.dart';
import '../data/hargeisa_safe_zones.dart';

const Color kNavy = Color(0xFF1A2B6D);
const Color kBlue = Color(0xFF2563EB);
const Color kPink = Color(0xFFEC4899);
const Color kBackground = Color(0xFFF5F7FF);
const Color kCardWhite = Color(0xFFFFFFFF);
const Color kTextDark = Color(0xFF1A2B6D);
const Color kTextMuted = Color(0xFF6B7280);

class SafeZonesScreen extends StatefulWidget {
  const SafeZonesScreen({super.key});

  @override
  State<SafeZonesScreen> createState() => _SafeZonesScreenState();
}

class _SafeZonesScreenState extends State<SafeZonesScreen> {
  final SafeZoneService _service = SafeZoneService();
  final MapController _mapController = MapController();

  LatLng? _currentPosition;
  List<SafeZone> _sortedZones = [];
  List<LatLng> _routePoints = [];
  SafeZone? _selectedZone;
  bool _loadingRoute = false;
  bool _isLoading = true;
  bool _locationError = false;
  String _locationErrorMessage = '';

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
    setState(() {
      _isLoading = true;
    });

    // Check if location services are enabled
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() {
        _locationError = true;
        _locationErrorMessage = 'Location services are turned off. Enable GPS to see nearby safe zones.';
        _sortedZones = hargeisaSafeZones;
        _isLoading = false;
      });
      return;
    }

    // Check location permission
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() {
          _locationError = true;
          _locationErrorMessage = 'Location permission denied. Showing all safe zones (unsorted).';
          _sortedZones = hargeisaSafeZones;
          _isLoading = false;
        });
        return;
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      setState(() {
        _locationError = true;
        _locationErrorMessage = 'Location permission permanently denied. Enable it in device Settings.';
        _sortedZones = hargeisaSafeZones;
        _isLoading = false;
      });
      return;
    }

    // Get current position
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 12));

      if (!mounted) return;
      
      setState(() {
        _currentPosition = LatLng(pos.latitude, pos.longitude);
        _sortedZones = _service.getSortedByDistance(_currentPosition!);
        _locationError = false;
        _isLoading = false;
        
        // Center map on user location
        _mapController.move(_currentPosition!, 14);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _locationError = true;
        _locationErrorMessage = 'Could not get your location: $e';
        _sortedZones = hargeisaSafeZones;
        _isLoading = false;
      });
    }
  }

  Future<void> _selectZone(SafeZone zone) async {
    if (_currentPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enable location to see routes')),
      );
      return;
    }

    setState(() {
      _selectedZone = zone;
      _loadingRoute = true;
      _routePoints = [];
    });

    try {
      final route = await _service.getRoute(_currentPosition!, zone.location);
      if (!mounted) return;
      
      setState(() => _routePoints = route);

      // Fit the map to show the whole route
      if (route.isNotEmpty) {
        final allPoints = [_currentPosition!, zone.location, ...route];
        final bounds = LatLngBounds.fromPoints(allPoints);
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.all(50),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not get route: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingRoute = false);
    }
  }

  Future<void> _startNavigation(SafeZone zone) async {
    final lat = zone.location.latitude;
    final lng = zone.location.longitude;

    // Google Maps navigation URL
    final googleNavUri = Uri.parse('google.navigation:q=$lat,$lng&mode=d');
    final webUri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '&destination=$lat,$lng'
      '&travelmode=driving',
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

  Color _colorFor(SafeZoneType type) {
    switch (type) {
      case SafeZoneType.police:
        return Colors.indigo;
      case SafeZoneType.hospital:
        return Colors.red;
      case SafeZoneType.clinic:
        return Colors.green;
      case SafeZoneType.pharmacy:
        return kBlue;
    }
  }

  IconData _iconFor(SafeZoneType type) {
    switch (type) {
      case SafeZoneType.police:
        return Icons.local_police;
      case SafeZoneType.hospital:
        return Icons.local_hospital;
      case SafeZoneType.clinic:
        return Icons.medical_services;
      case SafeZoneType.pharmacy:
        return Icons.local_pharmacy;
    }
  }

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m away';
    return '${(meters / 1000).toStringAsFixed(1)} km away';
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
                _buildMap(center),
                if (_isLoading) _buildLoadingOverlay(),
                if (_loadingRoute) _buildRouteLoadingIndicator(),
                if (_selectedZone != null && !_loadingRoute && !_isLoading)
                  _buildNavigateButton(),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: _buildZoneList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMap(LatLng center) {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: center,
        initialZoom: 14,
        minZoom: 8,
        maxZoom: 18,
        onTap: (_, __) {
          setState(() {
            _selectedZone = null;
            _routePoints = [];
          });
        },
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.bsafe',
          tileProvider: NetworkTileProvider(),
        ),
        // Route polyline
        if (_routePoints.isNotEmpty)
          PolylineLayer(
            polylines: [
              Polyline(
                points: _routePoints,
                strokeWidth: 5,
                color: kBlue,
                borderColor: Colors.white,
                borderStrokeWidth: 2,
              ),
            ],
          ),
        // Markers
        MarkerLayer(
          markers: [
            // Current location marker
            if (_currentPosition != null)
              Marker(
                point: _currentPosition!,
                width: 46,
                height: 46,
                alignment: Alignment.center,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: kBlue.withValues(alpha: 0.2),
                    border: Border.all(color: kBlue, width: 3),
                  ),
                  child: const Icon(
                    Icons.person_pin_circle,
                    color: kBlue,
                    size: 30,
                  ),
                ),
              ),
            // Safe zone markers
            ..._sortedZones.map((z) => Marker(
                  point: z.location,
                  width: 50,
                  height: 50,
                  alignment: Alignment.center,
                  child: GestureDetector(
                    onTap: () => _selectZone(z),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _colorFor(z.type).withValues(alpha: 0.2),
                        border: Border.all(
                          color: z == _selectedZone ? kPink : _colorFor(z.type),
                          width: z == _selectedZone ? 4 : 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _colorFor(z.type).withValues(alpha: 0.3),
                            blurRadius: 8,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Icon(
                        _iconFor(z.type),
                        color: _colorFor(z.type),
                        size: 24,
                      ),
                    ),
                  ),
                )),
          ],
        ),
      ],
    );
  }

  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.white.withValues(alpha: 0.7),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              color: kBlue,
            ),
            SizedBox(height: 16),
            Text(
              'Loading safe zones...',
              style: TextStyle(
                color: kNavy,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteLoadingIndicator() {
    return Positioned(
      top: 12,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: kCardWhite,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: kBlue,
                ),
              ),
              SizedBox(width: 8),
              Text(
                'Getting route...',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavigateButton() {
    return Positioned(
      bottom: 16,
      left: 16,
      right: 16,
      child: ElevatedButton.icon(
        onPressed: () => _startNavigation(_selectedZone!),
        icon: const Icon(Icons.navigation, color: Colors.white),
        label: Text(
          'Navigate to ${_selectedZone!.name}',
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: kPink,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 4,
        ),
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
      child: const Row(
        children: [
          Icon(Icons.shield_rounded, color: Colors.white, size: 24),
          SizedBox(width: 14),
          Text(
            'Safe Zones',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildZoneList() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: kBlue),
      );
    }

    if (_sortedZones.isEmpty) {
      return const Center(
        child: Text(
          'No safe zones available',
          style: TextStyle(color: kTextMuted),
        ),
      );
    }

    return Column(
      children: [
        if (_locationError) _buildLocationErrorBanner(),
        Expanded(child: _buildZoneListContent()),
      ],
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
            child: Text(
              _locationErrorMessage,
              style: TextStyle(color: Colors.orange.shade800, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildZoneListContent() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      itemCount: _sortedZones.length,
      itemBuilder: (context, i) {
        final z = _sortedZones[i];
        final selected = z == _selectedZone;
        final distance = _currentPosition != null
            ? _service.distanceTo(_currentPosition!, z)
            : null;

        return GestureDetector(
          onTap: () => _selectZone(z),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kCardWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? kPink : _colorFor(z.type).withValues(alpha: 0.15),
                width: selected ? 2 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _colorFor(z.type).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(_iconFor(z.type), color: _colorFor(z.type), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        z.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      if (distance != null)
                        Text(
                          _formatDistance(distance),
                          style: const TextStyle(
                            color: kTextMuted,
                            fontSize: 11,
                          ),
                        ),
                      if (z.address != null)
                        Text(
                          z.address!,
                          style: const TextStyle(
                            color: kTextMuted,
                            fontSize: 10,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: selected ? () => _startNavigation(z) : () => _selectZone(z),
                  child: Icon(
                    selected ? Icons.directions : Icons.chevron_right,
                    color: selected ? kPink : kTextMuted,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}