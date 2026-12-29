import 'dart:async';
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
import 'package:hive/hive.dart';
import 'notification_router.dart';
import 'notification_payload_model.dart';
import 'package:house_of_talent/services/notifications/notification_storage_service.dart';
import 'package:house_of_talent/services/local_storage_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/global_variables.dart' as globals;
import 'package:house_of_talent/providers/chat_refresh_provider.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';

class PushNotificationService {
  static final FlutterLocalNotificationsPlugin _localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static final StreamController<int> _orderRefreshController =
      StreamController<int>.broadcast();

  static final StreamController<void> _prTalentsRefreshController =
      StreamController<void>.broadcast();

  /// Broadcasts the affected orderId (or eventId) whenever an order/PR status
  /// notification arrives so open screens (e.g. WorkRequestDetailScreen,
  /// TalentWorkScreen) refresh live in real time.
  static Stream<int> get orderRefreshStream => _orderRefreshController.stream;

  /// Broadcasts when a PR's `my_talents` list changes (e.g. after accepting
  /// a talent's PR request) so PRWorkScreen updates its My Talents count live.
  static Stream<void> get prTalentsRefreshStream =>
      _prTalentsRefreshController.stream;

  static void notifyPrTalentsUpdated() {
    _prTalentsRefreshController.add(null);
  }

