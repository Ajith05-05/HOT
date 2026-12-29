import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:http/http.dart' as http;

class OrgEventService {
  static const _jsonEncoder = JsonEncoder.withIndent('  ');

  /// Unified console logger for Org Event endpoints, payloads, and responses.
  static void logTraffic({
    String tag = 'OrgEventService',
    required String action,
    required String endpoint,
    required dynamic payload,
    int? statusCode,
    dynamic response,
    dynamic error,
  }) {
    if (!kDebugMode) return;

    String formatData(dynamic data) {
      if (data == null) return 'null';
      if (data is String) {
        try {
          final decoded = jsonDecode(data);
          return _jsonEncoder.convert(decoded);
        } catch (_) {
          return data;
        }
      }
      try {
        return _jsonEncoder.convert(data);
      } catch (_) {
        return data.toString();
      }
    }

    final String prettyPayload = formatData(payload);
    final String prettyResponse = formatData(response);

    debugPrint('════════════════════════════════════════════════════════════════');
    debugPrint('🚀 [$tag] ACTION: $action');
    debugPrint('📍 ENDPOINT: $endpoint');
    debugPrint('📦 PAYLOAD:\n$prettyPayload');
    if (statusCode != null) {
      debugPrint('📊 STATUS CODE: $statusCode');
    }
    if (response != null) {
      debugPrint('📥 RESPONSE:\n$prettyResponse');
    }
    if (error != null) {
      debugPrint('❌ ERROR: $error');
    }
    debugPrint('════════════════════════════════════════════════════════════════');
  }

  static Future<http.Response> getAll({
    Map<String, dynamic>? find,
  }) async {
    final mergedFind = <String, dynamic>{...?find, 'is_event': true};
    final uri = Uri.parse(
      '${PrimaryConfigData.domainName}:${ApiEndPoints.auditionGetall}',
    );
    const headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final body = jsonEncode(<String, dynamic>{
      'domain_name': PrimaryConfigData.domainName,
      'user_id': 17,
      'extras': {
        'find': mergedFind,
      },
    });

    return HttpLogger.logRequest(
      tag: 'OrgEventService.getAll',
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
      send: () => http.post(uri, body: body, headers: headers),
    );
  }

  /// Updates an event in place. Org events live in the audition collection, so
  /// this uses the same `audition/update` endpoint and payload shape as
  /// [AuditionService.updateAudition].
  static Future<http.Response> update({
    required int eventId,
    required Map<String, dynamic> payload,
  }) async {
    final uri = Uri.parse(
      '${PrimaryConfigData.domainName}:${ApiEndPoints.auditionEdit}',
    );
    const headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final body = jsonEncode(<String, dynamic>{
      'domain_name': PrimaryConfigData.domainName,
      'user_id': 17,
      'payload': {
        'update_audition': payload,
      },
      'extras': {
        'find': {'id': eventId},
      },
    });

    return HttpLogger.logRequest(
      tag: 'OrgEventService.update',
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
      send: () => http
          .post(uri, body: body, headers: headers)
          .timeout(const Duration(seconds: 15)),
    );
  }

  static Future<http.Response> create({
    required Map<String, dynamic> payload,
  }) async {
    final createPayload = Map<String, dynamic>.from(payload)
      ..['is_event'] = true;

    final endpoint =
        '${PrimaryConfigData.domainName}:${ApiEndPoints.auditionCreate}';
    final uri = Uri.parse(endpoint);
    const headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final bodyMap = <String, dynamic>{
      'domain_name': PrimaryConfigData.domainName,
      'user_id': 17,
      'payload': {
        'create_audition': createPayload,
      },
    };
    final body = jsonEncode(bodyMap);

    logTraffic(
      tag: 'OrgEventService.create',
      action: 'CREATE EVENT (HTTP REQUEST)',
      endpoint: endpoint,
      payload: bodyMap,
    );

    try {
      final response = await HttpLogger.logRequest(
        tag: 'OrgEventService.create',
        method: 'POST',
        uri: uri,
        headers: headers,
        body: body,
        send: () => http.post(uri, body: body, headers: headers),
      );

      logTraffic(
        tag: 'OrgEventService.create',
        action: 'CREATE EVENT (HTTP RESPONSE)',
        endpoint: endpoint,
        payload: bodyMap,
        statusCode: response.statusCode,
        response: response.body,
      );

      return response;
    } catch (e) {
      logTraffic(
        tag: 'OrgEventService.create',
        action: 'CREATE EVENT (HTTP ERROR)',
        endpoint: endpoint,
        payload: bodyMap,
        error: e,
      );
      rethrow;
    }
  }
}
