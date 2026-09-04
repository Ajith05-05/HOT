import 'dart:convert';

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:http/http.dart' as http;

class SearchService {
  static Future<http.Response> searchResultsOnType(String searchElement) async {
    return await http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.getSearchResults}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"search": searchElement}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }
}
