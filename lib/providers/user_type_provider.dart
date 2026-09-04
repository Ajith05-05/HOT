import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/local_storage_service.dart';

enum UserType {
  customer,
  talent,
  pr,
}

extension UserTypeExtension on UserType {
  String get description {
    switch (this) {
      case UserType.customer:
        return 'customer';
      case UserType.talent:
        return 'talent';
      case UserType.pr:
        return 'pr';
      default:
        return 'customer';
    }
  }

  static UserType fromString(String? value) {
    switch (value) {
      case null:
        return UserType.customer;
      case 'user':
        return UserType.customer;
      case 'talent':
        return UserType.talent;
      case 'pr':
        return UserType.pr;
      default:
        return UserType.customer;
    }
  }
}

class UserTypeProvider extends StateNotifier<UserType?> {
  UserTypeProvider() : super(null) {
    _initialize();
  }

  void setUserType(UserType type) {
    state = type;
  }

  Future<void> _initialize() async {
    // final prefs = await SharedPreferences.getInstance();
    final prefs = HiveStorageService.box.get("userType");
    final getUserType = await LocalStorageService.getCurrentBusinessType();
    print("current user type: $getUserType");
    final userTypeString = prefs.getString('userType');
    if (userTypeString != null) {
      state = UserTypeExtension.fromString(userTypeString);
    } else {
      state = UserType.customer;
    }
  }
}
