import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/encryption_service.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/services/otp_services.dart';
import 'package:house_of_talent/providers/customer_provider.dart';
import 'package:house_of_talent/screens/login_and_registration/login_screen.dart';
import 'package:house_of_talent/widgets/error handlers/toast_widget.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/login_and_registration/register_screen_layout.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class RegisterTalentScreen extends ConsumerStatefulWidget {
  const RegisterTalentScreen({super.key});

  @override
  ConsumerState<RegisterTalentScreen> createState() =>
      _RegisterTalentScreenState();
}

class _RegisterTalentScreenState extends ConsumerState<RegisterTalentScreen> {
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
  final List<FocusNode> _otpFocusNodes = List.generate(5, (_) => FocusNode());

  final ImagePicker _picker = ImagePicker();
  XFile? _selectedImage;
  String? _uploadedImageUrl;
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isLoading = false;
  bool _isOtpSent = false;
  bool _isPhoneVerified = false;
  String _receivedOtp = '';

  @override
  void initState() {
    super.initState();
    _nameController.addListener(_updateOtpButtonState);
    _emailController.addListener(_updateOtpButtonState);
    _dobController.addListener(_updateOtpButtonState);
    _phoneController.addListener(_updateOtpButtonState);
  }

  void _updateOtpButtonState() {
    if (mounted) {
      setState(() {});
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

  @override
  void dispose() {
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
      });
      if (mounted) {
        await _uploadImage(image);
      }
    }
  }

  Future<void> _uploadImage(XFile image) async {
    if (!mounted) return;
    // Use navigatorKey to get a valid BuildContext
    final navigatorContext = navigatorKey.currentContext;
    if (navigatorContext == null) return;
    setState(() {
      _isLoading = true;
    });

    try {
      final imageFile = File(image.path);
      final url = await _uploadSingleImage(imageFile);

      setState(() {
        _uploadedImageUrl = url;
        _isLoading = false;
      });

      if (url == null && mounted) {
        AppMessenger.showSnackBar(navigatorContext, 
          const HOTSnackbarWidget(
            displayText: 'Failed to upload image. Please try again.',
          ).errorSnackbar(),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        AppMessenger.showSnackBar(navigatorContext, 
          const HOTSnackbarWidget(
            displayText: 'Failed to upload image. Please try again.',
          ).errorSnackbar(),
        );
      }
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

    final response = await request.send();
    if (response.statusCode == 200 || response.statusCode == 201) {
      final body = await response.stream.bytesToString();
      final decoded = json.decode(body);
      final data = decoded['result']?['data'];
      return data != null && data is List && data.isNotEmpty
          ? data[0]['location']
          : null;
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
    }
  }

  Future<void> _getOtp() async {
    if (!mounted) return;
    final navigatorContext = navigatorKey.currentContext;
    if (navigatorContext == null) return;

    // Enforce minimum age of 16 years
    if (!_isAtLeast16YearsOld()) {
      AppMessenger.showSnackBar(navigatorContext, 
        const HOTSnackbarWidget(
                displayText: 'You must be at least 16 years old to sign up.')
            .errorSnackbar(),
      );
      return;
    }

    if (_phoneController.text.trim().isEmpty ||
        _phoneController.text.trim().length != 10) {
      AppMessenger.showSnackBar(navigatorContext, 
        const HOTSnackbarWidget(
                displayText: 'Please enter a valid 10-digit phone number')
            .errorSnackbar(),
      );
      return;
    }

    final exists = await ref
        .read(loginProvider.notifier)
        .checkCustomer(number: _phoneController.text.trim());
    if (exists) {
      AppMessenger.showSnackBar(navigatorContext, 
        const HOTSnackbarWidget(
          displayText: 'User already exists with this number.',
        ).errorSnackbar(),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final result =
          await OtpServices.generateOtp(_phoneController.text.trim());
      final otpResponse = jsonDecode(result.body);

      if (otpResponse["success"] == 1) {
        setState(() {
          _isOtpSent = true;
          _isPhoneVerified = false;
          _isLoading = false;
        });
        if (mounted) {
          AppMessenger.showSnackBar(navigatorContext, 
            const HOTSnackbarWidget(displayText: 'OTP sent successfully!')
                .informationSnackbar(),
          );
        }
      } else {
        setState(() {
          _isLoading = false;
        });
        final errorContext = navigatorKey.currentContext;
        if (mounted && errorContext != null) {
          AppMessenger.showSnackBar(errorContext, 
            HOTSnackbarWidget(
              displayText: 'Failed to send OTP',
            ).errorSnackbar(),
          );
        }
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      final errorContext = navigatorKey.currentContext;
      if (mounted && errorContext != null) {
        AppMessenger.showSnackBar(errorContext, 
          const HOTSnackbarWidget(displayText: 'Error sending OTP')
              .errorSnackbar(),
        );
      }
    }
  }

  void _onOtpChanged(int index, String value) {
    if (value.isNotEmpty && index < 4) {
      _otpFocusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _otpFocusNodes[index - 1].requestFocus();
    }

    // Build OTP string
    _receivedOtp = _otpControllers.map((c) => c.text).join();
  }

  Future<void> _verifyOtpAndSubmit() async {
    if (!mounted) return;
    final navigatorContext = navigatorKey.currentContext;
    if (navigatorContext == null) return;
    final messenger = ScaffoldMessenger.of(navigatorContext);

    // Validation
    if (_nameController.text.trim().isEmpty ||
        _nameController.text.trim().length < 3) {
      AppMessenger.showSnackBar(context, 
        const HOTSnackbarWidget(
                displayText: 'Name must be at least 3 characters')
            .errorSnackbar(),
      );
      return;
    }

    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (_emailController.text.trim().isEmpty ||
        !emailRegex.hasMatch(_emailController.text.trim())) {
      AppMessenger.showSnackBar(context, 
        const HOTSnackbarWidget(
                displayText: 'Please enter a valid email address')
            .errorSnackbar(),
      );
      return;
    }

    if (_dobController.text.trim().isEmpty) {
      AppMessenger.showSnackBar(context, 
        const HOTSnackbarWidget(displayText: 'Please select date of birth')
            .errorSnackbar(),
      );
      return;
    }

    if (_phoneController.text.trim().isEmpty ||
        _phoneController.text.trim().length != 10) {
      AppMessenger.showSnackBar(context, 
        const HOTSnackbarWidget(
                displayText: 'Please enter a valid 10-digit phone number')
            .errorSnackbar(),
      );
      return;
    }

    _receivedOtp = _otpControllers.map((c) => c.text).join();

    if (!_isOtpSent) {
      AppMessenger.showSnackBar(context, 
        const HOTSnackbarWidget(displayText: 'Please verify your number')
            .errorSnackbar(),
      );
      return;
    }

    if (_receivedOtp.length != 5) {
      AppMessenger.showSnackBar(context, 
        const HOTSnackbarWidget(displayText: 'Please enter the complete OTP')
            .errorSnackbar(),
      );
      return;
    }

    if (_aliasController.text.trim().isEmpty) {
      AppMessenger.showSnackBar(context, 
        const HOTSnackbarWidget(displayText: 'Please enter your alias')
            .errorSnackbar(),
      );
      return;
    }
    if (_aliasController.text.trim().length > 20) {
      AppMessenger.showSnackBar(context, 
        const HOTSnackbarWidget(
                displayText: 'Alias must be at most 20 characters')
            .errorSnackbar(),
      );
      return;
    }

    if (_aboutMeController.text.trim().isEmpty) {
      AppMessenger.showSnackBar(context, 
        const HOTSnackbarWidget(displayText: 'Please tell us about yourself')
            .errorSnackbar(),
      );
      return;
    }

    if (_passwordController.text.isEmpty) {
      AppMessenger.showSnackBar(context, 
        const HOTSnackbarWidget(displayText: 'Please enter password')
            .errorSnackbar(),
      );
      return;
    }

    if (_passwordController.text != _confirmPasswordController.text) {
      AppMessenger.showSnackBar(context, 
        const HOTSnackbarWidget(displayText: 'Passwords do not match')
            .errorSnackbar(),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Verify OTP
      final result = await OtpServices.verfiyOtp(
          _phoneController.text.trim(), _receivedOtp);
      final verifyOtp = jsonDecode(result.body);

      if (verifyOtp["success"] == 1) {
        setState(() {
          _isPhoneVerified = true;
        });
        AppMessenger.showSnackBar(context, 
          const HOTSnackbarWidget(displayText: "OTP verified successfully")
              .informationSnackbar(),
        );

        // Hash password
        final hashedPassword =
            EncryptionService.hashString(_passwordController.text);

        // Generate login ID
        final loginID = UserServices.generateLoginID();

        // Create customer data for talent
        Map customerFullData = {
          "create_customer": {
            "name": _nameController.text.trim(),
            "email": _emailController.text.trim(),
            "phone_number": _phoneController.text.trim(),
            "password": hashedPassword,
            "date_of_birth": _dobController.text,
            "customer_type": "business customer",
            "business_type": "talent",
            "login_id": loginID,
            "alias": _aliasController.text.trim(),
            "about_me": _aboutMeController.text.trim(),
            "is_verified": false,
            "status": "pending",
          }
        };

        // Add profile image if uploaded
        if (_uploadedImageUrl != null && _uploadedImageUrl!.isNotEmpty) {
          customerFullData["create_customer"]["profile_image"] =
              _uploadedImageUrl;
        }

        // Check if phone exists
        final phoneExists = await ref
            .read(loginProvider.notifier)
            .checkCustomer(number: _phoneController.text.trim());

        if (phoneExists) {
          messenger.clearSnackBars();
          AppMessenger.showSnackBar(context, 
            const HOTSnackbarWidget(
              displayText: "An account already exists for this phone number.",
            ).errorSnackbar(),
          );
          setState(() {
            _isLoading = false;
          });
          return;
        }

        // Create customer
        final List<Map> customerData = await ref
            .read(loginProvider.notifier)
            .createCustomer(customerFullData);

        if (customerData.isEmpty) {
          messenger.clearSnackBars();
          AppMessenger.showSnackBar(context, 
            const HOTSnackbarWidget(
              displayText:
                  "Something went wrong in creating your account, try again!",
            ).errorSnackbar(),
          );
          setState(() {
            _isLoading = false;
          });
        } else {
          messenger.clearSnackBars();
          AppMessenger.showSnackBar(context, 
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
        if (verifyOtp["message"] == "Invalid OTP. Please Try Again" ||
            verifyOtp["message"] ==
                "OTP Expired or already Verified. Please Resend OTP") {
          AppMessenger.showSnackBar(context, 
            HOTSnackbarWidget(displayText: 'Invalid OTP. Please Try Again')
                .errorSnackbar(),
          );
        }
        setState(() {
          _isLoading = false;
        });
      }
    } catch (error) {
      AppMessenger.showSnackBar(context, 
        const HOTSnackbarWidget(
          displayText: "Something went wrong, Please try again!",
        ).errorSnackbar(),
      );
      setState(() {
        _isLoading = false;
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
                      'Register as a Talent',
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
                      'Register now to highlight your abilities, reach the right audience, and grow your career.',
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
                      child: Stack(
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
                                        child: const GradientCircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : Icon(
                                        Icons.edit,
                                        color: Colors.white,
                                        size:
                                            registerIconSize(screenWidth, 0.04),
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.025),

                    // Full Name
                    _buildLabel('Full Name', screenWidth),
                    _buildTextField(
                      controller: _nameController,
                      icon: Icons.person_outline,
                      hintText: 'Enter your full name',
                      screenWidth: screenWidth,
                    ),

                    SizedBox(height: screenHeight * 0.02),

                    // Email
                    _buildLabel('Email Address', screenWidth),
                    _buildTextField(
                      controller: _emailController,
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
                      children: [
                        Expanded(
                          child: _buildTextField(
                            controller: _phoneController,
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
                        if (_phoneController.text.trim().length == 10) ...[
                          SizedBox(width: screenWidth * 0.03),
                          GestureDetector(
                            onTap: _isLoading ? null : _getOtp,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: screenWidth * 0.035,
                                vertical: screenWidth * 0.025,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(
                                    color: _canGetOtp
                                        ? AppColors.rainbowAccent
                                        : Colors.grey),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: _isLoading
                                  ? SizedBox(
                                      width: screenWidth * 0.04,
                                      height: screenWidth * 0.04,
                                      child: const GradientCircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : Text(
                                      'Get OTP',
                                      style: TextStyle(
                                        color: _canGetOtp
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
                              border: Border.all(color: Colors.grey),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: TextField(
                              controller: _otpControllers[index],
                              focusNode: _otpFocusNodes[index],
                              textAlign: TextAlign.center,
                              keyboardType: TextInputType.number,
                              maxLength: 1,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: registerFontFromPx(
                                  screenWidth,
                                  20,
                                  maxOnTablet: 22,
                                ),
                                fontWeight: FontWeight.bold,
                              ),
                              decoration: const InputDecoration(
                                counterText: '',
                                border: InputBorder.none,
                              ),
                              onChanged: (value) => _onOtpChanged(index, value),
                            ),
                          );
                        }),
                      ),

                      SizedBox(height: screenHeight * 0.015),

                      // Resend OTP
                      Center(
                        child: TextButton(
                          onPressed:
                              (_isLoading || !_canGetOtp) ? null : _getOtp,
                          child: Text(
                            'Resend OTP',
                            style: TextStyle(
                              color: Colors.grey,
                              fontSize: registerFont(screenWidth, 0.035,
                                  maxOnTablet: 17),
                            ),
                            textScaleFactor: 1.0,
                          ),
                        ),
                      ),

                      SizedBox(height: screenHeight * 0.015),
                    ] else
                      SizedBox(height: screenHeight * 0.02),

                    // Alias
                    _buildLabel('Alias', screenWidth),
                    _buildTextField(
                      controller: _aliasController,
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
                                  color: Color(0xFF131313),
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
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      readOnly: readOnly,
      obscureText: obscureText,
      maxLines: maxLines,
      inputFormatters: inputFormatters,
      style: TextStyle(
        color: Colors.white,
        fontSize: registerFontFromPx(screenWidth, 16, maxOnTablet: 18),
      ),
      decoration: InputDecoration(
        prefixIcon: Icon(
          icon,
          color: Colors.grey,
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
        border: const UnderlineInputBorder(
          borderSide: BorderSide(color: Colors.white),
        ),
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: Colors.white.withOpacity(.3)),
        ),
        focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: AppColors.rainbowAccent),
        ),
      ),
    );
  }
}
