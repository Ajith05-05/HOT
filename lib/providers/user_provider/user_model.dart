import 'package:house_of_talent/providers/user_type_provider.dart';

class HotUser {
  String name;
  String customerType;
  UserType businessType;
  int id;
  String phoneNumber;
  String profileImage;
  String email;
  String loginId;
  int? talentID;
  int? prID;
  HotUser({
    required this.name,
    required this.customerType,
    required this.businessType,
    required this.id,
    required this.profileImage,
    required this.phoneNumber,
    required this.email,
    required this.loginId,
    required this.talentID,
    required this.prID,
  });
}
