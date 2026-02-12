import 'dart:typed_data';
import 'package:http/http.dart' as http;

class HfImageGenService {
  final String token;

  HfImageGenService({required this.token});

  static const String _endpoint =
      'https://router.huggingface.co/hf-inference/models/stabilityai/stable-diffusion-xl-base-1.0';

  Future<Uint8List> textToImage({
    required String prompt,
    int timeoutSeconds = 120,
  }) async {
    final resp = await http
        .post(
          Uri.parse(_endpoint),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body:
              '''
{
  "inputs": "$prompt",
  "options": { "wait_for_model": true }
}
''',
        )
        .timeout(Duration(seconds: timeoutSeconds));

    // HF returns raw image bytes on success
    if (resp.statusCode == 200) {
      return resp.bodyBytes;
    }

    throw Exception('HF error ${resp.statusCode}: ${resp.body}');
  }
}
