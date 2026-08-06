import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart' hide ActivityType;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:bsafe/features/sos/services/sms_service.dart';

import '../../location/services/location_service.dart';
import 'whatsapp_service.dart';
import '../../reports/services/activity_log_service.dart';
import 'share_log_service.dart';
import 'latest_location.dart';

enum ShareMethod { whatsapp, sms }

class SOSService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LocationService _locationService = LocationService();
  final WhatsAppService _whatsAppService = WhatsAppService();
  final SmsService _smsService = SmsService();
  final ActivityLogService _activityLog = ActivityLogService();
  final ShareLogService _shareLog = ShareLogService();

  Future<List<Map<String, dynamic>>> getContacts() async {
    final userId = FirebaseAuth.instance.currentUser!.uid;
    final collection =
        _firestore.collection('users').doc(userId).collection('contacts');

    try {
      final snapshot = await collection.get().timeout(const Duration(seconds: 6));
      return snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
    } catch (_) {
      try {
        final cached =
            await collection.get(const GetOptions(source: Source.cache));
        return cached.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
      } catch (_) {
        return [];
      }
    }
  }

  bool _looksLikeValidInternationalNumber(String phone) {
    final digitsOnly = phone.replaceAll(RegExp(r'[^\d]'), '');
    return phone.trim().startsWith('+') &&
        digitsOnly.length >= 10 &&
        digitsOnly.length <= 15;
  }

  Future<ShareMethod> _dispatch({
    required ShareMethod method,
    required String phone,
    required String message,
  }) async {
    final effectiveMethod =
        (method == ShareMethod.whatsapp && !_looksLikeValidInternationalNumber(phone))
            ? ShareMethod.sms
            : method;

    switch (effectiveMethod) {
      case ShareMethod.whatsapp:
        await _whatsAppService.sendMessage(phone: phone, message: message);
        break;
      case ShareMethod.sms:
        await _smsService.sendMessage(phone: phone, message: message);
        break;
    }
    return effectiveMethod;
  }

  Future<bool> _isOnline() async {
    final result = await Connectivity().checkConnectivity();
    return result.isNotEmpty && !result.contains(ConnectivityResult.none);
  }

  Future<Position> _getAccuratePosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception(
        'Location services are turned off. Please enable GPS/Location to send an accurate SOS.',
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission denied');
    }

    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      ).timeout(const Duration(seconds: 12));
      await LastLocationCache.save(pos);
      return pos;
    } catch (_) {
      // Fresh fix failed or timed out (common offline, since assisted-GPS
      // relies on network data to get a fix quickly). Fall back in order:
      // 1. The OS's own last-known position.
      // 2. Our own persisted cache of the last successful fix.
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) {
        await LastLocationCache.save(lastKnown);
        return lastKnown;
      }

      final cached = await LastLocationCache.getCachedPosition();
      if (cached != null) return cached;

      rethrow;
    }
  }

  // ── Send SOS to a single contact ──────────────────────────────────────────
  Future<void> sendSOS({
    required String phone,
    required ShareMethod method,
  }) async {
    final position = await _getAccuratePosition();
    final userId = FirebaseAuth.instance.currentUser!.uid;

    final alertRef = _firestore.collection('alerts').doc();
    await alertRef.set({
      'userId': userId,
      'latitude': position.latitude,
      'longitude': position.longitude,
      'accuracy': position.accuracy,
      'timestamp': Timestamp.now(),
      'status': 'active',
    });

    await alertRef.collection('recipients').add({
      'name': 'Contact',
      'phone': phone,
      'method': method.name,
      'opened': false,
      'openedAt': null,
    });

    await _locationService.startSharingLocation();

    await _dispatch(
      method: method,
      phone: phone,
      message: _buildMessage(position),
    );

    await _activityLog.logActivity(
      type: ActivityType.sosAlert,
      latitude: position.latitude,
      longitude: position.longitude,
      metadata: {'method': method.name}, // FIXED: Added metadata
    );
  }

  // ── Send SOS to ALL contacts automatically ───────────────────────────────
  Future<void> sendSOSToAll() async {
    final position = await _getAccuratePosition();
    final userId = FirebaseAuth.instance.currentUser!.uid;
    final online = await _isOnline();
    final method = online ? ShareMethod.whatsapp : ShareMethod.sms;

    final alertRef = _firestore.collection('alerts').doc();
    await alertRef.set({
      'userId': userId,
      'latitude': position.latitude,
      'longitude': position.longitude,
      'accuracy': position.accuracy,
      'timestamp': Timestamp.now(),
      'status': 'active',
      'sendMethod': method.name,
      'hasLocalRecording': true,
    });

    await _locationService.startSharingLocation();

    final allContacts = await getContacts();
    if (allContacts.isEmpty) {
      throw Exception(
        "No emergency contacts found. Please add contacts first.",
      );
    }

    final alertMessage = _buildMessage(position);

    for (final contact in allContacts) {
      final phone = contact['phone']?.toString() ?? '';
      final name = contact['name']?.toString() ?? 'Contact';
      if (phone.isEmpty) continue;

      await alertRef.collection('recipients').add({
        'name': name,
        'phone': phone,
        'method': method.name,
        'opened': false,
        'openedAt': null,
      });

      final usedMethod =
          await _dispatch(method: method, phone: phone, message: alertMessage);

      await _shareLog.logShare(
        name: name,
        phone: phone,
        method: usedMethod.name,
        type: ShareEventType.sosAlert,
      );
    }

    // FIXED: Added metadata parameter
    await _activityLog.logActivity(
      type: ActivityType.sosAlert,
      latitude: position.latitude,
      longitude: position.longitude,
      metadata: {
        'method': 'sendSOSToAll',
        'sendMethod': method.name,
        'contacts_count': allContacts.length,
      },
    );

    // Favorite contacts also get a "live location" style message
    final favoriteContacts =
        allContacts.where((c) => c['favorite'] == true).toList();

    if (favoriteContacts.isNotEmpty) {
      final liveMessage = _buildLiveMessage(position);
      for (final contact in favoriteContacts) {
        final phone = contact['phone']?.toString() ?? '';
        final name = contact['name']?.toString() ?? 'Contact';
        if (phone.isEmpty) continue;

        final usedMethod =
            await _dispatch(method: method, phone: phone, message: liveMessage);

        await _shareLog.logShare(
          name: name,
          phone: phone,
          method: usedMethod.name,
          type: ShareEventType.liveShareToFavorite,
        );
      }

      // FIXED: Added metadata parameter
      await _activityLog.logActivity(
        type: ActivityType.liveShareStarted,
        latitude: position.latitude,
        longitude: position.longitude,
        metadata: {
          'favorites_count': favoriteContacts.length,
          'method': method.name,
        },
      );
    }
  }

  // ── Send SOS via SMS only (No Internet Fallback) ─────────────────────────
  Future<void> sendSOSviaSMS() async {
    try {
      // FIXED: Use getCachedPosition() instead of get()
      final Position? position = await LastLocationCache.getCachedPosition();
      if (position == null) {
        throw Exception('Could not get your location. Please enable GPS.');
      }
      
      final userId = FirebaseAuth.instance.currentUser!.uid;

      final alertRef = _firestore.collection('alerts').doc();
      await alertRef.set({
        'userId': userId,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'timestamp': Timestamp.now(),
        'status': 'active',
        'sendMethod': 'sms_only',
        'hasLocalRecording': true,
      });

      final allContacts = await getContacts();
      if (allContacts.isEmpty) {
        throw Exception("No emergency contacts found. Please add contacts first.");
      }

      final alertMessage = _buildSMSSOSMessage(position);

      int sentCount = 0;
      final failedContacts = <String>[];

      for (final contact in allContacts) {
        final phone = contact['phone']?.toString() ?? '';
        final name = contact['name']?.toString() ?? 'Contact';
        if (phone.isEmpty) continue;

        try {
          await alertRef.collection('recipients').add({
            'name': name,
            'phone': phone,
            'method': 'sms',
            'opened': false,
            'openedAt': null,
          });

          await _smsService.sendMessage(
            phone: phone,
            message: alertMessage,
          );

          await _shareLog.logShare(
            name: name,
            phone: phone,
            method: 'sms',
            type: ShareEventType.sosAlert,
          );

          sentCount++;
        } catch (e) {
          failedContacts.add(name);
          print('Failed to send SMS to $name: $e');
        }
      }

      // FIXED: Added all required parameters
      await _activityLog.logActivity(
        type: ActivityType.sosAlert,
        latitude: position.latitude,
        longitude: position.longitude,
        metadata: {
          'method': 'sms_only',
          'sent_count': sentCount,
          'failed_contacts': failedContacts,
        },
      );

      if (sentCount == 0) {
        throw Exception('Could not send SMS to any contact. Please check your phone numbers.');
      }

      // Also send live location to favorites via SMS
      final favoriteContacts =
          allContacts.where((c) => c['favorite'] == true).toList();

      if (favoriteContacts.isNotEmpty) {
        final liveMessage = _buildSMSSOSMessage(position, isLive: true);
        for (final contact in favoriteContacts) {
          final phone = contact['phone']?.toString() ?? '';
          final name = contact['name']?.toString() ?? 'Contact';
          if (phone.isEmpty) continue;

          try {
            await _smsService.sendMessage(
              phone: phone,
              message: liveMessage,
            );

            await _shareLog.logShare(
              name: name,
              phone: phone,
              method: 'sms',
              type: ShareEventType.liveShareToFavorite,
            );
          } catch (e) {
            print('Failed to send live location SMS to $name: $e');
          }
        }

        // FIXED: Added all required parameters
        await _activityLog.logActivity(
          type: ActivityType.liveShareStarted,
          latitude: position.latitude,
          longitude: position.longitude,
          metadata: {
            'method': 'sms_only',
            'favorites_count': favoriteContacts.length,
          },
        );
      }
    } catch (e) {
      throw Exception('Failed to send SOS via SMS: $e');
    }
  }

  // ── Message builders ───────────────────────────────────────────────────────
  String _buildMessage(Position position) {
    final staleNote = position.accuracy == 0
        ? '\n⚠️ This is the last known location before losing signal — may not be current.\n'
        : '';
    return '''
🚨 EMERGENCY ALERT 🚨

I need help immediately!
Caawin ayaan u baahanahay!
$staleNote
📍 My location:
https://maps.google.com/?q=${position.latitude},${position.longitude}

Sent from BSafe
''';
  }

  String _buildLiveMessage(Position position) {
    final staleNote = position.accuracy == 0
        ? '\n⚠️ This is the last known location before losing signal — may not be current.\n'
        : '';
    return '''
📍 I'm sharing my location with you during an emergency.
$staleNote
View it here:
https://maps.google.com/?q=${position.latitude},${position.longitude}

Sent from BSafe
''';
  }

  String _buildSMSSOSMessage(Position position, {bool isLive = false}) {
    final staleNote = position.accuracy == 0
        ? '\n⚠️ This is the last known location before losing signal — may not be current.\n'
        : '';

    if (isLive) {
      return '''
📍 LIVE LOCATION SHARING (SMS)

I'm sharing my location during an emergency.
$staleNote
View here:
https://maps.google.com/?q=${position.latitude},${position.longitude}

Sent from BSafe
''';
    }

    return '''
🚨 EMERGENCY SOS - NO INTERNET 🚨

I need immediate help! This is an emergency.
$staleNote
📍 My location:
https://maps.google.com/?q=${position.latitude},${position.longitude}

📱 Sent from BSafe

Please contact emergency services immediately.
''';
  }

  // ── Stop SOS session ──────────────────────────────────────────────────────
  Future<void> stopSOS() async {
    try {
      await _locationService.stopSharingLocation();
      // FIXED: Use sosAlert with status metadata instead of sosEnded
      await _activityLog.logActivity(
        type: ActivityType.sosAlert,
        latitude: 0.0,
        longitude: 0.0,
        metadata: {'status': 'ended', 'method': 'manual_stop'},
      );
    } catch (e) {
      print('Failed to stop SOS: $e');
    }
  }
}