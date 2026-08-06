import 'package:flutter/material.dart';
import 'dart:async';
import 'package:vibration/vibration.dart';
import 'package:audioplayers/audioplayers.dart';

const Color kNavy      = Color(0xFF1A2B6D);
const Color kBlue      = Color(0xFF2563EB);
const Color kPink      = Color(0xFFEC4899);
const Color kCardWhite = Color(0xFFFFFFFF);
const Color kTextMuted = Color(0xFF6B7280);

// ── Countdown screen shown before the call arrives ───────────────────────────
class FakeCallCountdownScreen extends StatefulWidget {
  final String callerName;
  final String callerAvatar;
  final int delaySeconds;

  const FakeCallCountdownScreen({
    super.key,
    required this.callerName,
    required this.callerAvatar,
    required this.delaySeconds,
  });

  @override
  State<FakeCallCountdownScreen> createState() =>
      _FakeCallCountdownScreenState();
}

class _FakeCallCountdownScreenState
    extends State<FakeCallCountdownScreen> {
  late int _remaining;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _remaining = widget.delaySeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_remaining <= 1) {
        t.cancel();
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => FakeCallIncomingScreen(
                callerName: widget.callerName,
                callerAvatar: widget.callerAvatar,
              ),
            ),
          );
        }
      } else {
        setState(() => _remaining--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(widget.callerAvatar,
                style: const TextStyle(fontSize: 80)),
            const SizedBox(height: 24),
            const Text('Call arriving in',
                style: TextStyle(color: Colors.white54, fontSize: 16)),
            const SizedBox(height: 12),
            Text(
              '$_remaining',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 72,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Text('seconds',
                style: TextStyle(color: Colors.white54, fontSize: 16)),
            const SizedBox(height: 48),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel',
                  style: TextStyle(color: Colors.white38, fontSize: 14)),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Incoming call screen ──────────────────────────────────────────────────────
class FakeCallIncomingScreen extends StatefulWidget {
  final String callerName;
  final String callerAvatar;

  const FakeCallIncomingScreen({
    super.key,
    required this.callerName,
    required this.callerAvatar,
  });

  @override
  State<FakeCallIncomingScreen> createState() =>
      _FakeCallIncomingScreenState();
}

class _FakeCallIncomingScreenState
    extends State<FakeCallIncomingScreen>
    with SingleTickerProviderStateMixin {
  final AudioPlayer _audioPlayer = AudioPlayer();
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _callAnswered = false;
  Timer? _callTimer;
  int _callSeconds = 0;

  @override
  void initState() {
    super.initState();

    // Pulse animation for avatar ring
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _startRinging();
  }

  Future<void> _startRinging() async {
    // Vibrate in ringtone pattern
    if (await Vibration.hasVibrator() ?? false) {
      Vibration.vibrate(
        pattern: [0, 800, 400, 800, 400, 800],
        repeat: 2,
      );
    }

    // Play ringtone from assets — add your own or use a URL
    try {
      await _audioPlayer.setReleaseMode(ReleaseMode.loop);
      await _audioPlayer.play(AssetSource('sounds/ringtone.mp3'));
    } catch (_) {
      // No audio file — vibration only
    }
  }

  Future<void> _stopRinging() async {
    Vibration.cancel();
    await _audioPlayer.stop();
  }

  void _answerCall() async {
    await _stopRinging();
    setState(() => _callAnswered = true);
    _pulseController.stop();

    // Start call timer
    _callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _callSeconds++);
    });
  }

  void _declineCall() async {
    await _stopRinging();
    if (mounted) Navigator.pop(context);
  }

  void _endCall() async {
    _callTimer?.cancel();
    await _audioPlayer.dispose();
    if (mounted) Navigator.pop(context);
  }

  String get _callDuration {
    final m = (_callSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_callSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _callTimer?.cancel();
    _audioPlayer.dispose();
    Vibration.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: _callAnswered ? _buildActiveCall() : _buildIncomingCall(),
      ),
    );
  }

  // ── Incoming call UI ───────────────────────────────────────────────────────
  Widget _buildIncomingCall() {
    return Column(
      children: [
        const Spacer(flex: 2),

        // ── Caller info ──────────────────────────────────────────────
        AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (_, child) => Transform.scale(
            scale: _pulseAnimation.value,
            child: child,
          ),
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.1),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.3), width: 3),
            ),
            child: Center(
              child: Text(widget.callerAvatar,
                  style: const TextStyle(fontSize: 60)),
            ),
          ),
        ),

        const SizedBox(height: 24),

        Text(
          widget.callerName,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),

        const SizedBox(height: 8),

        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            'Incoming call...',
            style: TextStyle(color: Colors.white60, fontSize: 14),
          ),
        ),

        const Spacer(flex: 3),

        // ── Action buttons ───────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 50),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Decline
              _callButton(
                icon: Icons.call_end,
                color: Colors.red,
                label: 'Decline',
                onTap: _declineCall,
              ),

              // Answer
              _callButton(
                icon: Icons.call,
                color: Colors.green,
                label: 'Answer',
                onTap: _answerCall,
              ),
            ],
          ),
        ),

        const SizedBox(height: 48),
      ],
    );
  }

  // ── Active call UI ─────────────────────────────────────────────────────────
  Widget _buildActiveCall() {
    return Column(
      children: [
        const Spacer(flex: 2),

        // ── Caller info ──────────────────────────────────────────────
        Container(
          width: 110,
          height: 110,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.1),
          ),
          child: Center(
            child: Text(widget.callerAvatar,
                style: const TextStyle(fontSize: 56)),
          ),
        ),

        const SizedBox(height: 20),

        Text(
          widget.callerName,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          _callDuration,
          style: const TextStyle(
            color: Colors.greenAccent,
            fontSize: 18,
            fontWeight: FontWeight.w500,
            letterSpacing: 2,
          ),
        ),

        const Spacer(flex: 2),

        // ── In-call buttons ──────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _inCallButton(Icons.mic_off, 'Mute', Colors.white24),
              _inCallButton(Icons.volume_up, 'Speaker', Colors.white24),
              _inCallButton(Icons.dialpad, 'Keypad', Colors.white24),
            ],
          ),
        ),

        const SizedBox(height: 40),

        // End call button
        GestureDetector(
          onTap: _endCall,
          child: Container(
            width: 70,
            height: 70,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.red,
            ),
            child: const Icon(Icons.call_end,
                color: Colors.white, size: 32),
          ),
        ),
        const Text('End',
            style: TextStyle(color: Colors.white54, fontSize: 12)),

        const SizedBox(height: 48),
      ],
    );
  }

  Widget _callButton({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return Column(
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            child: Icon(icon, color: Colors.white, size: 32),
          ),
        ),
        const SizedBox(height: 8),
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 13)),
      ],
    );
  }

  Widget _inCallButton(IconData icon, String label, Color bg) {
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
          child: Icon(icon, color: Colors.white, size: 24),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 11)),
      ],
    );
  }
} 