import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' as http_parser;

class CloudinaryImageService {
  final String cloudName;
  final String unsignedUploadPreset;

  CloudinaryImageService({
    required this.cloudName,
    required this.unsignedUploadPreset,
  });

  Uri get _uploadUri =>
      Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');

  Future<(String imageUrl, String publicId)> uploadFile({
    required File file,
    required String folder,
  }) async {
    final req = http.MultipartRequest('POST', _uploadUri)
      ..fields['upload_preset'] = unsignedUploadPreset
      ..fields['folder'] = folder
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    final streamed = await req.send();
    final resp = await http.Response.fromStream(streamed);

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception(
        'Cloudinary upload failed ${resp.statusCode}: ${resp.body}',
      );
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final url = (data['secure_url'] ?? '') as String;
    final publicId = (data['public_id'] ?? '') as String;

    if (url.isEmpty || publicId.isEmpty) {
      throw Exception('Cloudinary response missing secure_url/public_id');
    }

    return (url, publicId);
  }

  Future<(String imageUrl, String publicId)> uploadJpegBytes({
    required Uint8List bytes,
    required String folder,
    String filename = 'ai.jpg',
  }) async {
    final req = http.MultipartRequest('POST', _uploadUri)
      ..fields['upload_preset'] = unsignedUploadPreset
      ..fields['folder'] = folder
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
          contentType: http_parser.MediaType('image', 'jpeg'),
        ),
      );

    final streamed = await req.send();
    final resp = await http.Response.fromStream(streamed);

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception(
        'Cloudinary upload failed ${resp.statusCode}: ${resp.body}',
      );
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final url = (data['secure_url'] ?? '') as String;
    final publicId = (data['public_id'] ?? '') as String;

    if (url.isEmpty || publicId.isEmpty) {
      throw Exception('Cloudinary response missing secure_url/public_id');
    }

    return (url, publicId);
  }
}
