import 'package:house_of_talent/services/hive_storage_service.dart';

/// Local storage service using Hive instead of SharedPreferences
class LocalStorageService {
  static Future<String?> getCurrentUsername() async {
    return HiveStorageService.getName();
  }

  static void setCurrentUsername(String name) async {
    await HiveStorageService.saveName(name);
  }

  static Future<String?> getCurrentBusinessType() async {
    return HiveStorageService.getBusinessType();
  }

  static void setCurrentBusinessType(String type) async {
    await HiveStorageService.saveBusinessType(type);
  }

  static Future<String?> getCurrentCustomerType() async {
    return HiveStorageService.getCustomerType();
  }

  static void setCurrentCustomerType(String type) async {
    await HiveStorageService.saveCustomerType(type);
  }

  static Future<String?> getCurrentUserEmail() async {
    return HiveStorageService.getEmail();
  }

  static void setCurrentUserEmail(String email) async {
    await HiveStorageService.saveEmail(email);
  }

  static Future<String?> getCurrentPhoneNumber() async {
    return HiveStorageService.getPhoneNumber();
  }

  static Future<String?> getProfileImageForUser() async {
    return HiveStorageService.getProfileImage();
  }

  static void setCurrentPhoneNumber(String phoneNumber) async {
    await HiveStorageService.savePhoneNumber(phoneNumber);
  }

  static Future<String?> getCurrentLoginID() async {
    return HiveStorageService.getLoginId();
  }

  static void setCurrentLoginID(String loginID) async {
    await HiveStorageService.saveLoginId(loginID);
  }

  static void setProfileImageForUser(String profileImage) async {
    await HiveStorageService.saveProfileImage(profileImage);
  }

  static Future<bool?> getWorkModeFlag() async {
    return HiveStorageService.box.get("work_mode_flag");
  }

  static void setWorkModeFlag(bool flag) async {
    await HiveStorageService.box.put("work_mode_flag", flag);
  }

  static Future<int?> getCurrentUserID() async {
    return HiveStorageService.getUserId();
  }

  static void setCurrentUserID(int userID) async {
    await HiveStorageService.saveUserId(userID);
  }

  static Future<int?> getCurrentTalentID() async {
    return HiveStorageService.box.get("talent_id");
  }

  static void setCurrentTalentID(int talentID) async {
    await HiveStorageService.box.put("talent_id", talentID);
  }

  static Future<int?> getCurrentPRID() async {
    return HiveStorageService.box.get("pr_id");
  }

  static void setCurrentPRID(int prID) async {
    await HiveStorageService.box.put("pr_id", prID);
  }

  static Future<String?> getCurrentUserDOB() async {
    return HiveStorageService.box.get("dob_local_storage");
  }

  static void setCurrentUserDOB(String dob) async {
    await HiveStorageService.box.put("dob_local_storage", dob);
  }
}
