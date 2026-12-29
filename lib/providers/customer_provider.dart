import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/services/user_services.dart';

class LoginNotifier extends StateNotifier<List<Map>> {
  LoginNotifier() : super(const []);

  Future<bool> checkCustomer({required String number}) async {
    HttpLogger.logEvent('LoginNotifier.checkCustomer', 'Checking phone existence', {
      'domain_name': PrimaryConfigData.domainName,
      'phone_number': number,
    });
    try {
      final response =
          await UserServices.getUserDetailsByPhoneNumber(number);
      if (response.statusCode != 200 && response.statusCode != 201) {
        HttpLogger.logEvent('LoginNotifier.checkCustomer', 'Phone check non-200 status', {
          'domain_name': PrimaryConfigData.domainName,
          'status_code': response.statusCode,
          'body': response.body,
        });
        return false;
      }

      final parsed = jsonDecode(response.body);
      final exists = parsed['success'] == 1 &&
          parsed['status_code'] == 200 &&
          parsed['result']?['data'] is List &&
          (parsed['result']['data'] as List).isNotEmpty;

      HttpLogger.logEvent('LoginNotifier.checkCustomer', 'Phone check result', {
        'domain_name': PrimaryConfigData.domainName,
        'phone_number': number,
        'exists': exists,
      });

      return exists;
    } catch (e, st) {
      HttpLogger.logEvent('LoginNotifier.checkCustomer', 'Phone check error: $e\n$st');
      return false;
    }
  }

  Future<List<Map>> createCustomer(Map customerFullData) async {
    final createCustomerMap = customerFullData["create_customer"];
    final phoneNumber = createCustomerMap is Map
        ? createCustomerMap["phone_number"]?.toString()
        : null;

    HttpLogger.logEvent('LoginNotifier.createCustomer', 'Registration payload received', {
      'domain_name': PrimaryConfigData.domainName,
      'phone_number': phoneNumber,
      'customer_type': createCustomerMap is Map ? createCustomerMap['customer_type'] : null,
      'business_type': createCustomerMap is Map ? createCustomerMap['business_type'] : null,
      'payload': customerFullData,
    });

    if (phoneNumber != null && phoneNumber.isNotEmpty) {
      final exists = await checkCustomer(number: phoneNumber);
      if (exists) {
        HttpLogger.logEvent('LoginNotifier.createCustomer',
            'Registration aborted: user already exists with this phone number', {
          'domain_name': PrimaryConfigData.domainName,
          'phone_number': phoneNumber,
        });
        return [];
      }
    }

    try {
      final customerDetails = await UserServices.createUser(customerFullData);

      final customerResult = jsonDecode(customerDetails.body);
      HttpLogger.logEvent('LoginNotifier.createCustomer', 'Response parsed', {
        'domain_name': PrimaryConfigData.domainName,
        'http_status_code': customerDetails.statusCode,
        'response_body': customerResult,
      });

      if (customerResult["status_code"] == 200 &&
          customerResult["success"] == 1) {
        if (customerResult["result"] != null &&
            customerResult["result"].isNotEmpty) {
          final result = customerResult["result"];
          state = [result];
          HttpLogger.logEvent('LoginNotifier.createCustomer', 'Registration successful', {
            'domain_name': PrimaryConfigData.domainName,
            'result': result,
          });
        } else {
          state = [];
        }
      } else {
        state = [];
        HttpLogger.logEvent('LoginNotifier.createCustomer', 'Registration unsuccessful', {
          'domain_name': PrimaryConfigData.domainName,
          'status_code': customerResult["status_code"],
          'success': customerResult["success"],
          'message': customerResult["message"] ?? customerResult["result"],
        });
      }
    } catch (e, st) {
      HttpLogger.logEvent('LoginNotifier.createCustomer', 'Registration failed with exception: $e\n$st');
      state = [];
    }
    return state;
  }
}

final loginProvider =
    StateNotifierProvider<LoginNotifier, List<Map>>((ref) => LoginNotifier());
