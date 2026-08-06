import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/share_log_service.dart';

const Color kNavy = Color(0xFF1A2B6D);
const Color kBlue = Color(0xFF2563EB);
const Color kPink = Color(0xFFEC4899);
const Color kBackground = Color(0xFFF5F7FF);
const Color kCardWhite = Color(0xFFFFFFFF);
const Color kTextDark = Color(0xFF1A2B6D);
const Color kTextMuted = Color(0xFF6B7280);

class SharedWithScreen extends StatefulWidget {
  const SharedWithScreen({super.key});

  @override
  State<SharedWithScreen> createState() => _SharedWithScreenState();
}

class _SharedWithScreenState extends State<SharedWithScreen> {
  final ShareLogService _service = ShareLogService();
  List<ShareLogEntry> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final entries = await _service.getShareLog();
    if (mounted) {
      setState(() {
        _entries = entries;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: kBlue))
                : _entries.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _entries.length,
                          itemBuilder: (context, i) => _buildEntryCard(_entries[i]),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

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
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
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
            child: const Icon(Icons.people_outline, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Shared With",
                style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
              ),
              Text(
                "People who received your location",
                style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.people_outline, size: 48, color: kTextMuted),
            const SizedBox(height: 12),
            const Text('No location shares yet',
                style: TextStyle(color: kTextMuted, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            const Text(
              'When you trigger SOS, everyone your\nlocation was sent to will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: kTextMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEntryCard(ShareLogEntry e) {
    final isFavoriteShare = e.type == ShareEventType.liveShareToFavorite;
    final methodIcon = e.method == 'whatsapp' ? Icons.chat : Icons.sms;
    final methodColor = e.method == 'whatsapp' ? Colors.green : kBlue;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCardWhite,
        borderRadius: BorderRadius.circular(16),
        border: isFavoriteShare ? Border.all(color: kPink.withValues(alpha: 0.3)) : null,
        boxShadow: [
          BoxShadow(color: kBlue.withValues(alpha: 0.07), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isFavoriteShare ? [kPink, Colors.deepOrange] : [kBlue, const Color(0xFF7C3AED)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                e.name.isNotEmpty ? e.name[0].toUpperCase() : '?',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(e.name,
                          style: const TextStyle(color: kTextDark, fontWeight: FontWeight.w700, fontSize: 14),
                          overflow: TextOverflow.ellipsis),
                    ),
                    if (isFavoriteShare) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.star_rounded, color: kPink, size: 14),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(e.phone, style: const TextStyle(color: kTextMuted, fontSize: 12)),
                const SizedBox(height: 4),
                Text(
                  DateFormat('MMM d, yyyy • h:mm a').format(e.timestamp),
                  style: const TextStyle(color: kTextMuted, fontSize: 11),
                ),
              ],
            ),
          ),
          Icon(methodIcon, color: methodColor, size: 20),
        ],
      ),
    );
  }
}