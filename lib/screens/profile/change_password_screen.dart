import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/services/encryption_service.dart';
import 'package:house_of_talent/services/otp_services.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/widgets/pin_put.dart';
import 'package:house_of_talent/widgets/error handlers/toast_widget.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class ChangePasswordScreen extends ConsumerStatefulWidget {
  final bool forPhone;
  final String? phoneNumberForOtp;
  const ChangePasswordScreen({
    super.key,
    required this.forPhone,
    this.phoneNumberForOtp,
  });

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _passwordController = TextEditingController();
  final _passwordConfirmController = TextEditingController();
  bool _isShowWidgets = false;
  String _receivedOtp = '';
  bool _otpStatus = true;
  bool _isLoader = false;
  bool _passwordVisible = true;
  bool _passwordVisibleNew = true;
  bool _timerStopped = false;
  bool _isValidate = true;
  bool _isConfirmValidate = true;
  Timer? countdownTimer;
  Duration myDuration = const Duration(seconds: 60);
  bool _passwordMatchValidate = true;
  bool _disableButton = true;
  int? _customerId;
  bool _isOtpVerified = false;

  @override
  void initState() {
    super.initState();
    _loadCustomerId();
  }

  Future<void> _loadCustomerId() async {
    final userId = HiveStorageService.getUserId();
    if (userId != null) {
      setState(() {
        _customerId = userId;
      });
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _passwordConfirmController.dispose();
    countdownTimer?.cancel();
    super.dispose();
  }

  void _getOtp(String otp) {
    if (otp.length == 5) {
      setState(() {
        _receivedOtp = otp;
        _disableButton = false;
      });
    } else {
      setState(() {
        _disableButton = true;
      });
    }
  }

  void _startTimer() {
    countdownTimer =
        Timer.periodic(const Duration(seconds: 1), (_) => _setCountDown());
  }

  void _stopTimer() {
    countdownTimer?.cancel();
  }

  void _resetTimer() {
    _stopTimer();
    setState(() => myDuration = const Duration(seconds: 60));
  }

  void _setCountDown() {
    const reduceSecondsBy = 1;
    setState(() {
      final seconds = myDuration.inSeconds - reduceSecondsBy;
      if (seconds < 0) {
        _stopTimer();
        _timerStopped = true;
      } else {
        myDuration = Duration(seconds: seconds);
      }
    });
  }

  Future<void> _verifyOtp() async {
    setState(() {
      _isLoader = true;
    });

    final phoneNumber =
        (widget.phoneNumberForOtp ?? HiveStorageService.getPhoneNumber() ?? '')
            .trim();
    try {
      final result = await OtpServices.verfiyOtp(phoneNumber, _receivedOtp);
      final verifyOtp = jsonDecode(result.body);

      if (verifyOtp["success"] == 1) {
        if (widget.forPhone) {
          if (mounted) {
            Navigator.pop(context, true);
          }
          return;
        }
        setState(() {
          _isOtpVerified = true;
          _isLoader = false;
          _otpStatus = true;
        });
        if (mounted) {
          AppMessenger.showSnackBar(context, 
            const HOTSnackbarWidget(
              displayText: 'OTP verified successfully!',
            ).informationSnackbar(),
          );
        }
      } else {
        setState(() {
          _isLoader = false;
          _otpStatus = false;
        });
        if (mounted) {
          AppMessenger.showSnackBar(context, 
            HOTSnackbarWidget(
              displayText: verifyOtp["message"] ?? 'Invalid OTP',
            ).errorSnackbar(),
          );
        }
      }
    } catch (e) {
      setState(() {
        _isLoader = false;
      });
      if (mounted) {
        AppMessenger.showSnackBar(context, 
          const HOTSnackbarWidget(
            displayText: 'Error verifying OTP',
          ).errorSnackbar(),
        );
      }
    }
  }

  Future<void> _handleResetPassword() async {
    setState(() {
      _isLoader = true;
    });

    final hashedPassword =
        EncryptionService.hashString(_passwordConfirmController.text);

    try {
      if (_customerId != null) {
        final secondResult = await UserServices.resetUserPassword(
          hashedPassword,
          _customerId!,
        );
        final updatePassword = jsonDecode(secondResult.body);

        if (updatePassword["success"] == 1) {
          setState(() {
            _isLoader = false;
          });

          // Reset login ID
          await _resetLoginID();

          if (mounted) {
            AppMessenger.showSnackBar(context, 
              const HOTSnackbarWidget(
                displayText: 'Password changed successfully!',
              ).informationSnackbar(),
            );
            Navigator.pop(context);
          }
        } else {
          setState(() {
            _isLoader = false;
          });
          if (mounted) {
            AppMessenger.showSnackBar(context, 
              HOTSnackbarWidget(
                displayText:
                    updatePassword["message"] ?? 'Failed to reset password',
              ).errorSnackbar(),
            );
          }
        }
      }
    } catch (err) {
      print("error in resetting password: $err");
      setState(() {
        _isLoader = false;
      });
      if (mounted) {
        AppMessenger.showSnackBar(context, 
          const HOTSnackbarWidget(
            displayText: 'Error resetting password',
          ).errorSnackbar(),
        );
      }
    }
  }

  bool _checkMatchPassword() {
    if (_passwordController.text == _passwordConfirmController.text) {
      _passwordMatchValidate = true;
      return true;
    } else {
      _passwordMatchValidate = false;
      return false;
    }
  }

  void _submitNewPassword() {
    if (_passwordController.text == '') {
      setState(() {
        _isValidate = false;
      });
      return;
    } else {
      setState(() {
        _isValidate = true;
      });
    }

    if (_passwordConfirmController.text == '') {
      setState(() {
        _isConfirmValidate = false;
      });
      return;
    } else {
      final bool matchPassword = _checkMatchPassword();
      setState(() {
        _isConfirmValidate = true;
      });

      if (matchPassword) {
        _handleResetPassword();
      } else {
        return;
      }
    }
  }

  Future<List<Map>> _checkCustomerData() async {
    final phoneNumber =
        (widget.phoneNumberForOtp ?? HiveStorageService.getPhoneNumber() ?? '')
            .trim();
    final response =
        await UserServices.getUserDetailsByPhoneNumber(phoneNumber);
    final data = jsonDecode(response.body);

    if (data['success'] == 1 &&
        data['result'] != null &&
        data['result']['data'] != null) {
      return List<Map>.from(data['result']['data']);
    } else {
      return [];
    }
  }

  Future<void> _handleContinuePressed() async {
    final phoneNumber =
        (widget.phoneNumberForOtp ?? HiveStorageService.getPhoneNumber() ?? '')
            .trim();

    if (phoneNumber.isEmpty || phoneNumber.length <= 9) {
      if (mounted) {
        AppMessenger.showSnackBar(context, 
          const HOTSnackbarWidget(
            displayText: 'Invalid phone number',
          ).errorSnackbar(),
        );
      }
      return;
    }

    if (!widget.forPhone) {
      final customerAvailable = await _checkCustomerData();
      if (customerAvailable.isEmpty) {
        if (mounted) {
          AppMessenger.showSnackBar(context, 
            const HOTSnackbarWidget(
              displayText: 'Account not found',
            ).errorSnackbar(),
          );
        }
        return;
      }
      _customerId = customerAvailable[0]["id"];
    }

    await _generateOtp();
    setState(() {
      _isShowWidgets = true;
      _disableButton = true;
      _startTimer();
    });
  }

  Future<void> _resetLoginID() async {
    final loginID = HiveStorageService.getLoginId();
    final customerID = HiveStorageService.getUserId();
    final newLoginID = UserServices.generateLoginID(loginID);

    Map updateCustomerBody = {"login_id": newLoginID};

    if (customerID != null) {
      try {
        await UserServices.updateUserDetails(
          payload: updateCustomerBody,
          userId: customerID,
        );
        await HiveStorageService.saveLoginId(newLoginID);
      } catch (e) {
        print("Error updating login ID: $e");
      }
    }
  }

  String? _validateConfirmPassword() {
    if (_isConfirmValidate) {
      if (_passwordMatchValidate) {
        return null;
      } else {
        return 'Password Not Matching';
      }
    } else {
      return '';
    }
  }

  Future<void> _generateOtp() async {
    setState(() {
      _isLoader = true;
    });
    final phoneNumber =
        (widget.phoneNumberForOtp ?? HiveStorageService.getPhoneNumber() ?? '')
            .trim();
    final isOtpGenerated = await OtpServices.generateOtp(phoneNumber);
    final result = jsonDecode(isOtpGenerated.body);
    if (result["success"] == 1) {
      setState(() {
        _isLoader = false;
      });
    } else {
      setState(() {
        _isLoader = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final phoneNumber =
        (widget.phoneNumberForOtp ?? HiveStorageService.getPhoneNumber() ?? '')
            .trim();

    String strDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = strDigits(myDuration.inMinutes.remainder(60));
    final seconds = strDigits(myDuration.inSeconds.remainder(60));

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        toolbarHeight:
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
        elevation: 0,
        backgroundColor: Colors.transparent,
        leadingWidth: screenWidth * 0.18,
        leading: Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: EdgeInsets.all(screenWidth * 0.03),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1B1D),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.chevron_left,
                color: Color(0xFFE8E8E8),
                size: 27,
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          // Black background
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          // ListView with gradient header
          ListView(
            // physics: NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
                child: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: screenHeight * 0.03),
                      // Title
                      Text(
                        widget.forPhone
                            ? 'Verify your phone number'
                            : _isOtpVerified
                                ? 'Reset your password'
                                : 'Change your password',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.07,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaleFactor: 1.0,
                      ),
                      SizedBox(height: screenHeight * 0.02),
                      if (!_isShowWidgets) ...[
                        Text(
                          widget.forPhone
                              ? 'An OTP will be sent to this new number.'
                              : 'An OTP will be sent to this number.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: screenWidth * 0.04,
                          ),
                          textScaleFactor: 1.0,
                        ),
                        SizedBox(height: screenHeight * 0.02),
                        Text(
                          phoneNumber,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.06,
                            fontWeight: FontWeight.w600,
                          ),
                          textScaleFactor: 1.0,
                        ),
                        SizedBox(height: screenHeight * 0.04),
                        SizedBox(
                          width: double.infinity,
                          height: screenHeight * 0.07,
                          child: GradientButton(
                            onPressed:
                                _isLoader ? null : _handleContinuePressed,
                            borderRadius: 50,
                            child: _isLoader
                                ? const GradientCircularProgressIndicator()
                                : Text(
                                    'Send OTP',
                                    style: TextStyle(
                                      color: Color(0xFF131313),
                                      fontSize: screenWidth * 0.05,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textScaleFactor: 1.0,
                                  ),
                          ),
                        ),
                      ] else if (!_isOtpVerified || widget.forPhone) ...[
                        Text(
                          widget.forPhone
                              ? 'Enter the received OTP to verify your number'
                              : 'Enter the received OTP to reset the password',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: screenWidth * 0.04,
                          ),
                          textScaleFactor: 1.0,
                        ),
                        SizedBox(height: screenHeight * 0.03),
                        Center(
                            child: PinPut(
                                enabled: !_isLoader,
                                sendOtp: _getOtp,
                                otpStatus: _otpStatus)),
                        SizedBox(height: screenHeight * 0.02),
                        Center(
                          child: _timerStopped
                              ? TextButton(
                                  onPressed: () {
                                    _timerStopped = false;
                                    _resetTimer();
                                    _startTimer();
                                    _generateOtp();
                                  },
                                  child: GradientColorize(
                                    child: Text(
                                      "Resent OTP",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: screenWidth * 0.04,
                                      ),
                                      textScaleFactor: 1.0,
                                    ),
                                  ),
                                )
                              : Text(
                                  'Resent OTP in $minutes:$seconds',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white70,
                                    fontSize: screenWidth * 0.04,
                                  ),
                                  textScaleFactor: 1.0,
                                ),
                        ),
                        SizedBox(height: screenHeight * 0.04),
                        SizedBox(
                          width: double.infinity,
                          height: screenHeight * 0.07,
                          child: GradientButton(
                            onPressed: _disableButton || _isLoader
                                ? null
                                : _verifyOtp,
                            borderRadius: 50,
                            child: _isLoader
                                ? const GradientCircularProgressIndicator()
                                : Text(
                                    widget.forPhone
                                        ? 'Verify Number'
                                        : 'Verify OTP',
                                    style: TextStyle(
                                      color: Color(0xFF131313),
                                      fontSize: screenWidth * 0.05,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textScaleFactor: 1.0,
                                  ),
                          ),
                        ),
                      ] else ...[
                        Text(
                          'Please enter your new password below.',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: screenWidth * 0.04,
                          ),
                          textScaleFactor: 1.0,
                        ),
                        SizedBox(height: screenHeight * 0.02),
                        TextFormField(
                            controller: _passwordController,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.04,
                            ),
                            obscureText: _passwordVisibleNew,
                            decoration: InputDecoration(
                              errorText:
                                  _isValidate ? null : 'Please enter password',
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _passwordVisibleNew
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                  color: Colors.white,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _passwordVisibleNew = !_passwordVisibleNew;
                                  });
                                },
                              ),
                              label: Text(
                                'New Password',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: screenWidth * 0.04,
                                ),
                                textScaleFactor: 1.0,
                              ),
                              enabledBorder: UnderlineInputBorder(
                                borderSide:
                                    BorderSide(color: Colors.grey[600]!),
                              ),
                              focusedBorder: UnderlineInputBorder(
                                borderSide:
                                    BorderSide(color: Colors.grey[400]!),
                              ),
                            ),
                          ),
                          SizedBox(height: screenHeight * 0.03),
                          TextFormField(
                            controller: _passwordConfirmController,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.04,
                            ),
                            obscureText: _passwordVisible,
                            decoration: InputDecoration(
                              errorText: _validateConfirmPassword(),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _passwordVisible
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                  color: Colors.white,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _passwordVisible = !_passwordVisible;
                                  });
                                },
                              ),
                              label: Text(
                                'Confirm Password',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: screenWidth * 0.04,
                                ),
                                textScaleFactor: 1.0,
                              ),
                              enabledBorder: UnderlineInputBorder(
                                borderSide:
                                    BorderSide(color: Colors.grey[600]!),
                              ),
                              focusedBorder: UnderlineInputBorder(
                                borderSide:
                                    BorderSide(color: Colors.grey[400]!),
                              ),
                            ),
                          ),
                          SizedBox(height: screenHeight * 0.05),
                          SizedBox(
                            width: double.infinity,
                            height: screenHeight * 0.07,
                            child: GradientButton(
                              onPressed: _isLoader ? null : _submitNewPassword,
                              borderRadius: 50,
                              child: _isLoader
                                  ? const GradientCircularProgressIndicator()
                                  : Text(
                                      'Set New Password',
                                      style: TextStyle(
                                        color: Color(0xFF131313),
                                        fontSize: screenWidth * 0.05,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textScaleFactor: 1.0,
                                    ),
                            ),
                          ),
                        ],
                        SizedBox(height: screenHeight * 0.05),
                      ],
                    ),
                ),
              ),
            ],
          ),
          // Back button (fixed position)
          // SafeArea(
          //   child: Padding(
          //     padding: EdgeInsets.all(screenWidth * 0.04),
          //     child: Align(
          //       alignment: Alignment.topLeft,
          //       child: GestureDetector(
          //         onTap: () => Navigator.pop(context),
          //         child: Container(
          //           padding: EdgeInsets.all(screenWidth * 0.03),
          //           decoration: const BoxDecoration(
          //             gradient: AppColors.rainbowGradient,
          //             shape: BoxShape.circle,
          //           ),
          //           child: Icon(
          //             Icons.arrow_back_ios_new,
          //             color: Colors.white,
          //             size: screenWidth * 0.05,
          //           ),
          //         ),
          //       ),
          //     ),
          //   ),
          // ),
        ],
      ),
    );
  }
}
