import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/home/home_screen.dart';
import 'package:http/http.dart' as http;
import 'package:house_of_talent/services/notifications/notification_service.dart';
import 'package:house_of_talent/screens/profile/privacy_policy_screen.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/services/encryption_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/providers/business_type_provider.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/screens/login_and_registration/account_type_selection_screen.dart';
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

  void _showSnackBar(String message, {bool isError = false}) {
    AppMessenger.showSnackBar(context, 
      SnackBar(
        duration: Duration(seconds: 1),
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleLogin() async {
    final phoneNumber = _phoneController.text.trim();
    final password = _passwordController.text.trim();

    if (phoneNumber.isEmpty) {
      _showSnackBar('Please enter your phone number', isError: true);
      return;
    }

    if (phoneNumber.length != 10) {
      _showSnackBar('Phone number must be 10 digits', isError: true);
      return;
    }

    if (password.isEmpty) {
      _showSnackBar('Please enter your password', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      //Check if user exists

      final res = await UserServices.getUserDetailsByPhoneNumber(phoneNumber);
      final customerData = jsonDecode(res.body);

      if (customerData['success'] != 1 ||
          customerData['result'] == null ||
          customerData['result']['data'] == null ||
          (customerData['result']['data'] as List).isEmpty) {
        setState(() => _isLoading = false);

        _showSnackBar(
          'No account found. Please register first.',
          isError: true,
        );

        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const AccountTypeSelectionScreen(),
            ),
          );
        }
        return;
      }

      // Extract userData properly
      final List dataList = customerData['result']['data'];
      final Map<String, dynamic> userData =
          Map<String, dynamic>.from(dataList.first);

      // Attempt login
      final passwordHash = EncryptionService.hashString(password);

      final loginResponse =
          await UserServices.loginUsingPassword(phoneNumber, passwordHash);

      final loginData = jsonDecode(loginResponse.body);

      if (loginData['status_code'] == 200 && loginData['success'] == 1) {
        // Save user locally
        await HiveStorageService.saveUserData(userData);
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
          final currentFcmToken = await PushNotificationService.getFcmToken();

          print('[FCM] getToken → $currentFcmToken');

          if (currentFcmToken != null && currentFcmToken.isNotEmpty) {
            final phone = userData['phone_number'];
            final userId = userData['id'];

            final existingResp =
                await UserServices.getUserDetailsByPhoneNumber(phone);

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
                tokens = [currentFcmToken];
              } else if (existingTokensRaw is List) {
                tokens = existingTokensRaw.map((e) => e.toString()).toList();

                if (!tokens.contains(currentFcmToken)) {
                  tokens.add(currentFcmToken);
                } else {
                  tokens = [];
                }
              } else if (existingTokensRaw is String) {
                tokens = [existingTokensRaw];

                if (!tokens.contains(currentFcmToken)) {
                  tokens.add(currentFcmToken);
                } else {
                  tokens = [];
                }
              }

              if (tokens.isNotEmpty) {
                print('[FCM] Updating fcm_devicetoken: $tokens');

                final resp = await UserServices.updateUserDetails(
                  payload: {"fcm_devicetoken": tokens},
                  userId: userId,
                );

                print(
                    '[FCM] Update response: ${resp.statusCode} ${resp.reasonPhrase}');
              }
            }
          }
        } on SocketException catch (e) {
          // Token sync is best-effort; login should continue when API is unreachable.
          print('[FCM] Token sync skipped (network unavailable): $e');
        } on http.ClientException catch (e) {
          // Handles wrapped socket-level failures from package:http.
          print('[FCM] Token sync skipped (client/network error): $e');
        } catch (e) {
          print('[FCM] Error syncing token: $e');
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
        _showSnackBar('Invalid credentials. Please try again.', isError: true);
      }
    } catch (e, st) {
      setState(() => _isLoading = false);
      print('Login error: $e');
      print(st);
      _showSnackBar('An error occurred. Please try again.', isError: true);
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
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.phone_outlined,
                            color: Colors.white.withOpacity(.3)),
                        hintText: 'Phone Number',
                        hintStyle: TextStyle(
                          color: Colors.grey.withOpacity(0.5),
                        ),
                        filled: true,
                        fillColor: Colors.transparent,
                        border: const UnderlineInputBorder(
                          borderSide: BorderSide(color: Colors.white),
                        ),
                        enabledBorder: UnderlineInputBorder(
                          borderSide:
                              BorderSide(color: Colors.white.withOpacity(.3)),
                        ),
                        focusedBorder: const UnderlineInputBorder(
                          borderSide:
                              BorderSide(color: AppColors.rainbowAccent),
                        ),
                        counterText: '', // Hide character counter
                      ),
                    ),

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
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.lock_outline,
                            color: Colors.white.withOpacity(.3)),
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
                        border: const UnderlineInputBorder(
                          borderSide: BorderSide(color: Colors.white),
                        ),
                        enabledBorder: UnderlineInputBorder(
                          borderSide:
                              BorderSide(color: Colors.white.withOpacity(.3)),
                        ),
                        focusedBorder: const UnderlineInputBorder(
                          borderSide:
                              BorderSide(color: AppColors.rainbowAccent),
                        ),
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.06),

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
