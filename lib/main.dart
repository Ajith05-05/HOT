import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:house_of_talent/app_globals.dart';
import 'package:house_of_talent/observers/app_observer.dart';
import 'package:house_of_talent/screens/login_and_registration/login_screen.dart';
import 'package:house_of_talent/screens/onboarding/onboarding_screen.dart';
import 'package:house_of_talent/screens/login_and_registration/account_type_selection_screen.dart';
import 'package:house_of_talent/screens/home/home_screen.dart';
import 'package:house_of_talent/screens/profile/complete_profile_personal_info_screen.dart';
import 'package:house_of_talent/screens/shared_preferences.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:house_of_talent/services/notifications/notification_service.dart';
import 'package:house_of_talent/utils/app_size.dart';
// AppFeatureFlags + navigatorKey live in app_globals.dart (avoids import cycles).
export 'package:house_of_talent/app_globals.dart';
class AppColors {
  static const Color primary =
      Color(0xFF131313); // #131313 — app screen background
  static const Color brandBlue = Color(0xFF0F1A8D);
  static const Color deepNavy = Color(0xFF040727);
  static const Color onBackground = Color(0xFF1D1D1D);
  static const Color secondary = Color.fromARGB(255, 240, 228, 192);
  static const Color tertiary = Color(0xFF1A1A1A);
  static const Color notice = Color(0xFFFF7A1A);

  // static const Color notice =  Color(0xFFF74626);

  static const Color homeGradientTop = Color(0xFF0F1A8D); // #0014E6
  static const Color homeGradientBottom = Color(0xFF131313); // #131313

  static const Color sectionSurface = Color(0xFF484848); // #484848

  /// Rainbow gradient for primary action buttons & selected indicators.
  static const LinearGradient rainbowGradient = LinearGradient(
    colors: [
      Color(0xFFF74626),
      Color(0xFFFF6621),
      Color(0xFFFE931E),
      Color(0xFFFDBB1B),
      Color(0xFFDED533),
      Color(0xFFA7DD5F),
      Color(0xFF63E696),
      Color(0xFF3FD6B8),
      Color(0xFF31B9CA),
      Color(0xFF249CDD),
      Color(0xFF3C5BC9),
    ],
    stops: [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0],
  );

  /// Same rainbow at 103.76deg (design spec).
  static LinearGradient get rainbowGradient103 => LinearGradient(
        begin: const Alignment(-0.971, -0.238),
        end: const Alignment(0.971, 0.238),
        colors: rainbowGradient.colors,
        stops: rainbowGradient.stops,
      );

  /// 12% black overlay used on top of the rainbow fill.
  static const Color rainbowOverlay = Color(0x1F000000);

  /// First rainbow stop — Color-only APIs (RefreshIndicator, borders, cursors).
  static const Color rainbowAccent = Color(0xFFFF7A1A);

  /// Full-screen scaffold background (#131313).
  static const LinearGradient screenScaffoldGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      homeGradientBottom,
      homeGradientBottom,
    ],
  );
}

/// Inter — four weights used across the app.
///
/// - [lean] — Light (300)
/// - [regular] — Regular (400)
/// - [bold] — Bold (700)
/// - [fullBold] — ExtraBold (800)
class AppFonts {
  AppFonts._();

  static String get family => GoogleFonts.inter().fontFamily ?? 'Inter';

  static const FontWeight lean = FontWeight.w300;
  static const FontWeight regular = FontWeight.w400;
  static const FontWeight bold = FontWeight.w700;
  static const FontWeight fullBold = FontWeight.w800;

  static TextStyle _style({
    required FontWeight fontWeight,
    TextStyle? textStyle,
    double? fontSize,
    Color? color,
    double? height,
    double? letterSpacing,
    TextDecoration? decoration,
  }) {
    return GoogleFonts.inter(
      textStyle: textStyle,
      fontWeight: fontWeight,
      fontSize: fontSize,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      decoration: decoration,
    );
  }

  static TextStyle leanStyle({
    TextStyle? textStyle,
    double? fontSize,
    Color? color,
    double? height,
    double? letterSpacing,
    TextDecoration? decoration,
  }) =>
      _style(
        fontWeight: lean,
        textStyle: textStyle,
        fontSize: fontSize,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        decoration: decoration,
      );

  static TextStyle regularStyle({
    TextStyle? textStyle,
    double? fontSize,
    Color? color,
    double? height,
    double? letterSpacing,
    TextDecoration? decoration,
  }) =>
      _style(
        fontWeight: regular,
        textStyle: textStyle,
        fontSize: fontSize,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        decoration: decoration,
      );

  static TextStyle boldStyle({
    TextStyle? textStyle,
    double? fontSize,
    Color? color,
    double? height,
    double? letterSpacing,
    TextDecoration? decoration,
  }) =>
      _style(
        fontWeight: bold,
        textStyle: textStyle,
        fontSize: fontSize,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        decoration: decoration,
      );

