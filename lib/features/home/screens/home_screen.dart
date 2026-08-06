import 'package:bsafe/features/fakecall/screens/fake_call_setup_screen.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import '../../sos/services/sos_service.dart';
import '../../location/screens/map_screen.dart';
import '../../auth/screens/login_screen.dart';
import '../../profile/screens/profile_screen.dart';
import '../../settings/screens/settings_screen.dart';
import '../../contacts/screens/contact_screen.dart';
import '../../contacts/services/contact_service.dart';
import '../../track/screens/shared_with_screen.dart';
import 'package:bsafe/features/auth/services/auth_service.dart';
import 'package:bsafe/core/settings/app_settings.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import '../../safety_tips/services/safety_tips_service.dart';
import '../../safety_tips/screens/safety_tips_screen.dart';
import '../../sos/services/voice_recorder_service.dart';
import '../../sos/services/siren_service.dart';
import '../../sos/services/latest_location.dart';
import '../../sos/constant/emergency_numbers.dart';
import '../../reports/screens/reports_map_screen.dart';
import '../services/nearby_reports_notifier.dart';

// ─── Color Palette ───────────────────────────────────────────────────────────
const Color kNavy = Color(0xFF1A2B6D);
const Color kBlue = Color(0xFF2563EB);
const Color kBlueLight = Color(0xFFDBEAFE);
const Color kPink = Color(0xFFEC4899);
const Color kPinkLight = Color(0xFFFCE7F3);
const Color kPinkPale = Color(0xFFFFF0F7);
const Color kBackground = Color(0xFFF5F7FF);
const Color kCardWhite = Color(0xFFFFFFFF);
const Color kTextDark = Color(0xFF1A2B6D);
const Color kTextMuted = Color(0xFF6B7280);
// ─────────────────────────────────────────────────────────────────────────────

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final SOSService _sosService = SOSService();
  final AuthService _authService = AuthService();
  final SafetyTipsService _safetyTipsService = SafetyTipsService();
  final VoiceRecorderService _voiceRecorder = VoiceRecorderService();
  final SirenService _sirenService = SirenService();
  final NearbyReportsNotifier _reportsNotifier = NearbyReportsNotifier();
  final ContactService _contactService = ContactService();

  int _selectedIndex = 0;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  Map<String, dynamic>? _featuredTip;
  bool _isRecording = false;
  bool _isSosActive = false; // true while live-sharing to favorites is on

  final List<Widget> _pages = [
    const SizedBox(),
    ContactsScreen(),
    const SharedWithScreen(),
    const MapScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _loadFeaturedTip();
    _checkNearbyReportsIfEnabled();
    _refreshLocationCache();
  }

  /// Quietly refreshes the last-known-location cache whenever the app
  /// opens (and GPS/network are available), so if the user later loses
  /// signal, SOS still has something recent to fall back on rather than
  /// a fix from days ago.
  Future<void> _refreshLocationCache() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 8));
      await LastLocationCache.save(pos);
    } catch (_) {
      // Fine — the existing cache (if any) just stays as-is.
    }
  }

  Future<void> _checkNearbyReportsIfEnabled() async {
    if (!AppSettings.instance.notificationsEnabled.value) return;
    await _reportsNotifier.init();
    await _reportsNotifier.checkForNewNearbyReports();
  }

  Future<void> _loadFeaturedTip() async {
    await _safetyTipsService.seedDefaultTips();
    final tip = await _safetyTipsService.getFeaturedTip();
    if (mounted) setState(() => _featuredTip = tip);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _sirenService.dispose();
    super.dispose();
  }

  Future<void> _logout() async {
    await _authService.logout();

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _callNumber(String number, String label) async {
    final uri = Uri(scheme: 'tel', path: number);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Could not launch dialer for $label.")),
      );
    }
  }

  // ── Send SOS via SMS (No Internet Fallback) ──────────────────────────────
  Future<void> _sendSOSviaSMS() async {
    try {
      // Get current location - FIXED: use getCachedPosition()
      final Position? position = await LastLocationCache.getCachedPosition();
      if (position == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Could not get your location. Please enable GPS."),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      final locationUrl = 
          'https://maps.google.com/?q=${position.latitude},${position.longitude}';
      
      final message = '''
🚨 EMERGENCY SOS - NO INTERNET 🚨

I need immediate help! This is an emergency.

📍 My location:
$locationUrl

📱 Sent from BSafe - Safety App

Please contact emergency services:
- Police: ${EmergencyNumbers.police}
- Ambulance: ${EmergencyNumbers.ambulance}
- Fire: ${EmergencyNumbers.fire}
''';

      // Get emergency contacts (all contacts)
      final contacts = await _contactService.getAllContacts();
      
      if (contacts.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("No contacts found. Please add emergency contacts first."),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      // Send SMS to each contact
      int sentCount = 0;
      for (final contact in contacts) {
        final phone = contact['phone'] as String?;
        if (phone != null && phone.isNotEmpty) {
          final smsUrl = Uri.parse(
            'sms:$phone?body=${Uri.encodeComponent(message)}',
          );
          if (await canLaunchUrl(smsUrl)) {
            await launchUrl(smsUrl, mode: LaunchMode.externalApplication);
            sentCount++;
          }
        }
      }

      if (sentCount > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("✅ SOS SMS sent to $sentCount contact(s)!"),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Could not send SMS. No valid phone numbers found."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error sending SMS: $e"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ── Emergency numbers sheet — shown right after SOS is sent ──────────────
  // Real dialing always requires one user tap: no OS lets an app silently
  // place a call without user interaction (this is a deliberate anti-abuse
  // restriction on both Android and iOS), so this gives one-tap access to
  // the hardcoded Somaliland emergency numbers instead of pretending to
  // auto-dial.
  void _showEmergencyCallSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Text(
                  "SOS sent — call for direct help?",
                  style: const TextStyle(
                      color: kTextDark, fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.local_police, color: Colors.blue),
                title: const Text('Call Police (888)'),
                onTap: () {
                  Navigator.pop(context);
                  _callNumber(EmergencyNumbers.police, "Police");
                },
              ),
              ListTile(
                leading: const Icon(Icons.medical_services, color: Colors.red),
                title: const Text('Call Ambulance (999)'),
                onTap: () {
                  Navigator.pop(context);
                  _callNumber(EmergencyNumbers.ambulance, "Ambulance");
                },
              ),
              ListTile(
                leading: const Icon(Icons.local_fire_department, color: Colors.deepOrange),
                title: const Text('Call Fire Brigade (555)'),
                onTap: () {
                  Navigator.pop(context);
                  _callNumber(EmergencyNumbers.fire, "Fire Brigade");
                },
              ),
              ListTile(
                leading: const Icon(Icons.close, color: kTextMuted),
                title: const Text('Not now'),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── SOS trigger: long-press only, fully automatic ─────────────────────────
  // - Sends the alert to all contacts (WhatsApp online / SMS offline)
  // - Starts live location sharing to favorite contacts only, updating
  //   every ~6 seconds
  // - Starts voice recording with visible banner + manual stop
  // - Plays a loud siren unless the user has switched to silent mode in
  //   Settings
  // - Offers one-tap emergency number calling afterward
  Future<void> _triggerSOS() async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: CircularProgressIndicator(color: kPink),
        ),
      );

      unawaited(_startRecordingWithFeedback());

      if (AppSettings.instance.sirenEnabled.value) {
        _sirenService.start().catchError((e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Siren could not play: $e'), backgroundColor: Colors.orange),
            );
          }
        });
      }

      await _sosService.sendSOSToAll();

      if (mounted) setState(() => _isSosActive = true);
      if (mounted) Navigator.of(context).pop();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("🚨 SOS sent! Live location shared with your favorite contacts."),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }

      if (mounted) _showEmergencyCallSheet();
    } catch (e) {
      if (mounted) Navigator.of(context).pop();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _startRecordingWithFeedback() async {
    final path = await _voiceRecorder.startRecording();
    if (path == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Could not start voice recording (check microphone permission)."),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (mounted) setState(() => _isRecording = true);

    Future.delayed(VoiceRecorderService.recordingDuration, () {
      if (mounted) setState(() => _isRecording = false);
    });
  }

  Future<void> _stopRecordingManually() async {
    await _voiceRecorder.stopRecording();
    if (mounted) setState(() => _isRecording = false);
  }

  Future<void> _stopSiren() async {
    await _sirenService.stop();
    if (mounted) setState(() {});
  }

  Future<void> _endSosSession() async {
    await _sirenService.stop();
    await _voiceRecorder.stopRecording();
    if (mounted) {
      setState(() {
        _isSosActive = false;
        _isRecording = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("SOS ended.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(),
      bottomNavigationBar: _buildBottomNav(),
      body: _selectedIndex == 0
          ? SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeroHeader(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 24),

                        _buildSOSButton(),

                        // ─── NO INTERNET - SEND AS SMS BUTTON ───
                        const SizedBox(height: 12),
                        _buildNoInternetSMSButton(),

                        if (_isSosActive) ...[
                          const SizedBox(height: 14),
                          _buildSosActiveBanner(),
                        ] else if (_isRecording) ...[
                          const SizedBox(height: 14),
                          _buildRecordingBanner(),
                        ],

                        const SizedBox(height: 28),

                        _buildLocationCard(),

                        const SizedBox(height: 28),

                        _buildSectionLabel("Quick Actions"),
                        const SizedBox(height: 14),
                        _buildQuickActions(),

                        const SizedBox(height: 28),

                        _buildSafetyTip(),

                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ],
              ),
            )
          : _pages[_selectedIndex],
    );
  }

  // ─── No Internet - Send as SMS Button ─────────────────────────────────────
  Widget _buildNoInternetSMSButton() {
    return Center(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ElevatedButton.icon(
          onPressed: _sendSOSviaSMS,
          icon: const Icon(Icons.sms, color: Colors.white, size: 20),
          label: const Text(
            "No Internet? Send as SMS",
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange.shade700,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: 3,
          ),
        ),
      ),
    );
  }

  // ─── App Bar ──────────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      elevation: 0,
      backgroundColor: Colors.transparent,
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [kPink, kBlue],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(Icons.shield, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          const Text(
            "BSafe",
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 22,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: Colors.white),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onSelected: (value) {
            switch (value) {
              case 'profile':
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
                break;
              case 'settings':
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
                break;
              case 'darkmode':
                // Dark mode toggle removed
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Dark mode is not available in this version")),
                );
                break;
              case 'notifications':
                final newValue = !AppSettings.instance.notificationsEnabled.value;
                AppSettings.instance.setNotifications(newValue);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(newValue ? "Notifications enabled" : "Notifications disabled")),
                );
                break;
              case 'about':
                showAboutDialog(
                  context: context,
                  applicationName: 'BSafe',
                  applicationVersion: '1.0.0',
                );
                break;
              case 'logout':
                _logout();
                break;
            }
          },
          itemBuilder: (context) => [
            _menuItem('profile', Icons.person, 'Profile'),
            _menuItem('settings', Icons.settings, 'Settings'),
            _menuItem('darkmode', Icons.dark_mode, 'Dark Mode'),
            _menuItem('notifications', Icons.notifications, 'Notifications'),
            _menuItem('about', Icons.info_outline, 'About BSafe'),
            _menuItem('logout', Icons.logout, 'Logout'),
          ],
        ),
      ],
    );
  }

  PopupMenuItem<String> _menuItem(String value, IconData icon, String label) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20, color: kBlue),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(
              color: kTextDark,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ─── Hero Header ──────────────────────────────────────────────────────────
  Widget _buildHeroHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 100, 24, 32),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [kNavy, Color(0xFF3B4FD8), Color(0xFFBE3A8E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(36),
          bottomRight: Radius.circular(36),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              "🛡️  You're Protected",
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            "Welcome 👋",
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "Stay safe wherever you go",
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  // ─── SOS Button — now LONG-PRESS only ──────────────────────────────────────
  Widget _buildSOSButton() {
    return Center(
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) =>
                Transform.scale(scale: _pulseAnimation.value, child: child),
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    kPink.withValues(alpha: 0.18),
                    kPink.withValues(alpha: 0.07),
                    Colors.transparent,
                  ],
                ),
              ),
              child: Center(
                child: Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFF2D6E), Color(0xFFB91C5C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: kPink.withValues(alpha: 0.5),
                        blurRadius: 30,
                        spreadRadius: 4,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onLongPress: _triggerSOS,
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.warning_rounded,
                            color: Colors.white,
                            size: 36,
                          ),
                          SizedBox(height: 4),
                          Text(
                            "SOS",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 3,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            "HOLD FOR HELP",
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            "Press and hold to send emergency alert",
            style: TextStyle(
              color: kTextMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ─── SOS Active Banner (shown after SOS fires) ─────────────────────────────
  Widget _buildSosActiveBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kPinkLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kPink.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(color: kPink, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  "SOS active",
                  style: TextStyle(color: kTextDark, fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (_isRecording)
                Expanded(
                  child: OutlinedButton(
                    onPressed: _stopRecordingManually,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: kPink),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text("Stop Recording", style: TextStyle(color: kPink, fontSize: 12)),
                  ),
                ),
              if (_isRecording) const SizedBox(width: 8),
              if (_sirenService.isPlaying)
                Expanded(
                  child: OutlinedButton(
                    onPressed: _stopSiren,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: kPink),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text("Stop Siren", style: TextStyle(color: kPink, fontSize: 12)),
                  ),
                ),
              if (_sirenService.isPlaying) const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: _endSosSession,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPink,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  child: const Text("End SOS", style: TextStyle(color: Colors.white, fontSize: 12)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── Recording Banner (shown if recording without a full SOS, edge case) ──
  Widget _buildRecordingBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: kPinkLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kPink.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(color: kPink, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              "Recording voice…",
              style: TextStyle(color: kTextDark, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: _stopRecordingManually,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              backgroundColor: kPink,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text("Stop", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // ─── Location Card ────────────────────────────────────────────────────────
  Widget _buildLocationCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [kBlueLight, kPinkLight],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kBlue.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: kBlue,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.location_on, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Current Location",
                style: TextStyle(
                  color: kTextMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                "Hargeisa, Somaliland",
                style: const TextStyle(
                  color: kTextDark,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.green.shade400,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              "Live",
              style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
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
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: kTextDark,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }

  // ─── Quick Actions ────────────────────────────────────────────────────────
  // NOTE: the "Emergency" card was removed per request — calling
  // police/ambulance/fire is now offered automatically right after SOS
  // fires (see _showEmergencyCallSheet), and "Share My Location" is
  // covered by the Track screen's live sharing.
  Widget _buildQuickActions() {
    final List<_ActionItem> actions = [
      _ActionItem(
        Icons.phone_in_talk,
        "Fake call",
        kBlue,
        kBlueLight,
        () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const FakeCallSetupScreen()),
        ),
      ),
      _ActionItem(
        Icons.shield_moon_rounded,
        "Safe Zones",
        kNavy,
        const Color(0xFFEEF2FF),
        () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MapScreen()),
        ),
      ),
      _ActionItem(
        Icons.add_location_alt_outlined,
        "Report",
        Colors.deepOrange,
        const Color(0xFFFFF1EA),
        () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ReportsMapScreen()),
        ),
      ),
    ];

    return Row(
      children: actions
          .map(
            (a) => Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: GestureDetector(
                  onTap: a.onTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    decoration: BoxDecoration(
                      color: kCardWhite,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: a.bgColor.withValues(alpha: 0.5),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: a.color.withValues(alpha: 0.4),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: a.bgColor,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(a.icon, color: a.color, size: 24),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          a.label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: kTextDark,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  // ─── Safety Tip ───────────────────────────────────────────────────────────
  Widget _buildSafetyTip() {
    final title = _featuredTip?['title']?.toString() ?? 'Safety Tip';
    final tip = _featuredTip?['tip']?.toString() ??
        'Always keep trusted contacts updated when traveling alone.';
    final moreInfoUrl = _featuredTip?['moreInfoUrl']?.toString();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [kNavy, Color(0xFF2C3FAF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: kNavy.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SafetyTipsScreen()),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: kPink.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.lightbulb_outline, color: kPink, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            title.toUpperCase(),
                            style: const TextStyle(
                              color: kPink,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                          const Spacer(),
                          const Icon(Icons.chevron_right, color: Colors.white54, size: 18),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tip,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (moreInfoUrl != null && moreInfoUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () async {
                final uri = Uri.tryParse(moreInfoUrl);
                if (uri != null && await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              child: const Padding(
                padding: EdgeInsets.only(left: 54),
                child: Text(
                  "Learn more →",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── Bottom Navigation ────────────────────────────────────────────────────
  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: kCardWhite,
        boxShadow: [
          BoxShadow(
            color: kNavy.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: (i) => setState(() => _selectedIndex = i),
          type: BottomNavigationBarType.fixed,
          backgroundColor: kCardWhite,
          selectedItemColor: kBlue,
          unselectedItemColor: Colors.grey.shade400,
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 11,
          ),
          unselectedLabelStyle: const TextStyle(fontSize: 11),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: "Home"),
            BottomNavigationBarItem(icon: Icon(Icons.people_alt_rounded), label: "Contacts"),
            BottomNavigationBarItem(icon: Icon(Icons.people_outline), label: "Shared"),
            BottomNavigationBarItem(icon: Icon(Icons.shield_rounded), label: "Safe Zones"),
            BottomNavigationBarItem(icon: Icon(Icons.person_rounded), label: "Account"),
          ],
        ),
      ),
    );
  }
}

// ─── Helper Model ────────────────────────────────────────────────────────────
class _ActionItem {
  final IconData icon;
  final String label;
  final Color color;
  final Color bgColor;
  final VoidCallback? onTap;
  const _ActionItem(
    this.icon,
    this.label,
    this.color,
    this.bgColor,
    this.onTap,
  );
}