  static void _emitOrderRefreshIfApplicable(NotificationPayload payload) {
    final type = payload.type.toLowerCase().trim();
    const orderTypes = {
      'pr_request_accepted',
      'pr_request_declined',
      'pr_assigned',
      'order_status_update',
      'order_request_accepted',
      'order_request_declined',
      'event_created',
    };
    if (!orderTypes.contains(type)) return;
    final id = payload.orderId ?? payload.eventId;
    if (id != null && id > 0) {
      print("⚡ Broadcasting live order refresh (type=$type, id=$id)");
      _orderRefreshController.add(id);
    }
  }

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
    try {
      await _iosPushChannel.invokeMethod<void>('registerForRemoteNotifications');
    } catch (_) {}
  }

  /// On iOS, FCM needs an APNS token first. Waits for the system to
  /// register with APNs; no-op on other platforms.
  ///
  /// Simulators on Apple silicon / T2 Macs (macOS 13+, Xcode 14+) get a token
  /// like a device does. Older simulator setups never do, and login awaits
  /// this, so they only wait [simulatorTimeout] instead of the full [timeout].
  static Future<String?> _waitForApnsToken({
    Duration timeout = const Duration(seconds: 20),
    Duration simulatorTimeout = const Duration(seconds: 15),
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return null;

    final messaging = FirebaseMessaging.instance;
    final deadline = DateTime.now().add(
      await _isIosSimulator() ? simulatorTimeout : timeout,
    );
    while (DateTime.now().isBefore(deadline)) {
      final apns = await messaging.getAPNSToken();
      if (apns != null && apns.isNotEmpty) return apns;
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    return messaging.getAPNSToken();
  }

  /// Returns null when APNS is not ready (e.g. a simulator on an Intel Mac or
  /// macOS < 13); otherwise the FCM token.
  static Future<String?> getFcmToken() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      final apns = await _waitForApnsToken();
      print('📱 [APNs] getAPNSToken in Dart: $apns');
      if (apns != null && apns.isNotEmpty) {
        print('✅ [APNs] Token ready in Dart: $apns');
      } else {
        print('ℹ️ [APNs] Token not yet observed in Dart getter, attempting FCM getToken directly via Native SDK...');
      }
    }

    FirebaseException? lastApnsError;
    for (var attempt = 0; attempt < 8; attempt++) {
      try {
        final token = await FirebaseMessaging.instance.getToken();
        if (token != null && token.isNotEmpty) {
          print('🔥 [FCM] Token acquired: $token');
          return token;
        }
      } on FirebaseException catch (e) {
        if (e.code != 'apns-token-not-set') rethrow;
        lastApnsError = e;
        print('⏳ [FCM] Waiting for APNs token to settle (attempt ${attempt + 1}/8)...');
        await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
      } catch (e) {
        print('⚠️ [FCM] getToken exception: $e');
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
    print(
      '⚠️ FCM getToken skipped: APNS token not available yet (${lastApnsError?.message}).',
    );
    return null;
  }

  /// Synchronizes the device's FCM token with the backend user record.
  /// Safe to call anywhere (idempotent):
  /// - on token refresh
  /// - during initialization
  /// - after login
  /// - on home screen load
  static Future<void> syncDeviceFcmToken({
    String? token,
    int? userId,
    String? phoneNumber,
  }) async {
    try {
      final fcmToken = token ?? await getFcmToken();
      if (fcmToken == null || fcmToken.isEmpty) {
        print('ℹ️ [FCM Sync] Token not available yet; skipping sync.');
        return;
      }

      final effectiveUserId = userId ?? HiveStorageService.getUserId();
      final effectivePhone = phoneNumber ?? HiveStorageService.getPhoneNumber();

      if (effectiveUserId == null ||
          effectivePhone == null ||
          effectivePhone.isEmpty) {
        print('ℹ️ [FCM Sync] User not logged in yet; token will sync after login.');
        return;
      }

      final existingResp =
          await UserServices.getUserDetailsByPhoneNumber(effectivePhone);
      final existing = jsonDecode(existingResp.body);

      if (existing['success'] == 1 &&
          existing['result'] != null &&
          existing['result']['data'] != null &&
          (existing['result']['data'] as List).isNotEmpty) {
        final existingUser =
            Map<String, dynamic>.from(existing['result']['data'][0]);
        final dynamic existingTokensRaw = existingUser['fcm_devicetoken'];

        List<String> tokens = [];
        if (existingTokensRaw == null) {
          tokens = [fcmToken];
        } else if (existingTokensRaw is List) {
          tokens = existingTokensRaw.map((e) => e.toString()).toList();
          if (!tokens.contains(fcmToken)) {
            tokens.add(fcmToken);
          } else {
            print('✅ [FCM Sync] Token is already registered with backend.');
            return;
          }
        } else if (existingTokensRaw is String) {
          tokens = [existingTokensRaw];
          if (!tokens.contains(fcmToken)) {
            tokens.add(fcmToken);
          } else {
            print('✅ [FCM Sync] Token is already registered with backend.');
            return;
          }
        }

        if (tokens.isNotEmpty) {
          print('🚀 [FCM Sync] Uploading device FCM token for user $effectiveUserId...');
          final resp = await UserServices.updateUserDetails(
            payload: {"fcm_devicetoken": tokens},
            userId: effectiveUserId,
          );
          print(
              '✅ [FCM Sync] Update response: ${resp.statusCode} ${resp.reasonPhrase}');
        }
      }
    } on SocketException catch (e) {
      print('⚠️ [FCM Sync] Skipped (network unavailable): $e');
    } on http.ClientException catch (e) {
      print('⚠️ [FCM Sync] Skipped (client error): $e');
    } catch (e) {
      print('⚠️ [FCM Sync] Error: $e');
    }
  }

  /// On iOS an FCM message that carries an `aps.alert` is displayed by the
  /// system itself, so also posting a local notification would duplicate it.
  static bool _isShownBySystem(RemoteMessage message) =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.iOS &&
      message.notification != null;

  static Map<String, dynamic>? _lastForegroundMessageData;
  static ProviderContainer? _container;
  static bool _initialLaunchHandled = false;
  static const String _placeholderAssetPath = 'assets/images/placeholder.png';

  static String _resolveUserType(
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

    final hiveType =
        (HiveStorageService.getBusinessType() ?? '').trim().toLowerCase();
    if (hiveType == 'customer' || hiveType == 'talent' || hiveType == 'pr') {
      return hiveType;
    }

    if (HiveStorageService.getProductId() != null) {
      return 'talent';
    }
    if (HiveStorageService.getPRId() != null) {
      return 'pr';
    }
    return 'customer';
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

    // If this chat is already open, refresh instead of pushing again.
    bool isSameChat = false;
    if (payload.orderId != null &&
        globals.currentlyOpenOrderId == payload.orderId) {
      final incomingIsPrivate = payload.chatType == 'talent_pr';
      if (globals.currentlyIsPrivate == incomingIsPrivate) {
        isSameChat = true;
      }
    }

    if (isSameChat && _container != null) {
      print(
          "⚡ $where tapped for already open chat. Refreshing messages for Order ID: ${payload.orderId}");
      clearChatNotifications(
        orderId: payload.orderId,
        senderName: payload.senderName,
      );

      _emitOrderRefreshIfApplicable(payload);
      final notifier = _container!.read(chatRefreshProvider.notifier);
      notifier.state = null;
      notifier.state = payload.orderId;
      return;
    }

    clearChatNotifications(
      orderId: payload.orderId,
      senderName: payload.senderName,
    );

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
        AndroidInitializationSettings('@drawable/ic_stat_notification');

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

    final androidPlugin = _localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        'chat_messages',
        'Chat Messages',
        description: 'Notifications for chat messages and event updates',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );
      await androidPlugin.createNotificationChannel(channel);
    }

    Future<void> handleLaunchDetails({required String where}) async {
      if (_initialLaunchHandled) return;
      final launchDetails =
          await _localNotificationsPlugin.getNotificationAppLaunchDetails();
      final launchPayload = launchDetails?.notificationResponse?.payload;
      if (launchPayload == null || launchPayload.isEmpty) return;
      try {
        _initialLaunchHandled = true;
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
      syncDeviceFcmToken(token: token);
    });

    // Get FCM token off the critical path so missing APNS cannot delay launch.
    Future<void>(() async {
      try {
        final token = await getFcmToken();
        print("🔥 FCM Token: $token");
        if (token != null && token.isNotEmpty) {
          await syncDeviceFcmToken(token: token);
        }
      } catch (e) {
        print("⚠️ FCM Token fetch failed: $e");
      }
    });

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (!HiveStorageService.isLoggedIn()) {
        print('ℹ️ [FCM onMessage] Suppressed foreground notification: user is logged out.');
        return;
      }
      _logRemoteMessage(message, where: 'onMessage');
      final payload = NotificationPayload.fromMap(message.data);
      _logPayload(payload, where: 'onMessage');

      // Broadcast live refresh for order / PR status notifications immediately.
      _emitOrderRefreshIfApplicable(payload);

      // SAME CHAT = same orderId AND same private/group flag.
      // Use the explicit chat_type to derive private (matching NotificationRouter logic).
      bool isSameChat = false;
      if (payload.type == 'chat' &&
          globals.currentlyOpenOrderId == payload.orderId) {
        final incomingIsPrivate = payload.chatType == 'talent_pr';
        if (globals.currentlyIsPrivate == incomingIsPrivate) {
          isSameChat = true;
        }
      }

      if (isSameChat) {
        // Chat window is already visible: just refresh messages, no banner.
        clearChatNotifications(
          orderId: payload.orderId,
          senderName: payload.senderName,
        );
        if (_container != null) {
          print("⚡ Triggering chat refresh for Order ID: ${payload.orderId}");
          final notifier = _container!.read(chatRefreshProvider.notifier);
          notifier.state = null;
          notifier.state = payload.orderId;
        }
        return;
      }

      if (_isShownBySystem(message)) return;

      // Chat is NOT open:
      // Data-only FCM → we are responsible for showing ONE local notification
      // on both iOS and Android.
      if (payload.type.isNotEmpty || message.notification != null) {
        final title = message.notification?.title ??
            message.data['title']?.toString() ??
            (payload.senderName.isNotEmpty ? payload.senderName : 'House of Talent');
        final body = message.notification?.body ??
            message.data['body']?.toString() ??
            message.data['message']?.toString() ??
            (payload.orderNumber.isNotEmpty ? payload.orderNumber : '');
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

      clearChatNotifications(
        orderId: payload.orderId,
        senderName: payload.senderName,
      );

      _emitOrderRefreshIfApplicable(payload);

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
        if (_initialLaunchHandled) return;
        _initialLaunchHandled = true;

        _logRemoteMessage(initialMessage, where: 'initialMessage');
        final payload = NotificationPayload.fromMap(initialMessage.data);
        _logPayload(payload, where: 'initialMessage');
        final currentUserType = _resolveUserType(
          await LocalStorageService.getCurrentBusinessType(),
          payload,
        );
        print('👤 userType[initialMessage]=$currentUserType');
        if (currentUserType == null) return;

        clearChatNotifications(
          orderId: payload.orderId,
          senderName: payload.senderName,
        );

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

    if (_isShownBySystem(message)) return;

    // Suppress background notifications if user is logged out
    try {
      if (Hive.isBoxOpen('houseOfTalentBox')) {
        final box = Hive.box('houseOfTalentBox');
        final phone = box.get('phone_number');
        final loginId = box.get('login_id');
        if (phone == null ||
            phone.toString().isEmpty ||
            loginId == null ||
            loginId.toString().isEmpty) {
          print(
              'ℹ️ [FCM background] Suppressed background notification: user is logged out.');
          return;
        }
      }
    } catch (_) {}

    // Data-only or notification messages: we own notifications for all types.
    if (payload.type.isNotEmpty || message.notification != null) {
      final title = message.notification?.title ??
          message.data['title']?.toString() ??
          (payload.senderName.isNotEmpty ? payload.senderName : 'House of Talent');
      final body = message.notification?.body ??
          message.data['body']?.toString() ??
          message.data['message']?.toString() ??
          (payload.orderNumber.isNotEmpty ? payload.orderNumber : '');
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
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 4));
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

  static final Map<String, List<Message>> _activeChatMessages = {};

  static String _getChatConversationKey(
      Map<String, dynamic>? data, String fallbackTitle) {
    final orderId = (data?['order_id'] ?? '').toString().trim();
    final chatType = (data?['chat_type'] ?? '').toString().trim().toLowerCase();
    final isGroup = chatType == 'group' ||
        (data?['is_group']?.toString() == 'true') ||
        (data?['notification_type']?.toString().toLowerCase().contains('group') == true) ||
        (data?['flow_type']?.toString().toLowerCase().contains('group') == true);

    // Group chat: unified key so all members' messages share a single banner!
    if (isGroup) {
      if (orderId.isNotEmpty && orderId != '0') {
        return 'chat_group_$orderId';
      }
      final groupName = (data?['user_event_name'] ?? data?['order_number'] ?? data?['event_name'] ?? fallbackTitle).toString().trim();
      return 'chat_group_${groupName.isNotEmpty ? groupName.toLowerCase() : 'general'}';
    }

    // Direct / order chat
    if (orderId.isNotEmpty && orderId != '0') {
      return 'chat_order_$orderId';
    }

    final senderName =
        (data?['sender_name'] ?? data?['title'] ?? fallbackTitle).toString().trim();
    if (senderName.isNotEmpty && !senderName.toLowerCase().contains('house of talent')) {
      return 'chat_${senderName.toLowerCase()}';
    }
    return 'chat_general';
  }

  static int _getChatNotificationId(String conversationKey) {
    return conversationKey.hashCode.abs() % 1000000;
  }

  /// Cancels active chat notifications and clears message history for a given chat/sender.
  static Future<void> clearChatNotifications({
    int? orderId,
    String? senderName,
    String? contactName,
  }) async {
    try {
      final name = (senderName ?? contactName ?? '').trim().toLowerCase();
      final keysToRemove = <String>[];
      for (final key in _activeChatMessages.keys) {
        if (orderId != null && key.contains('$orderId')) {
          keysToRemove.add(key);
        } else if (name.isNotEmpty && key.toLowerCase().contains(name)) {
          keysToRemove.add(key);
        }
      }
      for (final key in keysToRemove) {
        _activeChatMessages.remove(key);
        final id = _getChatNotificationId(key);
        await _localNotificationsPlugin.cancel(id);
      }
      if (orderId != null) {
        final id1 = _getChatNotificationId('chat_$orderId');
        final id2 = _getChatNotificationId('chat_group_$orderId');
        final id3 = _getChatNotificationId('chat_order_$orderId');
        await _localNotificationsPlugin.cancel(id1);
        await _localNotificationsPlugin.cancel(id2);
        await _localNotificationsPlugin.cancel(id3);
      }
    } catch (e) {
      print('⚠️ Error clearing chat notifications: $e');
    }
  }

  static Future<void> _showNotification(
      {String? title,
      String? body,
      String? imageUrl,
      Map<String, dynamic>? data}) async {
    final resolvedTitle =
        (title ?? data?['title'] ?? data?['sender_name'] ?? 'House of Talent')
            .toString()
            .trim();
    final resolvedBody = (body ??
            data?['body'] ??
            data?['message'] ??
            data?['order_number'] ??
            data?['user_event_name'] ??
            '')
        .toString()
        .trim();

    print('📬 Showing local notification: $resolvedTitle - $resolvedBody');

    // Save notification to local history for NotificationScreen
    try {
      await NotificationStorageService.saveNotification(
        title: resolvedTitle,
        body: resolvedBody,
        imageUrl: imageUrl,
        data: data,
      );
    } catch (e) {
      debugPrint('⚠️ Error caching notification in history: $e');
    }

    String? largeIconPath;

    if (imageUrl != null && imageUrl.isNotEmpty) {
      largeIconPath =
          await _downloadAndSaveFile(imageUrl, 'notification_large_icon');
    }

    // If download fails for the provided image or imageUrl was null, try the local placeholder
    largeIconPath ??= await _getPlaceholderPath();

    final chatType = (data?['chat_type'] ?? '').toString().trim().toLowerCase();
    final isGroup = chatType == 'group' ||
        (data?['is_group']?.toString() == 'true') ||
        (data?['notification_type']?.toString().toLowerCase().contains('group') == true) ||
        (data?['flow_type']?.toString().toLowerCase().contains('group') == true);

    final isChat = isGroup ||
        data?['notification_type'] == 'chat' ||
        data?['type'] == 'chat' ||
        data?['chat_type'] == 'customer_talent' ||
        data?['chat_type'] == 'talent_pr' ||
        data?['chat_type'] == 'customer_pr';

    final String conversationKey =
        isChat ? _getChatConversationKey(data, resolvedTitle) : '';
    // Single stable notification ID per conversation so multiple incoming messages
    // from group chats or direct chats update the single notification banner instead of spawning duplicates.
    final int notificationId = isChat
        ? _getChatNotificationId(conversationKey)
        : (DateTime.now().millisecondsSinceEpoch.remainder(100000) + 1000000);

    // Group title & sender resolution for clean single-banner presentation
    final String groupTitle = (data?['user_event_name'] ??
            data?['order_number'] ??
            data?['event_name'] ??
            'Group Chat')
        .toString()
        .trim();

    final String senderName = (data?['sender_name'] ??
            data?['customer_name'] ??
            data?['name'] ??
            (isGroup && resolvedTitle != groupTitle ? resolvedTitle : ''))
        .toString()
        .trim();

    final String displayTitle =
        (isGroup && groupTitle.isNotEmpty) ? groupTitle : resolvedTitle;

    final String displayBody =
        (isGroup && senderName.isNotEmpty && !resolvedBody.startsWith('$senderName:'))
            ? '$senderName: $resolvedBody'
            : resolvedBody;

    StyleInformation? styleInformation;
    if (isChat) {
      final person = Person(
        name: senderName.isNotEmpty
            ? senderName
            : (resolvedTitle.isNotEmpty ? resolvedTitle : 'House of Talent'),
        icon: largeIconPath != null
            ? BitmapFilePathAndroidIcon(largeIconPath)
            : null,
        important: true,
      );

      final newMessage = Message(
        resolvedBody.isNotEmpty ? resolvedBody : 'New message',
        DateTime.now(),
        person,
      );

      final history = _activeChatMessages.putIfAbsent(
        conversationKey,
        () => <Message>[],
      );
      history.add(newMessage);
      if (history.length > 20) {
        history.removeRange(0, history.length - 20);
      }

      styleInformation = MessagingStyleInformation(
        person,
        conversationTitle:
            (isGroup && groupTitle.isNotEmpty) ? groupTitle : null,
        groupConversation: isGroup,
        messages: List<Message>.from(history),
      );
    } else {
      styleInformation = BigTextStyleInformation(
        resolvedBody,
        contentTitle: resolvedTitle,
      );
    }

    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'chat_messages',
      'Chat Messages',
      channelDescription: 'Notifications for chat messages and event updates',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      icon: '@drawable/ic_stat_notification',
      color: const Color(0xFFD4AF37),
      largeIcon:
          largeIconPath != null ? FilePathAndroidBitmap(largeIconPath) : null,
      styleInformation: styleInformation,
      groupKey: isChat ? 'com.house_of_talent.chat_messages' : null,
      onlyAlertOnce: false,
    );

    final DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentBadge: true,
      presentSound: true,
      attachments: null,
      interruptionLevel: InterruptionLevel.active,
      threadIdentifier: isChat ? conversationKey : null,
    );

    final NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    try {
      await _localNotificationsPlugin.show(
        notificationId,
        displayTitle,
        displayBody,
        notificationDetails,
        payload: data != null ? jsonEncode(data) : null,
      );
    } catch (e) {
      print('⚠️ Failed to show stylized notification ($e). Falling back to basic notification.');
      await _localNotificationsPlugin.show(
        notificationId,
        displayTitle,
        displayBody,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'chat_messages',
            'Chat Messages',
            importance: Importance.max,
            priority: Priority.high,
            icon: '@drawable/ic_stat_notification',
            color: Color(0xFFD4AF37),
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentSound: true,
          ),
        ),
        payload: data != null ? jsonEncode(data) : null,
      );
    }
  }

  static Future<void> _requestPermissions() async {
    final messaging = FirebaseMessaging.instance;

    // iOS & Android 13+ (API 33+)
    NotificationSettings settings;
    try {
      settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );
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

  /// Displays an instant local test notification banner (useful for simulator & physical device debugging)
  static Future<void> showTestNotification({
    String title = 'Test Push Notification',
    String body = 'Testing notification banner display in House of Talent',
  }) async {
    await _showNotification(
      title: title,
      body: body,
      data: {
        'notification_type': 'test',
        'title': title,
        'body': body,
      },
    );
  }

  /// Schedules a local test notification after [delaySeconds] seconds.
  /// Tap button -> Press home / lock device -> Watch notification appear on lock screen / banner!
  static Future<void> scheduleTestNotification({
    int delaySeconds = 5,
    String title = 'Background Test Notification',
    String body = 'This banner appeared while app is in background! 🎉',
  }) async {
    Future.delayed(Duration(seconds: delaySeconds), () async {
      await showTestNotification(title: title, body: body);
    });
  }

  /// Triggers a test push notification from backend to a user ID.
  static Future<bool> sendBackendTestNotification({
    required int userId,
    String title = 'Backend FCM Test Notification',
    String body = 'Hello from House of Talent backend! Push delivered successfully.',
  }) async {
    try {
      final payload = {
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"id": userId},
          "payload": {
            "title": title,
            "body": body,
            "type": "test",
            "message": body,
            "timestamp": DateTime.now().toIso8601String(),
            "notification_type": "test",
            "sender_name": "House of Talent Test",
          }
        },
      };

      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      print("📡 Backend test push response: ${response.statusCode} ${response.body}");
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print("🚨 Backend test push failed: $e");
      return false;
    }
  }
}
