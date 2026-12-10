import 'dart:convert';
import 'package:http/http.dart' as http;

class RecommendationService {
  static const endpoint = String.fromEnvironment('AI_ENDPOINT');
  Future<String> recommend({required String hairType, required String faceShape, required String preferences}) async {
    if (endpoint.isEmpty) throw StateError('Yapay zekâ servisi ayarlı değil. README içindeki AI_ENDPOINT adımını uygulayın.');
    final response = await http.post(Uri.parse(endpoint), headers: {'Content-Type': 'application/json'}, body: jsonEncode({'hairType': hairType, 'faceShape': faceShape, 'preferences': preferences, 'language': 'tr', 'task': 'Berber saç ve sakal modeli önerisi ver. En fazla 3 öneri, kısa açıklama.'})).timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) throw StateError('Öneri servisi yanıt vermedi (${response.statusCode}).');
    final body = jsonDecode(response.body);
    if (body is Map && body['recommendation'] is String) return body['recommendation'] as String;
    throw const FormatException('Öneri servisi {"recommendation":"..."} biçiminde yanıt vermeli.');
  }
}