  static TextStyle fullBoldStyle({
    TextStyle? textStyle,
    double? fontSize,
    Color? color,
    double? height,
    double? letterSpacing,
    TextDecoration? decoration,
  }) =>
      _style(
        fontWeight: fullBold,
        textStyle: textStyle,
        fontSize: fontSize,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        decoration: decoration,
      );

  static TextTheme textTheme([TextTheme? base]) {
    final src = base ?? ThemeData.dark().textTheme;
    TextStyle apply(TextStyle? style, FontWeight weight) =>
        _style(fontWeight: weight, textStyle: style);

    return GoogleFonts.interTextTheme(src).copyWith(
      displayLarge: apply(src.displayLarge, fullBold),
      displayMedium: apply(src.displayMedium, fullBold),
      displaySmall: apply(src.displaySmall, bold),
      headlineLarge: apply(src.headlineLarge, fullBold),
      headlineMedium: apply(src.headlineMedium, bold),
      headlineSmall: apply(src.headlineSmall, bold),
      titleLarge: apply(src.titleLarge, bold),
      titleMedium: apply(src.titleMedium, bold),
      titleSmall: apply(src.titleSmall, regular),
      bodyLarge: apply(src.bodyLarge, regular),
      bodyMedium: apply(src.bodyMedium, regular),
      bodySmall: apply(src.bodySmall, lean),
      labelLarge: apply(src.labelLarge, bold),
      labelMedium: apply(src.labelMedium, regular),
      labelSmall: apply(src.labelSmall, lean),
    );
  }
}



@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print("📦 Background data received: ${message.data}");
  print("📦 Background notification received: ${message.notification}");

  // Ensure Firebase is initialized for background isolate
  await Firebase.initializeApp();

  // Delegate to specialized handler to show rich notifications (with images)
  await PushNotificationService.handleBackgroundMessage(message);
}

final Completer<void> firebaseReady = Completer<void>();

void _markFirebaseReady() {
  if (!firebaseReady.isCompleted) {
    firebaseReady.complete();
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();

  try {
    await SharedPreferencesHelper.instance.initialise();
  } catch (e, st) {
    print('⚠️ Hive init failed: $e\n$st');
  }

  runApp(
    UncontrolledProviderScope(container: container, child: const MyApp()),
  );

  // Firebase / push after first frame so iOS debug attach is not reset
  // while the isolate is blocked with no UI.
  await _initFirebaseAndPush(container);
}

Future<void> _initFirebaseAndPush(ProviderContainer container) async {
  try {
    print("Initializing Firebase...");
    if (kIsWeb) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: "AIzaSyAWujMen3rKDbKu6LFSD6vDuhnqo7QKRJc",
          authDomain: "labes-common-app-a2fa5.firebaseapp.com",
          projectId: "labes-common-app-a2fa5",
          storageBucket: "labes-common-app-a2fa5.appspot.com",
          messagingSenderId: "563382026704",
          appId: "1:563382026704:web:56cbaf4fc8e8b07e14b9d5",
          measurementId: "G-FVT7XXJZ1K",
        ),
      );
    } else if (Platform.isAndroid) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'AIzaSyDQpxqONFpkcBZTsALez85Jo1n-m5aTrMU',
          appId: '1:563382026704:android:2d37e22a77e373b314b9d5',
          messagingSenderId: '563382026704',
          projectId: 'labes-common-app-a2fa5',
          storageBucket: 'labes-common-app-a2fa5.appspot.com',
        ),
      );
    } else if (Platform.isIOS) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'AIzaSyBh8B1AC8Dw9N1qbk-t8FgZG7xYRjibjAw',
          appId: '1:563382026704:ios:c2587210eda93be214b9d5',
          messagingSenderId: '563382026704',
          projectId: 'labes-common-app-a2fa5',
          storageBucket: 'labes-common-app-a2fa5.appspot.com',
          iosBundleId: 'com.house.of.talent',
        ),
      ).timeout(const Duration(seconds: 8));
    } else {
      await Firebase.initializeApp();
    }

    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    print("Firebase initialized successfully.");
    _markFirebaseReady();
  } catch (e, st) {
    print('⚠️ Firebase init failed: $e\n$st');
    _markFirebaseReady();
    return;
  }

  try {
    await PushNotificationService.initialize(
      navigatorKey,
      container: container,
    ).timeout(const Duration(seconds: 8));
  } catch (e) {
    print('⚠️ PushNotificationService.initialize failed/timed out: $e');
  }
}

class MyApp extends StatefulWidget {
  final int? initialTab;

  const MyApp({super.key, this.initialTab});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  Widget _homeEntry() {
    if (AppFeatureFlags.enforceTalentProfileCompletionGate) {
      return TalentProfileCompletionGate(initialTabIndex: widget.initialTab);
    }
    return HomeScreen(initialTabIndex: widget.initialTab);
  }

