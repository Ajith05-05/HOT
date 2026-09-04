import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/local_storage_service.dart';

class AuthNotifier extends StateNotifier<bool> {
  AuthNotifier() : super(false) {
    _initialize();
  }

  void _initialize() async {
    final isLoggedIn = await LocalStorageService.getCurrentUserID();

    if (isLoggedIn == null) {
      state = false;
    } else {
      state = true;
    }
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, bool>(
  (ref) => AuthNotifier(),
);
