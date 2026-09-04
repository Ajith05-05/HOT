import 'package:house_of_talent/services/hive_storage_service.dart';

/// Helper class to maintain backward compatibility while using Hive
/// This is a wrapper around HiveStorageService
class SharedPreferencesHelper {
  static final SharedPreferencesHelper _instance =
      SharedPreferencesHelper._internal();

  static SharedPreferencesHelper get instance => _instance;

  SharedPreferencesHelper._internal();

  /// Initialize Hive storage
  Future<void> initialise() async {
    await HiveStorageService.init();
  }

  /// Getter to access Hive storage methods
  HivePrefsWrapper get prefs => HivePrefsWrapper();
}

/// Wrapper class to provide SharedPreferences-like interface for Hive
class HivePrefsWrapper {
  String? getString(String key) {
    switch (key) {
      case 'phone_number_local_storage':
        return HiveStorageService.getPhoneNumber();
      case 'name_local_storage':
        return HiveStorageService.getName();
      case 'business_type_local_storage':
        return HiveStorageService.getBusinessType();
      case 'customer_type_local_storage':
        return HiveStorageService.getCustomerType();
      case 'email_local_storage':
        return HiveStorageService.getEmail();
      case 'login_id':
        return HiveStorageService.getLoginId();
      case 'dob_local_storage':
        return HiveStorageService.box.get(key);
      default:
        return HiveStorageService.box.get(key);
    }
  }

  int? getInt(String key) {
    switch (key) {
      case 'user_id':
        return HiveStorageService.getUserId();
      case 'product_id':
        return HiveStorageService.getProductId();
      case 'talent_id':
        return HiveStorageService.box.get(key);
      case 'pr_id':
        return HiveStorageService.box.get(key);
      default:
        return HiveStorageService.box.get(key);
    }
  }

  bool? getBool(String key) {
    switch (key) {
      case 'has_seen_onboarding':
        return HiveStorageService.getHasSeenOnboarding();
      case 'work_mode_flag':
        return HiveStorageService.box.get(key);
      default:
        return HiveStorageService.box.get(key);
    }
  }

  Future<bool> setString(String key, String value) async {
    await HiveStorageService.box.put(key, value);
    return true;
  }

  Future<bool> setInt(String key, int value) async {
    await HiveStorageService.box.put(key, value);
    return true;
  }

  Future<bool> setBool(String key, bool value) async {
    if (key == 'has_seen_onboarding') {
      await HiveStorageService.setHasSeenOnboarding(value);
    } else {
      await HiveStorageService.box.put(key, value);
    }
    return true;
  }

  Future<bool> clear() async {
    await HiveStorageService.clearUserData();
    return true;
  }
}
