import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';

/// Provider for managing business type state throughout the app
/// Values can be: "talent", "pr", "customer"
class BusinessTypeNotifier extends StateNotifier<String?> {
  BusinessTypeNotifier() : super(null) {
    loadBusinessType();
  }

  /// Load business type from Hive storage
  void loadBusinessType() {
    final businessType = HiveStorageService.getBusinessType();
    state = businessType;
  }

  /// Update business type and save to Hive
  Future<void> setBusinessType(String businessType) async {
    await HiveStorageService.saveBusinessType(businessType);
    state = businessType;
  }

  /// Clear business type
  Future<void> clearBusinessType() async {
    await HiveStorageService.box.delete('business_type');
    state = null;
  }

  /// Check if user is a talent
  bool isTalent() {
    return state == 'talent';
  }

  /// Check if user is a PR
  bool isPR() {
    return state == 'pr';
  }

  /// Check if user is a customer
  bool isCustomer() {
    return state == 'customer';
  }
}

/// Provider instance for business type
final businessTypeProvider =
    StateNotifierProvider<BusinessTypeNotifier, String?>((ref) {
  return BusinessTypeNotifier();
});

