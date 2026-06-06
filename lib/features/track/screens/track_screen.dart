import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';

// ─── Color Palette ────────────────────────────────────────────────────────────
const Color kNavy       = Color(0xFF1A2B6D);
const Color kBlue       = Color(0xFF2563EB);
const Color kBlueLight  = Color(0xFFDBEAFE);
const Color kPink       = Color(0xFFEC4899);
const Color kPinkLight  = Color(0xFFFCE7F3);
const Color kBackground = Color(0xFFF5F7FF);
const Color kCardWhite  = Color(0xFFFFFFFF);
const Color kTextDark   = Color(0xFF1A2B6D);
const Color kTextMuted  = Color(0xFF6B7280);
// ─────────────────────────────────────────────────────────────────────────────

class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key});

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  final MapController _mapController = MapController();
  Position? _currentPosition;
  bool _isSharing = false;
  StreamSubscription<Position>? _locationSubscription;

  final List<_LocationEntry> _locationHistory = [];
  final List<LatLng> _routePoints = [];

  // Replace with real Firebase data later
  final List<Map<String, String>> _trackers = [
    {'name': 'Mom',         'initial': 'M', 'time': 'Active now'},
    {'name': 'Best Friend', 'initial': 'B', 'time': '5 min ago'},
  ];

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    if (!mounted) return;
    setState(() => _currentPosition = position);

    _mapController.move(
      LatLng(position.latitude, position.longitude),
      15,
    );
  }

  void _toggleSharing() {
    if (_isSharing) {
      _locationSubscription?.cancel();
      setState(() => _isSharing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Location sharing stopped")),
      );
    } else {
      _locationSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        ),
      ).listen((position) {
        if (!mounted) return;
        final latLng = LatLng(position.latitude, position.longitude);
        setState(() {
          _currentPosition = position;
          _routePoints.add(latLng);
          _locationHistory.insert(
            0,
            _LocationEntry(
              latLng: latLng,
              time: _formatTime(DateTime.now()),
              address:
                  '${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}',
            ),
          );
          if (_locationHistory.length > 20) _locationHistory.removeLast();
        });
        _mapController.move(latLng, 15);
      });

      setState(() => _isSharing = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Live location sharing started")),
      );
    }
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSharingButton(),
                  const SizedBox(height: 20),
                  _buildSectionLabel("Live Map"),
                  const SizedBox(height: 10),
                  _buildMap(),
                  const SizedBox(height: 20),
                  _buildSectionLabel("People Tracking Me"),
                  const SizedBox(height: 10),
                  _buildTrackersList(),
                  const SizedBox(height: 20),
                  _buildSectionLabel("Location History"),
                  const SizedBox(height: 10),
                  _buildLocationHistory(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Header ───────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [kNavy, Color(0xFF3B4FD8), Color(0xFFBE3A8E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft:  Radius.circular(30),
          bottomRight: Radius.circular(30),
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
            child: const Icon(Icons.location_searching,
                color: Colors.white, size: 24),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Track Me",
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold),
              ),
              Text(
                _isSharing
                    ? "Sharing live location..."
                    : "Location sharing off",
                style: TextStyle(
                    color: Colors.white.withOpacity(0.75), fontSize: 13),
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _isSharing
                  ? Colors.green.withOpacity(0.25)
                  : Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _isSharing
                    ? Colors.greenAccent
                    : Colors.white.withOpacity(0.3),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        _isSharing ? Colors.greenAccent : Colors.white54,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _isSharing ? "Live" : "Off",
                  style: TextStyle(
                    color: _isSharing
                        ? Colors.greenAccent
                        : Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Sharing Button ───────────────────────────────────────────────────────
  Widget _buildSharingButton() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _isSharing
                ? [const Color(0xFFFF2D6E), const Color(0xFFB91C5C)]
                : [kBlue, kNavy],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: (_isSharing ? kPink : kBlue).withOpacity(0.35),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: _toggleSharing,
          icon: Icon(
            _isSharing
                ? Icons.stop_circle_outlined
                : Icons.play_circle_outline,
            color: Colors.white,
          ),
          label: Text(
            _isSharing
                ? "Stop Sharing Location"
                : "Start Sharing Location",
            style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  // ─── Map ──────────────────────────────────────────────────────────────────
  Widget _buildMap() {
    final position = _currentPosition;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 260,
        child: position == null
            ? Container(
                decoration: BoxDecoration(
                  color: kBlueLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: kBlue),
                      SizedBox(height: 12),
                      Text("Getting your location...",
                          style: TextStyle(color: kTextMuted)),
                    ],
                  ),
                ),
              )
            : FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter:
                      LatLng(position.latitude, position.longitude),
                  initialZoom: 15,
                ),
                children: [
                  // ── OpenStreetMap tiles (free, no key) ──
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.bsafe',
                  ),
                  // ── Route polyline ──
                  if (_routePoints.length > 1)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: _routePoints,
                          strokeWidth: 4,
                          color: kBlue,
                        ),
                      ],
                    ),
                  // ── Current position marker ──
                  MarkerLayer(
                    markers: [
                      Marker(
                        point:
                            LatLng(position.latitude, position.longitude),
                        width: 40,
                        height: 40,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: kBlue.withOpacity(0.2),
                            border: Border.all(color: kBlue, width: 2),
                          ),
                          child: const Icon(Icons.person_pin_circle,
                              color: kBlue, size: 24),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  // ─── People Tracking Me ───────────────────────────────────────────────────
  Widget _buildTrackersList() {
    if (_trackers.isEmpty) {
      return _emptyCard("No one is tracking you right now");
    }
    return Column(
      children: _trackers.map((t) {
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: kCardWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kBlue.withOpacity(0.1)),
            boxShadow: [
              BoxShadow(
                  color: kNavy.withOpacity(0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 3)),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [kBlue, kPink],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Text(t['initial']!,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18)),
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t['name']!,
                      style: const TextStyle(
                          color: kTextDark,
                          fontWeight: FontWeight.w600,
                          fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(t['time']!,
                      style: const TextStyle(
                          color: kTextMuted, fontSize: 12)),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: kBlueLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text("Viewing",
                    style: TextStyle(
                        color: kBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ─── Location History ─────────────────────────────────────────────────────
  Widget _buildLocationHistory() {
    if (_locationHistory.isEmpty) {
      return _emptyCard(
          "No history yet — start sharing to record your route");
    }
    return Column(
      children: _locationHistory.map((entry) {
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: kCardWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kPink.withOpacity(0.1)),
            boxShadow: [
              BoxShadow(
                  color: kNavy.withOpacity(0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 3)),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: kPinkLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child:
                    const Icon(Icons.location_on, color: kPink, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.address,
                        style: const TextStyle(
                            color: kTextDark,
                            fontWeight: FontWeight.w600,
                            fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(entry.time,
                        style: const TextStyle(
                            color: kTextMuted, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ─── Section Label ────────────────────────────────────────────────────────
  Widget _buildSectionLabel(String label) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [kPink, kBlue],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Text(label,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: kTextDark)),
      ],
    );
  }

  // ─── Empty Card ───────────────────────────────────────────────────────────
  Widget _emptyCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kCardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kBlue.withOpacity(0.1)),
      ),
      child: Text(message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: kTextMuted, fontSize: 13)),
    );
  }
}

// ─── Model ────────────────────────────────────────────────────────────────────
class _LocationEntry {
  final LatLng latLng;
  final String time;
  final String address;
  const _LocationEntry({
    required this.latLng,
    required this.time,
    required this.address,
  });
}