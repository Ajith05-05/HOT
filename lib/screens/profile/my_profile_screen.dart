import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/providers/customer_provider.dart';
import 'package:house_of_talent/providers/image_upload_provider.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/screens/profile/change_password_screen.dart';
import 'package:house_of_talent/screens/profile/edit_name_modal.dart';
import 'package:house_of_talent/screens/profile/edit_number_modal.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:http/http.dart' as http;
import 'package:house_of_talent/utils/app_messenger.dart';

class MyProfileScreen extends ConsumerStatefulWidget {
  const MyProfileScreen({super.key});

  @override
  ConsumerState<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends ConsumerState<MyProfileScreen> {
  bool _isLoadingImage = false;
  Map<String, dynamic>? _customerData;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
    _fetchCustomerData();
  }

  void _loadProfileData() {
    ref.read(profileImageProvider);
  }

  Future<void> _fetchCustomerData() async {
    final phoneNumber = HiveStorageService.getPhoneNumber() ?? '';
    if (phoneNumber.isEmpty) return;
    try {
      final response =
          await UserServices.getUserDetailsByPhoneNumber(phoneNumber);
      final data = jsonDecode(response.body);
      final rows = data['result']?['data'];
      if (data['success'] == 1 &&
          rows is List &&
          rows.isNotEmpty &&
          rows.first is Map) {
        if (!mounted) return;
        setState(() {
          _customerData = Map<String, dynamic>.from(rows.first as Map);
        });
      }
    } catch (_) {}
  }

  Future<void> updateTalent({required String number}) async {
    Map<String, dynamic>? currentProductData;

    final userId = HiveStorageService.getProductId();
    if (userId == null) {
      debugPrint('user is null');
      return;
    }

    try {
      final productResponse = await TalentService.getTalentById(userId);
      final productData = jsonDecode(productResponse.body);

      if (productData['success'] == 1 &&
          productData['result'] != null &&
          productData['result']['data'] != null &&
          productData['result']['data'].isNotEmpty) {
        currentProductData =
            Map<String, dynamic>.from(productData['result']['data'][0]);
      }
    } catch (e) {
      debugPrint('Error fetching current product data: $e');
    }

    final keysToRemove = [
      'id',
      '_id',
      'created_on',
      'modified_on',
      'created_by',
      'store_id',
      'is_deleted'
    ];

    if (currentProductData != null) {
      for (final k in keysToRemove) {
        currentProductData.remove(k);
      }
    }

    final Map<String, dynamic> productUpdate = currentProductData != null
        ? Map<String, dynamic>.from(currentProductData)
        : {};
    productUpdate['phone_number'] = number;

    final Map<String, dynamic> requestBody = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": 16,
      "payload": {
        "productUpdate": productUpdate,
      },
      "extras": {
        "find": {
          "id": userId,
        }
      }
    };
    final uri = Uri.parse(
      "${PrimaryConfigData.domainName}:${ApiEndPoints.updateTalent}",
    );

    final response = await http.post(
      uri,
      body: jsonEncode(requestBody),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
    );

    final parsed = jsonDecode(response.body);

