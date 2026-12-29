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
import 'package:house_of_talent/services/http_logger.dart';
import 'package:http/http.dart' as http;
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';
import 'package:house_of_talent/screens/pr/pr_work_screen.dart';
import 'package:house_of_talent/screens/pr/my_talent_works.dart';

class MyProfileScreen extends ConsumerStatefulWidget {
  const MyProfileScreen({super.key});

  @override
  ConsumerState<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends ConsumerState<MyProfileScreen> {
  bool _isLoadingImage = false;
  bool _isLoadingTalents = false;
  Map<String, dynamic>? _customerData;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
    _fetchCustomerData();
    final bType =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
    if (bType == 'pr') {
      Future.microtask(() => _fetchPrTalents());
    }
  }

  void _loadProfileData() {
    ref.read(profileImageProvider);
  }

  Future<void> _fetchPrTalents() async {
    final businessType =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
    if (businessType != 'pr') return;

    final phoneNumber = HiveStorageService.getPhoneNumber();
    if (phoneNumber == null || phoneNumber.isEmpty) return;

    setState(() {
      _isLoadingTalents = true;
    });

    try {
      final response =
          await UserServices.getUserDetailsByPhoneNumber(phoneNumber);
      final responseData = jsonDecode(response.body);

      if (responseData['success'] == 1 &&
          responseData['status_code'] == 200 &&
          responseData['result'] != null) {
        final result = responseData['result'];
        final data = result['data'];

        if (data is List && data.isNotEmpty) {
          final firstItem = data.first;
          if (firstItem is Map<String, dynamic>) {
            await _loadMyTalentsFromData(firstItem);
            return;
          }
        }
      }
      ref.read(getTalentsProvider.notifier).clearTalents();
    } catch (e) {
      debugPrint("Error fetching PR talents in MyProfileScreen: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingTalents = false;
        });
      }
    }
  }

  Future<void> _loadMyTalentsFromData(Map<String, dynamic> row) async {
    try {
      final rawTalents = row['my_talents'];
      final Map<int, int> talentCustomerMap = {};

      if (rawTalents is List) {
        for (final item in rawTalents) {
          if (item is Map) {
            final talentId = int.tryParse('${item['talent_id']}');
            final customerId = int.tryParse('${item['customer_id']}');
            if (talentId != null && customerId != null) {
              talentCustomerMap[talentId] = customerId;
            }
          }
        }
      }

      if (talentCustomerMap.isNotEmpty) {
        await ref.read(getTalentsProvider.notifier).getTalents(
              talentCustomerMap: talentCustomerMap,
            );
      } else {
        ref.read(getTalentsProvider.notifier).clearTalents();
      }
    } catch (e) {
      debugPrint("Error in _loadMyTalentsFromData: $e");
    }
  }

  Future<void> _fetchCustomerData() async {
    final phoneNumber = HiveStorageService.getPhoneNumber() ?? '';
    if (phoneNumber.isEmpty) return;
    try {
      final response =
          await UserServices.getUserDetailsByPhoneNumber(phoneNumber);
      final data = jsonDecode(response.body);
      final rows = data['result']?['data'];
      if (data['success'] == 1 && rows is List && rows.isNotEmpty) {
        final currentUserId = HiveStorageService.getUserId();
        final localBusinessType =
            (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
        Map<String, dynamic>? matchingRow;

        // Match by user ID first
        if (currentUserId != null) {
          for (final item in rows) {
            if (item is Map &&
                (item['id'] == currentUserId ||
                    item['id']?.toString() == currentUserId.toString())) {
              matchingRow = Map<String, dynamic>.from(item);
              break;
            }
          }
        }

        // Fallback: match by business type
        if (matchingRow == null && localBusinessType.isNotEmpty) {
          for (final item in rows) {
            if (item is Map &&
                (item['business_type']?.toString().toLowerCase().trim() ==
                    localBusinessType)) {
              matchingRow = Map<String, dynamic>.from(item);
              break;
            }
          }
        }

        matchingRow ??= (rows.first is Map ? Map<String, dynamic>.from(rows.first as Map) : null);

        if (matchingRow != null && mounted) {
          setState(() {
            _customerData = matchingRow;
          });
          if (localBusinessType == 'pr') {
            _loadMyTalentsFromData(matchingRow);
          }
        }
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
    final encoded = jsonEncode(requestBody);

    final response = await HttpLogger.logRequest(
      tag: 'MyProfile.updateTalent',
      method: 'POST',
      uri: uri,
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: encoded,
      send: () => http.post(
        uri,
        body: encoded,
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
      ),
    );

    final parsed = jsonDecode(response.body);

    if (parsed['success'] == 1 && parsed['status_code'] == 200) {
      HttpLogger.logEvent('MyProfile.updateTalent', 'Talent number updated successfully on product record');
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
      HttpLogger.logEvent(
        'MyProfile._pickAndUploadImage',
        'Selected profile image, uploading to server...',
      );

      // Upload image using shared Riverpod uploader
      final uploadedUrl = await ref
          .read(imageUploadProvider.notifier)
          .uploadSingleImage(File(image.path));

      if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
        HttpLogger.logEvent(
          'MyProfile._pickAndUploadImage',
          'Image uploaded to AWS, updating customer record: $uploadedUrl',
        );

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
    final businessType =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        toolbarHeight:
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
        elevation: 0,
        backgroundColor: Colors.transparent,
        leadingWidth: screenWidth * 0.18,
        centerTitle: true,
        title: const Text(
          'My Profile',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
          textScaler: TextScaler.linear(1.0),
        ),
        leading: Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: EdgeInsets.all(screenWidth * 0.026),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E26),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withOpacity(0.08),
                ),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.white,
                size: 19,
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          ListView(
            padding: EdgeInsets.zero,
            children: [
              SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: dpHeight + 8,
                            height: dpHeight + 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: AppColors.rainbowGradient,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFE931E)
                                      .withOpacity(0.25),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(3.5),
                              child: Container(
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(0xFF16161C),
                                ),
                                child: ClipOval(
                                  child: ProfileImageWidget(
                                    imageUrl:
                                        profileImage?.isNotEmpty == true
                                            ? profileImage
                                            : null,
                                    size: dpHeight,
                                    borderColor: Colors.transparent,
                                    borderWidth: 0,
                                    backgroundColor:
                                        const Color(0xFF1C1C1C),
                                    placeholderIconColor: Colors.grey,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_isLoadingImage)
                            const GradientCircularProgressIndicator(),
                          Positioned(
                            bottom: 2,
                            right: 2,
                            child: GestureDetector(
                              onTap: _pickAndUploadImage,
                              child: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFFFE931E),
                                      Color(0xFFFF5E00),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black45,
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      name.isNotEmpty ? name : 'User',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.052,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.2,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFFE931E).withOpacity(0.4),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        (HiveStorageService.getBusinessType() ??
                                'Customer')
                            .toUpperCase(),
                        style: const TextStyle(
                          color: Color(0xFFFE931E),
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: screenHeight * 0.035),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
                child: Column(
                  children: [
                    _buildInfoField(
                      context,
                      icon: Icons.person_rounded,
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
                                  HttpLogger.logEvent(
                                    'MyProfile.editName',
                                    'Updating customer name to "$newName" for userId: $userId',
                                  );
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

                    SizedBox(height: screenHeight * 0.016),

                    // Number Field
                    _buildInfoField(
                      context,
                      icon: Icons.phone_rounded,
                      label: 'Phone Number',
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
                                  HttpLogger.logEvent(
                                    'MyProfile.editNumber',
                                    'Updating customer phone number to "$number" for userId: $userId',
                                  );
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

                    SizedBox(height: screenHeight * 0.016),
                    // Password Field
                    _buildInfoField(
                      context,
                      icon: Icons.lock_rounded,
                      label: 'Password',
                      textLabel: 'Change',
                      value: '•••••••••',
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
                  ],
                ),
              ),

              if (businessType == 'pr') ...[
                SizedBox(height: screenHeight * 0.025),
                _buildMyTalentsSection(context, screenWidth, screenHeight),
              ],

              SizedBox(height: screenHeight * 0.04),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoField(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String textLabel,
    required String value,
    required VoidCallback? onEdit,
    required double screenWidth,
    required double screenHeight,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.045,
        vertical: screenHeight * 0.018,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF22222B), Color(0xFF16161D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withOpacity(0.08),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Rainbow border icon container
          Container(
            width: 38,
            height: 38,
            padding: const EdgeInsets.all(1.5),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.rainbowGradient,
            ),
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF17171D),
              ),
              child: Center(
                child: GradientColorize(
                  child: Icon(icon, color: Colors.white, size: 18),
                ),
              ),
            ),
          ),
          SizedBox(width: screenWidth * 0.035),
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
                    fontSize: screenWidth * 0.032,
                    fontWeight: FontWeight.w400,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: screenWidth * 0.042,
                    fontWeight: FontWeight.w600,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
              ],
            ),
          ),
          if (onEdit != null) SizedBox(width: screenWidth * 0.02),
          if (onEdit != null)
            GestureDetector(
              onTap: onEdit,
              child: Container(
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.042,
                  vertical: screenHeight * 0.009,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFE931E), Color(0xFFFF5E00)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFE931E).withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  textLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMyTalentsSection(
    BuildContext context,
    double screenWidth,
    double screenHeight,
  ) {
    final talentState = ref.watch(getTalentsProvider);
    final isTablet = screenWidth > 600;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    padding: const EdgeInsets.all(1.5),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.rainbowGradient,
                    ),
                    child: Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF17171D),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.stars_rounded,
                          color: AppColors.notice,
                          size: 17,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'MY TALENTS',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                    textScaler: TextScaler.linear(1.0),
                  ),
                  if (talentState.talents.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.notice.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.notice.withValues(alpha: 0.45),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        '${talentState.talents.length}',
                        style: const TextStyle(
                          color: AppColors.notice,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                  ],
                ],
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const MyTalentsScreen(),
                    ),
                  );
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GradientColorize(
                      child: const Text(
                        'View All',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: AppColors.notice,
                      size: 12,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Content
          if (_isLoadingTalents)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28),
              alignment: Alignment.center,
              child: const GradientCircularProgressIndicator(),
            )
          else if (talentState.talents.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF22222B), Color(0xFF16161D)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.white.withOpacity(0.08),
                  width: 1.2,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.person_search_rounded,
                    size: 42,
                    color: Colors.white.withOpacity(0.3),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'No Talents Added Yet',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    textScaler: TextScaler.linear(1.0),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Talents managed under your representation will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey[400],
                      fontSize: 12,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: talentState.talents.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final talent = talentState.talents[index];
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      if (!talent.allowPr) {
                        AppMessenger.showSnackBar(
                          context,
                          SnackBar(
                            backgroundColor: const Color(0xFF1E1E28),
                            duration: const Duration(seconds: 2),
                            content: Text(
                              'You need permission to handle ${talent.name} events.',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        );
                        return;
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => MyTalentWorkScreen(
                            talent: talent,
                          ),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.04,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF22222B), Color(0xFF16161D)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.08),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          // Rainbow bordered CircleAvatar
                          Container(
                            padding: const EdgeInsets.all(1.8),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: AppColors.rainbowGradient,
                            ),
                            child: CircleAvatar(
                              radius: isTablet ? 24 : 20,
                              backgroundImage: talent.image.isNotEmpty
                                  ? NetworkImage(talent.image)
                                  : null,
                              backgroundColor: const Color(0xFF1A1A24),
                              child: talent.image.isEmpty
                                  ? const Icon(
                                      Icons.person,
                                      color: Colors.white54,
                                      size: 20,
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  talent.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  talent.categoryNames.isNotEmpty
                                      ? talent.categoryNames.join(' • ')
                                      : 'Talent',
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: 12,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: talent.allowPr
                                  ? AppColors.notice.withValues(alpha: 0.12)
                                  : Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: talent.allowPr
                                    ? AppColors.notice.withValues(alpha: 0.4)
                                    : Colors.white.withValues(alpha: 0.1),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              talent.allowPr ? 'Manage' : 'Restricted',
                              style: TextStyle(
                                color: talent.allowPr
                                    ? AppColors.notice
                                    : Colors.grey[400],
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.white38,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
