import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:house_of_talent/app_globals.dart';

/// App-wide snack vs toast switch.
///
/// - [useFlutterToast] `true`  → overlay toast (no app icon)
/// - [useFlutterToast] `false` → Material [SnackBar]
class AppMessenger {
  AppMessenger._();

  /// Flip this to choose toast vs snack for the whole app.
  /// Prefer [AppFeatureFlags.useFlutterToast] as the single switch.
  static bool get useFlutterToast => AppFeatureFlags.useFlutterToast;
  static set useFlutterToast(bool value) =>
      AppFeatureFlags.useFlutterToast = value;

  static OverlayEntry? _entry;
  static Timer? _timer;

  /// Preferred API for plain messages.
  static void show(
    BuildContext? context, {
    required String message,
    Color? backgroundColor,
    Color? textColor,
    Duration duration = const Duration(seconds: 2),
  }) {
    final text = message.trim();
    if (text.isEmpty) return;

    if (!useFlutterToast) {
      final ctx = context ?? navigatorKey.currentContext;
      if (ctx == null || !ctx.mounted) {
        _showNativeToastFallback(
          text,
          backgroundColor: backgroundColor,
          textColor: textColor,
          duration: duration,
        );
        return;
      }
      ScaffoldMessenger.of(ctx)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              text,
              style: TextStyle(color: textColor ?? Colors.white),
            ),
            backgroundColor: backgroundColor,
            duration: duration,
          ),
        );
      return;
    }

    _showOverlayToast(
      text,
      backgroundColor: backgroundColor ?? const Color(0xE6121212),
      textColor: textColor ?? Colors.white,
      duration: duration,
    );
  }

  /// Drop-in for `ScaffoldMessenger.of(context).showSnackBar(snackBar)`.
  ///
  /// When [useFlutterToast] is true, shows an icon-free overlay toast and
  /// returns `null` (safe after [Navigator.pop]).
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? showSnackBar(
    BuildContext? context,
    SnackBar snackBar,
  ) {
    final message = extractMessage(snackBar.content);
    final bg = snackBar.backgroundColor;
    final duration = snackBar.duration;

    if (!useFlutterToast) {
      final ctx = (context != null && context.mounted)
          ? context
          : navigatorKey.currentContext;
      if (ctx == null || !ctx.mounted) {
        _showNativeToastFallback(
          message,
          backgroundColor: bg,
          duration: duration,
        );
        return null;
      }
      return ScaffoldMessenger.of(ctx).showSnackBar(snackBar);
    }

    show(
      context,
      message: message,
      backgroundColor: bg,
      duration: duration,
    );
    return null;
  }

  /// Clears toast overlay and any snackbars.
  static void clear([BuildContext? context]) {
    _dismissOverlay();
    final ctx = context ?? navigatorKey.currentContext;
    if (ctx != null && ctx.mounted) {
      ScaffoldMessenger.of(ctx).clearSnackBars();
    }
  }

  static void _showOverlayToast(
    String message, {
    required Color backgroundColor,
    required Color textColor,
    required Duration duration,
  }) {
    final overlay = navigatorKey.currentState?.overlay;
    if (overlay == null) {
      _showNativeToastFallback(
        message,
        backgroundColor: backgroundColor,
        textColor: textColor,
        duration: duration,
      );
      return;
    }

    _dismissOverlay();

    _entry = OverlayEntry(
      builder: (context) {
        final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
        final bottomPad = MediaQuery.paddingOf(context).bottom;
        return Positioned(
          left: 20,
          right: 20,
          bottom: bottomInset + bottomPad + 24,
          child: IgnorePointer(
            child: Material(
              color: Colors.transparent,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  // Text only — no app icon.
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    overlay.insert(_entry!);
    _timer = Timer(duration, _dismissOverlay);
  }

  static void _dismissOverlay() {
    _timer?.cancel();
    _timer = null;
    _entry?.remove();
    _entry = null;
  }

  /// Last-resort platform toast if overlay is unavailable.
  static void _showNativeToastFallback(
    String message, {
    Color? backgroundColor,
    Color? textColor,
    Duration duration = const Duration(seconds: 2),
  }) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: duration.inMilliseconds > 2500
          ? Toast.LENGTH_LONG
          : Toast.LENGTH_SHORT,
      gravity: ToastGravity.BOTTOM,
      backgroundColor: backgroundColor ?? const Color(0xE6121212),
      textColor: textColor ?? Colors.white,
      fontSize: 14,
    );
  }

  /// Pull plain text out of typical SnackBar content widgets.
  static String extractMessage(Widget content) {
    if (content is Text) return content.data ?? '';
    if (content is RichText) {
      final span = content.text;
      if (span is TextSpan) return span.toPlainText();
    }
    if (content is DefaultTextStyle && content.child is Text) {
      return (content.child as Text).data ?? '';
    }
    if (content is Padding) {
      final child = content.child;
      if (child != null) return extractMessage(child);
      return '';
    }
    if (content is Center && content.child != null) {
      return extractMessage(content.child!);
    }
    if (content is Row) {
      final parts = content.children
          .map(extractMessage)
          .where((s) => s.trim().isNotEmpty);
      return parts.join(' ');
    }
    if (content is Column) {
      final parts = content.children
          .map(extractMessage)
          .where((s) => s.trim().isNotEmpty);
      return parts.join(' ');
    }
    if (content is Flexible) return extractMessage(content.child);
    if (content is Expanded) return extractMessage(content.child);
    if (content is SizedBox && content.child != null) {
      return extractMessage(content.child!);
    }
    return content.toStringShort();
  }
}
