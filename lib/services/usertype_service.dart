import 'dart:convert';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:http/http.dart' as http;

class UserTypeService {
  static Future<bool> checkIfUserIsTalent(String phoneNumber) async {
    final String getCustomerEndpoint = ApiEndPoints.customerDetails;

    final response = await http.post(
      Uri.parse("${PrimaryConfigData.domainName}:$getCustomerEndpoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"phone_number": phoneNumber}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );

    if (response.statusCode == 200||response.statusCode == 201) {
      final body = jsonDecode(response.body);

      if (body["status"] == true && body["data"] is List) {
        final users = body["data"] as List;

        // Check if any of the records contain "talent" in business_type
        final hasTalent = users.any((user) =>
            user["business_type"] != null &&
            user["business_type"].toString().toLowerCase().contains("talent"));
        print("$hasTalent");
        return hasTalent;
      }
    }

    return false;
  }
}
