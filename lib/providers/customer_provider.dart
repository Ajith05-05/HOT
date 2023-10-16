import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/all_services.dart' as services;



class LoginNotifier extends StateNotifier<List<Map>> {
  LoginNotifier() : super(const []);


  Future<List<Map>> checkCustomer(String phoneNumber) async {

    final customerDetails = await services.AllServices().getCustomerDetailByPhoneNumber(phoneNumber);

    final customerResult = jsonDecode(customerDetails.body);
    if (customerResult["status_code"] == 200) {
      if (customerResult["result"]["data"].length > 0) {
        final result = customerResult["result"]["data"][0];
        state = [result];
      } else {
        state = [];
      }
    }
    return state;
  }




Future<List<Map>> createCustomer(Map customerFullData) async {

    final customerDetails = await services.AllServices().createCustomer(customerFullData);

    final customerResult = jsonDecode(customerDetails.body);
    if (customerResult["status_code"] == 200) {
      if (customerResult["result"]["data"].length > 0) {
        final result = customerResult["result"]["data"][0];
        state = [result];
      } else {
        state = [];
      }
    }
    return state;
  }
}



final loginProvider = StateNotifierProvider<LoginNotifier, List<Map>>((ref) => LoginNotifier());
