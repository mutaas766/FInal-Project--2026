import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../data/hargeisa_safe_zones.dart';
import '../models/safe_zone_model.dart';

class SafeZoneService {
  /// Get all safe zones
  List<SafeZone> getAllSafeZones() => hargeisaSafeZones;

  /// Get safe zones sorted by distance from current location
  List<SafeZone> getSortedByDistance(LatLng current) {
    final zones = List<SafeZone>.from(hargeisaSafeZones);
    zones.sort((a, b) {
      final da = Geolocator.distanceBetween(
        current.latitude,
        current.longitude,
        a.location.latitude,
        a.location.longitude,
      );
      final db = Geolocator.distanceBetween(
        current.latitude,
        current.longitude,
        b.location.latitude,
        b.location.longitude,
      );
      return da.compareTo(db);
    });
    return zones;
  }

  /// Calculate distance between current location and a safe zone
  double distanceTo(LatLng current, SafeZone zone) {
    return Geolocator.distanceBetween(
      current.latitude,
      current.longitude,
      zone.location.latitude,
      zone.location.longitude,
    );
  }

  /// Get the nearest safe zone to the current location
  SafeZone? getNearestZone(LatLng current) {
    if (hargeisaSafeZones.isEmpty) return null;
    return getSortedByDistance(current).first;
  }

  /// Get safe zones within a certain radius (in kilometers)
  List<SafeZone> getZonesWithinRadius(LatLng current, double radiusKm) {
    return hargeisaSafeZones.where((zone) {
      final distance = distanceTo(current, zone);
      return distance <= radiusKm * 1000; // Convert km to meters
    }).toList();
  }

  /// Get safe zones by type
  List<SafeZone> getZonesByType(SafeZoneType type) {
    return hargeisaSafeZones.where((zone) => zone.type == type).toList();
  }

  /// Fetches a walking/driving route from [from] to [to] using OSRM's
  /// free public routing server. Returns a list of LatLng points to draw
  /// as a polyline. Throws on failure.
  Future<List<LatLng>> getRoute(LatLng from, LatLng to) async {
    try {
      final url = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${from.longitude},${from.latitude};${to.longitude},${to.latitude}'
        '?overview=full&geometries=geojson&steps=false',
      );

      final response = await http.get(url);
      
      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}');
      }

      final data = json.decode(response.body);
      
      if (data['code'] != 'Ok') {
        throw Exception('Route not found: ${data['code']}');
      }
      
      if (data['routes'] == null || (data['routes'] as List).isEmpty) {
        throw Exception('No route found between these locations');
      }

      final coords = data['routes'][0]['geometry']['coordinates'] as List;
      
      if (coords.isEmpty) {
        throw Exception('Empty route coordinates');
      }

      return coords
          .map((c) => LatLng(
                (c[1] as num).toDouble(),
                (c[0] as num).toDouble(),
              ))
          .toList();
    } catch (e) {
      // Fallback to a straight line route if OSRM fails
      return _getFallbackRoute(from, to);
    }
  }

  /// Fallback route in case OSRM fails (straight line with waypoints)
  List<LatLng> _getFallbackRoute(LatLng from, LatLng to) {
    final points = <LatLng>[];
    const steps = 10;
    
    for (int i = 0; i <= steps; i++) {
      final fraction = i / steps;
      final lat = from.latitude + (to.latitude - from.latitude) * fraction;
      final lng = from.longitude + (to.longitude - from.longitude) * fraction;
      points.add(LatLng(lat, lng));
    }
    
    return points;
  }

  /// Get estimated travel time and distance (in meters) between two points
  Future<Map<String, dynamic>> getRouteInfo(LatLng from, LatLng to) async {
    try {
      final url = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${from.longitude},${from.latitude};${to.longitude},${to.latitude}'
        '?overview=false',
      );

      final response = await http.get(url);
      
      if (response.statusCode != 200) {
        throw Exception('Could not fetch route info');
      }

      final data = json.decode(response.body);
      
      if (data['routes'] == null || (data['routes'] as List).isEmpty) {
        throw Exception('No route found');
      }

      final route = data['routes'][0];
      final duration = route['duration'] as double; // in seconds
      final distance = route['distance'] as double; // in meters

      return {
        'duration': Duration(seconds: duration.toInt()),
        'distance': distance,
        'durationText': _formatDuration(duration.toInt()),
        'distanceText': _formatDistance(distance),
      };
    } catch (e) {
      // Fallback calculation
      final distance = Geolocator.distanceBetween(
        from.latitude,
        from.longitude,
        to.latitude,
        to.longitude,
      );
      // Assuming average speed of 50 km/h
      final duration = Duration(seconds: (distance / 13.89).toInt()); // 50 km/h = 13.89 m/s
      
      return {
        'duration': duration,
        'distance': distance,
        'durationText': _formatDuration(duration.inSeconds),
        'distanceText': _formatDistance(distance),
      };
    }
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) {
      return '$hours h ${minutes} min';
    }
    return '$minutes min';
  }

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  /// Search safe zones by name
  List<SafeZone> searchZones(String query) {
    if (query.isEmpty) return hargeisaSafeZones;
    
    final lowerQuery = query.toLowerCase();
    return hargeisaSafeZones.where((zone) {
      return zone.name.toLowerCase().contains(lowerQuery) ||
          (zone.address?.toLowerCase().contains(lowerQuery) ?? false);
    }).toList();
  }

  /// Get a safe zone by ID
  SafeZone? getZoneById(String id) {
    try {
      return hargeisaSafeZones.firstWhere((zone) => zone.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Get statistics about safe zones
  Map<SafeZoneType, int> getZoneStatistics() {
    final stats = <SafeZoneType, int>{};
    for (final type in SafeZoneType.values) {
      stats[type] = hargeisaSafeZones.where((zone) => zone.type == type).length;
    }
    return stats;
  }
}