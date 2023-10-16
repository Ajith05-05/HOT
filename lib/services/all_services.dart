import 'package:house_of_talent/config/primary_config_data.dart'
    as domainDetails;
import 'package:house_of_talent/config/api_end_points.dart' as apiEndPoints;
import 'package:http/http.dart' as http;
import 'dart:convert';

class AllServices {
  final String domainName = const domainDetails.PrimaryConfigDate().domainName;
  final String customerEndPoint =
      const apiEndPoints.ApiEndPoints().customerDetails;
  final String otpEndPoint = const apiEndPoints.ApiEndPoints().otpGenerate;
  final String loginPasswordEndPoint =
      const apiEndPoints.ApiEndPoints().passwordLogin;
       final String loginOTPEndPoint =
      const apiEndPoints.ApiEndPoints().otpLogin;
  final String verifyOtpEndPoint = const apiEndPoints.ApiEndPoints().verifyOtp;
  final String passwordResetEndPoint =
      const apiEndPoints.ApiEndPoints().resetPassword;
       final String customerCreateEndPoint =
      const apiEndPoints.ApiEndPoints().customerCreate;

  Future getCustomerDetailByPhoneNumber(String phoneNumber) async {
    return await http.post(
      Uri.parse("$domainName:$customerEndPoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": domainName,
        "user_id": 23,
        "extras": {
          "find": {"phone_number": phoneNumber}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  Future generateOtp(String phoneNumber) async {
    return await http.post(
      Uri.parse("$domainName:$otpEndPoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": domainName,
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

  Future loginPassword(String phoneNumber, String password) async {
    return await http.post(
      Uri.parse("$domainName:$loginPasswordEndPoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": domainName,
        "username": "$phoneNumber-$domainName",
        "password": password
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  Future verfiyOtp(String phoneNumber, String otp) async {
    return await http.post(
      Uri.parse("$domainName:$verifyOtpEndPoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": domainName,
        "data": {
          "otp": {"mobile": phoneNumber, "userotp": otp}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  Future resetCustomerPassword(String password, int customerId) async {
    return await http.post(
      Uri.parse("$domainName:$passwordResetEndPoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": domainName,
        "user_id": 23,
        "payload": {
          "password_details": {"new_password": password}
        },
        "extras": {
          "find": {"id": customerId}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

Future createCustomer(Map customerData) async {
    return await http.post(
      Uri.parse("$domainName:$customerCreateEndPoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": domainName,
        "user_id": 23,
        "payload": customerData
       
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

 Future loginOTP(String phoneNumber) async {
    return await http.post(
      Uri.parse("$domainName:$loginOTPEndPoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": domainName,
        "username": phoneNumber,
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }


}
