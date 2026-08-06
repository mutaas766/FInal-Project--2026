import 'package:url_launcher/url_launcher.dart';

class SmsService {
  Future<void> sendMessage({
    required String phone,
    required String message,
  }) async {
    final uri = Uri(
      scheme: 'sms',
      path: phone,
      queryParameters: {'body': message},
    );

    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw Exception('Could not open SMS app for $phone');
    }
  }
}