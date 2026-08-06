import 'package:cloud_firestore/cloud_firestore.dart';

class SOSRecipient {
  final String id;
  final String name;
  final String phone;
  final String method; // 'whatsapp' | 'sms'
  final bool opened;
  final DateTime? openedAt;

  const SOSRecipient({
    required this.id,
    required this.name,
    required this.phone,
    required this.method,
    required this.opened,
    this.openedAt,
  });

  factory SOSRecipient.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return SOSRecipient(
      id: doc.id,
      name: data['name'] ?? 'Unknown',
      phone: data['phone'] ?? '',
      method: data['method'] ?? 'sms',
      opened: data['opened'] ?? false,
      openedAt: (data['openedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class SOSAlert {
  final String id;
  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final String status;
  final List<SOSRecipient> recipients;

  const SOSAlert({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    required this.status,
    required this.recipients,
  });

  factory SOSAlert.fromDoc(
    DocumentSnapshot doc,
    List<SOSRecipient> recipients,
  ) {
    final data = doc.data() as Map<String, dynamic>;
    return SOSAlert(
      id: doc.id,
      latitude: (data['latitude'] as num).toDouble(),
      longitude: (data['longitude'] as num).toDouble(),
      timestamp: (data['timestamp'] as Timestamp).toDate(),
      status: data['status'] ?? 'active',
      recipients: recipients,
    );
  }

  int get openedCount => recipients.where((r) => r.opened).length;
}
