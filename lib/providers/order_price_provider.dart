import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/order_services.dart';

final orderPriceProvider = StateNotifierProvider.family<OrderPriceNotifier, int?, int>(
  (ref, orderId) => OrderPriceNotifier(orderId),
);

class OrderPriceNotifier extends StateNotifier<int?> {
  final int orderId;

  OrderPriceNotifier(this.orderId) : super(null) {
    fetchPrice();
  }

  Future<void> fetchPrice() async {
    try {
      final response = await OrderServices.getOrderById(orderId);
      final decoded = jsonDecode(response.body);
      final data = decoded['result']['data'];
      state = data['talent_price'] ?? data['pr_price'];
    } catch (e) {
      print("Failed to fetch price: $e");
    }
  }

  void setPrice(int newPrice) {
    state = newPrice;
  }
}
