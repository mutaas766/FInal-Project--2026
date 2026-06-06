import 'package:url_launcher/url_launcher.dart';

class WhatsAppService {
  Future<void> sendMessage({
    required String phone,
    required String message,
  }) async {
    final url =
        'https://wa.me/$phone?text=${Uri.encodeComponent(message)}';

    final uri = Uri.parse(url);

    if (await canLaunchUrl(uri)) {
      await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } else {
      throw Exception("Could not open WhatsApp");
    }
  }
}