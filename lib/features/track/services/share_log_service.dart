import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

enum ShareEventType { 
  sosAlert, 
  liveShareToFavorite,
  liveShareStarted, // Added this
}

extension ShareEventTypeLabel on ShareEventType {
  String get label {
    switch (this) {
      case ShareEventType.sosAlert:
        return 'Emergency Alert';
      case ShareEventType.liveShareToFavorite:
        return 'Live Location (Favorite)';
      case ShareEventType.liveShareStarted: // Added this case
        return 'Live Location Started';
    }
  }
}

class ShareLogEntry {
  final String id;
  final String name;
  final String phone;
  final String method; // 'whatsapp' or 'sms'
  final ShareEventType type;
  final DateTime timestamp;

  ShareLogEntry({
    required this.id,
    required this.name,
    required this.phone,
    required this.method,
    required this.type,
    required this.timestamp,
  });

  factory ShareLogEntry.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ShareLogEntry(
      id: doc.id,
      name: data['name']?.toString() ?? 'Contact',
      phone: data['phone']?.toString() ?? '',
      method: data['method']?.toString() ?? '',
      type: ShareEventType.values.firstWhere(
        (t) => t.name == data['type'],
        orElse: () => ShareEventType.sosAlert,
      ),
      timestamp: (data['timestamp'] as Timestamp).toDate(),
    );
  }
}

/// Records who your location was shared with — every contact a location
/// message was sent to during an SOS, whether the broad alert (all
/// contacts) or the live-tracking-style message (favorites only).
class ShareLogService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference get _log {
    final userId = FirebaseAuth.instance.currentUser!.uid;
    return _firestore.collection('users').doc(userId).collection('share_log');
  }

  Future<void> logShare({
    required String name,
    required String phone,
    required String method,
    required ShareEventType type,
  }) async {
    try {
      await _log.add({
        'name': name,
        'phone': phone,
        'method': method,
        'type': type.name,
        'timestamp': Timestamp.now(),
      });
    } catch (_) {
      // Never let logging failure block the actual message send.
    }
  }

  Future<List<ShareLogEntry>> getShareLog({int limit = 200}) async {
    final snapshot =
        await _log.orderBy('timestamp', descending: true).limit(limit).get();
    return snapshot.docs.map((doc) => ShareLogEntry.fromDoc(doc)).toList();
  }
}