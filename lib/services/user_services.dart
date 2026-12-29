import 'dart:convert';
import 'dart:math';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/app_globals.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/services/notifications/notification_service.dart';
import 'package:house_of_talent/screens/login_and_registration/login_screen.dart';
import 'package:house_of_talent/services/local_storage_service.dart';
import 'package:http/http.dart' as http;

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';

import 'package:house_of_talent/global_variables.dart' as globals;

class UserServices {
  static const loginIDLength = 20;

  static const _jsonHeaders = <String, String>{
    'Content-Type': 'application/json; charset=UTF-8',
  };

  /// Default timeout for HTTP network requests across UserServices.
  static const Duration requestTimeout = Duration(seconds: 25);

  /// POSTs [body] as JSON to [endpoint] on the configured domain and logs
  /// the request, payload and response under [tag] (debug builds only).
  static Future<http.Response> _post(
    String tag,
    String endpoint,
    Map<String, dynamic> body,
  ) {
    final uri = Uri.parse("${PrimaryConfigData.domainName}:$endpoint");
    final encoded = jsonEncode(body);
    return HttpLogger.logRequest(
      tag: 'UserServices.$tag',
      method: 'POST',
      uri: uri,
      headers: _jsonHeaders,
      body: encoded,
      send: () => http
          .post(uri, body: encoded, headers: _jsonHeaders)
          .timeout(requestTimeout),
    );
  }

  static Future<http.Response> createUser(Map customerData) {
    return _post('createUser', ApiEndPoints.customerCreate, {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": customerData
    });
  }

