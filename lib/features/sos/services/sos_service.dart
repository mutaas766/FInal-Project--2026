import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';

import '../../location/services/location_service.dart';
import 'whatsapp_service.dart';

class SOSService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LocationService _locationService = LocationService();
  final WhatsAppService _whatsAppService = WhatsAppService();

  Future<List<Map<String, dynamic>>> getContacts() async {
    final userId = FirebaseAuth.instance.currentUser!.uid;

    final snapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('contacts')
        .get();

    return snapshot.docs.map((doc) => doc.data()).toList();
  }

  // ── Send SOS to a single contact (kept for backward compat) ──────────────
  Future<void> sendSOS({required String phone}) async {
    LocationPermission permission = await Geolocator.requestPermission();

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception("Location permission denied");
    }

    Position position = await Geolocator.getCurrentPosition();
    final userId = FirebaseAuth.instance.currentUser!.uid;

    await _firestore.collection('alerts').add({
      'userId': userId,
      'latitude': position.latitude,
      'longitude': position.longitude,
      'timestamp': Timestamp.now(),
      'status': 'active',
    });

    await _locationService.startSharingLocation();

    await _whatsAppService.sendMessage(
      phone: phone,
      message: _buildMessage(position),
    );
  }

  // ── Send SOS to ALL contacts at once ─────────────────────────────────────
  Future<void> sendSOSToAll() async {
    // 1. Check permission
    LocationPermission permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception("Location permission denied");
    }

    // 2. Get position
    Position position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    // 3. Save alert to Firestore
    final userId = FirebaseAuth.instance.currentUser!.uid;
    await _firestore.collection('alerts').add({
      'userId': userId,
      'latitude': position.latitude,
      'longitude': position.longitude,
      'timestamp': Timestamp.now(),
      'status': 'active',
    });

    // 4. Start live location sharing
    await _locationService.startSharingLocation();

    // 5. Get all contacts
    final contacts = await getContacts();

    if (contacts.isEmpty) {
      throw Exception("No emergency contacts found. Please add contacts first.");
    }

    // 6. Send WhatsApp message to every contact
    for (final contact in contacts) {
      final phone = contact['phone']?.toString() ?? '';
      if (phone.isEmpty) continue;

      await _whatsAppService.sendMessage(
        phone: phone,
        message: _buildMessage(position),
      );
    }
  }

  // ── Message builder ───────────────────────────────────────────────────────
  String _buildMessage(Position position) {
    return '''
🚨 EMERGENCY ALERT 🚨

I need help immediately!
Caawin ayaan u baahanahay!

📍 My live location:
https://maps.google.com/?q=${position.latitude},${position.longitude}

⚡ Live tracking has been activated.
You can follow my movement in real time.

Sent from BSafe
''';
  }
}