import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:dotted_border/dotted_border.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:house_of_talent/screens/shared/success_screen.dart';
import 'package:house_of_talent/services/encryption_service.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/widgets/error%20handlers/toast_widget.dart';
import 'package:image_picker/image_picker.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/providers/customer_provider.dart';
import 'package:house_of_talent/providers/image_upload_provider.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/services/otp_services.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:smart_auth/smart_auth.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/screens/login_and_registration/register_screen_layout.dart';
import 'package:house_of_talent/data/india_locations.dart';
import 'package:house_of_talent/widgets/india_city_picker.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

const String registerOrgDraftPayloadKey = 'register_org_payload_draft_v1';
const String registerOrgDraftStepKey = 'register_org_payload_draft_step_v1';

class RegisterOrganizationScreen extends ConsumerStatefulWidget {
  final bool loadFromDraft;

  const RegisterOrganizationScreen({
    super.key,
    this.loadFromDraft = true,
  });

  @override
  ConsumerState<RegisterOrganizationScreen> createState() =>
      _RegisterOrganizationScreenState();
}

class _RegisterOrganizationScreenState
    extends ConsumerState<RegisterOrganizationScreen> {
  static const int _totalSteps = 7;
  int _currentStep = 0;

  final _orgNameController = TextEditingController();
  final _orgTypeController = TextEditingController();
  final _yearController = TextEditingController();
  final _registrationNumberController = TextEditingController();
  final _addressLine1Controller = TextEditingController();
  final _addressLine2Controller = TextEditingController();
  final _contactPersonController = TextEditingController();
  final _designationController = TextEditingController();
  final _emailController = TextEditingController();
  final _ownerEmailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _pincodeController = TextEditingController();
  final _panController = TextEditingController();
  final _gstController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _ifscController = TextEditingController();
  final _instagramController = TextEditingController();
  final _websiteController = TextEditingController();
  final _teamSizeController = TextEditingController();
  final _servicesController = TextEditingController();
  final _aboutController = TextEditingController();
  final _declarationNameController = TextEditingController();

  XFile? _logo;
  XFile? _ownerIdProof;
  String? _logoUrl;
  String? _ownerIdProofUrl;
  PlatformFile? _panCardCopy;
  PlatformFile? _aadharCardCopy;
  PlatformFile? _businessRegistrationProof;
  PlatformFile? _addressProof;
  PlatformFile? _cancelledCheque;
  String? _panCardCopyUrl;
  String? _aadharCardCopyUrl;
  String? _businessRegistrationProofUrl;
  String? _addressProofUrl;
  String? _cancelledChequeUrl;
  bool _isSubmitting = false;
  String _uploadStatusText = '';
  Map<String, dynamic> _payloadByPages = {};
  String _draftLoginId = '';
  String? _signatureImageBase64;
  String? _signatureImageUrl;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  final List<String> _orgTypes = const [
    'Proprietary',
    'Partnership',
    'LLP',
    'Private Limited',
    'Limited'
  ];
  final List<String> _productionTypeOptions = const [
    'Film',
    'Web Series',
    'TV Shows',
    'Ads',
    'Events',
  ];
  final List<String> _servicesOfferedOptions = const [
    'Shooting',
    'Casting',
    'Direction',
    'Post Production',
  ];
  final Set<String> _selectedProductionTypes = {};
  final Set<String> _selectedServicesOffered = {};
  final List<Offset?> _signaturePoints = <Offset?>[];
  final List<TextEditingController> _ownerOtpControllers =
      List.generate(5, (_) => TextEditingController());
  late final List<FocusNode> _ownerOtpFocusNodes;
  bool _isOwnerOtpSent = false;
  bool _isOwnerOtpVerified = false;
  bool _isOwnerOtpLoading = false;
  String? _verifiedDraftPhoneNumber;

  Timer? _ownerOtpTimer;
  int _ownerTimerSeconds = 0;
  bool get _isOwnerTimerRunning => _ownerTimerSeconds > 0;
  String _lastOwnerOtpPhoneNumber = '';
  final SmartAuth _smartAuth = SmartAuth.instance;

  final Map<String, String> _errors = {};
  bool _hasSubmittedStep = false;

  @override
  void initState() {
    super.initState();
    _draftLoginId = UserServices.generateLoginID();
    _phoneController.addListener(_onOwnerPhoneChanged);

    _ownerOtpFocusNodes = List.generate(
      5,
      (index) => FocusNode(
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.backspace &&
              _ownerOtpControllers[index].text.isEmpty &&
              index > 0) {
            _ownerOtpControllers[index - 1].clear();
            _ownerOtpFocusNodes[index - 1].requestFocus();
            if (_hasSubmittedStep) {
              _updateFieldError('otp');
            }
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
      ),
    );
    if (widget.loadFromDraft) {
      _loadDraftFromPrefs();
    }
  }

  @override
  void dispose() {
    _stopOwnerTimer();
    _smartAuth.removeUserConsentApiListener();
    _orgNameController.dispose();
    _orgTypeController.dispose();
    _yearController.dispose();
    _registrationNumberController.dispose();
    _addressLine1Controller.dispose();
    _addressLine2Controller.dispose();
    _contactPersonController.dispose();
    _designationController.dispose();
    _emailController.dispose();
    _ownerEmailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    _panController.dispose();
    _gstController.dispose();
    _bankNameController.dispose();
    _accountNumberController.dispose();
    _ifscController.dispose();
    _instagramController.dispose();
    _websiteController.dispose();
    _teamSizeController.dispose();
    _servicesController.dispose();
    _aboutController.dispose();
    _declarationNameController.dispose();
    for (final controller in _ownerOtpControllers) {
      controller.dispose();
    }
    for (final node in _ownerOtpFocusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _onOwnerPhoneChanged() {
    _updateOtpButtonState();
    final currentPhone = _phoneController.text.trim();
    if (_isOwnerOtpSent &&
        _lastOwnerOtpPhoneNumber.isNotEmpty &&
        currentPhone != _lastOwnerOtpPhoneNumber) {
      _stopOwnerTimer();
      _smartAuth.removeUserConsentApiListener();
      _isOwnerOtpSent = false;
      _isOwnerOtpVerified = false;
      _passwordController.clear();
      _confirmPasswordController.clear();
      for (final c in _ownerOtpControllers) {
        c.clear();
      }
    }
    if (currentPhone.length != 10) {
      _errors.remove('otp');
    }
    _updateFieldError('phone');
    setState(() {});
  }

  void _startOwnerTimer([int seconds = 30]) {
    _ownerOtpTimer?.cancel();
    setState(() {
      _ownerTimerSeconds = seconds;
    });

    _ownerOtpTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_ownerTimerSeconds > 1) {
          _ownerTimerSeconds--;
        } else {
          _ownerTimerSeconds = 0;
          timer.cancel();
        }
      });
    });
  }

  void _stopOwnerTimer() {
    _ownerOtpTimer?.cancel();
    _ownerOtpTimer = null;
    if (mounted) {
      setState(() {
        _ownerTimerSeconds = 0;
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
          _applyOwnerOtp(code);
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

  void _applyOwnerOtp(String code) {
    final digits = code.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;

    setState(() {
      for (int i = 0; i < 5; i++) {
        if (i < digits.length) {
          _ownerOtpControllers[i].text = digits[i];
        } else {
          _ownerOtpControllers[i].clear();
        }
      }
      if (_hasSubmittedStep) {
        _updateFieldError('otp');
      } else {
        _errors.remove('otp');
      }
    });

    if (digits.length >= 5 && mounted) {
      FocusScope.of(context).unfocus();
    }
  }

  String? _getFieldError(String fieldKey) {
    switch (fieldKey) {
      case 'orgName':
        final name = _orgNameController.text.trim();
        if (name.isEmpty) return 'Please enter organization name';
        if (name.length < 3)
          return 'Organization name must be at least 3 characters';
        return null;

      case 'orgType':
        if (_orgTypeController.text.trim().isEmpty) {
          return 'Please select organization type';
        }
        return null;

      case 'year':
        if (_yearController.text.trim().isEmpty) {
          return 'Please select year of establishment';
        }
        return null;

      case 'logo':
        if (_logo == null && (_logoUrl == null || _logoUrl!.isEmpty)) {
          return 'Please upload organization logo';
        }
        return null;

      case 'contactPerson':
        final name = _contactPersonController.text.trim();
        if (name.isEmpty) return 'Please enter name';
        if (name.length < 3) return 'Name must be at least 3 characters';
        return null;

      case 'designation':
        if (_designationController.text.trim().isEmpty) {
          return 'Please enter designation';
        }
        return null;

      case 'phone':
        final phone = _phoneController.text.trim();
        if (phone.isEmpty) return 'Please enter mobile number';
        if (phone.length != 10)
          return 'Please enter a valid 10-digit phone number';
        if (!_isOwnerOtpVerified && !_isOwnerOtpSent) {
          return 'Please click Get OTP to verify your mobile number';
        }
        return null;

      case 'otp':
        if (_phoneController.text.trim().length != 10) return null;
        if (_isOwnerOtpVerified) return null;
        if (!_isOwnerOtpSent) return null;
        final otp = _ownerOtpControllers.map((c) => c.text).join();
        if (otp.isEmpty) return 'Please enter OTP';
        if (otp.length != 5) return 'Please enter complete 5-digit OTP';
        return null;

      case 'password':
        final password = _passwordController.text;
        if (password.isEmpty) return 'Please enter password';
        if (password.length < 6)
          return 'Password must be at least 6 characters';
        return null;

      case 'confirmPassword':
        final confirmPassword = _confirmPasswordController.text;
        if (confirmPassword.isEmpty) return 'Please confirm password';
        if (confirmPassword != _passwordController.text) {
          return 'Passwords do not match';
        }
        return null;

      case 'email':
        final email = _emailController.text.trim();
        if (email.isEmpty) return 'Please enter organization email';
        final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
        if (!emailRegex.hasMatch(email))
          return 'Please enter a valid email address';
        return null;

      case 'ownerEmail':
        final ownerEmail = _ownerEmailController.text.trim();
        if (ownerEmail.isNotEmpty) {
          final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
          if (!emailRegex.hasMatch(ownerEmail)) {
            return 'Please enter a valid email address';
          }
        }
        return null;

      case 'ownerIdProof':
        if (_ownerIdProof == null &&
            (_ownerIdProofUrl == null || _ownerIdProofUrl!.isEmpty)) {
          return 'Please upload owner ID proof';
        }
        return null;

      case 'addressLine1':
        if (_addressLine1Controller.text.trim().isEmpty) {
          return 'Please enter address line 1';
        }
        return null;

      case 'state':
        if (_stateController.text.trim().isEmpty) {
          return 'Please select state';
        }
        return null;

      case 'city':
        if (_cityController.text.trim().isEmpty) {
          return 'Please select city';
        }
        return null;

      case 'pincode':
        final pincode = _pincodeController.text.trim();
        if (pincode.isEmpty) return 'Please enter pincode';
        if (pincode.length != 6) return 'Please enter a valid 6-digit pincode';
        return null;

      case 'pan':
        final pan = _panController.text.trim();
        if (pan.isEmpty) return 'Please enter PAN number';
        if (!_isValidPan(pan)) return 'Please enter a valid PAN number';
        return null;

      case 'gst':
        final gst = _gstController.text.trim();
        if (gst.isEmpty) return 'Please enter GST number';
        if (!_isValidGst(gst)) return 'Please enter a valid GST number';
        return null;

      case 'bankName':
        if (_bankNameController.text.trim().isEmpty) {
          return 'Please enter bank name';
        }
        return null;

      case 'accountNumber':
        final acc = _accountNumberController.text.trim();
        if (acc.isEmpty) return 'Please enter account number';
        if (acc.length < 9) return 'Please enter a valid account number';
        return null;

      case 'ifsc':
        final ifsc = _ifscController.text.trim();
        if (ifsc.isEmpty) return 'Please enter IFSC code';
        if (!_isValidIfsc(ifsc)) return 'Please enter a valid IFSC code';
        return null;

      case 'productionTypes':
        if (_selectedProductionTypes.isEmpty) {
          return 'Please select at least one production type';
        }
        return null;

      case 'servicesOffered':
        if (_selectedServicesOffered.isEmpty) {
          return 'Please select at least one service offered';
        }
        return null;

      case 'panCardCopy':
        if (_panCardCopy == null &&
            (_panCardCopyUrl == null || _panCardCopyUrl!.isEmpty)) {
          return 'Please upload PAN card copy';
        }
        return null;

      case 'aadharCardCopy':
        if (_aadharCardCopy == null &&
            (_aadharCardCopyUrl == null || _aadharCardCopyUrl!.isEmpty)) {
          return 'Please upload Aadhar card copy';
        }
        return null;

      case 'businessRegistrationProof':
        if (_businessRegistrationProof == null &&
            (_businessRegistrationProofUrl == null ||
                _businessRegistrationProofUrl!.isEmpty)) {
          return 'Please upload business registration proof';
        }
        return null;

      case 'addressProof':
        if (_addressProof == null &&
            (_addressProofUrl == null || _addressProofUrl!.isEmpty)) {
          return 'Please upload address proof';
        }
        return null;

      case 'cancelledCheque':
        if (_cancelledCheque == null &&
            (_cancelledChequeUrl == null || _cancelledChequeUrl!.isEmpty)) {
          return 'Please upload cancelled cheque';
        }
        return null;

      case 'declarationName':
        final name = _declarationNameController.text.trim();
        if (name.isEmpty) return 'Please enter your full name';
        if (name.length < 3) return 'Name must be at least 3 characters';
        return null;

      case 'signature':
        if (!_hasSignature) {
          return 'Please sign above using your finger';
        }
        return null;

      default:
        return null;
    }
  }

  void _updateFieldError(String fieldKey) {
    if (!_hasSubmittedStep) return;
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

  Future<void> _pickLogo() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    if (!mounted) return;
    setState(() {
      _logo = image;
      _logoUrl = null;
      _errors.remove('logo');
    });
  }

  Future<void> _pickOwnerIdProof() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    if (!mounted) return;
    setState(() {
      _ownerIdProof = image;
      _ownerIdProofUrl = null;
      _errors.remove('ownerIdProof');
    });
  }

  Future<void> _pickYear(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 5),
      firstDate: DateTime(1950),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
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
    if (picked != null && mounted) {
      setState(() {
        _yearController.text = picked.year.toString();
        _errors.remove('year');
      });
    }
  }

  String _asString(dynamic value) => value?.toString() ?? '';

  List<String> _asStringList(dynamic value) {
    if (value is List) {
      return value.map((e) => e.toString()).toList();
    }
    return const [];
  }

  Map<String, dynamic> _buildPayloadByPages() {
    final phone = _phoneController.text.trim();
    final password = _passwordController.text.trim();
    final hashedPassword =
        password.isEmpty ? '' : EncryptionService.hashString(password);

    return <String, dynamic>{
      "name": _contactPersonController.text.trim(),
      "email": _emailController.text.trim(),
      "phone_number": phone,
      "password": hashedPassword,
      "date_of_birth": "",
      "customer_type": "business customer",
      "business_type": "org",
      "login_id": _draftLoginId,
      "alias": "",
      "about_me": "",
      "is_verified": false,
      'basic_information': {
        'organization_name': _orgNameController.text.trim(),
        'organization_type': _orgTypeController.text.trim(),
        'year_of_establishment': _yearController.text.trim(),
        'registration_number': _registrationNumberController.text.trim(),
        'logo': _logoUrl,
      },
      'owner_details': {
        'owner_name': _contactPersonController.text.trim(),
        'designation': _designationController.text.trim(),
        'mobile_number': phone,
        'mobile_verified': _isOwnerOtpVerified,
        'organization_email': _emailController.text.trim(),
        'owner_email': _ownerEmailController.text.trim(),
        'owner_id_proof_url': _ownerIdProofUrl,
      },
      'office_address': {
        'address_line_1': _addressLine1Controller.text.trim(),
        'address_line_2': _addressLine2Controller.text.trim(),
        'city': _cityController.text.trim(),
        'state': _stateController.text.trim(),
        'pincode': _pincodeController.text.trim(),
      },
      'financial_details': {
        'pan_number': _panController.text.trim(),
        'gst_number': _gstController.text.trim(),
        'bank_name': _bankNameController.text.trim(),
        'account_number': _accountNumberController.text.trim(),
        'ifsc_code': _ifscController.text.trim(),
      },
      'production_details': {
        'type_of_production': _selectedProductionTypes.toList(),
        'services_offered': _selectedServicesOffered.toList(),
      },
      'documents': {
        'pan_card_copy_url': _panCardCopyUrl,
        'aadhar_card_copy_url': _aadharCardCopyUrl,
        'business_registration_proof_url': _businessRegistrationProofUrl,
        'address_proof_url': _addressProofUrl,
        'cancelled_cheque_url': _cancelledChequeUrl,
      },
      'declaration': {
        'full_name': _declarationNameController.text.trim(),
        'signature_image_url': _signatureImageUrl,
      },
    };
  }

  Future<void> _saveDraftToPrefs({int? nextStep}) async {
    if (_hasSignature) {
      _signatureImageBase64 = await _captureSignatureAsBase64();
    } else {
      _signatureImageBase64 = null;
    }
    _payloadByPages = _buildPayloadByPages();
    final draftPayload = Map<String, dynamic>.from(_payloadByPages);
    // Persist raw password in draft so user can resume without retyping.
    draftPayload['password'] = _passwordController.text.trim();
    await HiveStorageService.box
        .put(registerOrgDraftPayloadKey, jsonEncode(draftPayload));
    await HiveStorageService.box
        .put(registerOrgDraftStepKey, nextStep ?? _currentStep);
    final draftRaw =
        HiveStorageService.box.get(registerOrgDraftPayloadKey) as String?;
    if (draftRaw == null || draftRaw.isEmpty) return;
    try {
      final draftMap = Map<String, dynamic>.from(jsonDecode(draftRaw));
      if ((draftMap['password']?.toString() ?? '').isNotEmpty) {
        draftMap['password'] = '******';
      }
      debugPrint(
        'Register organization draft payload:\n'
        '${const JsonEncoder.withIndent('  ').convert(draftMap)}',
      );
    } catch (_) {
      debugPrint('Invalid draft payload in Hive: $draftRaw');
    }
  }

  Future<void> _clearDraftFromPrefs() async {
    await HiveStorageService.box.delete(registerOrgDraftPayloadKey);
    await HiveStorageService.box.delete(registerOrgDraftStepKey);
  }

  Future<void> _loadDraftFromPrefs() async {
    final draftRaw =
        HiveStorageService.box.get(registerOrgDraftPayloadKey) as String?;
    if (draftRaw == null || draftRaw.isEmpty) return;
    final draftMap = Map<String, dynamic>.from(jsonDecode(draftRaw));
    if ((draftMap['password']?.toString() ?? '').isNotEmpty) {
      draftMap['password'] = '******';
    }
    debugPrint(
      const JsonEncoder.withIndent('  ').convert(draftMap),
    );
    var isDraftLoaded = false;
    try {
      final decoded = jsonDecode(draftRaw);
      if (decoded is! Map) return;
      final payload = Map<String, dynamic>.from(decoded);
      final basicInfo =
          Map<String, dynamic>.from(payload['basic_information'] ?? {});
      final ownerDetails =
          Map<String, dynamic>.from(payload['owner_details'] ?? {});
      final officeAddress =
          Map<String, dynamic>.from(payload['office_address'] ?? {});
      final financialDetails =
          Map<String, dynamic>.from(payload['financial_details'] ?? {});
      final productionDetails =
          Map<String, dynamic>.from(payload['production_details'] ?? {});
      final documents = Map<String, dynamic>.from(payload['documents'] ?? {});
      final declaration =
          Map<String, dynamic>.from(payload['declaration'] ?? {});
      final savedStep = HiveStorageService.box
          .get(registerOrgDraftStepKey, defaultValue: 0) as int;

      if (!mounted) return;
      setState(() {
        _payloadByPages = payload;
        _currentStep = savedStep.clamp(0, _totalSteps - 1);

        _contactPersonController.text = _asString(payload['name']);
        _emailController.text = _asString(payload['email']);
        _phoneController.text = _asString(payload['phone_number']);
        final draftPassword = _asString(payload['password']);
        _passwordController.text = draftPassword;
        _confirmPasswordController.text = draftPassword;
        _draftLoginId = _asString(payload['login_id']).isNotEmpty
            ? _asString(payload['login_id'])
            : _draftLoginId;

        _orgNameController.text = _asString(basicInfo['organization_name']);
        _orgTypeController.text = _asString(basicInfo['organization_type']);
        _yearController.text = _asString(basicInfo['year_of_establishment']);
        _registrationNumberController.text =
            _asString(basicInfo['registration_number']);
        _logoUrl = _asString(basicInfo['logo']).isEmpty
            ? null
            : _asString(basicInfo['logo']);

        _designationController.text = _asString(ownerDetails['designation']);
        _ownerEmailController.text = _asString(ownerDetails['owner_email']);
        _isOwnerOtpVerified = ownerDetails['mobile_verified'] == true;
        _verifiedDraftPhoneNumber =
            _isOwnerOtpVerified ? _asString(payload['phone_number']) : null;
        _ownerIdProofUrl = _asString(ownerDetails['owner_id_proof_url']).isEmpty
            ? null
            : _asString(ownerDetails['owner_id_proof_url']);

        _addressLine1Controller.text =
            _asString(officeAddress['address_line_1']);
        _addressLine2Controller.text =
            _asString(officeAddress['address_line_2']);
        _cityController.text = _asString(officeAddress['city']);
        _stateController.text = _asString(officeAddress['state']);
        if (_stateController.text.trim().isEmpty &&
            _cityController.text.trim().isNotEmpty) {
          _stateController.text =
              IndiaLocations.stateForCity(_cityController.text.trim()) ?? '';
        }
        _pincodeController.text = _asString(officeAddress['pincode']);

        _panController.text = _asString(financialDetails['pan_number']);
        _gstController.text = _asString(financialDetails['gst_number']);
        _bankNameController.text = _asString(financialDetails['bank_name']);
        _accountNumberController.text =
            _asString(financialDetails['account_number']);
        _ifscController.text = _asString(financialDetails['ifsc_code']);

        _selectedProductionTypes
          ..clear()
          ..addAll(_asStringList(productionDetails['type_of_production']));
        _selectedServicesOffered
          ..clear()
          ..addAll(_asStringList(productionDetails['services_offered']));

        _panCardCopyUrl = _asString(documents['pan_card_copy_url']).isEmpty
            ? null
            : _asString(documents['pan_card_copy_url']);
        _aadharCardCopyUrl =
            _asString(documents['aadhar_card_copy_url']).isEmpty
                ? null
                : _asString(documents['aadhar_card_copy_url']);
        _businessRegistrationProofUrl =
            _asString(documents['business_registration_proof_url']).isEmpty
                ? null
                : _asString(documents['business_registration_proof_url']);
        _addressProofUrl = _asString(documents['address_proof_url']).isEmpty
            ? null
            : _asString(documents['address_proof_url']);
        _cancelledChequeUrl =
            _asString(documents['cancelled_cheque_url']).isEmpty
                ? null
                : _asString(documents['cancelled_cheque_url']);

        _declarationNameController.text = _asString(declaration['full_name']);
        _signatureImageUrl =
            _asString(declaration['signature_image_url']).isEmpty
                ? null
                : _asString(declaration['signature_image_url']);
        _signatureImageBase64 =
            _asString(declaration['signature_image_base64']).isEmpty
                ? null
                : _asString(declaration['signature_image_base64']);
      });
      isDraftLoaded = true;
    } catch (_) {
    } finally {
      if (isDraftLoaded && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _showInfo('Data retrieved from drafts');
        });
      }
    }
  }

  Future<void> _onNextTap() async {
    if (_isSubmitting) return;

    _hasSubmittedStep = true;
    _errors.remove('submit');

    if (!_validateCurrentStep()) {
      if (_currentStep == 1) {
        if (!_isOwnerOtpVerified && !_isOwnerOtpSent) {
          _showError('Please click Get OTP to verify your mobile number');
          AppMessenger.showSnackBar(
            context,
            const HOTSnackbarWidget(
              displayText: 'Please click Get OTP to verify your mobile number',
            ).errorSnackbar(),
          );
        } else if (!_isOwnerOtpVerified) {
          final otp = _ownerOtpControllers.map((c) => c.text).join();
          if (otp.isEmpty) {
            _showError('Please enter OTP');
            AppMessenger.showSnackBar(
              context,
              const HOTSnackbarWidget(
                displayText: 'Please enter OTP',
              ).errorSnackbar(),
            );
          } else if (otp.length != 5) {
            _showError('Please enter complete 5-digit OTP');
            AppMessenger.showSnackBar(
              context,
              const HOTSnackbarWidget(
                displayText: 'Please enter complete 5-digit OTP',
              ).errorSnackbar(),
            );
          }
        }
      }
      return;
    }

    if (_currentStep == 1) {
      if (!_isOwnerOtpVerified) {
        final otpVerified = await _verifyOwnerOtp();
        if (!otpVerified) return;
      }
      if (!_isPasswordSectionValid()) {
        _validateCurrentStep();
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
      _uploadStatusText = '';
    });

    final imageUploadNotifier = ref.read(imageUploadProvider.notifier);

    Future<String?> uploadDoc({
      required PlatformFile file,
      required String label,
    }) async {
      if (file.path == null || file.path!.trim().isEmpty) {
        _showError('$label path not found');
        return null;
      }
      if (mounted) {
        setState(() {
          _uploadStatusText = 'Uploading $label...';
        });
      }
      return imageUploadNotifier.uploadSingleDocument(File(file.path!));
    }

    if (_currentStep < _totalSteps - 1) {
      if (_currentStep == 0 && _logo != null && _logoUrl == null) {
        setState(() {
          _uploadStatusText = 'Uploading organization logo...';
        });
        _logoUrl =
            await imageUploadNotifier.uploadSingleImage(File(_logo!.path));
        if (_logoUrl == null) {
          _showError('Failed to upload organization logo');
          if (mounted) {
            setState(() {
              _isSubmitting = false;
              _uploadStatusText = '';
            });
          }
          return;
        }
      }

      if (_currentStep == 1 &&
          _ownerIdProof != null &&
          _ownerIdProofUrl == null) {
        setState(() {
          _uploadStatusText = 'Uploading owner ID proof...';
        });
        _ownerIdProofUrl = await imageUploadNotifier.uploadSingleImage(
          File(_ownerIdProof!.path),
        );
        if (_ownerIdProofUrl == null) {
          _showError('Failed to upload owner ID proof');
          if (mounted) {
            setState(() {
              _isSubmitting = false;
              _uploadStatusText = '';
            });
          }
          return;
        }
      }

      if (_currentStep == 5) {
        if (_panCardCopy != null && _panCardCopyUrl == null) {
          _panCardCopyUrl = await uploadDoc(
            file: _panCardCopy!,
            label: 'PAN Card copy',
          );
          if (_panCardCopyUrl == null) {
            _showError('Failed to upload PAN Card copy');
            if (mounted) {
              setState(() {
                _isSubmitting = false;
                _uploadStatusText = '';
              });
            }
            return;
          }
        }

        if (_aadharCardCopy != null && _aadharCardCopyUrl == null) {
          _aadharCardCopyUrl = await uploadDoc(
            file: _aadharCardCopy!,
            label: 'Aadhar Card copy',
          );
          if (_aadharCardCopyUrl == null) {
            _showError('Failed to upload Aadhar Card copy');
            if (mounted) {
              setState(() {
                _isSubmitting = false;
                _uploadStatusText = '';
              });
            }
            return;
          }
        }

        if (_businessRegistrationProof != null &&
            _businessRegistrationProofUrl == null) {
          _businessRegistrationProofUrl = await uploadDoc(
            file: _businessRegistrationProof!,
            label: 'Business Registration proof',
          );
          if (_businessRegistrationProofUrl == null) {
            _showError('Failed to upload Business Registration proof');
            if (mounted) {
              setState(() {
                _isSubmitting = false;
                _uploadStatusText = '';
              });
            }
            return;
          }
        }

        if (_addressProof != null && _addressProofUrl == null) {
          _addressProofUrl = await uploadDoc(
            file: _addressProof!,
            label: 'Address proof',
          );
          if (_addressProofUrl == null) {
            _showError('Failed to upload Address proof');
            if (mounted) {
              setState(() {
                _isSubmitting = false;
                _uploadStatusText = '';
              });
            }
            return;
          }
        }

        if (_cancelledCheque != null && _cancelledChequeUrl == null) {
          _cancelledChequeUrl = await uploadDoc(
            file: _cancelledCheque!,
            label: 'Cancelled cheque',
          );
          if (_cancelledChequeUrl == null) {
            _showError('Failed to upload Cancelled cheque');
            if (mounted) {
              setState(() {
                _isSubmitting = false;
                _uploadStatusText = '';
              });
            }
            return;
          }
        }
      }

      await _saveDraftToPrefs(nextStep: _currentStep + 1);

      setState(() {
        _currentStep++;
        _isSubmitting = false;
        _uploadStatusText = '';
        _hasSubmittedStep = false;
        _errors.clear();
      });
      return;
    }

    if (_logo != null && _logoUrl == null) {
      _logoUrl = await imageUploadNotifier.uploadSingleImage(File(_logo!.path));
      if (_logoUrl == null) {
        _showError('Failed to upload organization logo');
        return;
      }
    }

    if (_ownerIdProof != null && _ownerIdProofUrl == null) {
      _ownerIdProofUrl = await imageUploadNotifier.uploadSingleImage(
        File(_ownerIdProof!.path),
      );
      if (_ownerIdProofUrl == null) {
        _showError('Failed to upload owner ID proof');
        return;
      }
    }

    if (_hasSignature &&
        (_signatureImageUrl == null || _signatureImageUrl!.isEmpty)) {
      setState(() {
        _uploadStatusText = 'Uploading e-sign...';
      });
      _signatureImageUrl = await _uploadSignatureToAws(imageUploadNotifier);
      if (_signatureImageUrl == null || _signatureImageUrl!.isEmpty) {
        _showError('Failed to upload e-sign');
        if (mounted) {
          setState(() {
            _isSubmitting = false;
            _uploadStatusText = '';
          });
        }
        return;
      }
    }

    _payloadByPages = _buildPayloadByPages();
    await _saveDraftToPrefs(nextStep: _currentStep);

    final finalPayload = Map<String, dynamic>.from(_payloadByPages);
    final declaration =
        Map<String, dynamic>.from(finalPayload['declaration'] ?? {});
    // Keep base64 only for local draft storage; send URL to API.
    declaration.remove('signature_image_base64');
    finalPayload['declaration'] = declaration;

    if ((finalPayload['password']?.toString() ?? '').isEmpty) {
      _showError(
          'Password is missing. Please verify mobile and enter password.');
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _uploadStatusText = '';
        });
      }
      return;
    }

    HttpLogger.logEvent(
        'RegisterOrg.submit', 'Final registration payload built', {
      'domain_name': PrimaryConfigData.domainName,
      'payload': finalPayload,
    });

    setState(() {
      _uploadStatusText = 'Creating customer...';
    });

    final customerData = await ref
        .read(loginProvider.notifier)
        .createCustomer({"create_customer": finalPayload});
    HttpLogger.logEvent(
        'RegisterOrg.submit', 'createCustomer result', customerData);

    if (customerData.isEmpty) {
      _showError('Something went wrong while creating your account');
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _uploadStatusText = '';
        });
      }
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const SuccessScreen(),
      ),
    );

    await _clearDraftFromPrefs();

    if (mounted) {
      setState(() {
        _isSubmitting = false;
        _uploadStatusText = '';
      });
    }
  }

  bool _isEmpty(TextEditingController controller) {
    return controller.text.trim().isEmpty;
  }

  bool _isValidPan(String pan) {
    final regex = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$', caseSensitive: false);
    return regex.hasMatch(pan.trim());
  }

  bool _isValidGst(String gst) {
    final value = gst.trim().toUpperCase();
    if (value.length != 15) return false;

    // 1-2: State code as per GST state/UT codes.
    const validStateCodes = <String>{
      '01',
      '02',
      '03',
      '04',
      '05',
      '06',
      '07',
      '08',
      '09',
      '10',
      '11',
      '12',
      '13',
      '14',
      '15',
      '16',
      '17',
      '18',
      '19',
      '20',
      '21',
      '22',
      '23',
      '24',
      '25',
      '26',
      '27',
      '28',
      '29',
      '30',
      '31',
      '32',
      '33',
      '34',
      '35',
      '36',
      '37',
      '38',
      '97'
    };
    final stateCode = value.substring(0, 2);
    if (!validStateCodes.contains(stateCode)) return false;

    // 3-12: PAN
    final panPart = value.substring(2, 12);
    if (!RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$').hasMatch(panPart)) return false;

    // 13: Entity number (1-9 or A-Z)
    final entityCode = value.substring(12, 13);
    if (!RegExp(r'^[1-9A-Z]$').hasMatch(entityCode)) return false;

    // 14: Default character should be Z for most registrations.
    final defaultChar = value.substring(13, 14);
    if (defaultChar != 'Z') return false;

    // 15: Alphanumeric checksum
    final checksum = value.substring(14, 15);
    return RegExp(r'^[0-9A-Z]$').hasMatch(checksum);
  }

  bool _isValidIfsc(String ifsc) {
    final value = ifsc.trim().toUpperCase();
    if (value.length != 11) return false;

    // 1-4: Bank code letters
    final bankCode = value.substring(0, 4);
    if (!RegExp(r'^[A-Z]{4}$').hasMatch(bankCode)) return false;

    // 5: Reserved separator
    if (value.substring(4, 5) != '0') return false;

    // 6-11: Branch code (alphanumeric)
    final branchCode = value.substring(5, 11);
    return RegExp(r'^[A-Z0-9]{6}$').hasMatch(branchCode);
  }

  bool _isStrongPassword(String password) {
    final value = password.trim();
    return value.length >= 6;
  }

  bool _isPasswordSectionValid() {
    if (!_isOwnerOtpVerified) return true;
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();
    if (password.isEmpty || confirmPassword.isEmpty) return false;
    if (!_isStrongPassword(password)) return false;
    return password == confirmPassword;
  }

  Future<void> _sendOwnerOtp() async {
    setState(() {
      _isOwnerOtpLoading = true;
    });

    if (_phoneController.text.trim().length != 10) {
      setState(() {
        _isOwnerOtpLoading = false;
        _errors['phone'] = 'Please enter a valid 10-digit phone number';
      });
      return;
    }

    final exists = await ref
        .read(loginProvider.notifier)
        .checkCustomer(number: _phoneController.text.trim());
    if (exists) {
      setState(() {
        _isOwnerOtpLoading = false;
        _errors['phone'] = 'User already exists with this number.';
      });
      return;
    }

    try {
      final result =
          await OtpServices.generateOtp(_phoneController.text.trim());
      final response = jsonDecode(result.body);
      HttpLogger.logEvent('RegisterOrg.sendOwnerOtp', 'Parsed OTP response', {
        'status_code': result.statusCode,
        'response': response,
      });
      if (response['success'] == 1) {
        setState(() {
          _isOwnerOtpSent = true;
          _isOwnerOtpVerified = false;
          _errors.remove('phone');
          _errors.remove('otp');
          _lastOwnerOtpPhoneNumber = _phoneController.text.trim();
          for (final c in _ownerOtpControllers) {
            c.clear();
          }
        });
        if (_ownerOtpFocusNodes.isNotEmpty) {
          _ownerOtpFocusNodes[0].requestFocus();
        }
        _startOwnerTimer(30);
        _listenForSms();
        _showInfo('OTP sent successfully');
      } else {
        setState(() {
          _errors['otp'] = response['message'] ?? 'Failed to send OTP';
        });
      }
    } catch (e, st) {
      HttpLogger.logEvent(
          'RegisterOrg.sendOwnerOtp', 'Send OTP failed: $e\n$st');
      setState(() {
        _errors['otp'] = 'Error sending OTP';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isOwnerOtpLoading = false;
        });
      }
    }
  }

  void _onOwnerOtpChanged(int index, String value) {
    if (value.isEmpty) {
      if (index > 0) {
        _ownerOtpFocusNodes[index - 1].requestFocus();
      }
      if (_hasSubmittedStep) {
        _updateFieldError('otp');
      }
      return;
    }

    final digits = value.replaceAll(RegExp(r'\D'), '');

    // Handle paste or auto-fill of multiple digits
    if (digits.length > 1) {
      if (digits.length >= 5) {
        _applyOwnerOtp(digits.substring(0, 5));
        return;
      } else {
        for (int i = 0; i < digits.length && (index + i) < 5; i++) {
          _ownerOtpControllers[index + i].text = digits[i];
        }
        final nextIndex = (index + digits.length).clamp(0, 4);
        _ownerOtpFocusNodes[nextIndex].requestFocus();
        if (_hasSubmittedStep) {
          _updateFieldError('otp');
        }
        return;
      }
    }

    // Single digit manual entry
    if (digits.isNotEmpty) {
      _ownerOtpControllers[index].text = digits[digits.length - 1];
      _ownerOtpControllers[index].selection =
          const TextSelection.collapsed(offset: 1);
      if (index < 4) {
        _ownerOtpFocusNodes[index + 1].requestFocus();
      } else {
        _ownerOtpFocusNodes[index].unfocus();
      }
    }

    if (_isOwnerOtpVerified) {
      setState(() {
        _isOwnerOtpVerified = false;
      });
    }

    if (_hasSubmittedStep) {
      _updateFieldError('otp');
    } else {
      final currentOtp = _ownerOtpControllers.map((c) => c.text).join();
      if (currentOtp.length == 5) {
        setState(() => _errors.remove('otp'));
      }
    }
  }

  Future<bool> _verifyOwnerOtp() async {
    final currentPhone = _phoneController.text.trim();
    final isSameAsVerifiedDraftPhone = _verifiedDraftPhoneNumber != null &&
        _verifiedDraftPhoneNumber == currentPhone;

    if (_isOwnerOtpVerified && isSameAsVerifiedDraftPhone) return true;

    if (_isOwnerOtpVerified && !isSameAsVerifiedDraftPhone) {
      setState(() {
        _isOwnerOtpVerified = false;
        _isOwnerOtpSent = false;
        for (final c in _ownerOtpControllers) {
          c.clear();
        }
      });
    }

    if (!_isOwnerOtpSent) {
      setState(() {
        _errors['otp'] = 'Please get OTP for mobile number verification';
      });
      return false;
    }

    final ownerOtp = _ownerOtpControllers.map((c) => c.text).join();
    if (ownerOtp.length != 5) {
      setState(() {
        _errors['otp'] = 'Please enter complete 5-digit OTP';
      });
      return false;
    }

    setState(() {
      _isOwnerOtpLoading = true;
    });

    try {
      final result = await OtpServices.verfiyOtp(
        _phoneController.text.trim(),
        ownerOtp,
      );
      final response = jsonDecode(result.body);
      HttpLogger.logEvent(
          'RegisterOrg.verifyOwnerOtp', 'Parsed verify-OTP response', {
        'status_code': result.statusCode,
        'response': response,
      });
      if (response['success'] == 1) {
        _stopOwnerTimer();
        _smartAuth.removeUserConsentApiListener();
        setState(() {
          _isOwnerOtpVerified = true;
          _verifiedDraftPhoneNumber = currentPhone;
          _errors.remove('otp');
        });
        _showInfo('OTP verified successfully');
        return true;
      }
      setState(() {
        _errors['otp'] = response['message'] ?? 'Invalid OTP. Please try again';
      });
      return false;
    } catch (e, st) {
      HttpLogger.logEvent(
          'RegisterOrg.verifyOwnerOtp', 'Verify OTP failed: $e\n$st');
      setState(() {
        _errors['otp'] = 'OTP verification failed';
      });
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _isOwnerOtpLoading = false;
        });
      }
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() {
      _errors['submit'] = message;
    });
  }

  void _showInfo(String message) {
    AppMessenger.showSnackBar(
      context,
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 1),
      ),
    );
  }

  bool _validateCurrentStep() {
    List<String> fields;
    switch (_currentStep) {
      case 0:
        fields = ['orgName', 'orgType', 'year', 'logo'];
        break;
      case 1:
        fields = [
          'contactPerson',
          'designation',
          'phone',
          'otp',
          'password',
          'confirmPassword',
          'email',
          'ownerEmail',
          'ownerIdProof',
        ];
        break;
      case 2:
        fields = ['addressLine1', 'state', 'city', 'pincode'];
        break;
      case 3:
        fields = ['pan', 'gst', 'bankName', 'accountNumber', 'ifsc'];
        break;
      case 4:
        fields = ['productionTypes', 'servicesOffered'];
        break;
      case 5:
        fields = [
          'panCardCopy',
          'aadharCardCopy',
          'businessRegistrationProof',
          'addressProof',
          'cancelledCheque',
        ];
        break;
      default:
        fields = ['declarationName', 'signature'];
        break;
    }

    final Map<String, String> stepErrors = {};
    for (final field in fields) {
      final error = _getFieldError(field);
      if (error != null) {
        stepErrors[field] = error;
      }
    }

    setState(() {
      _errors.clear();
      _errors.addAll(stepErrors);
    });

    return stepErrors.isEmpty;
  }

  bool get _hasSignature {
    return _signaturePoints.any((point) => point != null) ||
        (_signatureImageUrl?.isNotEmpty ?? false) ||
        (_signatureImageBase64?.isNotEmpty ?? false);
  }

  Future<Uint8List?> _captureSignaturePngBytes() async {
    final drawPoints = _signaturePoints.whereType<Offset>().toList();
    if (drawPoints.isNotEmpty) {
      final maxX = drawPoints.map((p) => p.dx).reduce((a, b) => a > b ? a : b);
      final maxY = drawPoints.map((p) => p.dy).reduce((a, b) => a > b ? a : b);
      final width = (maxX + 20).clamp(320.0, 1400.0).toDouble();
      final height = (maxY + 20).clamp(140.0, 700.0).toDouble();

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, width, height),
      );
      final paint = Paint()
        ..color = Colors.white
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;

      for (int i = 0; i < _signaturePoints.length - 1; i++) {
        final current = _signaturePoints[i];
        final next = _signaturePoints[i + 1];
        if (current != null && next != null) {
          canvas.drawLine(current, next, paint);
        }
      }

      final image = await recorder.endRecording().toImage(
            width.ceil(),
            height.ceil(),
          );
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    }

    if (_signatureImageBase64 != null && _signatureImageBase64!.isNotEmpty) {
      try {
        return base64Decode(_signatureImageBase64!);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  Future<String?> _captureSignatureAsBase64() async {
    final bytes = await _captureSignaturePngBytes();
    if (bytes == null) return null;
    return base64Encode(bytes);
  }

  Future<String?> _uploadSignatureToAws(ImageUploadNotifier uploader) async {
    final bytes = await _captureSignaturePngBytes();
    if (bytes == null) return null;

    final tempPath = '${Directory.systemTemp.path}/org_signature_'
        '${DateTime.now().millisecondsSinceEpoch}.png';
    final file = File(tempPath);
    await file.writeAsBytes(bytes, flush: true);

    try {
      return await uploader.uploadSingleImage(file);
    } finally {
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<bool> _handleBackNavigation() async {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
        _hasSubmittedStep = false;
        _errors.clear();
      });
      return false;
    }
    return true;
  }

  String get _stepTitle {
    switch (_currentStep) {
      case 0:
        return 'Set up your production profile';
      case 1:
        return 'Set up your production profile';
      case 2:
        return 'Set up your production profile';
      case 3:
        return 'Set up your production profile';
      case 4:
        return 'Set up your production profile';
      default:
        return 'Set up your production profile';
    }
  }

  String get _stepSubtitle {
    switch (_currentStep) {
      case 0:
        return 'Tell us about your production house to get started';
      case 1:
        return 'Tell us about your production house to get started';
      case 2:
        return 'Tell us about your production house to get started';
      case 3:
        return 'Tell us about your production house to get started';
      case 4:
        return 'Tell us about your production house to get started';
      default:
        return 'Tell us about your production house to get started';
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenHeight = size.height;
    final screenWidth = size.width;
    final padding = MediaQuery.paddingOf(context);
    final toolbarHeight = kToolbarHeight + padding.top * 0.3;

    return WillPopScope(
      onWillPop: _handleBackNavigation,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          toolbarHeight: toolbarHeight,
          elevation: 0,
          scrolledUnderElevation: 0,
          shadowColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          backgroundColor: Colors.transparent,
          forceMaterialTransparency: true,
          leadingWidth: AppBarCircularBackLeading.leadingWidth(screenWidth),
          leading: AppBarCircularBackLeading(
            leftInset: 24,
            onTap: () {
              _handleBackNavigation().then((shouldPop) {
                if (!mounted || !shouldPop) return;
                Navigator.pop(context);
              });
            },
          ),
          centerTitle: true,
          title: Text(
            'Create Account',
            style: TextStyle(
              color: Colors.white,
              fontSize: registerFont(screenWidth, 0.055, maxOnTablet: 26),
            ),
            textScaleFactor: 1.0,
          ),
        ),
        body: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: AppColors.screenScaffoldGradient,
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: screenHeight * 0.01),
                    StepProgressBar(
                        totalSteps: _totalSteps, currentStep: _currentStep),
                    SizedBox(height: screenHeight * 0.02),
                    Text(
                      _stepTitle,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize:
                            registerFont(screenWidth, 0.055, maxOnTablet: 26),
                        fontWeight: FontWeight.w700,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.008),
                    Text(
                      _stepSubtitle,
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize:
                            registerFont(screenWidth, 0.032, maxOnTablet: 17),
                      ),
                      textScaleFactor: 1.0,
                    ),
                    SizedBox(height: screenHeight * 0.02),
                    HeaderText(
                      text: _sectionTitleForStep(),
                    ),
                    SizedBox(height: screenHeight * 0.012),
                    Expanded(
                      child: SingleChildScrollView(
                        child: _buildStepContent(screenWidth),
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    if (_errors['submit'] != null) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Center(
                          child: Text(
                            _errors['submit']!,
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                    SizedBox(
                      width: double.infinity,
                      height: screenHeight * 0.07,
                      child: GradientButton(
                        onPressed: _isSubmitting ? null : _onNextTap,
                        borderRadius: 40,
                        child: _isSubmitting
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: screenWidth * 0.045,
                                    height: screenWidth * 0.045,
                                    child:
                                        const GradientCircularProgressIndicator(
                                      strokeWidth: 2.5,
                                    ),
                                  ),
                                  SizedBox(width: screenWidth * 0.03),
                                  Text(
                                    'Please wait...',
                                    style: TextStyle(
                                      color: Color(0xFF131313),
                                      fontSize: registerFont(screenWidth, 0.038,
                                          maxOnTablet: 18),
                                      fontWeight: FontWeight.w700,
                                    ),
                                    textScaleFactor: 1.0,
                                  ),
                                ],
                              )
                            : Text(
                                'Next',
                                style: TextStyle(
                                  color: Color(0xFF131313),
                                  fontSize: registerFont(screenWidth, 0.04,
                                      maxOnTablet: 19),
                                  fontWeight: FontWeight.w700,
                                ),
                                textScaleFactor: 1.0,
                              ),
                      ),
                    ),
                    if (_uploadStatusText.isNotEmpty) ...[
                      SizedBox(height: screenHeight * 0.008),
                      Center(
                        child: Text(
                          _uploadStatusText,
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: registerFont(screenWidth, 0.032,
                                maxOnTablet: 17),
                          ),
                          textScaleFactor: 1.0,
                        ),
                      ),
                    ],
                    SizedBox(height: screenHeight * 0.015),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _sectionTitleForStep() {
    if (_currentStep == 0) return 'Basic Information';
    if (_currentStep == 1) return 'Owner Details';
    if (_currentStep == 2) return 'Office Address';
    if (_currentStep == 3) return 'Financial Details';
    if (_currentStep == 4) return 'Production Details';
    if (_currentStep == 5) return 'Documents';
    return 'Declaration';
  }

  Widget _buildStepContent(double screenWidth) {
    switch (_currentStep) {
      case 0:
        return Column(
          children: [
            _buildLabel('Organization / Production House Name', screenWidth),
            _buildTextField(
              controller: _orgNameController,
              errorKey: 'orgName',
              imagePath: 'assets/images/profileicon.png',
              hintText: 'enter organization name',
              screenWidth: screenWidth,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Type of Organization', screenWidth),
            _buildDropdownField(screenWidth),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Year of Establishment', screenWidth),
            GestureDetector(
              onTap: () => _pickYear(context),
              child: AbsorbPointer(
                child: _buildTextField(
                  controller: _yearController,
                  errorKey: 'year',
                  imagePath: 'assets/images/yearlogo.png',
                  hintText: 'YYYY',
                  screenWidth: screenWidth,
                ),
              ),
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Registration Number (optional)', screenWidth),
            _buildTextField(
              controller: _registrationNumberController,
              imagePath: 'assets/images/fieldicon.png',
              hintText: 'enter registration number',
              screenWidth: screenWidth,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Upload Your Logo', screenWidth),
            Row(
              children: [
                _buildUploadBox(
                  screenWidth: screenWidth,
                  selected: _logo != null || (_logoUrl?.isNotEmpty ?? false),
                  isUploaded: _logoUrl != null && _logoUrl!.isNotEmpty,
                  errorText: _errors['logo'],
                  onTap: _pickLogo,
                ),
              ],
            ),
          ],
        );
      case 1:
        return Column(
          children: [
            _buildLabel('Name', screenWidth),
            _buildTextField(
              controller: _contactPersonController,
              errorKey: 'contactPerson',
              imagePath: 'assets/images/profileicon.png',
              hintText: 'Enter Name',
              screenWidth: screenWidth,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Designation', screenWidth),
            _buildTextField(
              controller: _designationController,
              errorKey: 'designation',
              imagePath: 'assets/images/designationicon.png',
              hintText: 'ceo / manager...',
              screenWidth: screenWidth,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Mobile number', screenWidth),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildTextField(
                    controller: _phoneController,
                    errorKey: 'phone',
                    imagePath: 'assets/images/phoneicon.png',
                    hintText: 'Enter Mobile Number',
                    screenWidth: screenWidth,
                    readOnly: _isOwnerOtpVerified,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                  ),
                ),
                if (_phoneController.text.trim().length == 10 &&
                    !_isOwnerOtpVerified) ...[
                  SizedBox(width: screenWidth * 0.02),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: GestureDetector(
                      onTap: (_isOwnerOtpLoading ||
                              _isOwnerTimerRunning ||
                              _isOwnerOtpVerified)
                          ? null
                          : _sendOwnerOtp,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.035,
                          vertical: screenWidth * 0.025,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color:
                                (!_isOwnerTimerRunning && !_isOwnerOtpVerified)
                                    ? AppColors.rainbowAccent
                                    : Colors.grey,
                          ),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: _isOwnerOtpLoading
                            ? SizedBox(
                                width: screenWidth * 0.04,
                                height: screenWidth * 0.04,
                                child: const GradientCircularProgressIndicator(
                                    strokeWidth: 2),
                              )
                            : Text(
                                _isOwnerTimerRunning
                                    ? '${_ownerTimerSeconds}s'
                                    : (_isOwnerOtpSent
                                        ? 'Resend OTP'
                                        : 'Get OTP'),
                                style: TextStyle(
                                  color: (!_isOwnerTimerRunning &&
                                          !_isOwnerOtpVerified)
                                      ? AppColors.rainbowAccent
                                      : Colors.grey,
                                  fontSize: registerFont(screenWidth, 0.03,
                                      maxOnTablet: 16),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (_isOwnerOtpSent) ...[
              SizedBox(height: screenWidth * 0.03),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(5, (index) {
                  final otpExtent =
                      registerOtpCellExtent(screenWidth, 0.12, maxOnTablet: 52);
                  return Container(
                    width: otpExtent,
                    height: otpExtent,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _errors['otp'] != null
                            ? Colors.redAccent
                            : Colors.white30,
                      ),
                    ),
                    child: TextField(
                      controller: _ownerOtpControllers[index],
                      focusNode: _ownerOtpFocusNodes[index],
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: registerFontFromPx(screenWidth, 18,
                            maxOnTablet: 20),
                      ),
                      decoration: const InputDecoration(
                        counterText: '',
                        border: InputBorder.none,
                      ),
                      onChanged: (value) => _onOwnerOtpChanged(index, value),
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
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
              if (_isOwnerOtpVerified) ...[
                SizedBox(height: screenWidth * 0.02),
                Text(
                  'Mobile number verified',
                  style: TextStyle(
                    color: Colors.greenAccent,
                    fontSize: registerFont(screenWidth, 0.03, maxOnTablet: 16),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Password', screenWidth),
            _buildTextField(
              controller: _passwordController,
              errorKey: 'password',
              imagePath: 'assets/images/fieldicon.png',
              hintText: 'Enter password',
              screenWidth: screenWidth,
              obscureText: _obscurePassword,
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() {
                    _obscurePassword = !_obscurePassword;
                  });
                },
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: Colors.grey.withOpacity(0.8),
                ),
              ),
            ),
            SizedBox(height: screenWidth * 0.04),
            _buildLabel('Confirm Password', screenWidth),
            _buildTextField(
              controller: _confirmPasswordController,
              errorKey: 'confirmPassword',
              imagePath: 'assets/images/fieldicon.png',
              hintText: 'Confirm password',
              screenWidth: screenWidth,
              obscureText: _obscureConfirmPassword,
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() {
                    _obscureConfirmPassword = !_obscureConfirmPassword;
                  });
                },
                icon: Icon(
                  _obscureConfirmPassword
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: Colors.grey.withOpacity(0.8),
                ),
              ),
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Organization Email ID', screenWidth),
            _buildTextField(
              controller: _emailController,
              errorKey: 'email',
              imagePath: 'assets/images/mailicon.png',
              hintText: 'Enter Org Email',
              screenWidth: screenWidth,
              keyboardType: TextInputType.emailAddress,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Owner Email ID (optional)', screenWidth),
            _buildTextField(
              controller: _ownerEmailController,
              errorKey: 'ownerEmail',
              imagePath: 'assets/images/mailicon.png',
              hintText: 'Enter Own Email',
              screenWidth: screenWidth,
              keyboardType: TextInputType.emailAddress,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Id Proof (Adhar/PAN)', screenWidth),
            Row(
              children: [
                _buildUploadBox(
                  screenWidth: screenWidth,
                  selected: _ownerIdProof != null ||
                      (_ownerIdProofUrl?.isNotEmpty ?? false),
                  isUploaded:
                      _ownerIdProofUrl != null && _ownerIdProofUrl!.isNotEmpty,
                  errorText: _errors['ownerIdProof'],
                  onTap: _pickOwnerIdProof,
                ),
              ],
            ),
          ],
        );
      case 2:
        return Column(
          children: [
            _buildLabel('Address Line 1', screenWidth),
            _buildTextField(
              controller: _addressLine1Controller,
              errorKey: 'addressLine1',
              imagePath: 'assets/images/addressicon.png',
              hintText: 'building name, street',
              screenWidth: screenWidth,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Address Line 2 (optional)', screenWidth),
            _buildTextField(
              controller: _addressLine2Controller,
              imagePath: 'assets/images/addressicon.png',
              hintText: 'landmark, area',
              screenWidth: screenWidth,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('State', screenWidth),
            GestureDetector(
              onTap: () async {
                final picked = await showIndiaStatePicker(
                  context,
                  selected: _stateController.text.trim(),
                );
                if (picked == null) return;
                setState(() {
                  _stateController.text = picked;
                  _cityController.text = resolveCityForState(
                    state: picked,
                    city: _cityController.text.trim(),
                  );
                  _errors.remove('state');
                  if (_cityController.text.trim().isNotEmpty) {
                    _errors.remove('city');
                  }
                });
              },
              child: AbsorbPointer(
                child: _buildTextField(
                  controller: _stateController,
                  errorKey: 'state',
                  imagePath: 'assets/images/cityicon.png',
                  hintText: 'Select state',
                  screenWidth: screenWidth,
                  readOnly: true,
                  suffixIcon: const Icon(
                    Icons.keyboard_arrow_down,
                    color: Colors.white54,
                  ),
                ),
              ),
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('City', screenWidth),
            GestureDetector(
              onTap: _stateController.text.trim().isEmpty
                  ? null
                  : () async {
                      final picked = await showIndiaCityPickerForState(
                        context,
                        state: _stateController.text.trim(),
                        selected: _cityController.text.trim(),
                      );
                      if (picked == null) return;
                      setState(() {
                        _cityController.text = picked;
                        _errors.remove('city');
                      });
                    },
              child: AbsorbPointer(
                child: _buildTextField(
                  controller: _cityController,
                  errorKey: 'city',
                  imagePath: 'assets/images/cityicon.png',
                  hintText: _stateController.text.trim().isEmpty
                      ? 'Select state first'
                      : 'Select city',
                  screenWidth: screenWidth,
                  readOnly: true,
                  suffixIcon: const Icon(
                    Icons.keyboard_arrow_down,
                    color: Colors.white54,
                  ),
                ),
              ),
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Pincode', screenWidth),
            _buildTextField(
              controller: _pincodeController,
              errorKey: 'pincode',
              imagePath: 'assets/images/locationicon.png',
              hintText: '6-digit pincode',
              screenWidth: screenWidth,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
            ),
          ],
        );
      case 3:
        return Column(
          children: [
            _buildLabel('PAN Number', screenWidth),
            _buildTextField(
              controller: _panController,
              errorKey: 'pan',
              imagePath: 'assets/images/panicon.png',
              hintText: 'ABCDE1234F',
              screenWidth: screenWidth,
              inputFormatters: [
                UpperCaseTextFormatter(),
                LengthLimitingTextInputFormatter(10),
              ],
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('GST Number', screenWidth),
            _buildTextField(
              controller: _gstController,
              errorKey: 'gst',
              imagePath: 'assets/images/gsticon.png',
              hintText: '22ABCDE1234F1Z5',
              screenWidth: screenWidth,
              inputFormatters: [
                UpperCaseTextFormatter(),
                LengthLimitingTextInputFormatter(15),
              ],
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Bank Name', screenWidth),
            _buildTextField(
              controller: _bankNameController,
              errorKey: 'bankName',
              imagePath: 'assets/images/orgicon.png',
              hintText: 'Enter bank name',
              screenWidth: screenWidth,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Account Number', screenWidth),
            _buildTextField(
              controller: _accountNumberController,
              errorKey: 'accountNumber',
              imagePath: 'assets/images/gsticon.png',
              hintText: 'Enter account number',
              screenWidth: screenWidth,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(18),
              ],
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('IFSC Code', screenWidth),
            _buildTextField(
              controller: _ifscController,
              errorKey: 'ifsc',
              imagePath: 'assets/images/panicon.png',
              hintText: 'ABCD0123456',
              screenWidth: screenWidth,
              inputFormatters: [
                UpperCaseTextFormatter(),
                LengthLimitingTextInputFormatter(11),
              ],
            ),
          ],
        );
      case 4:
        return _buildProductionDetails(screenWidth);
      case 5:
        return _buildDocumentsStep(screenWidth);
      default:
        return _buildDeclarationStep(screenWidth);
    }
  }

  Widget _buildProductionDetails(double screenWidth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel('Type of Production', screenWidth),
        SizedBox(height: screenWidth * 0.02),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _productionTypeOptions
              .map(
                (option) => _buildChoiceChip(
                  screenWidth: screenWidth,
                  label: option,
                  selected: _selectedProductionTypes.contains(option),
                  onTap: () {
                    setState(() {
                      if (_selectedProductionTypes.contains(option)) {
                        _selectedProductionTypes.remove(option);
                      } else {
                        _selectedProductionTypes.add(option);
                      }
                      _updateFieldError('productionTypes');
                    });
                  },
                ),
              )
              .toList(),
        ),
        if (_errors['productionTypes'] != null) ...[
          const SizedBox(height: 6),
          Text(
            _errors['productionTypes']!,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
        SizedBox(height: screenWidth * 0.06),
        const Divider(color: Colors.white24, thickness: 1),
        SizedBox(height: screenWidth * 0.04),
        _buildLabel('Services Offered', screenWidth),
        SizedBox(height: screenWidth * 0.02),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _servicesOfferedOptions
              .map(
                (option) => _buildChoiceChip(
                  screenWidth: screenWidth,
                  label: option,
                  selected: _selectedServicesOffered.contains(option),
                  onTap: () {
                    setState(() {
                      if (_selectedServicesOffered.contains(option)) {
                        _selectedServicesOffered.remove(option);
                      } else {
                        _selectedServicesOffered.add(option);
                      }
                      _updateFieldError('servicesOffered');
                    });
                  },
                ),
              )
              .toList(),
        ),
        if (_errors['servicesOffered'] != null) ...[
          const SizedBox(height: 6),
          Text(
            _errors['servicesOffered']!,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDocumentsStep(double screenWidth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel('PAN Card Copy', screenWidth),
        _buildUploadBox(
          screenWidth: screenWidth,
          selected:
              _panCardCopy != null || (_panCardCopyUrl?.isNotEmpty ?? false),
          isUploaded: _panCardCopyUrl != null && _panCardCopyUrl!.isNotEmpty,
          uploadedFileName: _panCardCopy?.name,
          errorText: _errors['panCardCopy'],
          onTap: () => _pickDocument((file) {
            _panCardCopy = file;
            _panCardCopyUrl = null;
            _errors.remove('panCardCopy');
          }),
        ),
        SizedBox(height: screenWidth * 0.04),
        _buildLabel('Aadhar Card Copy', screenWidth),
        _buildUploadBox(
          screenWidth: screenWidth,
          selected: _aadharCardCopy != null ||
              (_aadharCardCopyUrl?.isNotEmpty ?? false),
          isUploaded:
              _aadharCardCopyUrl != null && _aadharCardCopyUrl!.isNotEmpty,
          uploadedFileName: _aadharCardCopy?.name,
          errorText: _errors['aadharCardCopy'],
          onTap: () => _pickDocument((file) {
            _aadharCardCopy = file;
            _aadharCardCopyUrl = null;
            _errors.remove('aadharCardCopy');
          }),
        ),
        SizedBox(height: screenWidth * 0.04),
        _buildLabel('Business Registration Proof', screenWidth),
        _buildUploadBox(
          screenWidth: screenWidth,
          selected: _businessRegistrationProof != null ||
              (_businessRegistrationProofUrl?.isNotEmpty ?? false),
          isUploaded: _businessRegistrationProofUrl != null &&
              _businessRegistrationProofUrl!.isNotEmpty,
          uploadedFileName: _businessRegistrationProof?.name,
          errorText: _errors['businessRegistrationProof'],
          onTap: () => _pickDocument((file) {
            _businessRegistrationProof = file;
            _businessRegistrationProofUrl = null;
            _errors.remove('businessRegistrationProof');
          }),
        ),
        SizedBox(height: screenWidth * 0.04),
        _buildLabel('Address Proof', screenWidth),
        _buildUploadBox(
          screenWidth: screenWidth,
          selected:
              _addressProof != null || (_addressProofUrl?.isNotEmpty ?? false),
          isUploaded: _addressProofUrl != null && _addressProofUrl!.isNotEmpty,
          uploadedFileName: _addressProof?.name,
          errorText: _errors['addressProof'],
          onTap: () => _pickDocument((file) {
            _addressProof = file;
            _addressProofUrl = null;
            _errors.remove('addressProof');
          }),
        ),
        SizedBox(height: screenWidth * 0.04),
        _buildLabel('Cancelled Cheque', screenWidth),
        _buildUploadBox(
          screenWidth: screenWidth,
          selected: _cancelledCheque != null ||
              (_cancelledChequeUrl?.isNotEmpty ?? false),
          isUploaded:
              _cancelledChequeUrl != null && _cancelledChequeUrl!.isNotEmpty,
          uploadedFileName: _cancelledCheque?.name,
          errorText: _errors['cancelledCheque'],
          onTap: () => _pickDocument((file) {
            _cancelledCheque = file;
            _cancelledChequeUrl = null;
            _errors.remove('cancelledCheque');
          }),
        ),
      ],
    );
  }

  Widget _buildDeclarationStep(double screenWidth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'I hereby declare that all the information provided above is true and accurate to the best of my knowledge. I understand that any false information may result in the rejection of my application.',
          style: TextStyle(
            color: Colors.grey[300],
            fontSize: registerFont(screenWidth, 0.04, maxOnTablet: 19),
            height: 1.5,
          ),
          textScaleFactor: 1.0,
        ),
        SizedBox(height: screenWidth * 0.06),
        _buildLabel('Full Name', screenWidth),
        _buildTextField(
          controller: _declarationNameController,
          errorKey: 'declarationName',
          imagePath: 'assets/images/profileicon.png',
          hintText: 'Enter your full name',
          screenWidth: screenWidth,
        ),
        SizedBox(height: screenWidth * 0.06),
        Container(
          height: screenWidth * 0.52,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: _errors['signature'] != null
                ? Colors.redAccent.withOpacity(0.06)
                : Colors.white.withOpacity(0.06),
            border: Border.all(
              color: _errors['signature'] != null
                  ? Colors.redAccent
                  : Colors.white24,
            ),
          ),
          child: GestureDetector(
            onPanStart: (details) {
              setState(() {
                _signatureImageUrl = null;
                _signatureImageBase64 = null;
                _signaturePoints.add(details.localPosition);
                _errors.remove('signature');
              });
            },
            onPanUpdate: (details) {
              setState(() {
                _signatureImageUrl = null;
                _signatureImageBase64 = null;
                _signaturePoints.add(details.localPosition);
                _errors.remove('signature');
              });
            },
            onPanEnd: (_) {
              setState(() {
                _signaturePoints.add(null);
                _errors.remove('signature');
              });
            },
            child: CustomPaint(
              painter: _SignaturePainter(_signaturePoints),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        SizedBox(height: screenWidth * 0.02),
        Row(
          children: [
            Image.asset(
              'assets/images/esignicon.png',
              scale: 4,
              color: Colors.grey.withOpacity(0.6),
            ),
            SizedBox(width: screenWidth * 0.015),
            Expanded(
              child: Text(
                'Sign above using your finger',
                style: TextStyle(
                  color: Colors.grey[350],
                  fontSize: registerFont(screenWidth, 0.035, maxOnTablet: 18),
                ),
                textScaleFactor: 1.0,
              ),
            ),
            GestureDetector(
              onTap: () {
                setState(() {
                  _signaturePoints.clear();
                  _signatureImageUrl = null;
                  _signatureImageBase64 = null;
                  _updateFieldError('signature');
                });
              },
              child: GradientColorize(
                child: Text(
                  'Clear',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: registerFont(screenWidth, 0.036, maxOnTablet: 18),
                  ),
                  textScaleFactor: 1.0,
                ),
              ),
            ),
          ],
        ),
        if (_errors['signature'] != null) ...[
          const SizedBox(height: 6),
          Text(
            _errors['signature']!,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
        SizedBox(height: screenWidth * 0.01),
        Text(
          'Signature',
          style: TextStyle(
            color: Colors.grey[350],
            fontSize: registerFont(screenWidth, 0.04, maxOnTablet: 19),
          ),
          textScaleFactor: 1.0,
        ),
      ],
    );
  }

  Future<void> _pickDocument(void Function(PlatformFile?) assign) async {
    final result = await FilePicker.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'pdf'],
    );
    if (!mounted || result == null || result.files.isEmpty) return;

    final file = result.files.first;
    final ext = (file.extension ?? '').toLowerCase();
    const allowed = {'png', 'jpg', 'jpeg', 'pdf'};
    if (!allowed.contains(ext)) {
      _showError('Only PNG, JPG, JPEG, or PDF files are allowed');
      return;
    }

    setState(() {
      assign(file);
    });
  }

  Widget _buildUploadBox({
    required double screenWidth,
    required bool selected,
    bool isUploaded = false,
    String? uploadedFileName,
    String? errorText,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: DottedBorder(
            options: RoundedRectDottedBorderOptions(
              color: selected
                  ? Colors.green
                  : (errorText != null ? Colors.redAccent : Colors.white24),
              strokeWidth: 1.2,
              dashPattern: const [6, 3],
              radius: const Radius.circular(12),
              padding: const EdgeInsets.all(0),
            ),
            child: Container(
              width: screenWidth * 0.46,
              padding: EdgeInsets.symmetric(
                vertical: screenWidth * 0.035,
              ),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.green.withOpacity(0.1)
                    : (errorText != null
                        ? Colors.redAccent.withOpacity(0.08)
                        : Colors.transparent),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/images/uploadlogo.png',
                    height:
                        registerFontFromPx(screenWidth, 20, maxOnTablet: 22),
                    color: selected
                        ? Colors.green
                        : (errorText != null
                            ? Colors.redAccent
                            : Colors.grey.withOpacity(0.6)),
                    errorBuilder: (_, __, ___) => const SizedBox(),
                  ),
                  SizedBox(width: screenWidth * 0.02),
                  Flexible(
                    child: Text(
                      selected
                          ? (isUploaded ? 'Uploaded' : 'Selected')
                          : 'Click to upload',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected
                            ? Colors.green
                            : (errorText != null
                                ? Colors.redAccent
                                : Colors.grey[400]),
                        fontSize:
                            registerFont(screenWidth, 0.033, maxOnTablet: 17),
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 4),
          Text(
            errorText,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildChoiceChip({
    required double screenWidth,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.rainbowAccent : Colors.white24,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white54,
            fontSize: registerFont(screenWidth, 14 / 390, maxOnTablet: 15),
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text, double screenWidth) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: registerFont(screenWidth, 0.032, maxOnTablet: 17),
          ),
          textScaleFactor: 1.0,
        ),
      ),
    );
  }

  void _updateOtpButtonState() {
    if (mounted) {
      setState(() {});
    }
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String imagePath,
    required String hintText,
    required double screenWidth,
    TextInputType? keyboardType,
    bool readOnly = false,
    bool obscureText = false,
    Widget? suffixIcon,
    List<TextInputFormatter>? inputFormatters,
    int maxLines = 1,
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
          inputFormatters: inputFormatters,
          maxLines: maxLines,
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
            prefixIcon: Image.asset(
              imagePath,
              scale: 4,
              color: effectiveError != null
                  ? Colors.redAccent
                  : Colors.grey.withOpacity(0.6),
            ),
            suffixIcon: suffixIcon,
            hintText: hintText,
            hintStyle: TextStyle(
              color: Colors.grey.withOpacity(0.6),
              fontSize: registerFont(screenWidth, 0.038, maxOnTablet: 18),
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
          const SizedBox(height: 4),
          Text(
            effectiveError,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDropdownField(double screenWidth) {
    final String? effectiveError = _errors['orgType'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          value:
              _orgTypeController.text.isEmpty ? null : _orgTypeController.text,
          iconEnabledColor: Colors.grey,
          dropdownColor: const Color(0xFF10193B),
          style: TextStyle(
            color: Colors.white,
            fontSize: registerFont(screenWidth, 0.038, maxOnTablet: 18),
          ),
          decoration: InputDecoration(
            prefixIcon: Image.asset(
              'assets/images/orgicon.png',
              scale: 4,
              color: effectiveError != null
                  ? Colors.redAccent
                  : Colors.grey.withOpacity(0.6),
            ),
            hintText: 'select organization type',
            hintStyle: TextStyle(
              color: Colors.grey.withOpacity(0.6),
              fontSize: registerFont(screenWidth, 0.038, maxOnTablet: 18),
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
          items: _orgTypes
              .map(
                (item) => DropdownMenuItem<String>(
                  value: item,
                  child: Text(item),
                ),
              )
              .toList(),
          onChanged: (value) {
            setState(() {
              _orgTypeController.text = value ?? '';
              _updateFieldError('orgType');
            });
          },
        ),
        if (effectiveError != null) ...[
          const SizedBox(height: 4),
          Text(
            effectiveError,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}

class _SignaturePainter extends CustomPainter {
  final List<Offset?> points;

  _SignaturePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < points.length - 1; i++) {
      final current = points[i];
      final next = points[i + 1];
      if (current != null && next != null) {
        canvas.drawLine(current, next, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) {
    return oldDelegate.points != points;
  }
}

class HeaderText extends StatelessWidget {
  final String text;

  const HeaderText({
    super.key,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;

    return Text(
      text,
      style: TextStyle(
        color: Colors.white,
        fontSize: registerFont(width, 0.045, maxOnTablet: 22),
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

class StepProgressBar extends StatelessWidget {
  final int totalSteps;
  final int currentStep;

  const StepProgressBar({
    super.key,
    required this.totalSteps,
    required this.currentStep,
  });

  @override
  Widget build(BuildContext context) {
    final safeCurrent = currentStep.clamp(0, totalSteps - 1);

    return Row(
      children: List.generate(totalSteps, (index) {
        final isCompleted = index < safeCurrent;
        final isCurrent = index == safeCurrent;

        return Expanded(
          child: Container(
            height: 3,
            margin: EdgeInsets.only(
              right: index == totalSteps - 1 ? 0 : 5,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              color: isCurrent
                  ? AppColors.rainbowAccent.withValues(alpha: 0.4)
                  : isCompleted
                      ? AppColors.rainbowAccent
                      : const Color(0xff454545),
            ),
          ),
        );
      }),
    );
  }
}
