import 'dart:convert';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../errors/app_exception.dart';

class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };

    if (authenticated) {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) {
        throw const AppException('You must be signed in to continue.');
      }
      headers['Authorization'] = 'Bearer $token';
    }

    final http.Response response;
    try {
      response = await _client.post(
        uri,
        headers: headers,
        body: jsonEncode(body ?? const {}),
      ).timeout(const Duration(seconds: 45));
    } on TimeoutException {
      throw const AppException('The server took too long to respond. Check the connection and try again.');
    }

    Map<String, dynamic> decoded = const {};
    if (response.body.isNotEmpty) {
      try {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      } on FormatException {
        throw AppException('The server returned an unexpected response (HTTP ${response.statusCode}).');
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final msg = decoded['error']?.toString() ??
          'Request failed (${response.statusCode}).';
      throw AppException(msg);
    }

    return decoded;
  }
}
