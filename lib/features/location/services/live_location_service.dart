import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Handles real, persisted live-location sharing sessions.
///
/// Each session lives at `live_sessions/{sessionId}` where sessionId is a
/// random Firestore-generated document ID (long + unguessable, similar in
/// spirit to how Google Maps / Find My Friends share links work — security
/// through an unguessable token rather than requiring the viewer to have
/// an account).
///
/// Document shape:
///   userId: string
///   active: bool
///   latitude, longitude: double
///   startedAt: Timestamp
///   lastUpdate: Timestamp
class LiveLocationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference get _sessions => _firestore.collection('live_sessions');

  /// Starts a new sharing session and returns its ID (used to build the
  /// shareable link).
  Future<String> startSession({
    required double latitude,
    required double longitude,
  }) async {
    final userId = FirebaseAuth.instance.currentUser!.uid;
    final docRef = _sessions.doc(); // auto-generated random ID

    await docRef.set({
      'userId': userId,
      'active': true,
      'latitude': latitude,
      'longitude': longitude,
      'startedAt': Timestamp.now(),
      'lastUpdate': Timestamp.now(),
    });

    return docRef.id;
  }

  /// Pushes a new position to an active session.
  Future<void> updateLocation({
    required String sessionId,
    required double latitude,
    required double longitude,
  }) async {
    await _sessions.doc(sessionId).update({
      'latitude': latitude,
      'longitude': longitude,
      'lastUpdate': Timestamp.now(),
    });
  }

  /// Marks a session as no longer active (viewers will see "sharing
  /// stopped" instead of a stale last-known point).
  Future<void> stopSession(String sessionId) async {
    await _sessions.doc(sessionId).update({'active': false});
  }
}