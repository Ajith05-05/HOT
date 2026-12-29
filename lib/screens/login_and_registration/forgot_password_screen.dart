import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/login_and_registration/login_screen.dart';
import 'package:house_of_talent/services/encryption_service.dart';
import 'package:house_of_talent/services/otp_services.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/hot_logo.dart';
import 'package:house_of_talent/widgets/pin_put.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  final String? initialPhoneNumber;

  const ForgotPasswordScreen({
    super.key,
    this.initialPhoneNumber,
  });

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _isNewPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;

  bool _isOtpSent = false;
  bool _isOtpVerified = false;
  bool _isLoading = false;

  String _enteredOtp = '';
  bool _otpStatus = true;

  int? _userId;

  Timer? _countdownTimer;
  Duration _timerDuration = const Duration(seconds: 60);
  bool _canResendOtp = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialPhoneNumber != null &&
        widget.initialPhoneNumber!.trim().length == 10) {
      _phoneController.text = widget.initialPhoneNumber!.trim();
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    AppMessenger.showSnackBar(
      context,
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _startTimer() {
    _countdownTimer?.cancel();
    setState(() {
      _timerDuration = const Duration(seconds: 60);
      _canResendOtp = false;
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_timerDuration.inSeconds > 0) {
          _timerDuration = Duration(seconds: _timerDuration.inSeconds - 1);
        } else {
          _canResendOtp = true;
          timer.cancel();
        }
      });
    });
  }

  void _stopTimer() {
    _countdownTimer?.cancel();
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

    debugPrint(
        '════════════════════════════════════════════════════════════════');
    debugPrint('🚀 [ForgotPassword] ACTION: $action');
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
    debugPrint(
        '════════════════════════════════════════════════════════════════');
  }

  Future<void> _handleSendOtp() async {
    final phoneNumber = _phoneController.text.trim();

    if (phoneNumber.isEmpty) {
      _showSnackBar('Please enter your phone number', isError: true);
      return;
    }

    if (phoneNumber.length != 10) {
      _showSnackBar('Phone number must be 10 digits', isError: true);
      return;
    }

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
      action: 'Check User By Phone (Request)',
      endpoint: checkUserEndpoint,
      payload: checkUserPayload,
    );

    try {
      // 1. Verify user exists
      final res = await UserServices.getUserDetailsByPhoneNumber(phoneNumber);
      final customerData = jsonDecode(res.body);

      _logTraffic(
        action: 'Check User By Phone (Response)',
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
          'No account found with this phone number. Please check and try again.',
          isError: true,
        );
        return;
      }

      final List dataList = customerData['result']['data'];
      final Map<String, dynamic> userData =
          Map<String, dynamic>.from(dataList.first);
      _userId = userData['id'];

      // 2. Generate and send OTP
      final otpEndpoint =
          '${PrimaryConfigData.domainName}:${ApiEndPoints.otpGenerate}';
      final otpPayload = {
        "domain_name": PrimaryConfigData.domainName,
        "data": {
          "otp": {
            "countrycode": "+91",
            "mobile": phoneNumber,
            "otppurpose": "login"
          }
        }
      };

      _logTraffic(
        action: 'Generate OTP (Request)',
        endpoint: otpEndpoint,
        payload: otpPayload,
      );

      final otpResponse = await OtpServices.generateOtp(phoneNumber);
      final otpData = jsonDecode(otpResponse.body);

      _logTraffic(
        action: 'Generate OTP (Response)',
        endpoint: otpEndpoint,
        payload: otpPayload,
        statusCode: otpResponse.statusCode,
        response: otpData,
      );

      setState(() => _isLoading = false);

      if (otpData['success'] == 1) {
        setState(() {
          _isOtpSent = true;
          _enteredOtp = '';
          _otpStatus = true;
        });
        _startTimer();
        _showSnackBar('OTP sent successfully to +91 $phoneNumber');
      } else {
        _showSnackBar(
          otpData['message'] ?? 'Failed to send OTP. Please try again.',
          isError: true,
        );
      }
    } catch (e) {
      _logTraffic(
        action: 'Send OTP Error',
        endpoint: checkUserEndpoint,
        payload: checkUserPayload,
        error: e,
      );
      setState(() => _isLoading = false);
      if (e is TimeoutException) {
        _showSnackBar(
          'Connection timed out. Please check your internet connection.',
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
    }
  }

  Future<void> _handleResendOtp() async {
    if (!_canResendOtp || _isLoading) return;
    await _handleSendOtp();
  }

  Future<void> _handleVerifyOtp() async {
    final phoneNumber = _phoneController.text.trim();

    if (_enteredOtp.length != 5) {
      setState(() => _otpStatus = false);
      _showSnackBar('Please enter complete 5-digit OTP', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    final verifyEndpoint =
        '${PrimaryConfigData.domainName}:${ApiEndPoints.verifyOtp}';
    final verifyPayload = {
      "domain_name": PrimaryConfigData.domainName,
      "data": {
        "otp": {
          "mobile": phoneNumber,
          "userotp": _enteredOtp,
        }
      }
    };

    _logTraffic(
      action: 'Verify OTP (Request)',
      endpoint: verifyEndpoint,
      payload: verifyPayload,
    );

    try {
      final result = await OtpServices.verfiyOtp(phoneNumber, _enteredOtp);
      final verifyOtp = jsonDecode(result.body);

      _logTraffic(
        action: 'Verify OTP (Response)',
        endpoint: verifyEndpoint,
        payload: verifyPayload,
        statusCode: result.statusCode,
        response: verifyOtp,
      );

      setState(() => _isLoading = false);

      if (verifyOtp['success'] == 1) {
        _stopTimer();
        setState(() {
          _isOtpVerified = true;
          _otpStatus = true;
        });
        _showSnackBar('OTP verified successfully!');
      } else {
        setState(() => _otpStatus = false);
        _showSnackBar(
          verifyOtp['message'] ?? 'Invalid OTP. Please try again.',
          isError: true,
        );
      }
    } catch (e) {
      _logTraffic(
        action: 'Verify OTP Error',
        endpoint: verifyEndpoint,
        payload: verifyPayload,
        error: e,
      );
      setState(() => _isLoading = false);
      _showSnackBar('Error verifying OTP. Please try again.', isError: true);
    }
  }

  Future<void> _handleResetPassword() async {
    final newPassword = _newPasswordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (newPassword.isEmpty) {
      _showSnackBar('Please enter your new password', isError: true);
      return;
    }

    if (newPassword.length < 6) {
      _showSnackBar('Password must be at least 6 characters', isError: true);
      return;
    }

    if (confirmPassword.isEmpty) {
      _showSnackBar('Please confirm your new password', isError: true);
      return;
    }

    if (newPassword != confirmPassword) {
      _showSnackBar('Passwords do not match', isError: true);
      return;
    }

    if (_userId == null) {
      _showSnackBar('User information missing. Please try again.',
          isError: true);
      return;
    }

    setState(() => _isLoading = true);

    final resetEndpoint =
        '${PrimaryConfigData.domainName}:${ApiEndPoints.resetPassword}';
    final hashedPassword = EncryptionService.hashString(confirmPassword);
    final resetPayload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": {
        "password_details": {
          "new_password": hashedPassword,
        }
      },
      "extras": {
        "find": {
          "id": _userId,
        }
      }
    };

    _logTraffic(
      action: 'Reset Password (Request)',
      endpoint: resetEndpoint,
      payload: resetPayload,
    );

    try {
      final response =
          await UserServices.resetUserPassword(hashedPassword, _userId!);
      final updateData = jsonDecode(response.body);

      _logTraffic(
        action: 'Reset Password (Response)',
        endpoint: resetEndpoint,
        payload: resetPayload,
        statusCode: response.statusCode,
        response: updateData,
      );

      if (updateData['success'] == 1) {
        // Reset login ID session token
        try {
          final newLoginID = UserServices.generateLoginID();
          final updateLoginIdEndpoint =
              '${PrimaryConfigData.domainName}:${ApiEndPoints.customerUpdate}';
          final updateLoginIdPayload = {
            "domain_name": PrimaryConfigData.domainName,
            "user_id": PrimaryConfigData.userId,
            "payload": {'login_id': newLoginID},
            "extras": {
              "find": {'id': _userId!}
            }
          };

          _logTraffic(
            action: 'Update Login ID (Request)',
            endpoint: updateLoginIdEndpoint,
            payload: updateLoginIdPayload,
          );

          final updateResult = await UserServices.updateUserDetails(
            payload: {'login_id': newLoginID},
            userId: _userId!,
          );
          final updateBody = jsonDecode(updateResult.body);

          _logTraffic(
            action: 'Update Login ID (Response)',
            endpoint: updateLoginIdEndpoint,
            payload: updateLoginIdPayload,
            statusCode: updateResult.statusCode,
            response: updateBody,
          );
        } catch (e) {
          debugPrint('Error updating login id on password reset: $e');
        }

        setState(() => _isLoading = false);

        if (mounted) {
          _showSnackBar('Password changed successfully! Please log in.');
          // Navigate back to LoginScreen
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          );
        }
      } else {
        setState(() => _isLoading = false);
        _showSnackBar(
          updateData['message'] ??
              'Failed to reset password. Please try again.',
          isError: true,
        );
      }
    } catch (e) {
      _logTraffic(
        action: 'Reset Password Error',
        endpoint: resetEndpoint,
        payload: resetPayload,
        error: e,
      );
      setState(() => _isLoading = false);
      _showSnackBar('Error resetting password. Please try again.',
          isError: true);
    }
  }

  void _onBackTapped() {
    if (_isOtpVerified) {
      // If on change password step, allow going back to OTP or confirm exit
      setState(() {
        _isOtpVerified = false;
        _isOtpSent = false;
        _stopTimer();
      });
    } else if (_isOtpSent) {
      // If on OTP step, return to phone number step
      setState(() {
        _isOtpSent = false;
        _stopTimer();
      });
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenHeight = size.height;
    final screenWidth = size.width;
    final isTablet = screenWidth > 600;

    String strDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = strDigits(_timerDuration.inMinutes.remainder(60));
    final seconds = strDigits(_timerDuration.inSeconds.remainder(60));

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        toolbarHeight:
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
        elevation: 0,
        backgroundColor: Colors.transparent,
        leadingWidth: AppBarCircularBackLeading.leadingWidth(screenWidth),
        leading: AppBarCircularBackLeading(
          onTap: _onBackTapped,
        ),
      ),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.08),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: screenHeight * 0.02),
                  HotHeaderLogo(height: isTablet ? 72 : 56),
                  SizedBox(height: screenHeight * 0.01),
                  GradientColorize(
                    child: Text(
                      'Connect. Collaborate. Shine',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize:
                            isTablet ? screenWidth * 0.03 : screenWidth * 0.05,
                        fontStyle: FontStyle.italic,
                      ),
                      textScaleFactor: 1.0,
                    ),
                  ),
                  SizedBox(height: screenHeight * 0.04),

                  // Step progression pills
                  _buildStepIndicator(screenWidth, isTablet),
                  SizedBox(height: screenHeight * 0.04),

                  // Step 1: Enter Mobile Number
                  if (!_isOtpSent) ...[
                    Text(
                      'Forgot Password',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize:
                            isTablet ? screenWidth * 0.04 : screenWidth * 0.06,
                        fontWeight: FontWeight.w500,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    Text(
                      'Enter your registered mobile number to receive a verification OTP.',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: isTablet
                            ? screenWidth * 0.022
                            : screenWidth * 0.036,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.04),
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
                        prefixIcon: Icon(
                          Icons.phone_outlined,
                          color: Colors.white.withOpacity(.3),
                        ),
                        prefixText: '+91 ',
                        prefixStyle: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                        hintText: 'Enter 10-digit number',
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
                        counterText: '',
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.06),
                    Center(
                      child: SizedBox(
                        width: isTablet ? screenWidth / 1.5 : double.infinity,
                        height: isTablet
                            ? screenHeight * 0.06
                            : screenHeight * 0.07,
                        child: GradientButton(
                          onPressed: _isLoading ? null : _handleSendOtp,
                          borderRadius: 50,
                          child: _isLoading
                              ? const GradientCircularProgressIndicator()
                              : Text(
                                  'SEND OTP',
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
                  ],

                  // Step 2: Verify OTP
                  if (_isOtpSent && !_isOtpVerified) ...[
                    Text(
                      'Verify OTP',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize:
                            isTablet ? screenWidth * 0.04 : screenWidth * 0.06,
                        fontWeight: FontWeight.w500,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    Text(
                      'Enter the 5-digit verification code sent to',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: isTablet
                            ? screenWidth * 0.022
                            : screenWidth * 0.036,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.005),
                    Row(
                      children: [
                        Text(
                          '+91 ${_phoneController.text.trim()}',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isTablet
                                ? screenWidth * 0.024
                                : screenWidth * 0.04,
                            fontWeight: FontWeight.bold,
                          ),
                          textScaleFactor: 1.0,
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: () {
                            _stopTimer();
                            setState(() {
                              _isOtpSent = false;
                              _enteredOtp = '';
                              _otpStatus = true;
                            });
                          },
                          child: GradientColorize(
                            child: Text(
                              'Change Number',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isTablet
                                    ? screenWidth * 0.02
                                    : screenWidth * 0.035,
                                fontWeight: FontWeight.bold,
                                decoration: TextDecoration.underline,
                              ),
                              textScaleFactor: 1.0,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: screenHeight * 0.04),
                    Center(
                      child: PinPut(
                        enabled: !_isLoading,
                        sendOtp: (otp) {
                          setState(() {
                            _enteredOtp = otp;
                            _otpStatus = true;
                          });
                        },
                        otpStatus: _otpStatus,
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.025),
                    Center(
                      child: _canResendOtp
                          ? GestureDetector(
                              onTap: _isLoading ? null : _handleResendOtp,
                              child: GradientColorize(
                                child: Text(
                                  'Resend OTP',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: isTablet
                                        ? screenWidth * 0.02
                                        : screenWidth * 0.038,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textScaleFactor: 1.0,
                                ),
                              ),
                            )
                          : Text(
                              'Resend OTP in $minutes:$seconds',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: isTablet
                                    ? screenWidth * 0.02
                                    : screenWidth * 0.038,
                                fontWeight: FontWeight.w500,
                              ),
                              textScaleFactor: 1.0,
                            ),
                    ),
                    SizedBox(height: screenHeight * 0.04),
                    Center(
                      child: SizedBox(
                        width: isTablet ? screenWidth / 1.5 : double.infinity,
                        height: isTablet
                            ? screenHeight * 0.06
                            : screenHeight * 0.07,
                        child: GradientButton(
                          onPressed: (_isLoading || _enteredOtp.length != 5)
                              ? null
                              : _handleVerifyOtp,
                          borderRadius: 50,
                          child: _isLoading
                              ? const GradientCircularProgressIndicator()
                              : Text(
                                  'VERIFY OTP',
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
                  ],

                  // Step 3: Set New Password
                  if (_isOtpVerified) ...[
                    Text(
                      'Reset Password',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize:
                            isTablet ? screenWidth * 0.04 : screenWidth * 0.06,
                        fontWeight: FontWeight.w500,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    Text(
                      'Please create a new password. It must be at least 6 characters long.',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: isTablet
                            ? screenWidth * 0.022
                            : screenWidth * 0.036,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.04),
                    Text(
                      'New Password',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize:
                            isTablet ? screenWidth * 0.03 : screenWidth * 0.04,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    TextField(
                      controller: _newPasswordController,
                      obscureText: !_isNewPasswordVisible,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        prefixIcon: Icon(
                          Icons.lock_outline,
                          color: Colors.white.withOpacity(.3),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _isNewPasswordVisible
                                ? Icons.visibility
                                : Icons.visibility_off,
                            color: Colors.white.withOpacity(.3),
                          ),
                          onPressed: () {
                            setState(() {
                              _isNewPasswordVisible = !_isNewPasswordVisible;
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
                    SizedBox(height: screenHeight * 0.03),
                    Text(
                      'Confirm Password',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize:
                            isTablet ? screenWidth * 0.03 : screenWidth * 0.04,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    TextField(
                      controller: _confirmPasswordController,
                      obscureText: !_isConfirmPasswordVisible,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        prefixIcon: Icon(
                          Icons.lock_outline,
                          color: Colors.white.withOpacity(.3),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _isConfirmPasswordVisible
                                ? Icons.visibility
                                : Icons.visibility_off,
                            color: Colors.white.withOpacity(.3),
                          ),
                          onPressed: () {
                            setState(() {
                              _isConfirmPasswordVisible =
                                  !_isConfirmPasswordVisible;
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
                    Center(
                      child: SizedBox(
                        width: isTablet ? screenWidth / 1.5 : double.infinity,
                        height: isTablet
                            ? screenHeight * 0.06
                            : screenHeight * 0.07,
                        child: GradientButton(
                          onPressed: _isLoading ? null : _handleResetPassword,
                          borderRadius: 50,
                          child: _isLoading
                              ? const GradientCircularProgressIndicator()
                              : Text(
                                  'SET PASSWORD',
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
                  ],

                  SizedBox(height: screenHeight * 0.03),

                  // Back to Login link
                  Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Remember your password? ',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: isTablet
                                ? screenWidth * 0.02
                                : screenWidth * 0.038,
                          ),
                          textScaleFactor: 1.0,
                        ),
                        GestureDetector(
                          onTap: () {
                            Navigator.pushAndRemoveUntil(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const LoginScreen(),
                              ),
                              (route) => false,
                            );
                          },
                          child: GradientColorize(
                            child: Text(
                              'Log In',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isTablet
                                    ? screenWidth * 0.02
                                    : screenWidth * 0.038,
                                fontWeight: FontWeight.bold,
                              ),
                              textScaleFactor: 1.0,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: screenHeight * 0.04),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepIndicator(double screenWidth, bool isTablet) {
    final int currentStep = _isOtpVerified
        ? 3
        : _isOtpSent
            ? 2
            : 1;

    Widget buildCircle(int step, String label) {
      final bool isDone = currentStep > step;
      final bool isCurrent = currentStep == step;

      return Column(
        children: [
          Container(
            width: isTablet ? 36 : 28,
            height: isTablet ? 36 : 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDone || isCurrent
                  ? AppColors.rainbowAccent
                  : Colors.white.withOpacity(0.1),
              border: Border.all(
                color: isDone || isCurrent
                    ? AppColors.rainbowAccent
                    : Colors.white30,
                width: 1.5,
              ),
            ),
            child: Center(
              child: isDone
                  ? Icon(
                      Icons.check,
                      color: Colors.white,
                      size: isTablet ? 20 : 16,
                    )
                  : Text(
                      '$step',
                      style: TextStyle(
                        color: isCurrent ? Colors.white : Colors.white60,
                        fontSize: isTablet ? 14 : 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: isDone || isCurrent ? Colors.white : Colors.grey,
              fontSize: isTablet ? 12 : 11,
              fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      );
    }

    Widget buildLine(bool isActive) {
      return Expanded(
        child: Container(
          margin: const EdgeInsets.only(bottom: 16),
          height: 2,
          color: isActive ? AppColors.rainbowAccent : Colors.white24,
        ),
      );
    }

    return Row(
      children: [
        buildCircle(1, 'Mobile'),
        buildLine(currentStep >= 2),
        buildCircle(2, 'Verify OTP'),
        buildLine(currentStep >= 3),
        buildCircle(3, 'Set Password'),
      ],
    );
  }
}
