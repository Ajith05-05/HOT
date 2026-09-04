import 'package:http/http.dart' as http;
import 'dart:convert';

/// Helper class to log HTTP requests and responses
class HttpLogger {
  static Future<http.Response> logRequest(
    String method,
    Uri uri,
    Map<String, String>? headers,
    Object? body,
    Future<http.Response> Function() request,
  ) async {
    // Log request
    print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    print('🌐 HTTP $method Request');
    print('📍 URL: $uri');
    if (headers != null && headers.isNotEmpty) {
      print('📋 Headers: ${jsonEncode(headers)}');
    }
    if (body != null) {
      print('📦 Body: ${body is String ? body : jsonEncode(body)}');
    }
    print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

    final stopwatch = Stopwatch()..start();
    final response = await request();
    stopwatch.stop();

    // Log response
    print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    print('✅ HTTP Response (${stopwatch.elapsedMilliseconds}ms)');
    print('📊 Status Code: ${response.statusCode}');
    print('📋 Headers: ${response.headers}');
    try {
      final responseBody = jsonDecode(response.body);
      print('📦 Response Body: ${jsonEncode(responseBody)}');
    } catch (e) {
      print('📦 Response Body: ${response.body}');
    }
    print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n');

    return response;
  }
}






















