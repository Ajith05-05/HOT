import 'package:flutter/material.dart';

/// App-wide navigator key (push notifications, logout, messengers).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class AppFeatureFlags {
  static const bool enforceTalentProfileCompletionGate = false;

  /// `true` → overlay toast (no app icon). `false` → Material SnackBar.
  /// Consumed by [AppMessenger] for every app message.
  static bool useFlutterToast = true;
}
