import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/talent_service.dart';

class FilterProductNotifier extends StateNotifier<List<dynamic>> {
  FilterProductNotifier() : super(const []);

  Future<List> getFilterProducts(dynamic filters) async {
    final filterproductsList =
        await FilterService.getFilterProductsWithParams(filters);
    print("[LOG]: filter products list: $filterproductsList");
    try {
      final filterProductResult = jsonDecode(filterproductsList.body);
      if (filterProductResult["status_code"] == 200) {
        if (filterProductResult["result"].length > 0) {
          final result = filterProductResult["result"];
          state = [result];
        } else {
          state = [];
        }
      }
    } catch (error) {
      print("[ERROR] - $error");
    }

    return state;
  }
}

final filterproductProvider =
    StateNotifierProvider<FilterProductNotifier, List<dynamic>>(
        (ref) => FilterProductNotifier());
