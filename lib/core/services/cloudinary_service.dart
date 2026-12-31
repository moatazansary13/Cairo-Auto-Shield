import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../errors/app_exception.dart';
import 'api_client.dart';

class CloudinaryService {
  CloudinaryService(this._apiClient);

  final ApiClient _apiClient;

  Future<String> uploadImage(XFile file, {String folder = 'car_insurance'}) async {
    final sign = await _apiClient.post(
      '/api/cloudinary-sign',
      body: {'folder': folder},
    );

    final cloudName = sign['cloudName']?.toString() ?? '';
    final apiKey = sign['apiKey']?.toString() ?? '';
    final timestamp = sign['timestamp']?.toString() ?? '';
    final signature = sign['signature']?.toString() ?? '';
    final signedFolder = sign['folder']?.toString() ?? folder;

    if (cloudName.isEmpty || apiKey.isEmpty || signature.isEmpty) {
      throw const AppException('Invalid upload signature from server.');
    }

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );
    final request = http.MultipartRequest('POST', uri)
      ..fields['api_key'] = apiKey
      ..fields['timestamp'] = timestamp
      ..fields['signature'] = signature
      ..fields['folder'] = signedFolder
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    final streamed = await request.send();
    final responseBody = await streamed.stream.bytesToString();
    final json = jsonDecode(responseBody) as Map<String, dynamic>;

    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      final errMsg =
          (json['error'] as Map<String, dynamic>?)?['message']?.toString() ??
              'Photo upload failed.';
      throw AppException(errMsg);
    }

    final url = json['secure_url']?.toString();
    if (url == null || url.isEmpty) {
      throw const AppException('Cloudinary did not return a photo URL.');
    }
    return url;
  }
}
