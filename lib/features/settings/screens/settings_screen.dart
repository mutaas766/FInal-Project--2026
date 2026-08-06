import 'package:flutter/material.dart';
import '../../../core/settings/app_settings.dart';
import '../../sos/constant/emergency_numbers.dart';
import '../../sos/sos_screens/sos_recordings_screen.dart';

const Color kNavy = Color(0xFF1A2B6D);
const Color kBlue = Color(0xFF2563EB);
const Color kPink = Color(0xFFEC4899);
const Color kBackground = Color(0xFFF5F7FF);
const Color kCardWhite = Color(0xFFFFFFFF);
const Color kTextMuted = Color(0xFF6B7280);

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      appBar: AppBar(
        elevation: 0,
        title: const Text(
          "Settings",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [kNavy, kBlue, kPink],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
      
          ValueListenableBuilder<bool>(
            valueListenable: AppSettings.instance.notificationsEnabled,
            builder: (context, value, _) => _buildCard(
              icon: Icons.notifications,
              title: "Notifications",
              subtitle: "Get notified about new safety reports near you",
              trailing: Switch(
                value: value,
                activeThumbColor: kBlue,
                onChanged: (v) => AppSettings.instance.setNotifications(v),
              ),
            ),
          ),

          // ── Loud Siren / Silent Mode ──────────────────────────────────────
          ValueListenableBuilder<bool>(
            valueListenable: AppSettings.instance.sirenEnabled,
            builder: (context, value, _) => _buildCard(
              icon: value ? Icons.volume_up : Icons.volume_off,
              title: value ? "Loud SOS Siren" : "Silent SOS Mode",
              subtitle: value
                  ? "Plays a loud siren when SOS is triggered"
                  : "No sound when SOS is triggered — useful if you don't want anyone nearby to know you've asked for help",
              trailing: Switch(
                value: value,
                activeThumbColor: kPink,
                onChanged: (v) => AppSettings.instance.setSirenEnabled(v),
              ),
            ),
          ),

          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              "EMERGENCY NUMBERS (Somaliland)",
              style: TextStyle(
                color: kTextMuted,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),
          _buildReadOnlyNumberCard(
            icon: Icons.local_police,
            title: "Police",
            number: EmergencyNumbers.police,
          ),
          _buildReadOnlyNumberCard(
            icon: Icons.medical_services,
            title: "Ambulance",
            number: EmergencyNumbers.ambulance,
          ),
          _buildReadOnlyNumberCard(
            icon: Icons.local_fire_department,
            title: "Fire Brigade",
            number: EmergencyNumbers.fire,
          ),

          const SizedBox(height: 8),
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: kCardWhite,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: kPink.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.mic_none_rounded, color: kPink),
              ),
              title: const Text(
                "SOS Recordings",
                style: TextStyle(fontWeight: FontWeight.bold, color: kNavy),
              ),
              subtitle: const Text(
                "View, play, or delete saved voice recordings",
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              trailing: const Icon(Icons.chevron_right, color: kTextMuted),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SosRecordingsScreen()),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget trailing,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCardWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: kBlue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: kBlue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: kNavy,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }

  // Read-only — replaces the old editable TextField number cards.
  Widget _buildReadOnlyNumberCard({
    required IconData icon,
    required String title,
    required String number,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCardWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: kBlue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: kBlue),
          ),
          const SizedBox(width: 12),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, color: kNavy),
          ),
          const Spacer(),
          Text(
            number,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: kBlue,
              fontSize: 16,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}