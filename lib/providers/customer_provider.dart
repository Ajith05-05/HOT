import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/user_services.dart';

class LoginNotifier extends StateNotifier<List<Map>> {
  LoginNotifier() : super(const []);

  Future<bool> checkCustomer({required String number}) async {
    try {
      final response =
          await UserServices.getUserDetailsByPhoneNumber(number);
      if (response.statusCode != 200 && response.statusCode != 201) {
        return false;
      }

      final parsed = jsonDecode(response.body);
      if (parsed['success'] == 1 && parsed['status_code'] == 200) {
        final data = parsed['result']?['data'];
        return data is List && data.isNotEmpty;
      }

      return false;
    } catch (_) {
      return false;
    }
  }


  Future<List<Map>> createCustomer(Map customerFullData) async {
    final phoneNumber = customerFullData["create_customer"]["phone_number"];

    final exists = await checkCustomer(number:phoneNumber);
    if (exists) {
      return [];
    }
    final customerDetails = await UserServices.createUser(customerFullData);

    final customerResult = jsonDecode(customerDetails.body);
    if (customerResult["status_code"] == 200 &&
        customerResult["success"] == 1) {
      if (customerResult["success"] == 1) {
        print("$customerResult");
        if (customerResult["result"] != null &&
            customerResult["result"].isNotEmpty) {
          final result = customerResult["result"];
          state = [result];
        }
      } else {
        state = [];
      }
    }
    return state;
  }
}

final loginProvider =
    StateNotifierProvider<LoginNotifier, List<Map>>((ref) => LoginNotifier());
