import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';

/// Persists the last successfully obtained GPS position, so that if a
/// fresh location fix fails or times out (common when offline — GPS
/// works without internet, but Android's "assisted GPS" that speeds up
/// fixes relies on network data, so cold fixes can be much slower
/// without it), the app can immediately fall back to a recent real
/// position instead of failing entirely or hanging.
class LastLocationCache {
  static const _latKey = 'last_known_lat';
  static const _lngKey = 'last_known_lng';
  static const _timeKey = 'last_known_time';

  static Future<void> save(Position position) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_latKey, position.latitude);
    await prefs.setDouble(_lngKey, position.longitude);
    await prefs.setInt(_timeKey, DateTime.now().millisecondsSinceEpoch);
  }

  /// Returns a Position built from the cached values, or null if nothing
  /// has ever been cached. The returned Position's accuracy/speed/etc.
  /// fields are zeroed out since we only ever stored lat/lng/time —
  /// callers should treat this as "approximate, possibly stale" and
  /// ideally show the cached timestamp to the user/recipient.
  static Future<Position?> getCachedPosition() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_latKey);
    final lng = prefs.getDouble(_lngKey);
    final timeMillis = prefs.getInt(_timeKey);
    if (lat == null || lng == null) return null;

    final timestamp = timeMillis != null
        ? DateTime.fromMillisecondsSinceEpoch(timeMillis)
        : DateTime.now();

    return Position(
      latitude: lat,
      longitude: lng,
      timestamp: timestamp,
      accuracy: 0,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }

  /// How old the cached position is, or null if none is cached.
  static Future<Duration?> getCacheAge() async {
    final prefs = await SharedPreferences.getInstance();
    final timeMillis = prefs.getInt(_timeKey);
    if (timeMillis == null) return null;
    return DateTime.now()
        .difference(DateTime.fromMillisecondsSinceEpoch(timeMillis));
  }
}