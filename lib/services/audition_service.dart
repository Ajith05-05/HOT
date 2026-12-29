import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:http/http.dart' as http;

class AuditionService {
  static const _jsonEncoder = JsonEncoder.withIndent('  ');

  /// Unified console logger for Audition endpoints, payloads, and responses.
  static void logTraffic({
    String tag = 'AuditionService',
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

  static Future<http.Response> getAuditions({
    Map<String, dynamic>? find,
  }) async {
    final mergedFind = <String, dynamic>{...?find};
    final endpoint =
        "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionGetall}";
    final uri = Uri.parse(endpoint);
    const headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final bodyMap = <String, dynamic>{
      "domain_name": PrimaryConfigData.domainName,
      "user_id": 17,
      "extras": {
        "find": mergedFind,
      },
    };
    final body = jsonEncode(bodyMap);

    logTraffic(
      tag: 'AuditionService',
      action: 'GET AUDITIONS (ALL / FILTERED)',
      endpoint: endpoint,
      payload: bodyMap,
    );

    try {
      final response = await HttpLogger.logRequest(
        tag: 'AuditionService.getAuditions',
        method: 'POST',
        uri: uri,
        headers: headers,
        body: body,
        send: () => http
            .post(uri, body: body, headers: headers)
            .timeout(const Duration(seconds: 15)),
      );

      logTraffic(
        tag: 'AuditionService',
        action: 'GET AUDITIONS (ALL / FILTERED)',
        endpoint: endpoint,
        payload: bodyMap,
        statusCode: response.statusCode,
        response: response.body,
      );

      return response;
    } catch (e) {
      logTraffic(
        tag: 'AuditionService',
        action: 'GET AUDITIONS (ALL / FILTERED)',
        endpoint: endpoint,
        payload: bodyMap,
        error: e,
      );
      rethrow;
    }
  }

  static Future<http.Response> createAudition({
    required Map<String, dynamic> payload,
    bool isEvent = false,
  }) async {
    final createPayload = Map<String, dynamic>.from(payload);
    if (isEvent) {
      createPayload['is_event'] = true;
    }

    final endpoint =
        "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionCreate}";
    final uri = Uri.parse(endpoint);
    const headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final bodyMap = <String, dynamic>{
      "domain_name": PrimaryConfigData.domainName,
      "user_id": 17,
      "payload": {
        "create_audition": createPayload,
      },
    };
    final body = jsonEncode(bodyMap);

    logTraffic(
      tag: 'AuditionService',
      action: 'CREATE AUDITION',
      endpoint: endpoint,
      payload: bodyMap,
    );

    try {
      final response = await HttpLogger.logRequest(
        tag: 'AuditionService.createAudition',
        method: 'POST',
        uri: uri,
        headers: headers,
        body: body,
        send: () => http
            .post(uri, body: body, headers: headers)
            .timeout(const Duration(seconds: 15)),
      );

      logTraffic(
        tag: 'AuditionService',
        action: 'CREATE AUDITION',
        endpoint: endpoint,
        payload: bodyMap,
        statusCode: response.statusCode,
        response: response.body,
      );

      return response;
    } catch (e) {
      logTraffic(
        tag: 'AuditionService',
        action: 'CREATE AUDITION',
        endpoint: endpoint,
        payload: bodyMap,
        error: e,
      );
      rethrow;
    }
  }

  static Future<http.Response> updateAudition({
    required Map<String, dynamic> payload,
    required int auditionId,
  }) async {
    final endpoint =
        "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionEdit}";
    final uri = Uri.parse(endpoint);
    const headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final bodyMap = <String, dynamic>{
      "domain_name": PrimaryConfigData.domainName,
      "user_id": 17,
      "payload": {
        "update_audition": payload,
      },
      "extras": {
        "find": {"id": auditionId},
      },
    };
    final body = jsonEncode(bodyMap);

    logTraffic(
      tag: 'AuditionService',
      action: 'UPDATE AUDITION (ID: $auditionId)',
      endpoint: endpoint,
      payload: bodyMap,
    );

    try {
      final response = await HttpLogger.logRequest(
        tag: 'AuditionService.updateAudition',
        method: 'POST',
        uri: uri,
        headers: headers,
        body: body,
        send: () => http
            .post(uri, body: body, headers: headers)
            .timeout(const Duration(seconds: 15)),
      );

      logTraffic(
        tag: 'AuditionService',
        action: 'UPDATE AUDITION (ID: $auditionId)',
        endpoint: endpoint,
        payload: bodyMap,
        statusCode: response.statusCode,
        response: response.body,
      );

      return response;
    } catch (e) {
      logTraffic(
        tag: 'AuditionService',
        action: 'UPDATE AUDITION (ID: $auditionId)',
        endpoint: endpoint,
        payload: bodyMap,
        error: e,
      );
      rethrow;
    }
  }
}
