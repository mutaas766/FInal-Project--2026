import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum ReportCategory {
  harassment,
  theft,
  poorLighting,
  suspiciousActivity,
  accident,
  other,
}

enum ReportSeverity { low, medium, high }

extension ReportCategoryLabel on ReportCategory {
  String get label {
    switch (this) {
      case ReportCategory.harassment:
        return 'Harassment';
      case ReportCategory.theft:
        return 'Theft';
      case ReportCategory.poorLighting:
        return 'Poor Lighting';
      case ReportCategory.suspiciousActivity:
        return 'Suspicious Activity';
      case ReportCategory.accident:
        return 'Accident';
      case ReportCategory.other:
        return 'Other';
    }
  }
}

extension ReportSeverityLabel on ReportSeverity {
  String get label {
    switch (this) {
      case ReportSeverity.low:
        return 'Low';
      case ReportSeverity.medium:
        return 'Medium';
      case ReportSeverity.high:
        return 'High';
    }
  }
}

/// A single community safety report.
class SafetyReport {
  final String id;
  final ReportCategory category;
  final ReportSeverity severity;
  final String description;
  final LatLng location;
  final DateTime createdAt;
  final bool isMine;

  SafetyReport({
    required this.id,
    required this.category,
    required this.severity,
    required this.description,
    required this.location,
    required this.createdAt,
    required this.isMine,
  });

  factory SafetyReport.fromDoc(DocumentSnapshot doc, String? currentUserId) {
    final data = doc.data() as Map<String, dynamic>;
    return SafetyReport(
      id: doc.id,
      category: ReportCategory.values.firstWhere(
        (c) => c.name == data['category'],
        orElse: () => ReportCategory.other,
      ),
      severity: ReportSeverity.values.firstWhere(
        (s) => s.name == data['severity'],
        orElse: () => ReportSeverity.medium,
      ),
      description: data['description']?.toString() ?? '',
      location: LatLng(
        (data['latitude'] as num).toDouble(),
        (data['longitude'] as num).toDouble(),
      ),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      isMine: currentUserId != null && data['reporterId'] == currentUserId,
    );
  }
}

class SafetyReportService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference get _reports => _firestore.collection('reports');

  /// Creates a new community report. Stored with the reporter's UID
  /// internally (so they can manage/delete their own reports and so we
  /// have basic spam protection), but the UI never displays who submitted
  /// a given report to other users.
  Future<void> createReport({
    required ReportCategory category,
    required ReportSeverity severity,
    required String description,
    required double latitude,
    required double longitude,
  }) async {
    final userId = FirebaseAuth.instance.currentUser!.uid;
    await _reports.add({
      'category': category.name,
      'severity': severity.name,
      'description': description.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'reporterId': userId,
      'createdAt': Timestamp.now(),
    });
  }

  /// Fetches recent reports (last [limit], newest first) and returns only
  /// those within [radiusKm] of [center]. Distance filtering happens on
  /// the client since Firestore doesn't support native radius queries
  /// without a separate geohashing setup — fine at the scale of a single
  /// city like Hargeisa.
  Future<List<SafetyReport>> getNearbyReports({
    required LatLng center,
    double radiusKm = 15,
    int limit = 300,
  }) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    final snapshot = await _reports
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();

    final reports = snapshot.docs
        .map((doc) => SafetyReport.fromDoc(doc, currentUserId))
        .where((r) {
      final distanceMeters = Geolocator.distanceBetween(
        center.latitude,
        center.longitude,
        r.location.latitude,
        r.location.longitude,
      );
      return distanceMeters <= radiusKm * 1000;
    }).toList();

    return reports;
  }

  /// Reports submitted by the current user.
  Future<List<SafetyReport>> getMyReports() async {
    final userId = FirebaseAuth.instance.currentUser!.uid;
    final snapshot = await _reports
        .where('reporterId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs.map((doc) => SafetyReport.fromDoc(doc, userId)).toList();
  }

  /// Deletes a report — security rules only allow this if the current
  /// user is the original reporter.
  Future<void> deleteReport(String reportId) async {
    await _reports.doc(reportId).delete();
  }
}