import 'package:flutter_riverpod/flutter_riverpod.dart';

class WorkModeNotifier extends StateNotifier<bool> {
  WorkModeNotifier() : super(false);

  void toggleWorkMode() {
    state = !state;
  }
}

final workModeProvider = StateNotifierProvider<WorkModeNotifier, bool>(
  (ref) => WorkModeNotifier(),
);
