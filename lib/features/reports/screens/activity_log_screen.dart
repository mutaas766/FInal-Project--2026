import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../services/activity_log_service.dart';

const Color kNavy = Color(0xFF1A2B6D);
const Color kBlue = Color(0xFF2563EB);
const Color kPink = Color(0xFFEC4899);
const Color kBackground = Color(0xFFF5F7FF);
const Color kCardWhite = Color(0xFFFFFFFF);
const Color kTextDark = Color(0xFF1A2B6D);
const Color kTextMuted = Color(0xFF6B7280);

class ActivityLogScreen extends StatefulWidget {
  const ActivityLogScreen({super.key});

  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  final ActivityLogService _service = ActivityLogService();
  List<ActivityLogEntry> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final entries = await _service.getMyActivityLogs();
    if (mounted) {
      setState(() {
        _entries = entries;
        _loading = false;
      });
    }
  }

  IconData _iconFor(ActivityType type) {
    switch (type) {
      case ActivityType.sosAlert:
        return Icons.warning_rounded;
      case ActivityType.liveShareStarted:
        return Icons.location_on;
      case ActivityType.liveShareStopped:
        return Icons.location_off;
    }
  }

  Color _colorFor(ActivityType type) {
    switch (type) {
      case ActivityType.sosAlert:
        return kPink;
      case ActivityType.liveShareStarted:
        return Colors.green;
      case ActivityType.liveShareStopped:
        return kTextMuted;
    }
  }

  Future<void> _openInMaps(double lat, double lng) async {
    final uri = Uri.parse('https://www.google.com/maps?q=$lat,$lng');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _printLog() async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text('BSafe — Activity Log',
                style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          ),
          pw.Paragraph(
            text: 'Generated on ${DateFormat('MMM d, yyyy • h:mm a').format(DateTime.now())}',
          ),
          pw.SizedBox(height: 12),
          pw.Table.fromTextArray(
            headers: ['Event', 'Date & Time', 'Latitude', 'Longitude'],
            data: _entries.map((e) {
              return [
                e.type.label,
                DateFormat('MMM d, yyyy h:mm:ss a').format(e.timestamp),
                e.latitude.toStringAsFixed(6),
                e.longitude.toStringAsFixed(6),
              ];
            }).toList(),
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: 'BSafe_Activity_Log_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
    );
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Clear Activity Log',
            style: TextStyle(color: kTextDark, fontWeight: FontWeight.bold)),
        content: const Text(
          'Delete all recorded activity? This cannot be undone.',
          style: TextStyle(color: kTextMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: kTextMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kPink,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear All', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _service.clearAll();
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      appBar: AppBar(
        backgroundColor: kNavy,
        title: const Text('Activity Log',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (_entries.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.print_outlined, color: Colors.white),
              tooltip: 'Print / Share PDF',
              onPressed: _printLog,
            ),
          if (_entries.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined, color: Colors.white),
              tooltip: 'Clear all',
              onPressed: _confirmClearAll,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: kBlue))
          : _entries.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.history, size: 48, color: kTextMuted),
                        const SizedBox(height: 12),
                        const Text('No activity recorded yet',
                            style: TextStyle(color: kTextMuted, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 4),
                        const Text(
                          'SOS alerts and live-location sharing events\nwill appear here automatically.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: kTextMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _entries.length,
                  itemBuilder: (context, i) {
                    final e = _entries[i];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: kCardWhite,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: kBlue.withValues(alpha: 0.07),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _colorFor(e.type).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(_iconFor(e.type), color: _colorFor(e.type), size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.type.label,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700, fontSize: 13, color: kTextDark)),
                                const SizedBox(height: 4),
                                Text(
                                  DateFormat('MMM d, yyyy • h:mm:ss a').format(e.timestamp),
                                  style: const TextStyle(color: kTextMuted, fontSize: 12),
                                ),
                                const SizedBox(height: 2),
                                GestureDetector(
                                  onTap: () => _openInMaps(e.latitude, e.longitude),
                                  child: Text(
                                    '${e.latitude.toStringAsFixed(6)}, ${e.longitude.toStringAsFixed(6)}',
                                    style: const TextStyle(
                                        color: kBlue, fontSize: 11, decoration: TextDecoration.underline),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}