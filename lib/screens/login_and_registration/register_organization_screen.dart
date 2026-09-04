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
import 'package:image_picker/image_picker.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/providers/customer_provider.dart';
import 'package:house_of_talent/providers/image_upload_provider.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/otp_services.dart';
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
  final List<FocusNode> _ownerOtpFocusNodes =
      List.generate(5, (_) => FocusNode());
  bool _isOwnerOtpSent = false;
  bool _isOwnerOtpVerified = false;
  bool _isOwnerOtpLoading = false;
  String? _verifiedDraftPhoneNumber;

  @override
  void initState() {
    super.initState();
    _draftLoginId = UserServices.generateLoginID();
    _phoneController.addListener(_onOwnerPhoneChanged);
    if (widget.loadFromDraft) {
      _loadDraftFromPrefs();
    }
  }

  @override
  void dispose() {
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
    if (!_isOwnerOtpSent && !_isOwnerOtpVerified) return;
    setState(() {
      _isOwnerOtpSent = false;
      _isOwnerOtpVerified = false;
      _passwordController.clear();
      _confirmPasswordController.clear();
      for (final c in _ownerOtpControllers) {
        c.clear();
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
    });
  }

  Future<void> _pickOwnerIdProof() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    if (!mounted) return;
    setState(() {
      _ownerIdProof = image;
      _ownerIdProofUrl = null;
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

    if (!_validateCurrentStep()) {
      _showValidationMessage();
      return;
    }

    if (_currentStep == 1) {
      final otpVerified = await _verifyOwnerOtp();
      if (!otpVerified) return;
      if (!_isPasswordSectionValid()) {
        _showValidationMessage();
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

    debugPrint(
      'Register organization payload by pages:\n'
      '${const JsonEncoder.withIndent('  ').convert(finalPayload)}',
    );

    setState(() {
      _uploadStatusText = 'Creating customer...';
    });

    final customerData = await ref
        .read(loginProvider.notifier)
        .createCustomer({"create_customer": finalPayload});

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

  void _showValidationMessage() {
    if (_currentStep == 1 && _isOwnerOtpVerified) {
      final password = _passwordController.text.trim();
      final confirmPassword = _confirmPasswordController.text.trim();
      if (password.isEmpty || confirmPassword.isEmpty) {
        _showError('Please enter password and confirm password');
        return;
      }
      if (!_isStrongPassword(password)) {
        _showError('Password must be at least 6 characters');
        return;
      }
      if (password != confirmPassword) {
        _showError('Password and confirm password do not match');
        return;
      }
    }
    if (_currentStep == 3 && !_isValidPan(_panController.text.trim())) {
      _showError('Please enter a valid PAN number');
      return;
    }
    if (_currentStep == 3 && !_isValidGst(_gstController.text.trim())) {
      _showError('Please enter a valid GST number');
      return;
    }
    if (_currentStep == 3 && !_isValidIfsc(_ifscController.text.trim())) {
      _showError('Please enter a valid IFSC code');
      return;
    }
    AppMessenger.showSnackBar(context, 
      const SnackBar(
        content: Text(
          'Please fill all details',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.red,
      ),
    );
  }

  Future<void> _sendOwnerOtp() async {
    setState(() {
      _isOwnerOtpLoading = true;
    });

    if (_phoneController.text.trim().length != 10) {
      setState(() {
        _isOwnerOtpLoading = false;
      });

      _showError('Please enter a valid 10-digit phone number');
      return;
    }

    final exists = await ref
        .read(loginProvider.notifier)
        .checkCustomer(number: _phoneController.text.trim());
    if (exists) {
      setState(() {
        _isOwnerOtpLoading = false;
      });

      _showError('User already exists with this number.');
      return;
    }

    try {
      final result =
          await OtpServices.generateOtp(_phoneController.text.trim());
      final response = jsonDecode(result.body);
      if (response['success'] == 1) {
        setState(() {
          _isOwnerOtpSent = true;
          _isOwnerOtpVerified = false;
          for (final c in _ownerOtpControllers) {
            c.clear();
          }
        });
        _showInfo('OTP sent successfully');
      } else {
        _showError(response['message'] ?? 'Failed to send OTP');
      }
    } catch (_) {
      _showError('Error sending OTP');
    } finally {
      if (mounted) {
        setState(() {
          _isOwnerOtpLoading = false;
        });
      }
    }
  }

  void _onOwnerOtpChanged(int index, String value) {
    if (value.isNotEmpty && index < 4) {
      _ownerOtpFocusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _ownerOtpFocusNodes[index - 1].requestFocus();
    }
    if (_isOwnerOtpVerified) {
      setState(() {
        _isOwnerOtpVerified = false;
      });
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
      _showError('Please get OTP for mobile number verification');
      return false;
    }

    final ownerOtp = _ownerOtpControllers.map((c) => c.text).join();
    if (ownerOtp.length != 5) {
      _showError('Please enter the complete OTP');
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
      if (response['success'] == 1) {
        setState(() {
          _isOwnerOtpVerified = true;
          _verifiedDraftPhoneNumber = currentPhone;
        });
        _showInfo('OTP verified successfully');
        return true;
      }
      _showError(response['message'] ?? 'Invalid OTP. Please try again');
      return false;
    } catch (_) {
      _showError('OTP verification failed');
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
    AppMessenger.showSnackBar(context, 
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.red,
      ),
    );
  }

  void _showInfo(String message) {
    AppMessenger.showSnackBar(context, 
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 1),
      ),
    );
  }

  bool _validateCurrentStep() {
    switch (_currentStep) {
      case 0:
        return !_isEmpty(_orgNameController) &&
            !_isEmpty(_orgTypeController) &&
            !_isEmpty(_yearController) &&
            // !_isEmpty(_registrationNumberController) &&
            (_logo != null || (_logoUrl?.isNotEmpty ?? false));
      case 1:
        return !_isEmpty(_contactPersonController) &&
            !_isEmpty(_designationController) &&
            _phoneController.text.trim().length == 10 &&
            !_isEmpty(_emailController) &&
            _isPasswordSectionValid() &&
            (_ownerIdProof != null || (_ownerIdProofUrl?.isNotEmpty ?? false));
      case 2:
        return !_isEmpty(_addressLine1Controller) &&
            !_isEmpty(_cityController) &&
            !_isEmpty(_stateController) &&
            !_isEmpty(_pincodeController) &&
            _pincodeController.text.trim().length == 6;
      case 3:
        return !_isEmpty(_panController) &&
            _isValidPan(_panController.text.trim()) &&
            !_isEmpty(_gstController) &&
            _isValidGst(_gstController.text.trim()) &&
            !_isEmpty(_bankNameController) &&
            !_isEmpty(_accountNumberController) &&
            !_isEmpty(_ifscController) &&
            _isValidIfsc(_ifscController.text.trim());
      case 4:
        return _selectedProductionTypes.isNotEmpty &&
            _selectedServicesOffered.isNotEmpty;
      case 5:
        return (_panCardCopy != null ||
                (_panCardCopyUrl?.isNotEmpty ?? false)) &&
            (_aadharCardCopy != null ||
                (_aadharCardCopyUrl?.isNotEmpty ?? false)) &&
            (_businessRegistrationProof != null ||
                (_businessRegistrationProofUrl?.isNotEmpty ?? false)) &&
            (_addressProof != null ||
                (_addressProofUrl?.isNotEmpty ?? false)) &&
            (_cancelledCheque != null ||
                (_cancelledChequeUrl?.isNotEmpty ?? false));
      default:
        return !_isEmpty(_declarationNameController) && _hasSignature;
    }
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
                                    child: const GradientCircularProgressIndicator(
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
                    onTap: _pickLogo),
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
              imagePath: 'assets/images/profileicon.png',
              hintText: 'Enter Name',
              screenWidth: screenWidth,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Designation', screenWidth),
            _buildTextField(
              controller: _designationController,
              imagePath: 'assets/images/designationicon.png',
              hintText: 'ceo / manager...',
              screenWidth: screenWidth,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Mobile number', screenWidth),
            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    controller: _phoneController,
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
                if (_phoneController.text.trim().length == 10) ...[
                  SizedBox(width: screenWidth * 0.02),
                  GestureDetector(
                    onTap: _isOwnerOtpLoading ? null : _sendOwnerOtp,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.035,
                        vertical: screenWidth * 0.025,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.rainbowAccent),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: _isOwnerOtpLoading
                          ? SizedBox(
                              width: screenWidth * 0.04,
                              height: screenWidth * 0.04,
                              child: const GradientCircularProgressIndicator(strokeWidth: 2),
                            )
                          : GradientColorize(
                            child: Text(
                              _isOwnerOtpSent ? 'Resend OTP' : 'Get OTP',
                              style: TextStyle(
                                color: Colors.white,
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
                      border: Border.all(color: Colors.white30),
                    ),
                    child: TextField(
                      controller: _ownerOtpControllers[index],
                      focusNode: _ownerOtpFocusNodes[index],
                      maxLength: 1,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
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
              SizedBox(height: screenWidth * 0.02),
              if (_isOwnerOtpVerified)
                Text(
                  'Mobile number verified',
                  style: TextStyle(
                    color: Colors.greenAccent,
                    fontSize: registerFont(screenWidth, 0.03, maxOnTablet: 16),
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Password', screenWidth),
            _buildTextField(
              controller: _passwordController,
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
              imagePath: 'assets/images/mailicon.png',
              hintText: 'Enter Org Email',
              screenWidth: screenWidth,
              keyboardType: TextInputType.emailAddress,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Owner Email ID (optional)', screenWidth),
            _buildTextField(
              controller: _ownerEmailController,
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
                    isUploaded: _ownerIdProofUrl != null &&
                        _ownerIdProofUrl!.isNotEmpty,
                    onTap: _pickOwnerIdProof),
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
                });
              },
              child: AbsorbPointer(
                child: _buildTextField(
                  controller: _stateController,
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
                      setState(() => _cityController.text = picked);
                    },
              child: AbsorbPointer(
                child: _buildTextField(
                  controller: _cityController,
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
              imagePath: 'assets/images/orgicon.png',
              hintText: 'Enter bank name',
              screenWidth: screenWidth,
            ),
            SizedBox(height: screenWidth * 0.05),
            _buildLabel('Account Number', screenWidth),
            _buildTextField(
              controller: _accountNumberController,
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
                    });
                  },
                ),
              )
              .toList(),
        ),
        SizedBox(height: screenWidth * 0.06),
        Divider(color: Colors.white24, thickness: 1),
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
                    });
                  },
                ),
              )
              .toList(),
        ),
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
          onTap: () => _pickDocument((file) {
            _panCardCopy = file;
            _panCardCopyUrl = null;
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
          onTap: () => _pickDocument((file) {
            _aadharCardCopy = file;
            _aadharCardCopyUrl = null;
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
          onTap: () => _pickDocument((file) {
            _businessRegistrationProof = file;
            _businessRegistrationProofUrl = null;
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
          onTap: () => _pickDocument((file) {
            _addressProof = file;
            _addressProofUrl = null;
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
          onTap: () => _pickDocument((file) {
            _cancelledCheque = file;
            _cancelledChequeUrl = null;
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
            color: Colors.white.withOpacity(0.06),
            border: Border.all(color: Colors.white24),
          ),
          child: GestureDetector(
            onPanStart: (details) {
              setState(() {
                _signatureImageUrl = null;
                _signatureImageBase64 = null;
                _signaturePoints.add(details.localPosition);
              });
            },
            onPanUpdate: (details) {
              setState(() {
                _signatureImageUrl = null;
                _signatureImageBase64 = null;
                _signaturePoints.add(details.localPosition);
              });
            },
            onPanEnd: (_) {
              setState(() {
                _signaturePoints.add(null);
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
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: DottedBorder(
        options: RoundedRectDottedBorderOptions(
          color: selected ? Colors.green : Colors.white24,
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
            color:
                selected ? Colors.green.withOpacity(0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/images/uploadlogo.png',
                height: registerFontFromPx(screenWidth, 20, maxOnTablet: 22),
                color: selected ? Colors.green : Colors.grey.withOpacity(0.6),
                errorBuilder: (_, __, ___) => const SizedBox(),
              ),
              SizedBox(width: screenWidth * 0.02),
              Text(
                selected
                    ? (isUploaded ? 'Uploaded' : 'Selected')
                    : 'Click to upload',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.green : Colors.grey[400],
                  fontSize: registerFont(screenWidth, 0.033, maxOnTablet: 17),
                  fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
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
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      readOnly: readOnly,
      obscureText: obscureText,
      inputFormatters: inputFormatters,
      maxLines: maxLines,
      style: TextStyle(
        color: Colors.white,
        fontSize: registerFontFromPx(screenWidth, 16, maxOnTablet: 18),
      ),
      decoration: InputDecoration(
        prefixIcon: Image.asset(
          imagePath,
          scale: 4,
          color: Colors.grey.withOpacity(0.6),
        ),
        suffixIcon: suffixIcon,
        hintText: hintText,
        hintStyle: TextStyle(
          color: Colors.grey.withOpacity(0.6),
          fontSize: registerFont(screenWidth, 0.038, maxOnTablet: 18),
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

  Widget _buildDropdownField(double screenWidth) {
    return DropdownButtonFormField<String>(
      value: _orgTypeController.text.isEmpty ? null : _orgTypeController.text,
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
          color: Colors.grey.withOpacity(0.6),
        ),
        hintText: 'select organization type',
        hintStyle: TextStyle(
          color: Colors.grey.withOpacity(0.6),
          fontSize: registerFont(screenWidth, 0.038, maxOnTablet: 18),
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
        });
      },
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
