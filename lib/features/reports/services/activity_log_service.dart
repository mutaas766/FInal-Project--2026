import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

enum ActivityType {
  sosAlert,
  liveShareStarted,
  liveShareStopped,
}

extension ActivityTypeLabel on ActivityType {
  String get label {
    switch (this) {
      case ActivityType.sosAlert:
        return 'SOS Alert Sent';
      case ActivityType.liveShareStarted:
        return 'Live Location Sharing Started';
      case ActivityType.liveShareStopped:
        return 'Live Location Sharing Stopped';
    }
  }
}

/// A single automatically-recorded safety activity — exact time, date,
/// and coordinates of an emergency alert or location-sharing event.
class ActivityLogEntry {
  final String id;
  final ActivityType type;
  final DateTime timestamp;
  final double latitude;
  final double longitude;

  ActivityLogEntry({
    required this.id,
    required this.type,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
  });

  factory ActivityLogEntry.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ActivityLogEntry(
      id: doc.id,
      type: ActivityType.values.firstWhere(
        (t) => t.name == data['type'],
        orElse: () => ActivityType.sosAlert,
      ),
      timestamp: (data['timestamp'] as Timestamp).toDate(),
      latitude: (data['latitude'] as num).toDouble(),
      longitude: (data['longitude'] as num).toDouble(),
    );
  }
}

/// Automatically logs every emergency/safety-related event — SOS alerts,
/// live-sharing start/stop — with the exact date, time, and coordinates
/// at the moment it happened. Stored per-user under
/// users/{uid}/activity_logs, so existing Firestore rules already cover
/// access control (owner-only read/write).
class ActivityLogService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference get _logs {
    final userId = FirebaseAuth.instance.currentUser!.uid;
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('activity_logs');
  }

  Future<void> logActivity({
    required ActivityType type,
    required double latitude,
    required double longitude, required Map<String, Object> metadata,
  }) async {
    try {
      await _logs.add({
        'type': type.name,
        'timestamp': Timestamp.now(),
        'latitude': latitude,
        'longitude': longitude,
      });
    } catch (_) {
      // Logging failure should never block the actual safety action
      // (sending the SOS matters more than recording that it happened).
    }
  }

  Future<List<ActivityLogEntry>> getMyActivityLogs({int limit = 200}) async {
    final snapshot = await _logs
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .get();
    return snapshot.docs.map((doc) => ActivityLogEntry.fromDoc(doc)).toList();
  }

  Future<void> deleteEntry(String id) async {
    await _logs.doc(id).delete();
  }

  Future<void> clearAll() async {
    final snapshot = await _logs.get();
    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}