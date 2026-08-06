import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:intl/intl.dart';
import '../services/voice_recorder_service.dart';

const Color kNavy = Color(0xFF1A2B6D);
const Color kBlue = Color(0xFF2563EB);
const Color kPink = Color(0xFFEC4899);
const Color kBackground = Color(0xFFF5F7FF);
const Color kTextDark = Color(0xFF1A2B6D);
const Color kTextMuted = Color(0xFF6B7280);

class SosRecordingsScreen extends StatefulWidget {
  const SosRecordingsScreen({super.key});

  @override
  State<SosRecordingsScreen> createState() => _SosRecordingsScreenState();
}

class _SosRecordingsScreenState extends State<SosRecordingsScreen> {
  final VoiceRecorderService _voiceRecorder = VoiceRecorderService();
  final AudioPlayer _player = AudioPlayer();

  List<SosRecording> _recordings = [];
  bool _loading = true;
  String? _playingPath;

  @override
  void initState() {
    super.initState();
    _load();

    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingPath = null);
    });
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final recordings = await _voiceRecorder.listRecordings();
    if (mounted) {
      setState(() {
        _recordings = recordings;
        _loading = false;
      });
    }
  }

  Future<void> _togglePlay(SosRecording recording) async {
    if (_playingPath == recording.path) {
      await _player.stop();
      setState(() => _playingPath = null);
    } else {
      await _player.stop();
      await _player.play(DeviceFileSource(recording.path));
      setState(() => _playingPath = recording.path);
    }
  }

  Future<void> _confirmDelete(SosRecording recording) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Recording',
            style: TextStyle(color: kTextDark, fontWeight: FontWeight.bold)),
        content: Text(
          'Delete this recording from ${DateFormat('MMM d, yyyy • h:mm a').format(recording.timestamp)}?',
          style: const TextStyle(color: kTextMuted),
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
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      if (_playingPath == recording.path) {
        await _player.stop();
        _playingPath = null;
      }
      await _voiceRecorder.deleteRecording(recording.path);
      _load();
    }
  }

  Future<void> _confirmDeleteAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete All Recordings',
            style: TextStyle(color: kTextDark, fontWeight: FontWeight.bold)),
        content: Text(
          'Delete all ${_recordings.length} saved recordings? This cannot be undone.',
          style: const TextStyle(color: kTextMuted),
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
            child: const Text('Delete All', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _player.stop();
      _playingPath = null;
      await _voiceRecorder.deleteAllRecordings();
      _load();
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 120,
            pinned: true,
            backgroundColor: kNavy,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(20, 0, 0, 16),
              title: const Text(
                'SOS Recordings',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [kNavy, Color(0xFF3B4FD8), Color(0xFFBE3A8E)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
            actions: [
              if (_recordings.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.delete_sweep_outlined, color: Colors.white),
                  tooltip: 'Delete all',
                  onPressed: _confirmDeleteAll,
                ),
            ],
          ),
          if (_loading)
            const SliverToBoxAdapter(
              child: SizedBox(
                height: 300,
                child: Center(child: CircularProgressIndicator(color: kBlue)),
              ),
            )
          else if (_recordings.isEmpty)
            SliverToBoxAdapter(
              child: SizedBox(
                height: 400,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: const BoxDecoration(
                          color: Color(0xFFDBEAFE),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.mic_none_rounded,
                            size: 48, color: kBlue),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'No recordings yet',
                        style: TextStyle(
                            color: kTextMuted,
                            fontSize: 16,
                            fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Voice recordings are saved automatically\nwhen you trigger an SOS alert.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: kTextMuted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final recording = _recordings[index];
                    final isPlaying = _playingPath == recording.path;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: kBlue.withValues(alpha: 0.07),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => _togglePlay(recording),
                            child: Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: isPlaying ? kPink : const Color(0xFFDBEAFE),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
                                color: isPlaying ? Colors.white : kBlue,
                                size: 26,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  DateFormat('MMM d, yyyy • h:mm a')
                                      .format(recording.timestamp),
                                  style: const TextStyle(
                                    color: kTextDark,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  recording.formattedSize,
                                  style: const TextStyle(
                                      color: kTextMuted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded,
                                color: kTextMuted),
                            onPressed: () => _confirmDelete(recording),
                          ),
                        ],
                      ),
                    );
                  },
                  childCount: _recordings.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}