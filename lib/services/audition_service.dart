import 'dart:convert';

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:http/http.dart' as http;

class AuditionService {
  static Future<http.Response> getAuditions({
    Map<String, dynamic>? find,
  }) async {
    final mergedFind = <String, dynamic>{...?find};
   

    return http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionGetall}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": 17,
        "extras": {
          "find": mergedFind,
        },
      }),
      headers: const <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<http.Response> createAudition({
    required Map<String, dynamic> payload,
    bool isEvent = false,
  }) async {
    final createPayload = Map<String, dynamic>.from(payload);
    if (isEvent) {
      createPayload['is_event'] = true;
    }

    return http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionCreate}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": 17,
        "payload": {
          "create_audition": createPayload,
        },
      }),
      headers: const <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<http.Response> updateAudition({
    required Map<String, dynamic> payload,
    required int auditionId,
  }) async {
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.auditionEdit}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": 17,
        "payload": {
          "update_audition": payload,
        },
        "extras": {
          "find": {"id": auditionId},
        },
      }),
      headers: const <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }
}
