// providers/current_order_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/models/order_model.dart';

final currentOrderProvider = StateProvider<OrderModel?>((ref) => null);
