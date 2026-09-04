import 'dart:convert';

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:http/http.dart' as http;

class OrgEventService {
  static Future<http.Response> getAll({
    Map<String, dynamic>? find,
  }) async {
    final mergedFind = <String, dynamic>{...?find, 'is_event': true};

    return http.post(
      Uri.parse(
        '${PrimaryConfigData.domainName}:${ApiEndPoints.auditionGetall}',
      ),
      body: jsonEncode(<String, dynamic>{
        'domain_name': PrimaryConfigData.domainName,
        'user_id': 17,
        'extras': {
          'find': mergedFind,
        },
      }),
      headers: const <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<http.Response> create({
    required Map<String, dynamic> payload,
  }) async {
    final createPayload = Map<String, dynamic>.from(payload)
      ..['is_event'] = true;

    return http.post(
      Uri.parse(
        '${PrimaryConfigData.domainName}:${ApiEndPoints.auditionCreate}',
      ),
      body: jsonEncode(<String, dynamic>{
        'domain_name': PrimaryConfigData.domainName,
        'user_id': 17,
        'payload': {
          'create_audition': createPayload,
        },
      }),
      headers: const <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }
}