  static Future<http.Response> getUserDetailsByPhoneNumber(String phoneNumber) {
    return _post('getUserDetailsByPhoneNumber', ApiEndPoints.customerDetails, {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"phone_number": phoneNumber}
      }
    });
  }

  static Future<http.Response> getAllPrUsers() {
    return _post('getAllPrUsers', ApiEndPoints.customerDetails, {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {
          "business_type": "pr",
        }
      }
    });
  }

  static Future<http.Response> getAllCustomers() {
    return _post('getAllCustomers', ApiEndPoints.customerDetails, {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {
          "business_type": "customer",
        }
      }
    });
  }

  static Future<http.Response> getAllTalents() {
    return _post('getAllTalents', ApiEndPoints.customerDetails, {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {
          "business_type": "talent",
        }
      }
    });
  }

  static Future<http.Response> getAllOrgUsers(
      {Map<String, dynamic>? find}) async {
    final mergedFind = <String, dynamic>{
      "business_type": "org",
      ...?find,
    };
    return _post('getAllOrgUsers', ApiEndPoints.customerDetails, {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": mergedFind,
      }
    });
  }

  static Future<http.Response> updateUserDetails({
    required Map payload,
    required int userId,
  }) {
    return _post('updateUserDetails', ApiEndPoints.customerUpdate, {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": {"update_customer": payload},
      "extras": {
        "find": {
          "id": userId,
        }
      }
    });
  }

  static Future<http.Response> updateTalentDetails({
    required Map data,
    required int userId,
  }) {
    return _post('updateTalentDetails', ApiEndPoints.customerUpdate, {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": data,
      "extras": {
        "find": {
          "id": userId,
        }
      }
    });
  }

  static Future<http.Response> resetUserPassword(String password, int userId) {
    return _post('resetUserPassword', ApiEndPoints.resetPassword, {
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
    });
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

  static Future<http.Response> deleteCustomer(int userId) {
    return _post('deleteCustomer', ApiEndPoints.customerDelete, {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": 1,
      "payload": {"delete_data": {}, "variants": []},
      "extras": {
        "find": {"id": userId},
      },
    });
  }

  static Future<void> logout({bool skipFcmCleanup = false}) async {
    if (!skipFcmCleanup) {
      try {
        // Attempt to remove current device FCM token from customer's token array on the backend
        final int? userId = HiveStorageService.getUserId();
        final String? phoneNumber = HiveStorageService.getPhoneNumber();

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
                HttpLogger.logEvent('UserServices.logout',
                    'Removed device FCM token from backend for user $userId');
              }
            }
          }
        }
      } catch (e) {
        HttpLogger.logEvent('UserServices.logout',
            'Failed to remove FCM token from backend on logout: $e');
      }
    }

    // Always delete the device's FCM registration token from Firebase servers so
    // that Firebase immediately ceases delivering notifications to this device.
    try {
      await FirebaseMessaging.instance.deleteToken();
      HttpLogger.logEvent('UserServices.logout',
          'Successfully deleted Firebase device token from Firebase servers');
    } catch (e) {
      HttpLogger.logEvent('UserServices.logout',
          'Failed to delete Firebase device token: $e');
    }

    // Clear all Hive data but preserve onboarding flag
    await HiveStorageService.clearUserData();

    globals.isTalent = false;
    globals.isWorkMode = false;

    navigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/login',
      (route) => false,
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
  static Future<http.Response> getAllCustomerPlans() {
    return _post('getAllCustomerPlans', ApiEndPoints.getAllCustomerPlans, {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": 1,
      "extras": {
        "find": {},
      }
    });
  }

  ///
  /// Function to login using [phoneNumber] and [password]
  /// This function will check if the password and phone number are correct.
  /// If correct, it will return the user's details as a result to be saved locally
  ///
  static Future<http.Response> loginUsingPassword(
      String phoneNumber, String password) async {
    final response =
        await _post('loginUsingPassword', ApiEndPoints.passwordLogin, {
      "domain_name": PrimaryConfigData.domainName,
      "username": "$phoneNumber-${PrimaryConfigData.domainName}",
      "password": password
    });

    try {
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        if (data['access_token'] != null) {
          await HiveStorageService.saveAccessToken(
              data['access_token'].toString());
        }
        if (data['refresh_token'] != null) {
          await HiveStorageService.saveRefreshToken(
              data['refresh_token'].toString());
        }
      }
    } catch (e) {
      HttpLogger.logEvent(
          'UserServices.loginUsingPassword', 'Failed to store tokens: $e');
    }

    return response;
  }

  ///
  /// Function to login using [phoneNumber]
  /// MUST BE CALLED ONLY AFTER AN OTP VERIFICATION
  ///
  static Future<http.Response> loginUsingOtp(String phoneNumber) async {
    final response = await _post('loginUsingOtp', ApiEndPoints.otpLogin, {
      "domain_name": PrimaryConfigData.domainName,
      "username": phoneNumber,
    });

    try {
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        if (data['access_token'] != null) {
          await HiveStorageService.saveAccessToken(
              data['access_token'].toString());
        }
        if (data['refresh_token'] != null) {
          await HiveStorageService.saveRefreshToken(
              data['refresh_token'].toString());
        }
      }
    } catch (e) {
      HttpLogger.logEvent(
          'UserServices.loginUsingOtp', 'Failed to store tokens: $e');
    }

    return response;
  }

  /// Returns a valid Bearer access token for services requiring authentication.
  /// If no token is cached in Hive or it has expired, automatically obtains a fresh
  /// token using the stored user phone number and saves it.
  static Future<String?> getOrRefreshAccessToken(
      {bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cachedToken = HiveStorageService.getAccessToken();
      if (cachedToken != null && cachedToken.isNotEmpty) {
        return cachedToken;
      }
    }

    final phoneNumber = HiveStorageService.getPhoneNumber();
    if (phoneNumber != null && phoneNumber.isNotEmpty) {
      try {
        final response = await loginUsingOtp(phoneNumber);
        if (response.statusCode == 200 || response.statusCode == 201) {
          final data = jsonDecode(response.body);
          final newToken = data['access_token']?.toString();
          if (newToken != null && newToken.isNotEmpty) {
            await HiveStorageService.saveAccessToken(newToken);
            return newToken;
          }
        }
      } catch (e) {
        HttpLogger.logEvent(
            'UserServices.getOrRefreshAccessToken', 'Refresh failed: $e');
      }
    }
    return HiveStorageService.getAccessToken();
  }
}
