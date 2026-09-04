import 'dart:convert';

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:http/http.dart' as http;

class ManagerService {
  /// Base manager list call using customer getall with PR filter.
  static Future<http.Response> getAllManagers() async {
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.customerDetails}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": <String, dynamic>{
            "business_type": "pr",
          },
        },
      }),
      headers: const <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  /// Duplicate getAll method intentionally kept for easy
  /// future find-field expansion from calling screens.
  static Future<http.Response> getAllManagersDuplicate({
    Map<String, dynamic>? find,
  }) async {
    final mergedFind = <String, dynamic>{
      "business_type": "pr",
      ...?find,
    };
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.customerDetails}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": mergedFind,
        },
      }),
      headers: const <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }
}
