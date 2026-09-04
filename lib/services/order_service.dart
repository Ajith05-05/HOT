import 'dart:convert';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:http/http.dart' as http;

class OrderService {
  static Future<http.Response> orderUpsert({
    required Map payload,
  }) {
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.upsert}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": 17,
        "payload": {
          "order": payload,
        },
        "extras": {
          "find": {"id": ""},
        },
      }),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
    );
  }
}
