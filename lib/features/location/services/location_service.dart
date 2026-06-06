import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';

class LocationService {
  StreamSubscription<Position>? _positionStream;

  Future<void> startSharingLocation() async {

    LocationPermission permission =
        await Geolocator.requestPermission();

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    final uid =
        FirebaseAuth.instance.currentUser!.uid;

    _positionStream =
        Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen((Position position) async {

      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('tracking')
          .doc('live_location')
          .set({
        'latitude': position.latitude,
        'longitude': position.longitude,
        'lastUpdated': Timestamp.now(),
      }, SetOptions(merge: true));
    });
  }

  void stopSharingLocation() {
    _positionStream?.cancel();
  }
}