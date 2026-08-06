import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../services/safety_report_service.dart';

const Color kNavy = Color(0xFF1A2B6D);
const Color kBlue = Color(0xFF2563EB);
const Color kBlueLight = Color(0xFFDBEAFE);
const Color kPink = Color(0xFFEC4899);
const Color kBackground = Color(0xFFF5F7FF);
const Color kCardWhite = Color(0xFFFFFFFF);
const Color kTextDark = Color(0xFF1A2B6D);
const Color kTextMuted = Color(0xFF6B7280);

class CreateReportScreen extends StatefulWidget {
  const CreateReportScreen({super.key});

  @override
  State<CreateReportScreen> createState() => _CreateReportScreenState();
}

class _CreateReportScreenState extends State<CreateReportScreen> {
  final SafetyReportService _service = SafetyReportService();
  final TextEditingController _descriptionController = TextEditingController();
  final MapController _mapController = MapController();

  ReportCategory _category = ReportCategory.suspiciousActivity;
  ReportSeverity _severity = ReportSeverity.medium;
  LatLng? _pinLocation;
  bool _loadingLocation = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentLocation();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentLocation() async {
    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      if (!mounted) return;
      setState(() {
        _pinLocation = LatLng(position.latitude, position.longitude);
        _loadingLocation = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _pinLocation = const LatLng(9.5624, 44.0771); // Hargeisa fallback
        _loadingLocation = false;
      });
    }
  }

  Future<void> _submit() async {
    if (_pinLocation == null) return;
    if (_descriptionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add a short description.')),
      );
      return;
    }

    setState(() => _submitting = true);

    try {
      await _service.createReport(
        category: _category,
        severity: _severity,
        description: _descriptionController.text,
        latitude: _pinLocation!.latitude,
        longitude: _pinLocation!.longitude,
      );

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not submit report: $e')),
        );
      }
    }
  }

  Color _severityColor(ReportSeverity s) {
    switch (s) {
      case ReportSeverity.low:
        return Colors.green;
      case ReportSeverity.medium:
        return Colors.orange;
      case ReportSeverity.high:
        return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      appBar: AppBar(
        backgroundColor: kNavy,
        title: const Text('Report a Location',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('What happened?',
                style: TextStyle(
                    color: kTextDark, fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ReportCategory.values.map((c) {
                final selected = c == _category;
                return ChoiceChip(
                  label: Text(c.label),
                  selected: selected,
                  onSelected: (_) => setState(() => _category = c),
                  selectedColor: kBlue,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : kTextDark,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  backgroundColor: kCardWhite,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: kBlue.withValues(alpha: 0.2)),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 22),
            const Text('How severe?',
                style: TextStyle(
                    color: kTextDark, fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 10),
            Row(
              children: ReportSeverity.values.map((s) {
                final selected = s == _severity;
                final color = _severityColor(s);
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _severity = s),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: selected ? color.withValues(alpha: 0.15) : kCardWhite,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? color : kBlue.withValues(alpha: 0.15),
                          width: selected ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.circle, color: color, size: 14),
                          const SizedBox(height: 4),
                          Text(s.label,
                              style: TextStyle(
                                  color: kTextDark,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 22),
            const Text('Description',
                style: TextStyle(
                    color: kTextDark, fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 10),
            TextField(
              controller: _descriptionController,
              maxLines: 3,
              maxLength: 300,
              decoration: InputDecoration(
                hintText: 'Briefly describe what happened or what to watch for…',
                filled: true,
                fillColor: kCardWhite,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: kBlue.withValues(alpha: 0.15)),
                ),
              ),
            ),

            const SizedBox(height: 12),
            const Text('Location — drag the pin if needed',
                style: TextStyle(
                    color: kTextDark, fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 220,
                child: _loadingLocation
                    ? Container(
                        color: kBlueLight,
                        child: const Center(
                            child: CircularProgressIndicator(color: kBlue)),
                      )
                    : Stack(
                        alignment: Alignment.center,
                        children: [
                          FlutterMap(
                            mapController: _mapController,
                            options: MapOptions(
                              initialCenter: _pinLocation!,
                              initialZoom: 16,
                              onPositionChanged: (position, hasGesture) {
                                if (hasGesture) {
                                  setState(() => _pinLocation = position.center);
                                }
                              },
                            ),
                            children: [
                              TileLayer(
                                urlTemplate:
                                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName: 'com.example.bsafe',
                              ),
                            ],
                          ),
                          // Fixed center pin — the map moves underneath it,
                          // so the pin always represents the map's center.
                          const Icon(Icons.location_on, color: kPink, size: 42),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _submitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPink,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : const Text(
                        'Submit Report',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Reports are shared anonymously with nearby BSafe users to help others stay aware.',
              textAlign: TextAlign.center,
              style: TextStyle(color: kTextMuted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}