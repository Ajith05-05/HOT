// ignore_for_file: public_member_api_docs, sort_constructors_first

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:house_of_talent/providers/user_provider/user_model.dart';
import 'package:house_of_talent/providers/user_type_provider.dart';
import 'package:house_of_talent/services/local_storage_service.dart';

class UserState {
  HotUser? user;
  bool isLoading;
  UserState({
    required this.user,
    required this.isLoading,
  });
}

class UserNotifier extends StateNotifier<UserState> {
  UserNotifier()
      : super(UserState(
          user: null,
          isLoading: false,
        )) {
    getLocalStorageValues();
  }

  void setLocalStorageValues() {
    if (state.user != null) {
      LocalStorageService.setCurrentLoginID(state.user!.loginId);
      LocalStorageService.setProfileImageForUser(state.user!.profileImage);
      LocalStorageService.setCurrentPhoneNumber(state.user!.phoneNumber);
      LocalStorageService.setCurrentUserEmail(state.user!.email);
      LocalStorageService.setCurrentUsername(state.user!.name);
      LocalStorageService.setCurrentUserID(state.user!.id);
      LocalStorageService.setCurrentCustomerType(state.user!.customerType);
      LocalStorageService.setCurrentBusinessType(
          state.user!.businessType.description);
      LocalStorageService.setCurrentTalentID(state.user!.talentID ?? 0);
      LocalStorageService.setCurrentPRID(state.user!.prID ?? 0);
    }
  }

  void getLocalStorageValues() async {
    state = UserState(user: null, isLoading: true);

    if (await LocalStorageService.getCurrentLoginID() != null) {
      state = UserState(
        user: HotUser(
          profileImage:
              await LocalStorageService.getProfileImageForUser() ?? "",
          name: await LocalStorageService.getCurrentUsername() ?? "",
          businessType: UserTypeExtension.fromString(
              await LocalStorageService.getCurrentBusinessType() ?? ""),
          customerType:
              await LocalStorageService.getCurrentCustomerType() ?? "",
          id: await LocalStorageService.getCurrentUserID() ?? 0,
          phoneNumber: await LocalStorageService.getCurrentPhoneNumber() ?? "",
          email: await LocalStorageService.getCurrentUserEmail() ?? "",
          loginId: await LocalStorageService.getCurrentLoginID() ?? "",
          talentID: await LocalStorageService.getCurrentTalentID(),
          prID: await LocalStorageService.getCurrentPRID(),
        ),
        isLoading: false,
      );
    } else {
      state = UserState(user: null, isLoading: false);
    }
  }
}

final userProvider =
    StateNotifierProvider<UserNotifier, UserState>((ref) => UserNotifier());
