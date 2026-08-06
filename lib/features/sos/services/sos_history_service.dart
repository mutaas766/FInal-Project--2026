import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/sos_alerts.dart';

class SOSHistoryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Waits for Firebase Auth to confirm a signed-in user rather than
  /// force-unwrapping `currentUser` immediately. On a cold app start,
  /// `currentUser` can briefly be null while Firebase Auth restores the
  /// saved session — force-unwrapping at that exact moment throws, which
  /// is very likely why history appeared to "disappear" after reopening
  /// the app. Waiting here (with a short timeout) avoids that race.
  Future<String> _getConfirmedUserId() async {
    final current = FirebaseAuth.instance.currentUser;
    if (current != null) return current.uid;

    try {
      final user = await FirebaseAuth.instance
          .authStateChanges()
          .firstWhere((u) => u != null)
          .timeout(const Duration(seconds: 5));
      return user!.uid;
    } catch (_) {
      throw Exception(
        'Not signed in yet — please try again in a moment.',
      );
    }
  }

  Future<List<SOSAlert>> getAlerts() async {
    final userId = await _getConfirmedUserId();

    final alertsSnapshot = await _firestore
        .collection('alerts')
        .where('userId', isEqualTo: userId)
        .orderBy('timestamp', descending: true)
        .get();

    final List<SOSAlert> alerts = [];

    for (final doc in alertsSnapshot.docs) {
      try {
        final recipientsSnapshot = await doc.reference.collection('recipients').get();
        final recipients = recipientsSnapshot.docs.map((r) => SOSRecipient.fromDoc(r)).toList();
        alerts.add(SOSAlert.fromDoc(doc, recipients));
      } catch (_) {
        // Skip this one alert if its recipients can't be read, rather
        // than failing the entire history list because of one bad entry.
        alerts.add(SOSAlert.fromDoc(doc, const []));
      }
    }

    return alerts;
  }
}