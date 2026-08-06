import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../services/safety_report_service.dart';
import 'create_report_screen.dart';

const Color kNavy = Color(0xFF1A2B6D);
const Color kBlue = Color(0xFF2563EB);
const Color kPink = Color(0xFFEC4899);
const Color kBackground = Color(0xFFF5F7FF);
const Color kCardWhite = Color(0xFFFFFFFF);
const Color kTextDark = Color(0xFF1A2B6D);
const Color kTextMuted = Color(0xFF6B7280);

class ReportsMapScreen extends StatefulWidget {
  const ReportsMapScreen({super.key});

  @override
  State<ReportsMapScreen> createState() => _ReportsMapScreenState();
}

class _ReportsMapScreenState extends State<ReportsMapScreen> {
  final SafetyReportService _service = SafetyReportService();
  final MapController _mapController = MapController();

  LatLng? _currentPosition;
  List<SafetyReport> _reports = [];
  SafetyReport? _selectedReport;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      final center = LatLng(position.latitude, position.longitude);
      final reports = await _service.getNearbyReports(center: center);

      if (!mounted) return;
      setState(() {
        _currentPosition = center;
        _reports = reports;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not load reports: $e')));
    }
  }

  Color _categoryColor(ReportCategory c) {
    switch (c) {
      case ReportCategory.harassment:
        return Colors.deepOrange;
      case ReportCategory.theft:
        return Colors.red;
      case ReportCategory.poorLighting:
        return Colors.amber.shade800;
      case ReportCategory.suspiciousActivity:
        return kPink;
      case ReportCategory.accident:
        return kBlue;
      case ReportCategory.other:
        return kTextMuted;
    }
  }

  IconData _categoryIcon(ReportCategory c) {
    switch (c) {
      case ReportCategory.harassment:
        return Icons.report_problem;
      case ReportCategory.theft:
        return Icons.warning_amber_rounded;
      case ReportCategory.poorLighting:
        return Icons.lightbulb_outline;
      case ReportCategory.suspiciousActivity:
        return Icons.visibility_outlined;
      case ReportCategory.accident:
        return Icons.car_crash_outlined;
      case ReportCategory.other:
        return Icons.info_outline;
    }
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  Future<void> _openCreateReport() async {
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CreateReportScreen()),
    );
    if (submitted == true) {
      _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Report submitted — thank you for helping others stay safe.',
            ),
            backgroundColor: Colors.green,
          ),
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
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: kBlue))
                : FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(initialCenter: center, initialZoom: 14),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.bsafe',
                      ),
                      MarkerLayer(
                        markers: [
                          if (_currentPosition != null)
                            Marker(
                              point: _currentPosition!,
                              width: 46,
                              height: 46,
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: kBlue.withValues(alpha: 0.2),
                                  border: Border.all(color: kBlue, width: 2),
                                ),
                                child: const Icon(
                                  Icons.person_pin_circle,
                                  color: kBlue,
                                ),
                              ),
                            ),
                          ..._reports.map(
                            (r) => Marker(
                              point: r.location,
                              width: 40,
                              height: 40,
                              child: GestureDetector(
                                onTap: () =>
                                    setState(() => _selectedReport = r),
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _categoryColor(
                                      r.category,
                                    ).withValues(alpha: 0.15),
                                    border: Border.all(
                                      color: r == _selectedReport
                                          ? kPink
                                          : _categoryColor(r.category),
                                      width: r == _selectedReport ? 3 : 2,
                                    ),
                                  ),
                                  child: Icon(
                                    _categoryIcon(r.category),
                                    color: _categoryColor(r.category),
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
          Expanded(flex: 4, child: _buildReportsList()),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateReport,
        backgroundColor: kPink,
        icon: const Icon(Icons.add_location_alt, color: Colors.white),
        label: const Text(
          'Report',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
      child: Row(
        children: [
          const Icon(Icons.shield_rounded, color: Colors.white, size: 24),
          const SizedBox(width: 14),
          const Text(
            'Community Reports',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Spacer(),
          Text(
            '${_reports.length} nearby',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportsList() {
    if (_reports.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.map_outlined, size: 48, color: kTextMuted),
              const SizedBox(height: 12),
              const Text(
                'No reports nearby yet',
                style: TextStyle(
                  color: kTextMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Be the first to report something in your area.',
                style: TextStyle(color: kTextMuted, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
      itemCount: _reports.length,
      itemBuilder: (context, i) {
        final r = _reports[i];
        final selected = r == _selectedReport;
        return GestureDetector(
          onTap: () => setState(() => _selectedReport = r),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kCardWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? kPink
                    : _categoryColor(r.category).withValues(alpha: 0.15),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _categoryColor(r.category).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _categoryIcon(r.category),
                    color: _categoryColor(r.category),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            r.category.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: kTextDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _categoryColor(
                                r.category,
                              ).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              r.severity.label,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: _categoryColor(r.category),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: kTextMuted, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _timeAgo(r.createdAt),
                        style: const TextStyle(color: kTextMuted, fontSize: 11),
                      ),
                    ],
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