  Widget decidePageOnCondition(BuildContext context) {
    try {
      String? phoneNumber = SharedPreferencesHelper.instance.prefs
          .getString('phone_number_local_storage');
      bool hasSeenOnboarding = SharedPreferencesHelper.instance.prefs
              .getBool('has_seen_onboarding') ??
          false;

      if (!hasSeenOnboarding) {
        return const OnboardingScreen();
      }
      if (phoneNumber == null) {
        return const LoginScreen();
      }
      return _homeEntry();
    } catch (e) {
      print('⚠️ decidePageOnCondition: $e');
      return const LoginScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      supportedLocales: const [
        Locale('en', 'IN'),
      ],
      // Globals used here:
      // - navigatorKey: app-wide Navigator (push notifications, logout, register screens)
      // - AppColors.primary / AppColors.brandBlue: theme
      // - AppFeatureFlags.enforceTalentProfileCompletionGate: /home route
      // - MyAppRouteObserver: navigatorObservers
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      navigatorObservers: [MyAppRouteObserver()],
      title: 'House Of Talent',
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.primary,
        fontFamily: AppFonts.family,
        textTheme: AppFonts.textTheme(ThemeData.dark().textTheme),
        primaryTextTheme: AppFonts.textTheme(ThemeData.dark().primaryTextTheme),
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.brandBlue,
          brightness: Brightness.dark,
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: Colors.white,
        ),
        appBarTheme: AppBarTheme(
          titleTextStyle: AppFonts.boldStyle(
            color: Colors.white,
            fontSize: 20,
          ),
          toolbarTextStyle: AppFonts.regularStyle(color: Colors.white),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      builder: (context, child) {
        // AppSize.init(context);
        return DefaultTextStyle.merge(
          style: AppFonts.regularStyle(),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: decidePageOnCondition(context),
      routes: {
        '/onboarding': (context) => const OnboardingScreen(),
        '/login': (context) => const LoginScreen(),
        '/account-type': (context) => const AccountTypeSelectionScreen(),
        '/home': (context) => AppFeatureFlags.enforceTalentProfileCompletionGate
            ? const TalentProfileCompletionGate()
            : const HomeScreen(),
      },
    );
  }
}

class TalentProfileCompletionGate extends StatefulWidget {
  final int? initialTabIndex;

  const TalentProfileCompletionGate({super.key, this.initialTabIndex});

  @override
  State<TalentProfileCompletionGate> createState() =>
      _TalentProfileCompletionGateState();
}

class _TalentProfileCompletionGateState
    extends State<TalentProfileCompletionGate> {
  late final Future<bool> _needsProfileCompletionFuture =
      _needsProfileCompletion();

  bool _asBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value?.toString().trim().toLowerCase() ?? '';
    return text == 'true' || text == '1' || text == 'yes';
  }

  Future<int?> _resolveProductId() async {
    final savedProductId = HiveStorageService.getProductId();
    if (savedProductId != null && savedProductId > 0) return savedProductId;

    final currentUserId = HiveStorageService.getUserId();
    if (currentUserId == null) return null;

    try {
      final response = await TalentService.getTalents();
      final parsed = jsonDecode(response.body);
      final raw = parsed['result']?['data'];
      if (raw is! List) return null;
      for (final item in raw) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final customerIdRaw = map['customer_id'];
        final customerId = customerIdRaw is int
            ? customerIdRaw
            : int.tryParse(customerIdRaw?.toString() ?? '');
        if (customerId != currentUserId) continue;

        final productIdRaw = map['id'];
        final productId = productIdRaw is int
            ? productIdRaw
            : int.tryParse(productIdRaw?.toString() ?? '');
        if (productId != null && productId > 0) {
          await HiveStorageService.saveProductId(productId);
          return productId;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<bool> _needsProfileCompletion() async {
    if (!AppFeatureFlags.enforceTalentProfileCompletionGate) {
      return false;
    }
    final businessType =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
    if (businessType != 'talent') return false;

    final productId = await _resolveProductId();
    if (productId == null) return false;

    try {
      final response = await TalentService.getTalentById(productId);
      final parsed = jsonDecode(response.body);
      if (parsed['success'] != 1) return false;
      final dataNode = parsed['result']?['data'];
      final talent = dataNode is List
          ? (dataNode.isNotEmpty ? dataNode.first : null)
          : dataNode;
      if (talent is! Map) return false;

      final map = Map<String, dynamic>.from(talent);
      final completionValue = map['profile_completion'];
      final completed = _asBool(completionValue);
      return !completed;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _needsProfileCompletionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: AppColors.homeGradientBottom,
            body: Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          );
        }
        if (snapshot.data == true) {
          return const CompleteProfilePersonalInfoScreen(
            forceCompletionGate: true,
          );
        }
        return HomeScreen(initialTabIndex: widget.initialTabIndex);
      },
    );
  }
}
