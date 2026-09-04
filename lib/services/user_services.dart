import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/services/notifications/notification_service.dart';
import 'package:house_of_talent/screens/login_and_registration/login_screen.dart';
import 'package:house_of_talent/services/local_storage_service.dart';
import 'package:http/http.dart' as http;

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';

import 'package:house_of_talent/global_variables.dart' as globals;

class UserServices {
  static const loginIDLength = 20;

  static Future<http.Response> createUser(Map customerData) async {
    final String createCustomerEndpoint = ApiEndPoints.customerCreate;

    return await http.post(
      Uri.parse("${PrimaryConfigData.domainName}:$createCustomerEndpoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "payload": customerData
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<http.Response> getUserDetailsByPhoneNumber(
      String phoneNumber) async {
    final String getCustomerEndpoint = ApiEndPoints.customerDetails;
    return await http.post(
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
  }

  static Future<http.Response> getAllPrUsers() async {
    final String getCustomerEndpoint = ApiEndPoints.customerDetails;
    return await http.post(
      Uri.parse("${PrimaryConfigData.domainName}:$getCustomerEndpoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {
            "business_type": "pr",
          }
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<http.Response> getAllCustomers() async {
    final String getCustomerEndpoint = ApiEndPoints.customerDetails;
    return await http.post(
      Uri.parse("${PrimaryConfigData.domainName}:$getCustomerEndpoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {
            "business_type": "customer",
          }
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<http.Response> getAllTalents() async {
    final String getCustomerEndpoint = ApiEndPoints.customerDetails;
    return await http.post(
      Uri.parse("${PrimaryConfigData.domainName}:$getCustomerEndpoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {
            "business_type": "talent",
          }
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<http.Response> getAllOrgUsers({Map<String, dynamic>? find}) async {
    final String getCustomerEndpoint = ApiEndPoints.customerDetails;
    final mergedFind = <String, dynamic>{
      "business_type": "org",
      ...?find,
    };
    return await http.post(
      Uri.parse("${PrimaryConfigData.domainName}:$getCustomerEndpoint"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": mergedFind,
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<http.Response> updateUserDetails({
    required Map payload,
    required int userId,
  }) async {
    return await http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.customerUpdate}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "payload": {"update_customer": payload},
        "extras": {
          "find": {
            "id": userId,
          }
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future updateTalentDetails({
    required Map data,
    required int userId,
  }) async {
    return await http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.customerUpdate}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "payload": data,
        "extras": {
          "find": {
            "id": userId,
          }
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future resetUserPassword(String password, int userId) async {
    return await http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.resetPassword}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "payload": {
          "password_details": {
            "new_password": password,
          }
        },
        "extras": {
          "find": {
            "id": userId,
          }
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static String generateLoginID([String? currentID]) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789!@#%&';
    final random = Random();
    final genString = String.fromCharCodes(Iterable.generate(
        loginIDLength, (_) => chars.codeUnitAt(random.nextInt(chars.length))));
    if (currentID != null) {
      if (currentID != genString) {
        return genString;
      } else {
        return String.fromCharCodes(Iterable.generate(loginIDLength,
            (_) => chars.codeUnitAt(random.nextInt(chars.length))));
      }
    } else {
      return genString;
    }
  }

  static Future<http.Response> deleteCustomer(int userId) async {
    return await http.post(
      Uri.parse(
        "${PrimaryConfigData.domainName}:${ApiEndPoints.customerDelete}",
      ),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": 1,
        "payload": {"delete_data": {}, "variants": []},
        "extras": {
          "find": {"id": userId},
        },
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<void> logout() async {
    try {
      // Attempt to remove current device FCM token from customer's token array before logout
      final box = await Hive.openBox('houseOfTalentBox');
      final int? userId = box.get('user_id');
      final String? phoneNumber = box.get('phone_number');

      if (phoneNumber != null && userId != null) {
        final currentFcmToken = await PushNotificationService.getFcmToken();
        if (currentFcmToken != null && currentFcmToken.isNotEmpty) {
          final existingResp = await getUserDetailsByPhoneNumber(phoneNumber);
          final existing = jsonDecode(existingResp.body);
          if (existing['success'] == 1 &&
              existing['result'] != null &&
              existing['result']['data'] != null &&
              (existing['result']['data'] as List).isNotEmpty) {
            final existingUser = existing['result']['data'][0] as Map;
            final dynamic existingTokensRaw = existingUser['fcm_devicetoken'];

            List<String> tokens = [];
            if (existingTokensRaw is List) {
              tokens = existingTokensRaw.map((e) => e.toString()).toList();
            } else if (existingTokensRaw is String) {
              tokens = [existingTokensRaw];
            }

            if (tokens.contains(currentFcmToken)) {
              tokens.remove(currentFcmToken);
              await updateUserDetails(
                payload: {
                  "fcm_devicetoken": tokens,
                },
                userId: userId,
              );
            }
          }
        }
      }
    } catch (_) {}

    // Clear all Hive data but preserve onboarding flag
    final box2 = await Hive.openBox('houseOfTalentBox');
    // Save onboarding flag before clearing
    final bool hasSeenOnboarding =
        box2.get('has_seen_onboarding', defaultValue: false);
    await box2.clear();
    // Restore onboarding flag after clearing
    await box2.put('has_seen_onboarding', hasSeenOnboarding);
    // Explicitly reset subscription flag on logout
    await box2.put('has_subscription', false);
    await Future.delayed(const Duration(seconds: 1));

    globals.isTalent = false;
    globals.isWorkMode = false;

    navigatorKey.currentState?.pushReplacement(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  static Future<bool> checkPasswordStatus() async {
    final phoneNumber = await LocalStorageService.getCurrentPhoneNumber();
    final loginID = await LocalStorageService.getCurrentLoginID();

    if (phoneNumber != null && phoneNumber.isNotEmpty) {
      try {
        var response = await getUserDetailsByPhoneNumber(phoneNumber);

        final decodedResponse = jsonDecode(response.body);

        if (decodedResponse["result"]["data"][0]["login_id"] == loginID) {
          return true;
        } else {
          logout();
          return false;
        }
      } catch (error) {
        return false;
      }
    } else {
      return false;
    }
  }

  /// This function will check if the current user is valid or not
  ///
  /// this is to check for loginID changes and if the user status has been changed to blocked
  static Future<bool> checkIfValidUser() async {
    String? loginID = await LocalStorageService.getCurrentLoginID();
    String? phoneNumber = await LocalStorageService.getCurrentPhoneNumber();

    if (loginID == null || phoneNumber == null) {
      return false;
    }

    return true;
  }

  ///
  /// Function to get the categories of customer plans available for a customer
  ///
  static Future<http.Response> getAllCustomerPlans() async {
    return await http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.getAllCustomerPlans}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": 1,
        "extras": {
          "find": {},
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  ///
  /// Function to login using [phoneNumber] and [password]
  /// This function will check if the password and phone number are correct.
  /// If correct, it will return the user's details as a result to be saved locally
  ///
  static Future<http.Response> loginUsingPassword(
      String phoneNumber, String password) async {
    return await http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.passwordLogin}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "username": "$phoneNumber-${PrimaryConfigData.domainName}",
        "password": password
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  ///
  /// Function to login using [phoneNumber]
  /// MUST BE CALLED ONLY AFTER AN OTP VERIFICATION
  ///
  static Future<http.Response> loginUsingOtp(String phoneNumber) async {
    return await http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.otpLogin}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "username": phoneNumber,
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }
}
