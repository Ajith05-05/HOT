import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:house_of_talent/app_globals.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/home/home_screen.dart';
import 'package:http/http.dart' as http;
import 'package:house_of_talent/services/notifications/notification_service.dart';
import 'package:house_of_talent/screens/profile/privacy_policy_screen.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/services/encryption_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/providers/business_type_provider.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/screens/login_and_registration/account_type_selection_screen.dart';
import 'package:house_of_talent/screens/login_and_registration/forgot_password_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/hot_logo.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isLoading = false;
  final Map<String, String> _errors = {};
  bool _hasSubmitted = false;

  @override
  void initState() {
    super.initState();
    _requestNotificationPermission();
  }

  Future<void> _requestNotificationPermission() async {
    try {
      await firebaseReady.future.timeout(const Duration(seconds: 12));
      if (Firebase.apps.isEmpty) return;

      final currentSettings =
          await FirebaseMessaging.instance.getNotificationSettings();

      if (currentSettings.authorizationStatus ==
              AuthorizationStatus.authorized ||
          currentSettings.authorizationStatus ==
              AuthorizationStatus.provisional) {
        print(
            '[FCM] Permission already granted on login screen: ${currentSettings.authorizationStatus}');
        return;
      }

      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      print(
          '[FCM] Permission requested on login screen: ${settings.authorizationStatus}');
    } catch (e) {
      print('[FCM] Permission request failed: $e');
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _getFieldError(String fieldKey) {
    switch (fieldKey) {
      case 'phone':
        final phoneNumber = _phoneController.text.trim();
        if (phoneNumber.isEmpty) {
          return 'Please enter your phone number';
        }
        if (phoneNumber.length != 10) {
          return 'Phone number must be 10 digits';
        }
        return null;

      case 'password':
        final password = _passwordController.text;
        if (password.isEmpty) {
          return 'Please enter your password';
        }
        return null;

      default:
        return null;
    }
  }

  bool _validateAllFields() {
    final fields = ['phone', 'password'];
    final Map<String, String> newErrors = {};
    for (final field in fields) {
      final error = _getFieldError(field);
      if (error != null) {
        newErrors[field] = error;
      }
    }
    setState(() {
      _errors.clear();
      _errors.addAll(newErrors);
    });
    return newErrors.isEmpty;
  }

  void _updateFieldError(String fieldKey) {
    if (!_hasSubmitted) return;
    setState(() {
      final error = _getFieldError(fieldKey);
      if (error == null) {
        _errors.remove(fieldKey);
      } else {
        _errors[fieldKey] = error;
      }
    });
  }

  void _showSnackBar(String message, {bool isError = false}) {
    AppMessenger.showSnackBar(context, 
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _logTraffic({
    required String action,
    required String endpoint,
    required dynamic payload,
    int? statusCode,
    dynamic response,
    dynamic error,
  }) {
    const encoder = JsonEncoder.withIndent('  ');
    String formatData(dynamic data) {
      if (data == null) return 'null';
      if (data is String) {
        try {
          final decoded = jsonDecode(data);
          return encoder.convert(decoded);
        } catch (_) {
          return data;
        }
      }
      try {
        return encoder.convert(data);
      } catch (_) {
        return data.toString();
      }
    }

    final String prettyPayload = formatData(payload);
    final String prettyResponse = formatData(response);

    debugPrint('════════════════════════════════════════════════════════════════');
    debugPrint('🚀 [LoginScreen] ACTION: $action');
    debugPrint('📍 ENDPOINT: $endpoint');
    debugPrint('📦 PAYLOAD:\n$prettyPayload');
    if (statusCode != null) {
      debugPrint('📊 STATUS CODE: $statusCode');
    }
    if (response != null) {
      debugPrint('📥 RESPONSE:\n$prettyResponse');
    }
    if (error != null) {
      debugPrint('❌ ERROR: $error');
    }
    debugPrint('════════════════════════════════════════════════════════════════');
  }

  Future<void> _handleLogin() async {
    setState(() {
      _hasSubmitted = true;
    });

    if (!_validateAllFields()) {
      return;
    }

    final phoneNumber = _phoneController.text.trim();
    final password = _passwordController.text.trim();

    setState(() => _isLoading = true);

    final checkUserEndpoint =
        '${PrimaryConfigData.domainName}:${ApiEndPoints.customerDetails}';
    final checkUserPayload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"phone_number": phoneNumber}
      }
    };

    _logTraffic(
      action: 'Check User Existence (Request)',
      endpoint: checkUserEndpoint,
      payload: checkUserPayload,
    );

    try {
      //Check if user exists

      final res = await UserServices.getUserDetailsByPhoneNumber(phoneNumber);
      final customerData = jsonDecode(res.body);

      _logTraffic(
        action: 'Check User Existence (Response)',
        endpoint: checkUserEndpoint,
        payload: checkUserPayload,
        statusCode: res.statusCode,
        response: customerData,
      );

      if (customerData['success'] != 1 ||
          customerData['result'] == null ||
          customerData['result']['data'] == null ||
          (customerData['result']['data'] as List).isEmpty) {
        setState(() => _isLoading = false);
        _showSnackBar(
          'No account found. Please register first.',
          isError: true,
        );
        return;
      }

      // Extract userData properly
      final List dataList = customerData['result']['data'];
      final Map<String, dynamic> userData =
          Map<String, dynamic>.from(dataList.first);

      // Attempt login
      final passwordHash = EncryptionService.hashString(password);

      final loginEndpoint =
          '${PrimaryConfigData.domainName}:${ApiEndPoints.passwordLogin}';
      final loginPayload = {
        "phone_number": phoneNumber,
        "password": passwordHash,
      };

      _logTraffic(
        action: 'Login Using Password (Request)',
        endpoint: loginEndpoint,
        payload: loginPayload,
      );

      final loginResponse =
          await UserServices.loginUsingPassword(phoneNumber, passwordHash);

      final loginData = jsonDecode(loginResponse.body);

      _logTraffic(
        action: 'Login Using Password (Response)',
        endpoint: loginEndpoint,
        payload: loginPayload,
        statusCode: loginResponse.statusCode,
        response: loginData,
      );

      if (loginData['status_code'] == 200 && loginData['success'] == 1) {
        // Save user locally
        await HiveStorageService.saveUserData(userData);
        if (loginData['access_token'] != null) {
          await HiveStorageService.saveAccessToken(
              loginData['access_token'].toString());
        }
        if (loginData['refresh_token'] != null) {
          await HiveStorageService.saveRefreshToken(
              loginData['refresh_token'].toString());
        }
        final image = userData['profile_image'];
        ref.read(profileImageProvider.notifier).setImage(image);
        // Subscription Plan
        if (userData['subscription_plan_details'] != null) {
          final subscriptionPlan =
              SubscriptionPlan.fromJson(userData['subscription_plan_details']);
          ref.read(subscriptionProvider.notifier).setPlan(subscriptionPlan);
        }

        final accountType = userData['business_type'] ?? 'customer';

        print('🔐 Login successful - Account Type: $accountType');

        ref.read(businessTypeProvider.notifier).setBusinessType(accountType);

        // _showSnackBar('Login successful!');

        // FCM Token Sync
        try {
          await PushNotificationService.syncDeviceFcmToken(
            userId: userData['id'],
            phoneNumber: userData['phone_number'],
          );
        } catch (e) {
          print('[FCM] Error syncing token on login: $e');
        }
        setState(() => _isLoading = false);
        _showSnackBar('Login successful!');
        if (mounted) {
          final Widget landing =
              AppFeatureFlags.enforceTalentProfileCompletionGate
                  ? const TalentProfileCompletionGate()
                  : const HomeScreen();
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => landing),
            (route) => false,
          );
        }
      } else {
        setState(() => _isLoading = false);
        _showSnackBar(
          loginData['message'] ?? 'Invalid credentials. Please try again.',
          isError: true,
        );
      }
    } catch (e, st) {
      _logTraffic(
        action: 'Login Error',
        endpoint: checkUserEndpoint,
        payload: checkUserPayload,
        error: e,
      );
      setState(() => _isLoading = false);
      if (e is TimeoutException) {
        _showSnackBar(
          'Connection timed out. Please check your internet connection and try again.',
          isError: true,
        );
      } else if (e is SocketException) {
        _showSnackBar(
          'Network connection error. Please verify your internet connection.',
          isError: true,
        );
      } else {
        _showSnackBar('An error occurred. Please try again.', isError: true);
      }
      print('Login error: $e');
      print(st);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenHeight = size.height;
    final screenWidth = size.width;
    final isTablet = screenWidth > 600;
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          // Main content
          SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.08),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: screenHeight * 0.04),
                    HotHeaderLogo(height: isTablet ? 72 : 56),
                    SizedBox(height: screenHeight * 0.01),

                    // Subtitle
                    GradientColorize(
                      child: Text(
                        'Connect. Collaborate. Shine',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isTablet
                              ? screenWidth * 0.03
                              : screenWidth * 0.05,
                          fontStyle: FontStyle.italic,
                        ),
                        textScaleFactor: 1.0,
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.06),

                    // Log In label
                    Text(
                      'Log In',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize:
                            isTablet ? screenWidth * 0.04 : screenWidth * 0.06,
                        fontWeight: FontWeight.w500,
                      ),
                      textScaleFactor: 1.0,
                    ),

                    SizedBox(height: screenHeight * 0.03),

                    // Email Address (Phone Number) Field
                    Text(
                      'Phone Number',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize:
                            isTablet ? screenWidth * 0.03 : screenWidth * 0.04,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      onChanged: (value) => _updateFieldError('phone'),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        prefixIcon: Icon(
                          Icons.phone_outlined,
                          color: _errors['phone'] != null
                              ? Colors.redAccent
                              : Colors.white.withOpacity(.3),
                        ),
                        hintText: 'Phone Number',
                        hintStyle: TextStyle(
                          color: Colors.grey.withOpacity(0.5),
                        ),
                        filled: true,
                        fillColor: Colors.transparent,
                        border: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: _errors['phone'] != null
                                ? Colors.redAccent
                                : Colors.white,
                          ),
                        ),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: _errors['phone'] != null
                                ? Colors.redAccent
                                : Colors.white.withOpacity(.3),
                          ),
                        ),
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: _errors['phone'] != null
                                ? Colors.redAccent
                                : AppColors.rainbowAccent,
                          ),
                        ),
                        counterText: '', // Hide character counter
                      ),
                    ),
                    if (_errors['phone'] != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _errors['phone']!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                        ),
                      ),
                    ],

                    SizedBox(height: screenHeight * 0.03),

                    // Password Field
                    Text(
                      'Password',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize:
                            isTablet ? screenWidth * 0.03 : screenWidth * 0.04,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    TextField(
                      controller: _passwordController,
                      obscureText: !_isPasswordVisible,
                      onChanged: (value) => _updateFieldError('password'),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        prefixIcon: Icon(
                          Icons.lock_outline,
                          color: _errors['password'] != null
                              ? Colors.redAccent
                              : Colors.white.withOpacity(.3),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _isPasswordVisible
                                ? Icons.visibility
                                : Icons.visibility_off,
                            color: Colors.white.withOpacity(.3),
                          ),
                          onPressed: () {
                            setState(() {
                              _isPasswordVisible = !_isPasswordVisible;
                            });
                          },
                        ),
                        hintText: '••••••••',
                        hintStyle: TextStyle(
                          color: Colors.grey.withOpacity(0.5),
                        ),
                        filled: true,
                        fillColor: Colors.transparent,
                        border: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: _errors['password'] != null
                                ? Colors.redAccent
                                : Colors.white,
                          ),
                        ),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: _errors['password'] != null
                                ? Colors.redAccent
                                : Colors.white.withOpacity(.3),
                          ),
                        ),
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: _errors['password'] != null
                                ? Colors.redAccent
                                : AppColors.rainbowAccent,
                          ),
                        ),
                      ),
                    ),
                    if (_errors['password'] != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _errors['password']!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                        ),
                      ),
                    ],

                    SizedBox(height: screenHeight * 0.015),

                    // Forgot Password link
                    Align(
                      alignment: Alignment.centerRight,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ForgotPasswordScreen(
                                initialPhoneNumber:
                                    _phoneController.text.trim(),
                              ),
                            ),
                          );
                        },
                        child: Text(
                          'Forgot Password?',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: isTablet
                                ? screenWidth * 0.022
                                : screenWidth * 0.035,
                            fontWeight: FontWeight.w500,
                          ),
                          textScaleFactor: 1.0,
                        ),
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.04),

                    // Login Button
                    Center(
                      child: SizedBox(
                        width: isTablet ? screenWidth / 1.5 : double.infinity,
                        height: isTablet
                            ? screenHeight * 0.06
                            : screenHeight * 0.07,
                        child: GradientButton(
                          onPressed: _handleLogin,
                          borderRadius: 50,
                          child: _isLoading
                              ? const GradientCircularProgressIndicator()
                              : Text(
                                  'LOGIN',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: isTablet
                                        ? screenWidth * 0.02
                                        : screenWidth * 0.035,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.5,
                                  ),
                                  textScaleFactor: 1.0,
                                ),
                        ),
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.03),

                    // Sign In link
                    Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "I'm a new user. ",
                            style: TextStyle(
                              color: Colors.grey,
                              fontSize: isTablet
                                  ? screenWidth * 0.02
                                  : screenWidth * 0.04,
                            ),
                            textScaleFactor: 1.0,
                          ),
                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const AccountTypeSelectionScreen(),
                                ),
                              );
                            },
                            child: GradientColorize(
                              child: Text(
                                'Sign Up',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isTablet
                                      ? screenWidth * 0.02
                                      : screenWidth * 0.04,
                                  fontWeight: FontWeight.bold,
                                ),
                                textScaleFactor: 1.0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.03),

                    Center(
                      child: RichText(
                        textAlign: TextAlign.center,
                        textScaleFactor: 1.0,
                        text: TextSpan(
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: isTablet
                                ? screenWidth * 0.02
                                : screenWidth * 0.03,
                          ),
                          children: [
                            TextSpan(
                              text: "By Registering, You agree to Hot's ",
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: isTablet
                                    ? screenWidth * 0.02
                                    : screenWidth * 0.03,
                              ),
                            ),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.baseline,
                              baseline: TextBaseline.alphabetic,
                              child: GradientColorize(
                                child: Text(
                                  "Terms of use",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: isTablet
                                        ? screenWidth * 0.02
                                        : screenWidth * 0.03,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            TextSpan(
                              text: " and\n",
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: isTablet
                                    ? screenWidth * 0.02
                                    : screenWidth * 0.03,
                              ),
                            ),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.baseline,
                              baseline: TextBaseline.alphabetic,
                              child: GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => PrivacyPolicyScreen(),
                                    ),
                                  );
                                },
                                child: GradientColorize(
                                  child: Text(
                                    "Privacy Policy",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: isTablet
                                          ? screenWidth * 0.02
                                          : screenWidth * 0.03,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.03),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
