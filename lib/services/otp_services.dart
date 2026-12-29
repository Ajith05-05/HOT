import 'dart:convert';
import 'package:http/http.dart' as http;

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/http_logger.dart';

class OtpServices {
  /// Function to generate an OTP and send it to the [phoneNumber] parameter
  static Future<http.Response> generateOtp(String phoneNumber) async {
    final uri =
        Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.otpGenerate}");
    final body = jsonEncode(<String, dynamic>{
      "domain_name": PrimaryConfigData.domainName,
      "data": {
        "otp": {
          "countrycode": "+91",
          "mobile": phoneNumber,
          "otppurpose": "login"
        }
      }
    });
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };

    return HttpLogger.logRequest(
      tag: 'OtpServices.generateOtp',
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
      send: () => http
          .post(uri, body: body, headers: headers)
          .timeout(const Duration(seconds: 25)),
    );
  }

  /// Function to verify OTP
  /// sending params [phoneNumber] and [otp]
  /// returns response of success or failure
  static Future<http.Response> verfiyOtp(String phoneNumber, String otp) async {
    final uri =
        Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.verifyOtp}");
    final body = jsonEncode(<String, dynamic>{
      "domain_name": PrimaryConfigData.domainName,
      "data": {
        "otp": {
          "mobile": phoneNumber,
          "userotp": otp,
        }
      }
    });
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };

    return HttpLogger.logRequest(
      tag: 'OtpServices.verifyOtp',
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
      send: () => http
          .post(uri, body: body, headers: headers)
          .timeout(const Duration(seconds: 25)),
    );
  }
}
