import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

// Envoie des messages via le bot WhatsApp Baileys (Railway).
// Admin doit configurer app_config/whatsapp :
//   { "botUrl": "https://web-production-xxxx.up.railway.app", "apiKey": "..." }
class WhatsAppService {
  static String? _botUrl;
  static String? _apiKey;
  static bool _loaded = false;

  static Future<void> _load() async {
    if (_loaded) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('whatsapp')
          .get();
      if (doc.exists) {
        _botUrl = doc.data()?['botUrl'] as String?;
        _apiKey = doc.data()?['apiKey'] as String?;
        // Fallback: anciens champs UltraMsg ignorés
      }
      _loaded = true;
    } catch (_) {}
  }

  static bool get isConfigured =>
      _botUrl != null &&
      _botUrl!.isNotEmpty &&
      _apiKey != null &&
      _apiKey!.isNotEmpty;

  static void reset() {
    _loaded = false;
    _botUrl = null;
    _apiKey = null;
  }

  /// Envoie un message WhatsApp via le bot Railway.
  /// Fail silencieux si non configuré ou erreur réseau.
  static Future<void> send(String phone, String message) async {
    await _load();
    if (!isConfigured) {
      print('[WhatsApp] Bot non configuré — message non envoyé');
      return;
    }

    final p = _normalizePhone(phone);
    if (p.isEmpty) return;

    try {
      final url = Uri.parse('${_botUrl!.trimRight()}/send');
      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'x-api-key': _apiKey!,
            },
            body: jsonEncode({'phone': p, 'message': message}),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        print('[WhatsApp] Erreur /send ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      print('[WhatsApp] Erreur envoi: $e');
    }
  }

  static String _normalizePhone(String raw) {
    var p = raw.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (p.isEmpty) return '';
    if (!p.startsWith('+')) p = '+$p';
    return p;
  }
}
