import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/models/org_user_model.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/user_services.dart';

class OrgUserState {
  final OrgUserModel? user;
  final bool isLoading;
  final String? error;

  const OrgUserState({
    required this.user,
    required this.isLoading,
    required this.error,
  });

  factory OrgUserState.initial() {
    return const OrgUserState(
      user: null,
      isLoading: false,
      error: null,
    );
  }

  OrgUserState copyWith({
    OrgUserModel? user,
    bool clearUser = false,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return OrgUserState(
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class OrgUserNotifier extends StateNotifier<OrgUserState> {
  OrgUserNotifier() : super(OrgUserState.initial());

  void patchOrgUser({
    String? profileImage,
    String? alias,
    String? name,
    String? email,
    List<String>? myPrs,
  }) {
    final existing = state.user;
    if (existing == null) return;
    state = state.copyWith(
      user: existing.copyWith(
        profileImage: profileImage,
        alias: alias,
        name: name,
        email: email,
        myPrs: myPrs,
      ),
    );
  }

  Future<void> fetchOrgUser({String? phoneNumber}) async {
    final phone = (phoneNumber ?? HiveStorageService.getPhoneNumber() ?? '').trim();
    if (phone.isEmpty) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await UserServices.getAllOrgUsers(find: {
        "phone_number": phone,
      });
      final body = jsonDecode(response.body);
      final rows = body['result']?['data'];
      if (body['success'] == 1 &&
          rows is List &&
          rows.isNotEmpty &&
          rows.first is Map) {
        final org = OrgUserModel.fromJson(Map<String, dynamic>.from(rows.first as Map));
        state = state.copyWith(
          isLoading: false,
          user: org,
        );
        return;
      }
      state = state.copyWith(
        isLoading: false,
        error: 'Organization profile not found',
        clearUser: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
    }
  }
}

final orgUserProvider =
    StateNotifierProvider<OrgUserNotifier, OrgUserState>((ref) {
  return OrgUserNotifier();
});
