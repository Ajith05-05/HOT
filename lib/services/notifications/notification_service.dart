import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter/services.dart';
import 'notification_router.dart';
import 'notification_payload_model.dart';
import 'package:house_of_talent/services/local_storage_service.dart';
import 'package:house_of_talent/global_variables.dart' as globals;
import 'package:house_of_talent/providers/chat_refresh_provider.dart';

class PushNotificationService {
  static final FlutterLocalNotificationsPlugin _localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static const MethodChannel _iosPushChannel =
      MethodChannel('house_of_talent/ios_push');

  static bool? _isIosSimulatorCached;

  /// Dart cannot see SIMULATOR_* env vars on iOS. Ask native instead.
  static Future<bool> _isIosSimulator() async {
    if (_isIosSimulatorCached != null) return _isIosSimulatorCached!;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      _isIosSimulatorCached = false;
      return false;
    }
    try {
      final value = await _iosPushChannel.invokeMethod<bool>('isSimulator');
      _isIosSimulatorCached = value ?? false;
    } catch (_) {
      _isIosSimulatorCached = false;
    }
    return _isIosSimulatorCached!;
  }

  static Future<void> _registerForRemoteNotifications() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    if (await _isIosSimulator()) return;
    try {
      await _iosPushChannel.invokeMethod<void>('registerForRemoteNotifications');
    } catch (_) {}
  }

  /// On iOS, FCM needs an APNS token first. Waits for the system to
  /// register with APNs (real devices); no-op on other platforms.
  static Future<String?> _waitForApnsToken({
    Duration timeout = const Duration(seconds: 20),
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return null;
    if (await _isIosSimulator()) return null;

    final messaging = FirebaseMessaging.instance;
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      final apns = await messaging.getAPNSToken();
      if (apns != null && apns.isNotEmpty) return apns;
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    return messaging.getAPNSToken();
  }

  /// Returns null on iOS Simulator (no APNS) or when APNS is not ready; otherwise the FCM token.
  static Future<String?> getFcmToken() async {
    if (await _isIosSimulator()) {
      print(
        '⚠️ iOS Simulator: skipping FCM getToken (no APNS). Use a real iPhone/iPad.',
      );
      return null;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      final apns = await _waitForApnsToken();
      if (apns == null || apns.isEmpty) {
        print(
          '⚠️ FCM getToken skipped: APNS token not available yet. '
          'On Simulator this is expected; on a device enable Push Notifications '
          'and a valid APNs key in Firebase.',
        );
        return null;
      }
    }

    FirebaseException? lastApnsError;
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        return await FirebaseMessaging.instance.getToken();
      } on FirebaseException catch (e) {
        if (e.code != 'apns-token-not-set') rethrow;
        lastApnsError = e;
        await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
      }
    }
    print(
      '⚠️ FCM getToken skipped: APNS token not available yet (${lastApnsError?.message}).',
    );
    return null;
  }

  static Map<String, dynamic>? _lastForegroundMessageData;
  static ProviderContainer? _container;
  static const String _placeholderAssetPath = 'assets/images/placeholder.png';

  static String? _resolveUserType(
      String? storedUserType, NotificationPayload payload) {
    final stored = (storedUserType ?? '').trim().toLowerCase();
    if (stored == 'customer' || stored == 'talent' || stored == 'pr') {
      return stored;
    }

    final fromPayload = payload.receiverType.trim().toLowerCase();
    if (fromPayload == 'customer' ||
        fromPayload == 'talent' ||
        fromPayload == 'pr') {
      return fromPayload;
    }
    return null;
  }

  static Future<void> _routeFromPayloadMap(
    Map<String, dynamic> payloadMap,
    GlobalKey<NavigatorState> navigatorKey, {
    required String where,
  }) async {
    final payload = NotificationPayload.fromMap(payloadMap);
    _logPayload(payload, where: where);

    final currentUserType = _resolveUserType(
      await LocalStorageService.getCurrentBusinessType(),
      payload,
    );
    print('👤 userType[$where]=$currentUserType');
    if (currentUserType == null) return;

    // If this chat is already open, refresh instead of pushing again.
    bool isSameChat = false;
    if (globals.currentlyOpenOrderId == payload.orderId) {
      final incomingIsPrivate = !payload.isGroupChat;
      if (globals.currentlyIsPrivate == incomingIsPrivate) {
        isSameChat = true;
      }
    }

    if (isSameChat && _container != null) {
      print(
          "⚡ $where tapped for already open chat. Refreshing messages for Order ID: ${payload.orderId}");
      final notifier = _container!.read(chatRefreshProvider.notifier);
      notifier.state = null;
      notifier.state = payload.orderId;
      return;
    }

    NotificationRouter.routeToChat(
      payload,
      navigatorKey,
      currentUserType.toLowerCase(),
    );
  }

  static void _logRemoteMessage(RemoteMessage message,
      {required String where}) {
    print('🔔 FCM [$where] raw: ${message.toMap()}');
    print('🔔 FCM [$where] data: ${message.data}');
    print('🔔 FCM [$where] notification: ${message.notification}');
  }

  static void _logPayload(NotificationPayload payload,
      {required String where}) {
    print(
      '🧭 PAYLOAD [$where] type=${payload.type} '
      'orderId=${payload.orderId} eventId=${payload.eventId} '
      'chatType=${payload.chatType} isGroup=${payload.isGroupChat} '
      'receiver=${payload.receiverType} sender=${payload.senderName}',
    );
  }

  static Future<void> _initializeLocalNotifications(
    GlobalKey<NavigatorState> navigatorKey,
  ) async {
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iosInitSettings =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      defaultPresentAlert: true,
      defaultPresentBadge: true,
      defaultPresentSound: true,
      defaultPresentBanner: true,
      defaultPresentList: true,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosInitSettings,
    );

    print("📬 Initializing local notifications...");
    await _localNotificationsPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) async {
        print("🔔🎯 Local notification tapped! Payload: ${response.payload}");
        Map<String, dynamic>? tappedData;
        if (response.payload != null && response.payload!.isNotEmpty) {
          try {
            final decoded = jsonDecode(response.payload!);
            if (decoded is Map<String, dynamic>) {
              tappedData = decoded;
            } else {
              print("⚠️ Decoded payload is not a Map: $decoded");
            }
          } catch (e) {
            print("⚠️ Exception decoding payload: $e");
          }
        } else {
          print("⚠️ response.payload is null or empty!");
        }

        tappedData ??= _lastForegroundMessageData;

        if (tappedData == null) {
          print("🚫 tappedData is completely null. Routing aborted.");
          return;
        }

        print("✅ Routing with tappedData: $tappedData");
        await _routeFromPayloadMap(
          tappedData,
          navigatorKey,
          where: 'localTap',
        );
      },
    );

    await _localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
    await _localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );

    Future<void> handleLaunchDetails({required String where}) async {
      final launchDetails =
          await _localNotificationsPlugin.getNotificationAppLaunchDetails();
      final launchPayload = launchDetails?.notificationResponse?.payload;
      if (launchPayload == null || launchPayload.isEmpty) return;
      try {
        print("🚀 $where payload(raw): $launchPayload");
        final decoded = jsonDecode(launchPayload);
        if (decoded is Map<String, dynamic>) {
          await _routeFromPayloadMap(
            decoded,
            navigatorKey,
            where: where,
          );
        }
      } catch (e) {
        print('err in decoding $e');
      }
    }

    Future.microtask(() async {
      await handleLaunchDetails(where: 'localLaunch');
    });
    Future.delayed(const Duration(milliseconds: 800), () async {
      await handleLaunchDetails(where: 'localLaunchDelayed');
    });

    print("✅ Local notifications initialized (Plugin)");
  }

  static Future<void> initialize(GlobalKey<NavigatorState> navigatorKey,
      {ProviderContainer? container}) async {
    _container = container;

    // Register tap handlers BEFORE permission prompts and before Firebase
    // Messaging takes the UNUserNotificationCenter delegate.
    await _initializeLocalNotifications(navigatorKey);

    // STEP 1: Request Permissions (after splash is gone / plugin is ready)
    await _requestPermissions();

    // iOS Foreground Notification presentation options:
    // We don't rely on the system notification (we use data-only messages),
    // but keep sound/badge behavior.
    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
      alert:
          true, // MUST be true for local notifications to pop a banner on iOS foreground
      badge: true,
      sound: true,
    );

    FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      print('🔥 FCM Token refreshed: $token');
    });

    // Get FCM token off the critical path so missing APNS cannot delay launch.
    Future<void>(() async {
      try {
        final token = await getFcmToken();
        print("🔥 FCM Token: $token");
      } catch (e) {
        print("⚠️ FCM Token fetch failed: $e");
      }
    });

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      _logRemoteMessage(message, where: 'onMessage');
      final payload = NotificationPayload.fromMap(message.data);
      _logPayload(payload, where: 'onMessage');

      // SAME CHAT = same orderId AND same private/group flag.
      // Use the explicit chat_type to derive private (matching NotificationRouter logic).
      bool isSameChat = false;
      if (globals.currentlyOpenOrderId == payload.orderId) {
        final incomingIsPrivate = payload.chatType == 'talent_pr';
        if (globals.currentlyIsPrivate == incomingIsPrivate) {
          isSameChat = true;
        }
      }

      if (isSameChat) {
        // Chat window is already visible: just refresh messages, no banner.
        if (_container != null) {
          print("⚡ Triggering chat refresh for Order ID: ${payload.orderId}");
          final notifier = _container!.read(chatRefreshProvider.notifier);
          notifier.state = null;
          notifier.state = payload.orderId;
        }
        return;
      }

      // Chat is NOT open:
      // Data-only FCM → we are responsible for showing ONE local notification
      // on both iOS and Android.
      if (payload.type.isNotEmpty) {
        final title = message.data['title']?.toString() ?? payload.senderName;
        final body = message.data['body']?.toString() ?? payload.orderNumber;
        _lastForegroundMessageData = message.data;
        _showNotification(
          title: title,
          body: body,
          imageUrl: payload.senderImage,
          data: message.data,
        );
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) async {
      _logRemoteMessage(message, where: 'onMessageOpenedApp');
      final payload = NotificationPayload.fromMap(message.data);
      _logPayload(payload, where: 'onMessageOpenedApp');
      final currentUserType = _resolveUserType(
        await LocalStorageService.getCurrentBusinessType(),
        payload,
      );
      print('👤 userType[onMessageOpenedApp]=$currentUserType');

      if (currentUserType == null) return;

      // Always trigger a refresh for this order when a notification is tapped.
      // If the chat is already open, router will skip pushing a new screen,
      // but the existing ChatScreen will reload via chatRefreshProvider.
      if (_container != null) {
        print(
            "⚡ Notification tapped. Requesting chat refresh for Order ID: ${payload.orderId}");
        final notifier = _container!.read(chatRefreshProvider.notifier);
        notifier.state = null;
        notifier.state = payload.orderId;
      }

      NotificationRouter.routeToChat(
        payload,
        navigatorKey,
        currentUserType.toLowerCase(),
      );
    });

    // Never block app launch on getInitialMessage — it can hang on iOS
    // (especially before APNS / UIScene is fully ready).
    Future.microtask(() async {
      try {
        final initialMessage = await FirebaseMessaging.instance
            .getInitialMessage()
            .timeout(const Duration(seconds: 3), onTimeout: () => null);
        if (initialMessage == null) return;

        _logRemoteMessage(initialMessage, where: 'initialMessage');
        final payload = NotificationPayload.fromMap(initialMessage.data);
        _logPayload(payload, where: 'initialMessage');
        final currentUserType = _resolveUserType(
          await LocalStorageService.getCurrentBusinessType(),
          payload,
        );
        print('👤 userType[initialMessage]=$currentUserType');
        if (currentUserType == null) return;

        if (_container != null) {
          print(
              "⚡ App opened from notification. Requesting chat refresh for Order ID: ${payload.orderId}");
          final notifier = _container!.read(chatRefreshProvider.notifier);
          notifier.state = null;
          notifier.state = payload.orderId;
        }

        NotificationRouter.routeToChat(
          payload,
          navigatorKey,
          currentUserType.toLowerCase(),
        );
      } catch (e) {
        print('⚠️ getInitialMessage skipped: $e');
      }
    });

    print("✅ PushNotificationService initialize complete");
  }

  /// Entry point for background messages.
  /// This must be a static or top-level function.
  @pragma('vm:entry-point')
  static Future<void> handleBackgroundMessage(RemoteMessage message) async {
    _logRemoteMessage(message, where: 'background');
    final payload = NotificationPayload.fromMap(message.data);
    _logPayload(payload, where: 'background');

    // Data-only messages: we own notifications for all types.
    if (payload.type.isNotEmpty) {
      final title = message.data['title']?.toString() ?? payload.senderName;
      final body = message.data['body']?.toString() ?? payload.orderNumber;
      await showRichNotification(
        title: title,
        body: body,
        imageUrl: payload.senderImage,
        data: message.data,
      );
    }
  }

  /// Public wrapper for showing a notification, suitable for background use.
  static Future<void> showRichNotification({
    String? title,
    String? body,
    String? imageUrl,
    Map<String, dynamic>? data,
  }) async {
    // DO NOT re-initialize _localNotificationsPlugin here!
    // Re-initializing in the background isolate overwrites the Native method channel
    // callback handle to point to the background isolate, completely destroying
    // the foreground/main isolate's `onDidReceiveNotificationResponse` handler!

    await _showNotification(
      title: title,
      body: body,
      imageUrl: imageUrl,
      data: data,
    );
  }

  static Future<String?> _downloadAndSaveFile(
      String? url, String fileName) async {
    if (url == null || url.isEmpty) return null;
    try {
      final directory = await getTemporaryDirectory();

      // Extract extension from URL if possible, otherwise default to .jpg
      String extension = '.jpg';
      try {
        final uri = Uri.parse(url);
        final path = uri.path;
        if (path.contains('.')) {
          extension = path.substring(path.lastIndexOf('.'));
          // Clean up any extra query params or noise after the extension
          if (extension.contains('?')) {
            extension = extension.substring(0, extension.indexOf('?'));
          }
        }
      } catch (_) {}

      final filePath = '${directory.path}/$fileName$extension';
      final response = await http.get(Uri.parse(url));
      final file = File(filePath);
      await file.writeAsBytes(response.bodyBytes);
      return filePath;
    } catch (e) {
      print("❌ Error downloading notification image: $e");
      return null;
    }
  }

  static Future<String?> _getPlaceholderPath() async {
    try {
      final directory = await getTemporaryDirectory();
      final filePath = '${directory.path}/placeholder.png';
      final file = File(filePath);

      if (!await file.exists()) {
        final byteData = await rootBundle.load(_placeholderAssetPath);
        await file.writeAsBytes(byteData.buffer
            .asUint8List(byteData.offsetInBytes, byteData.lengthInBytes));
      }
      return filePath;
    } catch (e) {
      print("❌ Error getting placeholder path: $e");
      return null;
    }
  }

  static Future<void> _showNotification(
      {String? title,
      String? body,
      String? imageUrl,
      Map<String, dynamic>? data}) async {
    print('📬 Showing local notification: $title');

    String? largeIconPath;

    if (imageUrl != null && imageUrl.isNotEmpty) {
      largeIconPath =
          await _downloadAndSaveFile(imageUrl, 'notification_large_icon');
    }

    // If download fails for the provided image or imageUrl was null, try the local placeholder
    largeIconPath ??= await _getPlaceholderPath();

    final person = Person(
      name: title ?? 'House of Talent',
      icon: largeIconPath != null
          ? BitmapFilePathAndroidIcon(largeIconPath)
          : null,
      important: true,
    );

    AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'chat_messages',
      'Chat Messages',
      channelDescription: 'Notifications for chat messages',
      importance: Importance.max,
      priority: Priority.high,
      largeIcon:
          largeIconPath != null ? FilePathAndroidBitmap(largeIconPath) : null,
      styleInformation: MessagingStyleInformation(
        person,
        messages: [
          Message(
            body ?? '',
            DateTime.now(),
            person,
          ),
        ],
      ),
    );

    DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentBadge: true,
      presentSound: true,
      // Keep iOS foreground local notification simple and reliable.
      // Rich attachments can fail silently on some devices/versions and end up
      // playing only sound without a visible banner.
      attachments: null,
      interruptionLevel: InterruptionLevel.active,
    );

    NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    final int uniqueId =
        DateTime.now().millisecondsSinceEpoch.remainder(100000);

    await _localNotificationsPlugin.show(
      uniqueId,
      title,
      body,
      notificationDetails,
      payload: data != null ? jsonEncode(data) : null,
    );
  }

  static Future<void> _requestPermissions() async {
    final messaging = FirebaseMessaging.instance;

    // iOS & Android 13+ (API 33+)
    NotificationSettings settings;
    try {
      settings = await messaging
          .requestPermission(
            alert: true,
            announcement: false,
            badge: true,
            carPlay: false,
            criticalAlert: false,
            provisional: false,
            sound: true,
          )
          .timeout(const Duration(seconds: 4));
    } catch (e) {
      print('⚠️ FCM requestPermission skipped: $e');
      return;
    }

    print(
        "🔐 FCM Notification permission status: ${settings.authorizationStatus}");

    // APNs registration after the permission prompt (required on device).
    await _registerForRemoteNotifications();

    // Android 13+ runtime permission check only.
    if (!kIsWeb && Platform.isAndroid) {
      if (await Permission.notification.isDenied ||
          await Permission.notification.isPermanentlyDenied) {
        final status = await Permission.notification.request();
        print("🔐 Android runtime notification permission status: $status");

        if (status != PermissionStatus.granted) {
          print(
              "⚠️ User did not grant Android runtime notification permission.");
        }
      }
    }
  }
}
