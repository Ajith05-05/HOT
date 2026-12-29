import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Console logger for HTTP traffic (request, payload, response).
///
/// Everything is gated behind [kDebugMode], so release builds print nothing.
/// Sensitive keys (password, token, otp …) are masked before printing.
class HttpLogger {
  HttpLogger._();

  /// Global toggle for verbose HTTP traffic and event logging.
  /// Set to `false` (default) to disable continuous HTTP logs in debug console.
  /// Set to `true` whenever you need to refer to request/response traffic for debugging.
  static bool enabled = false;

  /// Whether to print a concise 1-line error message when an HTTP request fails
  /// (status >= 400 or network exception) even when [enabled] is `false`.
  static bool logErrors = true;

  /// Enable or disable HTTP console logging programmatically.
  static void setLoggingEnabled(bool isEnabled) {
    enabled = isEnabled;
  }

  static const _line = '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━';
  static const _encoder = JsonEncoder.withIndent('  ');

  static const _sensitiveKeys = {
    'password',
    'confirm_password',
    'new_password',
    'userotp',
    'otp',
    'token',
    'access_token',
    'refresh_token',
    'authorization',
  };

  /// Wraps a [send] call and logs the request, payload and response.
  ///
  /// [tag] identifies the caller, e.g. `RegisterPR.createCustomer`.
  /// [body] may be a JSON `String`, a `Map`, a `List`, or `null`.
  static Future<http.Response> logRequest({
    required String tag,
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Object? body,
    required Future<http.Response> Function() send,
  }) async {
    _logRequest(
        tag: tag, method: method, uri: uri, headers: headers, body: body);

    final stopwatch = Stopwatch()..start();
    try {
      final response = await send();
      stopwatch.stop();
      _logResponse(
        tag: tag,
        statusCode: response.statusCode,
        elapsedMs: stopwatch.elapsedMilliseconds,
        headers: response.headers,
        body: response.body,
      );
      return response;
    } catch (error, stackTrace) {
      stopwatch.stop();
      _logError(tag, stopwatch.elapsedMilliseconds, error, stackTrace);
      rethrow;
    }
  }

  /// Same as [logRequest] but for `http.MultipartRequest` / streamed sends.
  /// Reads the response stream once and returns a regular [http.Response].
  static Future<http.Response> logMultipart({
    required String tag,
    required http.MultipartRequest request,
  }) async {
    _logRequest(
      tag: tag,
      method: request.method,
      uri: request.url,
      headers: request.headers,
      body: {
        'fields': request.fields,
        'files': request.files
            .map((f) => {
                  'field': f.field,
                  'filename': f.filename,
                  'length': f.length,
                  'contentType': f.contentType.toString(),
                })
            .toList(),
      },
    );

    final stopwatch = Stopwatch()..start();
    try {
      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);
      stopwatch.stop();
      _logResponse(
        tag: tag,
        statusCode: response.statusCode,
        elapsedMs: stopwatch.elapsedMilliseconds,
        headers: response.headers,
        body: response.body,
      );
      return response;
    } catch (error, stackTrace) {
      stopwatch.stop();
      _logError(tag, stopwatch.elapsedMilliseconds, error, stackTrace);
      rethrow;
    }
  }

  /// Logs a non-HTTP step in a flow (e.g. "payload built", "parsed result").
  static void logEvent(String tag, String message, [Object? data]) {
    if (!kDebugMode || !enabled) return;
    final buffer = StringBuffer('ℹ️  [$tag] $message');
    if (data != null) {
      buffer.write('\n${_pretty(data)}');
    }
    debugPrint(buffer.toString());
  }

  // ---------------------------------------------------------------- internals

  static void _logRequest({
    required String tag,
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Object? body,
  }) {
    if (!kDebugMode || !enabled) return;
    String? domain;
    if (body is Map && body['domain_name'] != null) {
      domain = body['domain_name'].toString();
    } else if (body is String) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map && decoded['domain_name'] != null) {
          domain = decoded['domain_name'].toString();
        }
      } catch (_) {}
    }
    domain ??= (uri.host.isNotEmpty ? '${uri.scheme}://${uri.host}' : null);

    final buffer = StringBuffer()
      ..writeln(_line)
      ..writeln('🌐 [$tag] $method REQUEST');
    if (domain != null && domain.isNotEmpty) {
      buffer.writeln('🏷️  Domain: $domain');
    }
    buffer.writeln('📍 URL: $uri');
    if (headers != null && headers.isNotEmpty) {
      buffer.writeln('📋 Headers: ${_pretty(headers)}');
    }
    if (body != null) {
      buffer.writeln('📦 Payload:\n${_pretty(body)}');
    }
    buffer.write(_line);
    debugPrint(buffer.toString());
  }

  static void _logResponse({
    required String tag,
    required int statusCode,
    required int elapsedMs,
    required Map<String, String> headers,
    required String body,
  }) {
    if (!kDebugMode) return;
    final ok = statusCode >= 200 && statusCode < 300;
    if (!ok && logErrors && !enabled) {
      debugPrint('❌ [$tag] HTTP $statusCode (${elapsedMs}ms)');
      return;
    }
    if (!enabled) return;
    final buffer = StringBuffer()
      ..writeln(_line)
      ..writeln(
          '${ok ? '✅' : '❌'} [$tag] RESPONSE $statusCode (${elapsedMs}ms)');
    if (headers.isNotEmpty) {
      buffer.writeln('📋 Headers: ${_pretty(headers)}');
    }
    buffer.writeln('📦 Response Body:\n${_pretty(body)}');
    buffer.write('$_line\n');
    debugPrint(buffer.toString());
  }

  static void _logError(
      String tag, int elapsedMs, Object error, StackTrace stackTrace) {
    if (!kDebugMode) return;
    if (!enabled && !logErrors) return;
    if (!enabled && logErrors) {
      debugPrint('💥 [$tag] REQUEST FAILED after ${elapsedMs}ms: $error');
      return;
    }
    debugPrint('$_line\n'
        '💥 [$tag] REQUEST FAILED after ${elapsedMs}ms\n'
        '$error\n$stackTrace\n'
        '$_line\n');
  }

  /// Pretty-prints JSON-ish data with sensitive keys masked.
  static String _pretty(Object? data) {
    Object? value = data;
    if (data is String) {
      try {
        value = jsonDecode(data);
      } catch (_) {
        return data;
      }
    }
    try {
      return _encoder.convert(_mask(value));
    } catch (_) {
      return value.toString();
    }
  }

  static Object? _mask(Object? value) {
    if (value is Map) {
      return value.map((key, v) {
        final k = key.toString();
        final hidden = _sensitiveKeys.contains(k.toLowerCase());
        return MapEntry(k, hidden ? '***' : _mask(v));
      });
    }
    if (value is List) return value.map(_mask).toList();
    return value;
  }
}
