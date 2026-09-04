import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';

/// Provider for managing payment/subscription status throughout the app
/// Returns true if user has an active subscription, false otherwise
class PaymentStatusNotifier extends StateNotifier<bool> {
  PaymentStatusNotifier() : super(false) {
    loadPaymentStatus();
  }

  /// Load payment status from Hive storage
  void loadPaymentStatus() {
    final hasSubscription = HiveStorageService.getHasSubscription();
    state = hasSubscription;
  }

  /// Update payment status and save to Hive
  Future<void> setPaymentStatus(bool hasSubscription) async {
    await HiveStorageService.saveHasSubscription(hasSubscription);
    state = hasSubscription;
  }

  /// Clear payment status
  Future<void> clearPaymentStatus() async {
    await HiveStorageService.saveHasSubscription(false);
    state = false;
  }
}

/// Provider instance for payment status
final paymentStatusProvider =
    StateNotifierProvider<PaymentStatusNotifier, bool>((ref) {
  return PaymentStatusNotifier();
});
