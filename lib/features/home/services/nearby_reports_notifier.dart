import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../reports/services/safety_report_service.dart';

/// Checks for new community safety reports near the user's current
/// location and shows a local notification if any have appeared since
/// the last check. This is what the "Notifications" setting actually
/// controls — no backend push server involved, just a check run when
/// the app is opened.
class NearbyReportsNotifier {
  static const _lastCheckedKey = 'nearby_reports_last_checked';
  final SafetyReportService _reportService = SafetyReportService();
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings();
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );
    await _notifications.initialize(settings: settings);
  }

  Future<void> checkForNewNearbyReports() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastCheckedMillis = prefs.getInt(_lastCheckedKey);
      final lastChecked = lastCheckedMillis != null
          ? DateTime.fromMillisecondsSinceEpoch(lastCheckedMillis)
          : DateTime.now().subtract(const Duration(days: 1));

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
      ).timeout(const Duration(seconds: 8));

      final center = LatLng(position.latitude, position.longitude);
      final reports = await _reportService.getNearbyReports(
        center: center,
        radiusKm: 10,
      );

      final newReports = reports
          .where((r) => r.createdAt.isAfter(lastChecked))
          .toList();

      if (newReports.isNotEmpty) {
        await _showNotification(newReports.length);
      }

      await prefs.setInt(
        _lastCheckedKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {
      // Best-effort — never let a notification check crash app startup.
    }
  }

Future<void> _showNotification(int count) async {
  const androidDetails = AndroidNotificationDetails(
    'nearby_reports',
    'Nearby Safety Reports',
    channelDescription:
        'Notifies you when new community safety reports appear near you',
    importance: Importance.high,
    priority: Priority.high,
  );
  const iOSDetails = DarwinNotificationDetails();
  const details = NotificationDetails(
    android: androidDetails,
    iOS: iOSDetails,
  );

  await _notifications.show(
    id: 1001,
    title: 'New Safety Report Nearby',
    body: count == 1
        ? 'Someone reported a safety concern near you.'
        : '$count new safety reports were added near you.'
   
  );
}
}

