import 'dart:convert';
import 'dart:io';

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:http/http.dart' as http;

Uri _buildApiUri({
  required String endpoint,
  required String scheme,
}) {
  final baseUri = Uri.parse(PrimaryConfigData.domainName);
  final slashIndex = endpoint.indexOf('/');
  final port = int.parse(endpoint.substring(0, slashIndex));
  final path = endpoint.substring(slashIndex);

  return Uri(
    scheme: scheme,
    host: baseUri.host,
    port: port,
    path: path,
  );
}

class CategoryService {
  static Future<http.Response> getCategories() async {
    final body = <String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {},
          "pagination": false,
          "paginationDetails": {"limit": 1, "pagesize": 25},
          "sorting": true,
          "sortingDetails": {"sortfield": "name", "sortorder": -1}
        }
      };
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final secureUri =
        _buildApiUri(endpoint: ApiEndPoints.getCategories, scheme: 'https');
    const retryDelays = <Duration>[
      Duration(milliseconds: 300),
      Duration(milliseconds: 800),
    ];
    final encodedBody = jsonEncode(body);

    for (int attempt = 0; attempt <= retryDelays.length; attempt++) {
      try {
        return await http.post(
          secureUri,
          body: encodedBody,
          headers: headers,
        );
      } on http.ClientException catch (e) {
        final message = e.message.toLowerCase();
        final isTransient = message.contains('connection closed') ||
            message.contains('connection reset') ||
            message.contains('connection refused');
        if (!isTransient || attempt == retryDelays.length) rethrow;
      } on SocketException {
        if (attempt == retryDelays.length) rethrow;
      }

      await Future.delayed(retryDelays[attempt]);
    }

    throw const SocketException('Unreachable');
  }
}
