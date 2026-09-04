import 'dart:convert';
import 'package:http/http.dart' as http;

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';

class OtpServices {
  /// Function to generate an OTP and send it to the [phoneNumber] parameter
  static Future generateOtp(String phoneNumber) async {
    return await http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.otpGenerate}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "data": {
          "otp": {
            "countrycode": "+91",
            "mobile": phoneNumber,
            "otppurpose": "login"
          }
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  /// Function to verify OTP
  /// sending params [phoneNumber] and [otp]
  /// returns response of success or failure
  static Future<http.Response> verfiyOtp(String phoneNumber, String otp) async {
    return await http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.verifyOtp}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "data": {
          "otp": {
            "mobile": phoneNumber,
            "userotp": otp,
          }
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }
}
