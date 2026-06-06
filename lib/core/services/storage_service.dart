import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const String _keyOnboarding = "seen_onboarding";

  // Save onboarding as seen
  static Future<void> setOnboardingSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyOnboarding, true);
  }

  // Check onboarding status
  static Future<bool> isOnboardingSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyOnboarding) ?? false;
  }
}