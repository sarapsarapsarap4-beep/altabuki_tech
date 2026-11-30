import 'dart:convert';
import 'package:http/http.dart' as http;
import 'session.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class Api {
  // Set your server URL at build time:
  // flutter build apk --release --dart-define=API_BASE_URL=https://your-domain.example
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:5000',
  );

  static Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (Session.token != null) 'Authorization': 'Bearer ${Session.token}',
  };

  static Future<Map<String, dynamic>> get(String path) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl$path'), headers: _headers)
          .timeout(const Duration(seconds: 20));
      return _decode(response);
    } catch (_) {
      throw ApiException('تعذر الاتصال بالخادم. تحقق من الإنترنت وإعداد عنوان الخادم.');
    }
  }

  static Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl$path'),
        headers: _headers,
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 20));
      return _decode(response);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('تعذر الاتصال بالخادم. حاول مرة أخرى.');
    }
  }

  static Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> data = {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {}
    if (response.statusCode >= 200 && response.statusCode < 300) return data;
    throw ApiException(data['message']?.toString() ?? 'تعذر تنفيذ الطلب.');
  }
}
