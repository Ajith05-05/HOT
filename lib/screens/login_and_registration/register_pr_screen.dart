import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/app_globals.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/encryption_service.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/services/otp_services.dart';
import 'package:house_of_talent/providers/customer_provider.dart';
import 'package:house_of_talent/screens/login_and_registration/login_screen.dart';
import 'package:house_of_talent/widgets/error handlers/toast_widget.dart';
import 'package:house_of_talent/main.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:smart_auth/smart_auth.dart';
import 'package:house_of_talent/screens/login_and_registration/register_screen_layout.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class RegisterPRScreen extends ConsumerStatefulWidget {
  const RegisterPRScreen({super.key});

  @override
  ConsumerState<RegisterPRScreen> createState() => _RegisterPRScreenState();
}

class _RegisterPRScreenState extends ConsumerState<RegisterPRScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _aliasController = TextEditingController();
  final TextEditingController _aboutMeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  final List<TextEditingController> _otpControllers =
      List.generate(5, (_) => TextEditingController());
  late final List<FocusNode> _otpFocusNodes;

  Timer? _otpTimer;
  int _timerSeconds = 0;
  bool get _isTimerRunning => _timerSeconds > 0;
  String _lastOtpPhoneNumber = '';
  final SmartAuth _smartAuth = SmartAuth.instance;

  final ImagePicker _picker = ImagePicker();
  XFile? _selectedImage;
  String? _uploadedImageUrl;
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isLoading = false;
  bool _isOtpSent = false;
  bool _isPhoneVerified = false;
  String _receivedOtp = '';

  final Map<String, String> _errors = {};
  bool _hasSubmitted = false;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(_updateOtpButtonState);
    _emailController.addListener(_updateOtpButtonState);
    _dobController.addListener(_updateOtpButtonState);
    _phoneController.addListener(_updateOtpButtonState);

    _otpFocusNodes = List.generate(
      5,
      (index) => FocusNode(
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.backspace &&
              _otpControllers[index].text.isEmpty &&
              index > 0) {
            _otpControllers[index - 1].clear();
            _otpFocusNodes[index - 1].requestFocus();
            _receivedOtp = _otpControllers.map((c) => c.text).join();
            if (_hasSubmitted) {
              _updateFieldError('otp');
            }
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
      ),
    );
  }

  void _updateOtpButtonState() {
    if (mounted) {
      final currentPhone = _phoneController.text.trim();
      if (_isOtpSent &&
          _lastOtpPhoneNumber.isNotEmpty &&
          currentPhone != _lastOtpPhoneNumber) {
        _isOtpSent = false;
        _isPhoneVerified = false;
        _stopTimer();
        _smartAuth.removeUserConsentApiListener();
        for (var c in _otpControllers) {
          c.clear();
        }
        _receivedOtp = '';
      }
      if (currentPhone.length != 10) {
        _errors.remove('otp');
      }
      setState(() {});
    }
  }

  void _startTimer([int seconds = 30]) {
    _otpTimer?.cancel();
    setState(() {
      _timerSeconds = seconds;
    });

    _otpTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_timerSeconds > 1) {
          _timerSeconds--;
        } else {
          _timerSeconds = 0;
          timer.cancel();
        }
      });
    });
  }

  void _stopTimer() {
    _otpTimer?.cancel();
    _otpTimer = null;
    if (mounted) {
      setState(() {
        _timerSeconds = 0;
      });
    }
  }

  Future<void> _listenForSms() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    try {
      await _smartAuth.removeUserConsentApiListener();

      final res = await _smartAuth.getSmsWithUserConsentApi();
      if (!mounted) return;

      if (res.hasData) {
        String? code = res.requireData.code;
        if (code == null || code.trim().length != 5) {
          final smsBody = res.requireData.sms;
          code = _extractOtpFromSms(smsBody);
        }

        if (code != null && code.length == 5) {
          _applyOtp(code);
        }
      }
    } catch (e) {
      debugPrint('Error listening for SMS: $e');
    }
  }

  String? _extractOtpFromSms(String sms) {
    final match = RegExp(r'\b\d{5}\b').firstMatch(sms);
    if (match != null) {
      return match.group(0);
    }
    final fallback = RegExp(r'\d{5}').firstMatch(sms);
    if (fallback != null) {
      return fallback.group(0);
    }
    return null;
  }

  void _applyOtp(String code) {
    final digits = code.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;

    setState(() {
      for (int i = 0; i < 5; i++) {
        if (i < digits.length) {
          _otpControllers[i].text = digits[i];
        } else {
          _otpControllers[i].clear();
        }
      }
      _receivedOtp = _otpControllers.map((c) => c.text).join();
      if (_hasSubmitted) {
        _updateFieldError('otp');
      } else {
        _errors.remove('otp');
      }
    });

    if (digits.length >= 5 && mounted) {
      FocusScope.of(context).unfocus();
    }
  }

  bool get _canGetOtp {
    final nameValid = _nameController.text.trim().length >= 3;
    final emailValid = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
        .hasMatch(_emailController.text.trim());
    final dobValid = _dobController.text.trim().isNotEmpty;
    return nameValid && emailValid && dobValid;
  }

  bool _isAtLeast16YearsOld() {
    try {
      final dobText = _dobController.text.trim();
      if (dobText.isEmpty) return false;

      final dob = DateTime.parse(dobText);
      final today = DateTime.now();
      int age = today.year - dob.year;
      if (today.month < dob.month ||
          (today.month == dob.month && today.day < dob.day)) {
        age--;
      }
      return age >= 16;
    } catch (_) {
      return false;
    }
  }

  String? _getFieldError(String fieldKey) {
    switch (fieldKey) {
      case 'name':
        final name = _nameController.text.trim();
        if (name.isEmpty) {
          return 'Please enter your full name';
        }
        if (name.length < 3) {
          return 'Name must be at least 3 characters';
        }
        return null;

      case 'email':
        final email = _emailController.text.trim();
        final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
        if (email.isEmpty) {
          return 'Please enter your email';
        }
        if (!emailRegex.hasMatch(email)) {
          return 'Please enter a valid email address';
        }
        return null;

      case 'dob':
        final dob = _dobController.text.trim();
        if (dob.isEmpty) {
          return 'Please select date of birth';
        }
        if (!_isAtLeast16YearsOld()) {
          return 'You must be at least 16 years old to sign up.';
        }
        return null;

      case 'phone':
        final phone = _phoneController.text.trim();
        if (phone.isEmpty) {
          return 'Please enter phone number';
        }
        if (phone.length != 10) {
          return 'Please enter a valid 10-digit phone number';
        }
        if (!_isPhoneVerified && !_isOtpSent) {
          return 'Please click Get OTP to verify your phone number';
        }
        return null;

      case 'otp':
        if (_phoneController.text.trim().length != 10) {
          return null;
        }
        if (!_isPhoneVerified && !_isOtpSent) {
          return null;
        }
        if (_isPhoneVerified) {
          return null;
        }
        final otp = _otpControllers.map((c) => c.text).join();
        if (otp.isEmpty) {
          return 'Please enter OTP';
        }
        if (otp.length != 5) {
          return 'Please enter the complete OTP';
        }
        return null;

      case 'alias':
        final alias = _aliasController.text.trim();
        if (alias.isEmpty) {
          return 'Please enter your alias';
        }
        if (alias.length > 20) {
          return 'Alias must be at most 20 characters';
        }
        return null;

      case 'aboutMe':
        final aboutMe = _aboutMeController.text.trim();
        if (aboutMe.isEmpty) {
          return 'Please tell us about yourself';
        }
        return null;

      case 'password':
        final password = _passwordController.text;
        if (password.isEmpty) {
          return 'Please enter password';
        }
        return null;

      case 'confirmPassword':
        final confirmPassword = _confirmPasswordController.text;
        if (confirmPassword.isEmpty) {
          return 'Please confirm your password';
        }
        if (confirmPassword != _passwordController.text) {
          return 'Passwords do not match';
        }
        return null;

      default:
        return null;
    }
  }

  bool _validateAllFields() {
    final fields = [
      'name',
      'email',
      'dob',
      'phone',
      'otp',
      'alias',
      'aboutMe',
      'password',
      'confirmPassword',
    ];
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

      if (fieldKey == 'password' &&
          _confirmPasswordController.text.isNotEmpty) {
        final confirmError = _getFieldError('confirmPassword');
        if (confirmError == null) {
          _errors.remove('confirmPassword');
        } else {
          _errors['confirmPassword'] = confirmError;
        }
      }

      if (fieldKey == 'phone') {
        _errors.remove('otp');
      }
    });
  }

  @override
  void dispose() {
    _stopTimer();
    _smartAuth.removeUserConsentApiListener();
    _nameController.dispose();
    _emailController.dispose();
    _dobController.dispose();
    _phoneController.dispose();
    _aliasController.dispose();
    _aboutMeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    for (var controller in _otpControllers) {
      controller.dispose();
    }
    for (var node in _otpFocusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (!mounted) return;
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null && mounted) {
      setState(() {
        _selectedImage = image;
        _errors.remove('image');
      });
      if (mounted) {
        await _uploadImage(image);
      }
    }
  }

  Future<void> _uploadImage(XFile image) async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });

    try {
      final imageFile = File(image.path);
      final url = await _uploadSingleImage(imageFile);

      setState(() {
        _uploadedImageUrl = url;
        _isLoading = false;
        if (url == null) {
          _errors['image'] = 'Failed to upload image. Please try again.';
        } else {
          _errors.remove('image');
        }
      });
    } catch (e, st) {
      HttpLogger.logEvent('RegisterPR.uploadImage', 'Upload failed: $e\n$st');
      setState(() {
        _isLoading = false;
        _errors['image'] = 'Failed to upload image. Please try again.';
      });
    }
  }

  Future<String?> _uploadSingleImage(File imageFile) async {
    final uri = Uri.parse(
        "${PrimaryConfigData.domainName}:${ApiEndPoints.imageupload}");
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll({
        'Accept': 'application/json,text/plain,*/*',
        'domain_name': PrimaryConfigData.domainName,
        'source': 'Product',
      })
      ..files.add(await http.MultipartFile.fromPath(
        'upload',
        imageFile.path,
        filename: p.basename(imageFile.path),
      ));

    final response = await HttpLogger.logMultipart(
      tag: 'RegisterPR.uploadImage',
      request: request,
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = json.decode(response.body);
      final data = decoded['result']?['data'];
      final location = data != null && data is List && data.isNotEmpty
          ? data[0]['location']
          : null;
      HttpLogger.logEvent('RegisterPR.uploadImage', 'Parsed image URL',
          {'location': location});
      return location;
    }
    return null;
  }

  Future<void> _selectDate(BuildContext ctx) async {
    DateTime initial = DateTime(2000);
    try {
      final text = _dobController.text.trim();
      if (text.isNotEmpty) {
        initial = DateTime.parse(text);
      }
    } catch (_) {
      initial = DateTime(2000);
    }

    final DateTime? picked = await showDatePicker(
      context: ctx,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.rainbowAccent,
              onPrimary: Colors.white,
              surface: Color(0xFF1A1F3A),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _dobController.text =
            "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
      });
      _updateFieldError('dob');
    }
  }

  Future<void> _getOtp() async {
    if (!mounted) return;

    // Enforce minimum age of 16 years
    if (!_isAtLeast16YearsOld()) {
      setState(() {
        _errors['dob'] = 'You must be at least 16 years old to sign up.';
      });
      return;
    }

    if (_phoneController.text.trim().isEmpty ||
        _phoneController.text.trim().length != 10) {
      setState(() {
        _errors['phone'] = 'Please enter a valid 10-digit phone number';
      });
      return;
    }

    final exists = await ref
        .read(loginProvider.notifier)
        .checkCustomer(number: _phoneController.text.trim());
    if (exists) {
      setState(() {
        _errors['phone'] = 'User already exists with this number.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errors.remove('phone');
      _errors.remove('otp');
    });

    try {
      final result =
          await OtpServices.generateOtp(_phoneController.text.trim());
      final otpResponse = jsonDecode(result.body);
      HttpLogger.logEvent('RegisterPR.sendOtp', 'Parsed OTP response', {
        'success': otpResponse['success'],
        'message': otpResponse['message'],
      });

      if (otpResponse["success"] == 1) {
        setState(() {
          _isOtpSent = true;
          _lastOtpPhoneNumber = _phoneController.text.trim();
          _isPhoneVerified = false;
          _isLoading = false;
          _errors.remove('otp');
        });

        // Clear boxes on (re)send
        for (var c in _otpControllers) {
          c.clear();
        }
        _receivedOtp = '';
        if (_otpFocusNodes.isNotEmpty) {
          _otpFocusNodes[0].requestFocus();
        }

        // Start 30-second countdown timer and start listening for SMS
        _startTimer(30);
        _listenForSms();

        if (_hasSubmitted) {
          _updateFieldError('otp');
        }
        if (mounted) {
          final navigatorContext = navigatorKey.currentContext;
          if (navigatorContext != null) {
            AppMessenger.showSnackBar(
              navigatorContext,
              const HOTSnackbarWidget(displayText: 'OTP sent successfully!')
                  .informationSnackbar(),
            );
          }
        }
      } else {
        setState(() {
          _isLoading = false;
          _errors['phone'] = otpResponse["message"] ?? 'Failed to send OTP';
        });
      }
    } catch (e, st) {
      HttpLogger.logEvent('RegisterPR.sendOtp', 'Send OTP failed: $e\n$st');
      setState(() {
        _isLoading = false;
        _errors['phone'] = 'Error sending OTP. Please try again.';
      });
    }
  }

  void _onOtpChanged(int index, String value) {
    if (value.isEmpty) {
      if (index > 0) {
        _otpFocusNodes[index - 1].requestFocus();
      }
      _receivedOtp = _otpControllers.map((c) => c.text).join();
      if (_hasSubmitted) {
        _updateFieldError('otp');
      }
      return;
    }

    final digits = value.replaceAll(RegExp(r'\D'), '');

    // Handle paste or auto-fill of multiple digits
    if (digits.length > 1) {
      if (digits.length >= 5) {
        _applyOtp(digits.substring(0, 5));
        return;
      } else {
        for (int i = 0; i < digits.length && (index + i) < 5; i++) {
          _otpControllers[index + i].text = digits[i];
        }
        final nextIndex = (index + digits.length).clamp(0, 4);
        _otpFocusNodes[nextIndex].requestFocus();
        _receivedOtp = _otpControllers.map((c) => c.text).join();
        if (_hasSubmitted) {
          _updateFieldError('otp');
        }
        return;
      }
    }

    // Single digit manual entry
    if (digits.isNotEmpty) {
      _otpControllers[index].text = digits[digits.length - 1];
      _otpControllers[index].selection =
          const TextSelection.collapsed(offset: 1);
      if (index < 4) {
        _otpFocusNodes[index + 1].requestFocus();
      } else {
        _otpFocusNodes[index].unfocus();
      }
    }

    _receivedOtp = _otpControllers.map((c) => c.text).join();
    if (_hasSubmitted) {
      _updateFieldError('otp');
    } else if (_receivedOtp.length == 5) {
      setState(() => _errors.remove('otp'));
    }
  }

  Future<void> _verifyOtpAndSubmit() async {
    if (!mounted) return;

    _hasSubmitted = true;
    _receivedOtp = _otpControllers.map((c) => c.text).join();

    if (!_validateAllFields()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errors.remove('submit');
    });

    final navigatorContext = navigatorKey.currentContext;
    if (navigatorContext == null) return;
    final messenger = ScaffoldMessenger.of(navigatorContext);

    try {
      // Verify OTP
      final result = await OtpServices.verfiyOtp(
          _phoneController.text.trim(), _receivedOtp);
      final verifyOtp = jsonDecode(result.body);
      HttpLogger.logEvent('RegisterPR.submit', 'Parsed verify-OTP response', {
        'success': verifyOtp['success'],
        'message': verifyOtp['message'],
      });

      if (verifyOtp["success"] == 1) {
        _stopTimer();
        _smartAuth.removeUserConsentApiListener();
        setState(() {
          _isPhoneVerified = true;
          _errors.remove('otp');
        });
        AppMessenger.showSnackBar(
          context,
          const HOTSnackbarWidget(displayText: "OTP verified successfully")
              .informationSnackbar(),
        );

        // Hash password
        final hashedPassword =
            EncryptionService.hashString(_passwordController.text);

        // Generate login ID
        final loginID = UserServices.generateLoginID();

        // Create customer data for PR
        Map customerFullData = {
          "create_customer": {
            "name": _nameController.text.trim(),
            "email": _emailController.text.trim(),
            "phone_number": _phoneController.text.trim(),
            "password": hashedPassword,
            "date_of_birth": _dobController.text,
            "customer_type": "business customer",
            "business_type": "pr",
            "login_id": loginID,
            "alias": _aliasController.text.trim(),
            "about_me": _aboutMeController.text.trim(),
            "is_verified": false,
          }
        };

        // Add profile image if uploaded
        if (_uploadedImageUrl != null && _uploadedImageUrl!.isNotEmpty) {
          customerFullData["create_customer"]["profile_image"] =
              _uploadedImageUrl;
        }
        HttpLogger.logEvent(
            'RegisterPR.submit', 'Customer payload built', customerFullData);

        // Check if phone exists
        final phoneExists = await ref
            .read(loginProvider.notifier)
            .checkCustomer(number: _phoneController.text.trim());
        HttpLogger.logEvent('RegisterPR.submit', 'Phone exists check',
            {'phone': _phoneController.text.trim(), 'exists': phoneExists});

        if (phoneExists) {
          setState(() {
            _isLoading = false;
            _errors['phone'] =
                "An account already exists for this phone number.";
          });
          return;
        }

        // Create customer
        final List<Map> customerData = await ref
            .read(loginProvider.notifier)
            .createCustomer(customerFullData);
        HttpLogger.logEvent(
            'RegisterPR.submit', 'createCustomer result', customerData);

        if (customerData.isEmpty) {
          setState(() {
            _isLoading = false;
            _errors['submit'] =
                "Something went wrong in creating your account, try again!";
          });
        } else {
          messenger.clearSnackBars();
          AppMessenger.showSnackBar(
            context,
            const HOTSnackbarWidget(
              displayText: "Account created successfully, Please Log in!",
            ).informationSnackbar(),
          );

          if (!mounted) return;

          final navContext = navigatorKey.currentContext;
          if (navContext != null) {
            Navigator.pushAndRemoveUntil(
              navContext,
              MaterialPageRoute(builder: (context) => const LoginScreen()),
              (route) => false,
            );
          }
        }
      } else {
        // Invalid OTP
        setState(() {
          _isLoading = false;
          _errors['otp'] =
              verifyOtp["message"] ?? 'Invalid OTP. Please Try Again';
        });
      }
    } catch (error, stackTrace) {
      HttpLogger.logEvent(
          'RegisterPR.submit', 'Registration failed: $error\n$stackTrace');
      setState(() {
        _isLoading = false;
        _errors['submit'] = "Something went wrong, Please try again!";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenHeight = size.height;
    final screenWidth = size.width;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Background gradient
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: screenHeight * 0.03),

                    AppBarCircularBackLeading(
                      leftInset: 0,
                      onTap: () => Navigator.pop(context),
                    ),

                    SizedBox(height: screenHeight * 0.02),

                    // Title
                    Text(
                      'Register as a Public Relation',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize:
                            registerFont(screenWidth, 0.055, maxOnTablet: 26),
                        fontWeight: FontWeight.bold,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.005),

                    // Subtitle
                    Text(
                      'Sign up to connect brands with the right audience and build lasting relationships.',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize:
                            registerFont(screenWidth, 0.032, maxOnTablet: 17),
                      ),
                      textScaleFactor: 1.0,
                    ),

                    SizedBox(height: screenHeight * 0.02),

                    // Profile Image
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            children: [
                              _selectedImage == null
                                  ? ProfileImageWidget(
                                      size: registerProfileImageDiameter(
                                        screenWidth,
                                        phoneFraction: 0.3,
                                      ),
                                    )
                                  : ProfileImageWidget(
                                      imageFile: File(_selectedImage!.path),
                                      size: registerProfileImageDiameter(
                                        screenWidth,
                                        phoneFraction: 0.3,
                                      ),
                                    ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: GestureDetector(
                                  onTap: _isLoading ? null : _pickImage,
                                  child: Container(
                                    padding: EdgeInsets.all(screenWidth * 0.02),
                                    decoration: const BoxDecoration(
                                      color: AppColors.rainbowAccent,
                                      shape: BoxShape.circle,
                                    ),
                                    child: _isLoading
                                        ? SizedBox(
                                            width: registerIconSize(
                                                screenWidth, 0.035),
                                            height: registerIconSize(
                                                screenWidth, 0.035),
                                            child:
                                                const GradientCircularProgressIndicator(
                                                    strokeWidth: 2),
                                          )
                                        : Icon(
                                            Icons.edit,
                                            color: Colors.white,
                                            size: registerIconSize(
                                                screenWidth, 0.04),
                                          ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_errors['image'] != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _errors['image']!,
                              style: TextStyle(
                                color: Colors.redAccent,
                                fontSize: registerFontFromPx(
                                    screenWidth, 12, maxOnTablet: 14),
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ],
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.025),

                    // Full Name
                    _buildLabel('Full Name', screenWidth),
                    _buildTextField(
                      controller: _nameController,
                      errorKey: 'name',
                      icon: Icons.person_outline,
                      hintText: 'Enter your full name',
                      screenWidth: screenWidth,
                    ),

                    SizedBox(height: screenHeight * 0.02),

                    // Email
                    _buildLabel('Email Address', screenWidth),
                    _buildTextField(
                      controller: _emailController,
                      errorKey: 'email',
                      icon: Icons.email_outlined,
                      hintText: 'Enter your email',
                      keyboardType: TextInputType.emailAddress,
                      screenWidth: screenWidth,
                    ),

                    SizedBox(height: screenHeight * 0.02),

                    // Date of Birth
                    _buildLabel('Date of Birth', screenWidth),
                    GestureDetector(
                      onTap: () => _selectDate(context),
                      child: AbsorbPointer(
                        child: _buildTextField(
                          controller: _dobController,
                          errorKey: 'dob',
                          icon: Icons.calendar_today_outlined,
                          hintText: 'YYYY-MM-DD',
                          screenWidth: screenWidth,
                        ),
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.02),

                    // Phone Number; Get OTP only when 10 digits
                    _buildLabel('Phone Number', screenWidth),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildTextField(
                            controller: _phoneController,
                            errorKey: 'phone',
                            icon: Icons.phone_outlined,
                            hintText: 'Enter phone number',
                            keyboardType: TextInputType.phone,
                            readOnly: _isPhoneVerified,
                            screenWidth: screenWidth,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(10),
                            ],
                          ),
                        ),
                        if (_phoneController.text.trim().length == 10 && !_isPhoneVerified) ...[
                          SizedBox(width: screenWidth * 0.03),
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: GestureDetector(
                              onTap: (_isLoading ||
                                      _isTimerRunning ||
                                      !_canGetOtp ||
                                      _isPhoneVerified)
                                  ? null
                                  : _getOtp,
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: screenWidth * 0.035,
                                  vertical: screenWidth * 0.025,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                      color: (_canGetOtp &&
                                              !_isTimerRunning &&
                                              !_isPhoneVerified)
                                          ? AppColors.rainbowAccent
                                          : Colors.grey),
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: _isLoading
                                    ? SizedBox(
                                        width: screenWidth * 0.04,
                                        height: screenWidth * 0.04,
                                        child:
                                            const GradientCircularProgressIndicator(
                                                strokeWidth: 2),
                                      )
                                    : Text(
                                        _isTimerRunning
                                            ? '${_timerSeconds}s'
                                            : (_isOtpSent ? 'Resend OTP' : 'Get OTP'),
                                        style: TextStyle(
                                          color: (_canGetOtp &&
                                                  !_isTimerRunning &&
                                                  !_isPhoneVerified)
                                              ? AppColors.rainbowAccent
                                              : Colors.grey,
                                          fontSize: registerFont(
                                              screenWidth, 0.035,
                                              maxOnTablet: 17),
                                          fontWeight: FontWeight.bold,
                                        ),
                                        textScaleFactor: 1.0,
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),

                    if (_isOtpSent) ...[
                      SizedBox(height: screenHeight * 0.02),

                      // OTP Input Boxes
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List.generate(5, (index) {
                          final otpCell = registerOtpCellExtent(
                            screenWidth,
                            0.14,
                          );
                          return Container(
                            width: otpCell,
                            height: otpCell,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: _errors['otp'] != null
                                    ? Colors.redAccent
                                    : Colors.grey,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: TextField(
                              controller: _otpControllers[index],
                              focusNode: _otpFocusNodes[index],
                              textAlign: TextAlign.center,
                              keyboardType: TextInputType.number,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: registerFontFromPx(
                                  screenWidth,
                                  20,
                                  maxOnTablet: 22,
                                ),
                                fontWeight: FontWeight.bold,
                              ),
                              autofillHints: const [AutofillHints.oneTimeCode],
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                counterText: '',
                                border: InputBorder.none,
                              ),
                              onChanged: (value) => _onOtpChanged(index, value),
                            ),
                          );
                        }),
                      ),

                      if (_errors['otp'] != null) ...[
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text(
                            _errors['otp']!,
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontSize: registerFontFromPx(
                                  screenWidth, 12, maxOnTablet: 14),
                            ),
                          ),
                        ),
                      ],



                      SizedBox(height: screenHeight * 0.015),
                    ] else
                      SizedBox(height: screenHeight * 0.02),

                    // Alias
                    _buildLabel('Alias', screenWidth),
                    _buildTextField(
                      controller: _aliasController,
                      errorKey: 'alias',
                      icon: Icons.person_outline,
                      hintText: 'Enter your alias (max 20 characters)',
                      screenWidth: screenWidth,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(20),
                      ],
                    ),

                    SizedBox(height: screenHeight * 0.02),

                    // About Me
                    _buildLabel('About Me', screenWidth),
                    _buildTextField(
                      controller: _aboutMeController,
                      errorKey: 'aboutMe',
                      icon: Icons.info_outline,
                      hintText: 'Tell us about yourself...',
                      screenWidth: screenWidth,
                      maxLines: 3,
                    ),

                    SizedBox(height: screenHeight * 0.02),

                    // New Password
                    _buildLabel('New Password', screenWidth),
                    _buildTextField(
                      controller: _passwordController,
                      errorKey: 'password',
                      icon: Icons.lock_outline,
                      hintText: '••••••••',
                      obscureText: !_isPasswordVisible,
                      screenWidth: screenWidth,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _isPasswordVisible
                              ? Icons.visibility
                              : Icons.visibility_off,
                          color: Colors.grey,
                        ),
                        onPressed: () {
                          setState(() {
                            _isPasswordVisible = !_isPasswordVisible;
                          });
                        },
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.02),

                    // Confirm Password
                    _buildLabel('Confirm Password', screenWidth),
                    _buildTextField(
                      controller: _confirmPasswordController,
                      errorKey: 'confirmPassword',
                      icon: Icons.lock_outline,
                      hintText: '••••••••',
                      obscureText: !_isConfirmPasswordVisible,
                      screenWidth: screenWidth,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _isConfirmPasswordVisible
                              ? Icons.visibility
                              : Icons.visibility_off,
                          color: Colors.grey,
                        ),
                        onPressed: () {
                          setState(() {
                            _isConfirmPasswordVisible =
                                !_isConfirmPasswordVisible;
                          });
                        },
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.03),

                    // General / Submit inline error
                    if (_errors['submit'] != null) ...[
                      Center(
                        child: Text(
                          _errors['submit']!,
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontSize: registerFontFromPx(
                                screenWidth, 13, maxOnTablet: 15),
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      SizedBox(height: screenHeight * 0.02),
                    ],

                    // Submit Button
                    SizedBox(
                      width: double.infinity,
                      height: screenHeight * 0.07,
                      child: GradientButton(
                        onPressed: _isLoading ? null : _verifyOtpAndSubmit,
                        borderRadius: 50,
                        child: _isLoading
                            ? const GradientCircularProgressIndicator()
                            : Text(
                                'VERIFY & SUBMIT',
                                style: TextStyle(
                                  color: const Color(0xFF131313),
                                  fontSize: registerFont(screenWidth, 0.04,
                                      maxOnTablet: 19),
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                                textScaleFactor: 1.0,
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

  Widget _buildLabel(String text, double screenWidth) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: Colors.grey[400],
          fontSize: registerFont(screenWidth, 0.032, maxOnTablet: 17),
        ),
        textScaleFactor: 1.0,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required IconData icon,
    required String hintText,
    required double screenWidth,
    TextInputType? keyboardType,
    bool obscureText = false,
    bool readOnly = false,
    Widget? suffixIcon,
    int maxLines = 1,
    List<TextInputFormatter>? inputFormatters,
    String? errorKey,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    final String? effectiveError =
        errorText ?? (errorKey != null ? _errors[errorKey] : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          readOnly: readOnly,
          obscureText: obscureText,
          maxLines: maxLines,
          inputFormatters: inputFormatters,
          onChanged: (value) {
            onChanged?.call(value);
            if (errorKey != null) {
              _updateFieldError(errorKey);
            }
          },
          style: TextStyle(
            color: Colors.white,
            fontSize: registerFontFromPx(screenWidth, 16, maxOnTablet: 18),
          ),
          decoration: InputDecoration(
            prefixIcon: Icon(
              icon,
              color: effectiveError != null ? Colors.redAccent : Colors.grey,
              size: registerIconSize(screenWidth, 0.055),
            ),
            suffixIcon: suffixIcon,
            hintText: hintText,
            hintStyle: TextStyle(
              color: Colors.grey.withOpacity(0.5),
              fontSize: registerFontFromPx(screenWidth, 14, maxOnTablet: 16),
            ),
            filled: true,
            fillColor: Colors.transparent,
            border: UnderlineInputBorder(
              borderSide: BorderSide(
                color: effectiveError != null ? Colors.redAccent : Colors.white,
              ),
            ),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(
                color: effectiveError != null
                    ? Colors.redAccent
                    : Colors.white.withOpacity(.3),
              ),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(
                color: effectiveError != null
                    ? Colors.redAccent
                    : AppColors.rainbowAccent,
              ),
            ),
          ),
        ),
        if (effectiveError != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              effectiveError,
              style: TextStyle(
                color: Colors.redAccent,
                fontSize: registerFontFromPx(screenWidth, 12, maxOnTablet: 14),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