    if (parsed['success'] == 1 && parsed['status_code'] == 200) {
      debugPrint('Talent Number updated successfully');
    }
  }

  Future<void> _pickAndUploadImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image == null) return;

    setState(() {
      _isLoadingImage = true;
    });

    try {
      // Upload image using shared Riverpod uploader
      final uploadedUrl = await ref
          .read(imageUploadProvider.notifier)
          .uploadSingleImage(File(image.path));

      if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
        // Update profile image in storage
        await HiveStorageService.saveProfileImage(uploadedUrl);

        // Update on server
        final userId = HiveStorageService.getUserId();
        if (userId != null) {
          await UserServices.updateUserDetails(
            payload: {"profile_image": uploadedUrl},
            userId: userId,
          );
        }
        setState(() {
          _isLoadingImage = false;
        });

        await HiveStorageService.saveProfileImage(uploadedUrl);

        ref.read(profileImageProvider.notifier).setImage(uploadedUrl);
        setState(() {
          _customerData = {
            ...?_customerData,
            'profile_image': uploadedUrl,
          };
        });
        if (mounted) {
          AppMessenger.showSnackBar(context, 
            const SnackBar(
              content: Text('Profile image updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        setState(() {
          _isLoadingImage = false;
        });
        if (mounted) {
          AppMessenger.showSnackBar(context, 
            const SnackBar(
              content: Text('Failed to upload image'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      print('Error uploading profile image: $e');
      setState(() {
        _isLoadingImage = false;
      });
      if (mounted) {
        AppMessenger.showSnackBar(context, 
          const SnackBar(
            content: Text(
              'Could not upload profile image. Please try again.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    final name = (_customerData?['name'] ?? HiveStorageService.getName() ?? '')
        .toString();
    final phoneNumber = (_customerData?['phone_number'] ??
            HiveStorageService.getPhoneNumber() ??
            '')
        .toString();

    final double dpHeight = screenWidth * 0.35;
    final stateProfileImage = ref.watch(profileImageProvider);
    final apiProfileImage = (_customerData?['profile_image'] ?? '').toString();
    final profileImage =
        apiProfileImage.isNotEmpty ? apiProfileImage : stateProfileImage;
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
          Container(
            decoration: BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          ListView(
            padding: EdgeInsets.zero,
            children: [
              Stack(
                alignment: Alignment.topCenter,
                children: [
                  SafeArea(
                    child: Column(
                      children: [
                        Center(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: dpHeight + 6,
                                height: dpHeight + 6,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              SizedBox(
                                width: dpHeight,
                                height: dpHeight,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    ProfileImageWidget(
                                      imageUrl: profileImage?.isNotEmpty == true
                                          ? profileImage
                                          : null,
                                      size: dpHeight,
                                      borderColor: Colors.white,
                                      borderWidth: 4,
                                      backgroundColor: const Color(0xFF1C1C1C),
                                      placeholderIconColor: Colors.grey,
                                    ),
                                    if (_isLoadingImage)
                                      const GradientCircularProgressIndicator(),
                                  ],
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: GestureDetector(
                                  onTap: _pickAndUploadImage,
                                  child: Container(
                                    padding:
                                        EdgeInsets.all(screenWidth * 0.025),
                                    decoration: const BoxDecoration(
                                      color: AppColors.rainbowAccent,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.edit,
                                      color: Colors.white,
                                      size: screenWidth * 0.05,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              SizedBox(height: screenHeight * 0.05),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.06),
                child: Column(
                  children: [
                    _buildInfoField(
                      context,
                      label: 'Name',
                      textLabel: 'Edit',
                      value: name,
                      onEdit: () {
                        final messenger = ScaffoldMessenger.of(context);
                        final parentContext = context;
                        showDialog(
                          context: parentContext,
                          builder: (dialogContext) => EditNameModal(
                            currentName: name,
                            onSave: (newName) async {
                              final userId = HiveStorageService.getUserId();
                              if (userId != null) {
                                try {
                                  final response =
                                      await UserServices.updateUserDetails(
                                    payload: {"name": newName},
                                    userId: userId,
                                  );
                                  final result = jsonDecode(response.body);
                                  if (result['success'] == 1) {
                                    await HiveStorageService.saveName(newName);
                                    if (mounted) {
                                      Navigator.pop(dialogContext);
                                      setState(() {
                                        _customerData = {
                                          ...?_customerData,
                                          'name': newName,
                                        };
                                      });
                                      AppMessenger.showSnackBar(context, 
                                        const SnackBar(
                                          content:
                                              Text('Name updated successfully'),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    }
                                  }
                                } catch (e) {
                                  print('Error updating name: $e');
                                  if (mounted) {
                                    AppMessenger.showSnackBar(context, 
                                      const SnackBar(
                                        content: Text(
                                          'Could not update your name. Please try again.',
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                }
                              }
                            },
                          ),
                        );
                      },
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                    ),

                    SizedBox(height: screenHeight * 0.025),

                    // Number Field
                    _buildInfoField(
                      context,
                      label: 'Number',
                      textLabel: 'Change',
                      value: phoneNumber,
                      onEdit: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final parentContext = context;
                        showDialog(
                          context: parentContext,
                          builder: (dialogContext) => EditNumberModal(
                            currentNumber: phoneNumber,
                            onSave: (number) async {
                              final exists = await ref
                                  .read(loginProvider.notifier)
                                  .checkCustomer(number: number);
                              if (exists) {
                                return 'User already exists with this number.';
                              }
                              final currentDigits =
                                  phoneNumber.replaceAll(RegExp(r'\D'), '');
                              if (number == currentDigits) {
                                return 'Please enter a different number.';
                              }
                              if (number.length != 10) {
                                return 'Please enter a valid 10-digit number.';
                              }

                              if (mounted) Navigator.pop(dialogContext);

                              final bool? isOtpVerified =
                                  await Navigator.push<bool>(
                                parentContext,
                                MaterialPageRoute(
                                  builder: (_) => ChangePasswordScreen(
                                    forPhone: true,
                                    phoneNumberForOtp: number,
                                  ),
                                ),
                              );

                              if (isOtpVerified != true) {
                                return 'OTP not verified.';
                              }

                              final userId = HiveStorageService.getUserId();
                              if (userId != null) {
                                try {
                                  final response =
                                      await UserServices.updateUserDetails(
                                    payload: {"phone_number": number},
                                    userId: userId,
                                  );
                                  final result = jsonDecode(response.body);
                                  if (result['success'] == 1 &&
                                      result['status_code'] == 200) {
                                    final businessType =
                                        HiveStorageService.getBusinessType();
                                    if (businessType == 'talent') {
                                      await updateTalent(number: number);
                                    }
                                    await HiveStorageService.savePhoneNumber(
                                        number);
                                    if (mounted) {
                                      setState(() {
                                        _customerData = {
                                          ...?_customerData,
                                          'phone_number': number,
                                        };
                                      });
                                      AppMessenger.showSnackBar(context, 
                                        const SnackBar(
                                          content: Text(
                                              'Phone number updated successfully'),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    }
                                  }
                                } catch (e) {
                                  debugPrint(
                                      'err updating number to customer $e');
                                  if (mounted) {
                                    AppMessenger.showSnackBar(context, 
                                      SnackBar(
                                        content: Text(
                                            'Something went wrong! try again.'),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                  return 'Failed to update number. Try again.';
                                }
                              }
                              return null;
                            },
                          ),
                        );
                      },
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                    ),

                    SizedBox(height: screenHeight * 0.025),
                    // Number Field
                    _buildInfoField(
                      context,
                      label: 'Password',
                      textLabel: 'Change',
                      value: '*********',
                      onEdit: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ChangePasswordScreen(
                              forPhone: false,
                            ),
                          ),
                        );
                      },
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                    ),

                    // Change Password
                    // _buildChangePasswordOption(
                    //   context,
                    //   screenWidth: screenWidth,
                    //   screenHeight: screenHeight,
                    // ),
                  ],
                ),
              ),

              // Add some bottom padding so the last item can scroll up
              SizedBox(height: screenHeight * 0.04),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoField(
    BuildContext context, {
    required String label,
    required String textLabel,
    required String value,
    required VoidCallback? onEdit,
    required double screenWidth,
    required double screenHeight,
  }) {
    return Container(
      padding: EdgeInsets.all(screenWidth * 0.05),
      decoration: BoxDecoration(
        color: AppColors.sectionSurface,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left: label + value
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: screenWidth * 0.04,
                    fontWeight: FontWeight.w400,
                  ),
                  textScaleFactor: 1.0,
                ),
                SizedBox(height: screenHeight * 0.01),
                Text(
                  value,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: screenWidth * 0.045,
                    fontWeight: FontWeight.w500,
                  ),
                  textScaleFactor: 1.0,
                ),
              ],
            ),
          ),
          if (onEdit != null) SizedBox(width: screenWidth * 0.03),
          if (onEdit != null)
            GestureDetector(
              onTap: onEdit,
              child: Container(
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.05,
                  vertical: screenHeight * 0.012,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(25),
                ),
                child: Text(
                  textLabel,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: screenWidth * 0.04,
                    fontWeight: FontWeight.w500,
                  ),
                  textScaleFactor: 1.0,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
