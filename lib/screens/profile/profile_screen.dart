import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/app_globals.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/services/notifications/notification_service.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:flutter/foundation.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/providers/image_upload_provider.dart';
import 'package:house_of_talent/providers/org_user_provider.dart';
import 'package:house_of_talent/providers/business_type_provider.dart';
import 'package:house_of_talent/screens/organization/create_audition_screen.dart';
import 'package:house_of_talent/screens/profile/my_plan_screen.dart';
import 'package:house_of_talent/screens/profile/privacy_policy_screen.dart';
import 'package:house_of_talent/screens/tools/curved_layout_builder_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/services/otp_services.dart';
import 'package:house_of_talent/widgets/pin_put.dart';
import 'package:house_of_talent/widgets/error handlers/toast_widget.dart';
import 'package:house_of_talent/screens/profile/my_profile_screen.dart';
import 'package:house_of_talent/screens/pr/pr_work_screen.dart';
import 'package:house_of_talent/screens/profile/complete_profile_personal_info_screen.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:house_of_talent/screens/profile/favorites_screen.dart';
import 'package:house_of_talent/screens/profile/verify_identity_screen.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isLoggingOut = false;
  Map<String, dynamic>? _customerData;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fetchCustomerData();
    });
    _checkTalentStatus();
    _fetchTalentDetails();
  }

  Future<void> _fetchCustomerData() async {
    final localBusinessType =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
    if (localBusinessType == 'org') {
      await ref.read(orgUserProvider.notifier).fetchOrgUser();
      return;
    }

    final phoneNumber = HiveStorageService.getPhoneNumber() ?? '';
    if (phoneNumber.isEmpty) return;
    try {
      final response =
          await UserServices.getUserDetailsByPhoneNumber(phoneNumber);
      final data = jsonDecode(response.body);
      final rows = data['result']?['data'];
      if (data['success'] == 1 && rows is List && rows.isNotEmpty) {
        final currentUserId = HiveStorageService.getUserId();
        Map<String, dynamic>? matchingRow;

        // 1. Try to find the exact record matching current user ID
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

        // 2. Fallback: match by current business type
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

        // 3. Fallback: first available record
        if (matchingRow == null && rows.first is Map) {
          matchingRow = Map<String, dynamic>.from(rows.first as Map);
        }

        if (matchingRow != null) {
          HttpLogger.logEvent('ProfileScreen._fetchCustomerData', 'Customer data resolved', {
            'userId': matchingRow['id'],
            'businessType': matchingRow['business_type'],
            'name': matchingRow['name'],
          });
          if (!mounted) return;
          setState(() {
            _customerData = matchingRow;
          });
        }
      }
    } catch (e) {
      HttpLogger.logEvent('ProfileScreen._fetchCustomerData', 'Error fetching customer data', {
        'error': e.toString(),
      });
    }
  }

  bool _isLoadingImage = false;

  Future<void> _pickAndUploadImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image == null) return;

    setState(() {
      _isLoadingImage = true;
    });

    try {
      HttpLogger.logEvent(
        'ProfileScreen._pickAndUploadImage',
        'Selected profile avatar, uploading to server...',
      );

      // Upload image using shared Riverpod uploader
      final uploadedUrl = await ref
          .read(imageUploadProvider.notifier)
          .uploadSingleImage(File(image.path));

      if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
        HttpLogger.logEvent(
          'ProfileScreen._pickAndUploadImage',
          'Avatar uploaded to AWS, updating customer record: $uploadedUrl',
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
        print(uploadedUrl);
        ref.read(profileImageProvider.notifier).setImage(uploadedUrl);
        setState(() {
          _customerData = {
            ...?_customerData,
            'profile_image': uploadedUrl,
          };
        });
        final localBusinessType =
            (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
        if (localBusinessType == 'org') {
          ref
              .read(orgUserProvider.notifier)
              .patchOrgUser(profileImage: uploadedUrl);
        }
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

  Future<void> _checkTalentStatus() async {
    final businessType = HiveStorageService.getBusinessType();

    // Only check status for talent users
    if (businessType != 'talent') return;

    try {
      final phoneNumber = HiveStorageService.getPhoneNumber();
      if (phoneNumber == null) return;

      final response =
          await UserServices.getUserDetailsByPhoneNumber(phoneNumber);
      final data = jsonDecode(response.body);

      if (data['success'] == 1 &&
          data['result'] != null &&
          data['result']['data'] != null &&
          data['result']['data'].isNotEmpty) {
        final currentUserId = HiveStorageService.getUserId();
        final list = data['result']['data'] as List;
        Map<String, dynamic>? userData;
        for (final item in list) {
          if (item is Map &&
              (item['id'] == currentUserId ||
                  item['id']?.toString() == currentUserId.toString() ||
                  item['business_type'] == 'talent')) {
            userData = Map<String, dynamic>.from(item);
            break;
          }
        }
        userData ??= Map<String, dynamic>.from(list[0]);
        final apiStatus = (userData['status'] as String?)?.toLowerCase();

        if (apiStatus == 'approved') {
          await HiveStorageService.saveStatus('approved');
        }
      }
    } catch (e) {
      print('Error checking talent status: $e');
    }
    ref.read(subscriptionProvider);
  }

  Map<String, dynamic>? _talentData;
  bool _isLoading = true;
  String cateNames = '';
  Future<void> _fetchTalentDetails() async {
    final businessType =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
    if (businessType != 'talent') {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      return;
    }

    var productId = HiveStorageService.getProductId();
    if (productId == null) {
      final userId = HiveStorageService.getUserId();
      if (userId != null) {
        try {
          final talentsResp = await TalentService.getTalents();
          final talentsData = jsonDecode(talentsResp.body);
          if (talentsData['success'] == 1 &&
              talentsData['result']?['data'] is List) {
            final talentsList = talentsData['result']['data'] as List;
            for (final t in talentsList) {
              if (t is Map &&
                  (t['customer_id'] == userId ||
                      t['customer_id']?.toString() == userId.toString() ||
                      t['user_id'] == userId ||
                      t['user_id']?.toString() == userId.toString())) {
                final id = t['id'] is int
                    ? t['id'] as int
                    : int.tryParse(t['id'].toString());
                if (id != null) {
                  productId = id;
                  await HiveStorageService.saveProductId(id);
                  break;
                }
              }
            }
          }
        } catch (_) {}
      }
    }

    if (productId == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      return;
    }

    try {
      final response = await TalentService.getTalentById(productId);
      final data = jsonDecode(response.body);

      if (data['success'] == 1 && data['result']?['data'] != null) {
        final list = data['result']['data'];
        final item = list is List && list.isNotEmpty
            ? list[0]
            : (list is Map ? list : null);

        if (item != null) {
          final categories = item['categorynames'] as List? ?? [];
          final names = categories.isNotEmpty
              ? categories
                  .map((c) => c is Map ? c['name']?.toString() : null)
                  .where((n) => n != null && n.isNotEmpty)
                  .join(' | ')
              : '';

          if (mounted) {
            setState(() {
              _talentData = Map<String, dynamic>.from(item);
              cateNames = names;
              _isLoading = false;
            });
          }
          return;
        }
      }
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      print('Error fetching talent details: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final orgState = ref.watch(orgUserProvider);
    final providerBusinessType =
        ref.watch(businessTypeProvider)?.toLowerCase().trim();
    final localBusinessType =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
    final orgUser = (localBusinessType == 'org' || providerBusinessType == 'org')
        ? orgState.user
        : null;

    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    final displayName = (orgUser != null && orgUser.name.isNotEmpty)
        ? orgUser.name
        : (_customerData?['name'] ?? HiveStorageService.getName() ?? 'User')
            .toString();

    // Prioritize active business type from Hive / Provider over stale customer records
    String resolvedBusinessType = 'customer';
    if (localBusinessType.isNotEmpty) {
      resolvedBusinessType = localBusinessType;
    } else if (providerBusinessType != null && providerBusinessType.isNotEmpty) {
      resolvedBusinessType = providerBusinessType;
    } else if (orgUser?.businessType != null && orgUser!.businessType.isNotEmpty) {
      resolvedBusinessType = orgUser.businessType.toLowerCase().trim();
    } else if (_customerData?['business_type'] != null &&
        _customerData!['business_type'].toString().isNotEmpty) {
      resolvedBusinessType =
          _customerData!['business_type'].toString().toLowerCase().trim();
    }

    final businessType = resolvedBusinessType;
    final alias = (orgUser?.alias ??
            _customerData?['alias'] ??
            HiveStorageService.getAlias())
        ?.toString();
    final talent = businessType == 'talent';
    final org = businessType == 'org';
    final customer = businessType == 'customer';

    final String roleLabel;
    switch (businessType) {
      case 'talent':
        roleLabel = cateNames.isNotEmpty ? cateNames : 'Talent';
        break;
      case 'pr':
        roleLabel = 'PR Manager';
        break;
      case 'org':
        roleLabel = 'Organization';
        break;
      case 'customer':
      default:
        roleLabel = 'Customer';
        break;
    }

    final double headerHeight = screenHeight * 0.28;
    final double dpHeight = screenWidth * 0.35;
    final double dpTopPadding = headerHeight - (dpHeight / 2);
    final stateProfileImage = ref.watch(profileImageProvider);
    final apiProfileImage =
        (orgUser?.profileImage ?? _customerData?['profile_image'] ?? '')
            .toString();
    final profileImage =
        apiProfileImage.isNotEmpty ? apiProfileImage : stateProfileImage;
    final scaffold = Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        toolbarHeight:
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.2,
        elevation: 0,
        backgroundColor: Colors.transparent,
        leadingWidth: screenWidth * 0.2,
        leading: Padding(
          padding: EdgeInsets.only(left: screenWidth * 0.04),
          child: Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                final nav = Navigator.of(context);
                if (nav.canPop()) {
                  nav.pop();
                }
              },
              child: Container(
                padding: EdgeInsets.all(screenWidth * 0.026),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B1B20),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF2C2C36)),
                ),
                child: const Icon(
                  Icons.chevron_left_rounded,
                  color: Color(0xFFE8E8E8),
                  size: 26,
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Profile',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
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
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.04,
                    vertical: screenHeight * 0.015,
                  ),
                  child: Column(
                    children: [
                      // Avatar with radiant rainbow gradient ring (no camera icon)
                      Center(
                        child: GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const MyProfileScreen(),
                              ),
                            );
                          },
                          child: Container(
                            width: dpHeight + 8,
                            height: dpHeight + 8,
                            padding: const EdgeInsets.all(3.5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: AppColors.rainbowGradient,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFE931E)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 20,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: const BoxDecoration(
                                color: Color(0xFF131313),
                                shape: BoxShape.circle,
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  ProfileImageWidget(
                                    imageUrl: profileImage?.isNotEmpty == true
                                        ? profileImage
                                        : null,
                                    size: dpHeight,
                                    borderColor: Colors.transparent,
                                    borderWidth: 0,
                                    backgroundColor: const Color(0xFF1C1C1C),
                                    placeholderIcon: Icons.person,
                                    placeholderIconColor: Colors.grey,
                                  ),
                                  if (_isLoadingImage)
                                    const GradientCircularProgressIndicator(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: screenHeight * 0.016),

                      // User Display Name
                      Center(
                        child: Text(
                          displayName,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.058,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                          textScaleFactor: 1.0,
                        ),
                      ),
                      SizedBox(height: screenHeight * 0.008),

                      // Role Badge Chip with Orange & Rainbow accents
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.notice.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.notice.withValues(alpha: 0.45),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GradientColorize(
                                child: Icon(
                                  talent
                                      ? Icons.stars_rounded
                                      : (org
                                          ? Icons.corporate_fare_rounded
                                          : (businessType == 'pr'
                                              ? Icons.business_center_rounded
                                              : Icons.person_rounded)),
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                              const SizedBox(width: 6),
                              GradientColorize(
                                child: Text(
                                  roleLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      if (talent) ...[
                        SizedBox(height: screenHeight * 0.018),
                        Center(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFE931E)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: GradientButton(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const CompleteProfilePersonalInfoScreen(),
                                  ),
                                );
                              },
                              borderRadius: 22,
                              padding: EdgeInsets.symmetric(
                                horizontal: screenWidth * 0.055,
                                vertical: screenHeight * 0.012,
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.edit_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Update Your Profile',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],

                      // Alias (if available)
                      if (alias != null && alias.isNotEmpty) ...[
                        SizedBox(height: screenHeight * 0.014),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1B1B22),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.notice.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            alias,
                            style: TextStyle(
                              color: Colors.grey[300],
                              fontSize: screenWidth * 0.034,
                              fontStyle: FontStyle.italic,
                            ),
                            textScaleFactor: 1.0,
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Menu Options Grouped
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04,
                  vertical: screenHeight * 0.01,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Section 1: Account & Services
                    Padding(
                      padding: const EdgeInsets.only(left: 6, bottom: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 3.5,
                            height: 13,
                            decoration: BoxDecoration(
                              gradient: AppColors.rainbowGradient,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 7),
                          GradientColorize(
                            child: const Text(
                              'ACCOUNT & SERVICES',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF212128),
                            Color(0xFF16161B),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF2D2D38),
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
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Column(
                          children: [
                            _buildMenuItem(
                              context,
                              imageName: 'assets/images/profileicon.png',
                              title: 'My Profile',
                              subtitle: 'View & edit your full profile',
                              iconColor: AppColors.notice,
                              iconBgColor:
                                  AppColors.notice.withValues(alpha: 0.14),
                              isGrouped: true,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const MyProfileScreen(),
                                  ),
                                );
                              },
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                            ),
                            if (businessType == 'talent') ...[
                              const Divider(
                                height: 1,
                                thickness: 1,
                                indent: 64,
                                endIndent: 16,
                                color: Color(0xFF282834),
                              ),
                              _buildMenuItem(
                                context,
                                imageName: 'assets/images/myprsicon.png',
                                title: "My PR’s",
                                subtitle: 'Manage your PR representatives',
                                iconColor: const Color(0xFF60A5FA),
                                iconBgColor:
                                    const Color(0xFF60A5FA).withOpacity(0.12),
                                isGrouped: true,
                                onTap: () {
                                  HttpLogger.logEvent('ProfileScreen',
                                      'Navigating to MyPrScreen', {
                                    'businessType': businessType,
                                    'productId':
                                        HiveStorageService.getProductId(),
                                    'userId': HiveStorageService.getUserId(),
                                  });
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const MyPrScreen(),
                                    ),
                                  );
                                },
                                screenWidth: screenWidth,
                                screenHeight: screenHeight,
                              ),
                            ],
                            if (businessType == 'pr') ...[
                              const Divider(
                                height: 1,
                                thickness: 1,
                                indent: 64,
                                endIndent: 16,
                                color: Color(0xFF282834),
                              ),
                              _buildMenuItem(
                                context,
                                imageName: 'assets/images/myprsicon.png',
                                title: "My Talents",
                                subtitle:
                                    'Talents managed under your representation',
                                iconColor: const Color(0xFF60A5FA),
                                iconBgColor: const Color(0xFF60A5FA)
                                    .withValues(alpha: 0.12),
                                isGrouped: true,
                                onTap: () {
                                  HttpLogger.logEvent('ProfileScreen',
                                      'Navigating to MyTalentsScreen', {
                                    'businessType': businessType,
                                    'userId': HiveStorageService.getUserId(),
                                  });
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const MyTalentsScreen(),
                                    ),
                                  );
                                },
                                screenWidth: screenWidth,
                                screenHeight: screenHeight,
                              ),
                            ],
                            const Divider(
                              height: 1,
                              thickness: 1,
                              indent: 64,
                              endIndent: 16,
                              color: Color(0xFF282834),
                            ),
                            _buildMenuItem(
                              context,
                              imageName: 'assets/images/favicons.png',
                              title: 'Your Plan',
                              subtitle: 'Membership & active subscription',
                              iconColor: const Color(0xFFFF9E2C),
                              iconBgColor:
                                  const Color(0xFFFF9E2C).withValues(alpha: 0.14),
                              isGrouped: true,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => MyPlanScreen(),
                                  ),
                                );
                              },
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                            ),
                            if (customer) ...[
                              const Divider(
                                height: 1,
                                thickness: 1,
                                indent: 64,
                                endIndent: 16,
                                color: Color(0xFF282834),
                              ),
                              _buildMenuItem(
                                context,
                                imageName: 'assets/images/favicons.png',
                                title: 'Favorites',
                                subtitle: 'Your saved favorite talents',
                                iconColor: const Color(0xFFF74626),
                                iconBgColor:
                                    const Color(0xFFF74626).withValues(alpha: 0.14),
                                isGrouped: true,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const FavoritesScreen(),
                                    ),
                                  );
                                },
                                screenWidth: screenWidth,
                                screenHeight: screenHeight,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.024),

                    // Section 2: Preferences & System
                    Padding(
                      padding: const EdgeInsets.only(left: 6, bottom: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 3.5,
                            height: 13,
                            decoration: BoxDecoration(
                              gradient: AppColors.rainbowGradient,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 7),
                          GradientColorize(
                            child: const Text(
                              'PREFERENCES & SYSTEM',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF212128),
                            Color(0xFF16161B),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF2D2D38),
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
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Column(
                          children: [
                            _buildMenuItem(
                              context,
                              imageName: 'assets/images/settingsicon.png',
                              title: 'Settings',
                              subtitle: 'App settings & account preferences',
                              iconColor: const Color(0xFFA78BFA),
                              iconBgColor:
                                  const Color(0xFFA78BFA).withOpacity(0.12),
                              isGrouped: true,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => SettingsScreen(),
                                  ),
                                );
                              },
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                            ),
                            const Divider(
                              height: 1,
                              thickness: 1,
                              indent: 64,
                              endIndent: 16,
                              color: Color(0xFF282834),
                            ),
                            _buildMenuItem(
                              context,
                              imageName: 'assets/images/privacypolicyicon.png',
                              title: 'Privacy Policy',
                              subtitle: 'Read privacy policy & terms',
                              trailing: Icons.open_in_new_rounded,
                              iconColor: const Color(0xFF818CF8),
                              iconBgColor:
                                  const Color(0xFF818CF8).withOpacity(0.12),
                              isGrouped: true,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        PrivacyPolicyScreen(),
                                  ),
                                );
                              },
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.024),

                    // Section 3: Logout
                    _buildMenuItem(
                      context,
                      imageName: '',
                      title: 'Logout',
                      subtitle: 'Sign out of your account',
                      isLogout: true,
                      onTap: () {
                        _showLogoutConfirmation(context);
                      },
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                    ),
                  ],
                ),
              ),
              SizedBox(height: screenHeight * 0.04),
            ],
          ),
        ],
      ),
    );

    return Stack(
      children: [
        scaffold,
        if (_isLoggingOut)
          Positioned.fill(
            child: Container(
              color: Colors.black.withOpacity(0.75),
              child: Center(
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.08,
                    vertical: screenHeight * 0.03,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: AppColors.rainbowAccent.withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const GradientCircularProgressIndicator(
                        strokeWidth: 4,
                      ),
                      SizedBox(height: screenHeight * 0.02),
                      Text(
                        'Logging out...',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.05,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.none,
                        ),
                        textScaleFactor: 1.0,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _showLogoutConfirmation(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.sectionSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'Logout',
            style: TextStyle(
              color: Colors.white,
              fontSize: screenWidth * 0.05,
            ),
            textScaleFactor: 1.0,
          ),
          content: Text(
            'Are you sure you want to logout?',
            style: TextStyle(
              color: Colors.grey[300],
              fontSize: screenWidth * 0.04,
            ),
            textScaleFactor: 1.0,
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          actions: [
            SizedBox(
              width: double.infinity,
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.grey[600],
                        padding: EdgeInsets.symmetric(
                          vertical: screenWidth * 0.028,
                        ),
                        minimumSize: const Size(0, 44),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.037,
                        ),
                        textScaleFactor: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GradientButton(
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        setState(() {
                          _isLoggingOut = true;
                        });
                        try {
                          await UserServices.logout();
                        } catch (error) {
                          if (!mounted) return;
                          setState(() {
                            _isLoggingOut = false;
                          });
                          AppMessenger.showSnackBar(context, 
                            const SnackBar(
                              content:
                                  Text('Failed to logout. Please try again.'),
                            ),
                          );
                        }
                      },
                      width: double.infinity,
                      height: 44,
                      borderRadius: 14,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        'Logout',
                        style: TextStyle(
              color: Colors.white,
                          fontSize: screenWidth * 0.037,
                        ),
                        textScaleFactor: 1.0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

Widget _buildMenuItem(
  BuildContext context, {
  required String title,
  required String imageName,
  IconData? leadingIcon,
  IconData? trailing,
  bool isLogout = false,
  required VoidCallback onTap,
  required double screenWidth,
  required double screenHeight,
  String? subtitle,
  Color? iconColor,
  Color? iconBgColor,
  bool isGrouped = false,
}) {
  final iconCol = iconColor ??
      (isLogout ? const Color(0xFFEF4444) : AppColors.notice);
  final iconBg = iconBgColor ??
      (isLogout
          ? const Color(0xFFEF4444).withOpacity(0.12)
          : AppColors.notice.withOpacity(0.14));

  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(isGrouped ? 0 : 18),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: screenWidth * 0.045,
          vertical: screenHeight * 0.016,
        ),
        decoration: isGrouped
            ? null
            : BoxDecoration(
                gradient: isLogout
                    ? const LinearGradient(
                        colors: [Color(0xFF261315), Color(0xFF1C0E10)],
                      )
                    : const LinearGradient(
                        colors: [Color(0xFF212128), Color(0xFF17171C)],
                      ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isLogout
                      ? const Color(0xFFEF4444).withOpacity(0.35)
                      : const Color(0xFF2E2E38),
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
            Container(
              width: 40,
              height: 40,
              padding: const EdgeInsets.all(1.5),
              decoration: BoxDecoration(
                gradient: isLogout
                    ? const LinearGradient(
                        colors: [Color(0xFFEF4444), Color(0xFF991B1B)],
                      )
                    : AppColors.rainbowGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF17171D),
                  borderRadius: BorderRadius.circular(10.5),
                ),
                child: Center(
                  child: isLogout
                      ? const Icon(
                          Icons.logout_rounded,
                          color: Color(0xFFEF4444),
                          size: 19,
                        )
                      : GradientColorize(
                          child: imageName.trim().isNotEmpty
                              ? Image.asset(
                                  imageName,
                                  width: 19,
                                  height: 19,
                                  color: Colors.white,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Icon(
                                      leadingIcon ?? Icons.circle,
                                      color: Colors.white,
                                      size: 19,
                                    );
                                  },
                                )
                              : Icon(
                                  leadingIcon ?? Icons.circle,
                                  color: Colors.white,
                                  size: 19,
                                ),
                        ),
                ),
              ),
            ),
            SizedBox(width: screenWidth * 0.035),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isLogout
                          ? const Color(0xFFFF6B6B)
                          : Colors.white,
                      fontSize: screenWidth * 0.04,
                      fontWeight: FontWeight.w600,
                    ),
                    textScaleFactor: 1.0,
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: screenWidth * 0.03,
                      ),
                      textScaleFactor: 1.0,
                    ),
                  ],
                ],
              ),
            ),
            trailing != null
                ? Icon(
                    trailing,
                    color: isLogout
                        ? const Color(0xFFEF4444).withOpacity(0.7)
                        : Colors.grey[400],
                    size: screenWidth * 0.05,
                  )
                : GradientColorize(
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white,
                      size: screenWidth * 0.055,
                    ),
                  ),
          ],
        ),
      ),
    ),
  );
}

void showNotificationTestBottomSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const NotificationTestBottomSheet(),
  );
}

class NotificationTestBottomSheet extends StatefulWidget {
  const NotificationTestBottomSheet({super.key});

  @override
  State<NotificationTestBottomSheet> createState() =>
      _NotificationTestBottomSheetState();
}

class _NotificationTestBottomSheetState
    extends State<NotificationTestBottomSheet> {
  String? _fcmToken;
  bool _isLoadingToken = true;
  bool _isSendingRemote = false;
  bool _isSyncing = false;
  String _statusMessage = '';

  @override
  void initState() {
    super.initState();
    _fetchToken();
  }

  Future<void> _fetchToken() async {
    setState(() {
      _isLoadingToken = true;
      _statusMessage = 'Fetching device token...';
    });
    try {
      final token = await PushNotificationService.getFcmToken();
      if (mounted) {
        setState(() {
          _fcmToken = token;
          _isLoadingToken = false;
          _statusMessage = token != null && token.isNotEmpty
              ? 'FCM token ready'
              : 'Failed to acquire FCM token';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingToken = false;
          _statusMessage = 'Error getting token: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final userId = HiveStorageService.getUserId();
    final userType = HiveStorageService.getBusinessType() ?? 'User';

    return Container(
      constraints: BoxConstraints(maxHeight: screenHeight * 0.85),
      decoration: const BoxDecoration(
        color: Color(0xFF1B1B1D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: screenWidth * 0.05,
            vertical: screenHeight * 0.02,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              SizedBox(height: screenHeight * 0.02),
              Row(
                children: [
                  const Icon(
                    Icons.notifications_active,
                    color: Color(0xFFE50914),
                    size: 26,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Notification Diagnostics',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(color: Colors.white12, height: 24),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Status Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF262629),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'User ID: ${userId ?? "Not logged in"} ($userType)',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.refresh,
                                      color: Colors.white70, size: 20),
                                  onPressed: _fetchToken,
                                  tooltip: 'Refresh Token',
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            if (_isLoadingToken)
                              const Row(
                                children: [
                                  SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Fetching FCM token...',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              )
                            else if (_fcmToken != null && _fcmToken!.isNotEmpty)
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'FCM: ${_fcmToken!.substring(0, 14)}...${_fcmToken!.substring(_fcmToken!.length - 8)}',
                                      style: const TextStyle(
                                        color: Colors.greenAccent,
                                        fontSize: 12,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.copy,
                                        color: Colors.white, size: 18),
                                    tooltip: 'Copy Token',
                                    onPressed: () {
                                      Clipboard.setData(
                                          ClipboardData(text: _fcmToken!));
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              'FCM Token copied to clipboard!'),
                                          duration: Duration(seconds: 2),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              )
                            else
                              const Text(
                                'Token not available yet',
                                style: TextStyle(
                                  color: Colors.orangeAccent,
                                  fontSize: 12,
                                ),
                              ),
                            if (_statusMessage.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  _statusMessage,
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Test 1: Immediate local banner
                      _buildDiagnosticAction(
                        icon: Icons.flash_on,
                        title: 'Test 1: Instant Local Banner',
                        subtitle:
                            'Displays foreground banner right now on screen.',
                        buttonText: 'Show Banner',
                        buttonColor: Colors.blueAccent,
                        onPressed: () async {
                          await PushNotificationService.showTestNotification(
                            title: 'Instant Local Notification',
                            body:
                                'Foreground banner works! Push system is operational.',
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Foreground banner triggered!'),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 12),

                      // Test 2: Delayed background banner
                      _buildDiagnosticAction(
                        icon: Icons.timer,
                        title: 'Test 2: Background / Lock Screen (5s)',
                        subtitle:
                            'Tap, then immediately lock device or swipe to home screen.',
                        buttonText: 'Start 5s Timer',
                        buttonColor: Colors.purpleAccent,
                        onPressed: () async {
                          await PushNotificationService.scheduleTestNotification(
                            delaySeconds: 5,
                            title: 'Background Notification Works! 🎉',
                            body:
                                'This banner fired while app was in background/locked.',
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                    '5s timer started! Lock screen or go to home screen now.'),
                                duration: Duration(seconds: 3),
                              ),
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 12),

                      // Test 3: Backend FCM remote push
                      _buildDiagnosticAction(
                        icon: Icons.cloud_upload_outlined,
                        title: 'Test 3: Backend FCM Remote Push',
                        subtitle:
                            'Sends real backend API push to current User ID via APNs.',
                        buttonText:
                            _isSendingRemote ? 'Sending...' : 'Send Push to Me',
                        buttonColor: const Color(0xFFE50914),
                        onPressed: _isSendingRemote || userId == null
                            ? null
                            : () async {
                                setState(() {
                                  _isSendingRemote = true;
                                  _statusMessage =
                                      'Sending remote push via backend for User $userId...';
                                });
                                final ok = await PushNotificationService
                                    .sendBackendTestNotification(
                                  userId: userId,
                                  title: 'House of Talent Push',
                                  body:
                                      'Remote push successfully delivered to User $userId!',
                                );
                                if (mounted) {
                                  setState(() {
                                    _isSendingRemote = false;
                                    _statusMessage = ok
                                        ? '✅ Backend dispatched remote push!'
                                        : '❌ Backend failed to dispatch push. Check server.';
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(ok
                                          ? 'Push sent! Check your notification center.'
                                          : 'Failed to send remote push.'),
                                      duration: const Duration(seconds: 3),
                                    ),
                                  );
                                }
                              },
                      ),
                      const SizedBox(height: 12),

                      // Test 4: Sync token
                      _buildDiagnosticAction(
                        icon: Icons.sync,
                        title: 'Test 4: Re-Sync FCM Token',
                        subtitle:
                            'Uploads current device token to backend user profile.',
                        buttonText:
                            _isSyncing ? 'Syncing...' : 'Sync with Backend',
                        buttonColor: Colors.teal,
                        onPressed: _isSyncing
                            ? null
                            : () async {
                                setState(() {
                                  _isSyncing = true;
                                  _statusMessage = 'Syncing token to backend...';
                                });
                                await PushNotificationService
                                    .syncDeviceFcmToken();
                                if (mounted) {
                                  setState(() {
                                    _isSyncing = false;
                                    _statusMessage =
                                        'Token sync with backend completed.';
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Token synced to backend!'),
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                }
                              },
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDiagnosticAction({
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonText,
    required Color buttonColor,
    required VoidCallback? onPressed,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF262629),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: buttonColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                minimumSize: const Size(0, 36),
              ),
              onPressed: onPressed,
              child: Text(
                buttonText,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isProcessingDelete = false;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    return Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          toolbarHeight:
              kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
          elevation: 0,
          backgroundColor: Colors.transparent,
          leadingWidth: screenWidth * 0.18,
          title: Text(
            'Settings',
            style: TextStyle(
              color: Colors.white,
              fontSize: screenWidth * 0.06,
              fontWeight: FontWeight.bold,
            ),
          ),
          leading: Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _isProcessingDelete ? null : () => Navigator.pop(context),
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
              decoration: const BoxDecoration(
                gradient: AppColors.screenScaffoldGradient,
              ),
            ),
            SafeArea(
              child: Padding(
                padding: EdgeInsets.all(screenWidth * 0.04),
                child: Column(
                  children: [
                    _buildMenuItem(
                      context,
                      imageName: 'assets/images/profileicon.png',
                      title: 'Verify Identity',
                      onTap: () {
                        if (_isProcessingDelete) return;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const VerifyIdentityScreen(),
                          ),
                        );
                      },
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                    ),
                    SizedBox(height: screenHeight * 0.005),
                    _buildMenuItem(
                      context,
                      imageName: 'assets/images/profileicon.png',
                      title: 'Delete Account',
                      trailing: Icons.arrow_forward_ios_rounded,
                      onTap: () {
                        if (_isProcessingDelete) return;
                        _showDeleteAccountDialog(context);
                      },
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                    ),
                    SizedBox(height: screenHeight * 0.005),
                  ],
                ),
              ),
            ),
            if (_isProcessingDelete)
              Container(
                color: Colors.black54,
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Colors.white),
                      SizedBox(height: 16),
                      Text(
                        'Sending OTP...',
                        style: TextStyle(color: Colors.white, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ));
  }

  Future<void> _showDeleteAccountDialog(BuildContext context) async {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.sectionSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text(
          "Delete Account",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          "This action is permanent and will delete all of your data. An OTP will be sent to your registered phone number for verification. Continue?",
          style:
              TextStyle(color: Colors.grey[300], fontSize: screenWidth * 0.04),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text("CANCEL", style: TextStyle(color: Colors.grey[400])),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await _processDeleteAccountFlow();
            },
            child: const Text("PROCEED", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _processDeleteAccountFlow() async {
    final phoneNumber = HiveStorageService.getPhoneNumber() ?? '';
    if (phoneNumber.isEmpty) {
      if (mounted) {
        AppMessenger.showSnackBar(
          context,
          const HOTSnackbarWidget(displayText: 'Phone number not found')
              .errorSnackbar(),
        );
      }
      return;
    }

    if (_isProcessingDelete) return;

    setState(() => _isProcessingDelete = true);
    try {
      HttpLogger.logEvent('SettingsScreen.deleteAccount',
          'Generating OTP for phone: $phoneNumber');
      final response = await OtpServices.generateOtp(phoneNumber);
      final data = jsonDecode(response.body);

      if (!mounted) return;
      setState(() => _isProcessingDelete = false);

      if (data['success'] == 1) {
        _showOtpVerifyDialog(phoneNumber);
      } else {
        AppMessenger.showSnackBar(
          context,
          HOTSnackbarWidget(
            displayText: data['message'] ?? 'Failed to send OTP',
          ).errorSnackbar(),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessingDelete = false);
      HttpLogger.logEvent(
          'SettingsScreen.deleteAccount', 'Error generating OTP: $e');
      AppMessenger.showSnackBar(
        context,
        HOTSnackbarWidget(
          displayText: e is TimeoutException
              ? 'Request timed out. Please check your connection and try again.'
              : 'Something went wrong, please try again',
        ).errorSnackbar(),
      );
    }
  }

  void _showOtpVerifyDialog(String phoneNumber) {
    String receivedOtp = '';
    bool otpError = false;
    bool isDeleting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.sectionSurface,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              title: const Text("Verify OTP",
                  style: TextStyle(color: Colors.white)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Enter the 5-digit code sent to $phoneNumber",
                    style: TextStyle(color: Colors.grey[400], fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  PinPut(
                    enabled: !isDeleting,
                    sendOtp: (otp) {
                      receivedOtp = otp;
                      if (otp.length == 5) {
                        setDialogState(() => otpError = false);
                      }
                    },
                    otpStatus: !otpError,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isDeleting
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child:
                      Text("CANCEL", style: TextStyle(color: Colors.grey[400])),
                ),
                TextButton(
                  onPressed: isDeleting
                      ? null
                      : () async {
                          if (receivedOtp.length < 5) {
                            setDialogState(() => otpError = true);
                            return;
                          }

                          setDialogState(() {
                            isDeleting = true;
                            otpError = false;
                          });

                          try {
                            HttpLogger.logEvent(
                              'SettingsScreen.deleteAccount',
                              'Verifying OTP for delete: $phoneNumber',
                            );
                            final verifyResp = await OtpServices.verfiyOtp(
                                phoneNumber, receivedOtp);
                            final verifyData = jsonDecode(verifyResp.body);

                            if (verifyData['success'] != 1) {
                              setDialogState(() {
                                isDeleting = false;
                                otpError = true;
                              });
                              if (context.mounted) {
                                AppMessenger.showSnackBar(
                                  context,
                                  HOTSnackbarWidget(
                                    displayText:
                                        verifyData['message'] ?? 'Invalid OTP',
                                  ).errorSnackbar(),
                                );
                              }
                              return;
                            }

                            final customerId =
                                HiveStorageService.getUserId() ?? 0;
                            HttpLogger.logEvent(
                              'SettingsScreen.deleteAccount',
                              'OTP verified successfully, calling deleteCustomer: $customerId',
                            );
                            final deleteResp =
                                await UserServices.deleteCustomer(customerId);
                            final deleteData = jsonDecode(deleteResp.body);

                            if (deleteData['success'] == 1 ||
                                deleteData['status_code'] == 200) {
                              HttpLogger.logEvent(
                                'SettingsScreen.deleteAccount',
                                'Customer deleted successfully, clearing data & logging out',
                              );

                              // Close dialog cleanly first
                              if (dialogContext.mounted &&
                                  Navigator.canPop(dialogContext)) {
                                Navigator.pop(dialogContext);
                              }

                              // Perform logout and redirect to login
                              await UserServices.logout(skipFcmCleanup: true);

                              final rootCtx = navigatorKey.currentContext;
                              if (rootCtx != null && rootCtx.mounted) {
                                AppMessenger.showSnackBar(
                                  rootCtx,
                                  const HOTSnackbarWidget(
                                    displayText:
                                        'Account deleted successfully',
                                  ).successSnackbar(),
                                );
                              }
                            } else {
                              setDialogState(() => isDeleting = false);
                              if (context.mounted) {
                                AppMessenger.showSnackBar(
                                  context,
                                  HOTSnackbarWidget(
                                    displayText: deleteData['message'] ??
                                        'Something went wrong, please try again',
                                  ).errorSnackbar(),
                                );
                              }
                            }
                          } catch (e) {
                            setDialogState(() => isDeleting = false);
                            HttpLogger.logEvent(
                              'SettingsScreen.deleteAccount',
                              'Exception during account deletion: $e',
                            );
                            if (context.mounted) {
                              AppMessenger.showSnackBar(
                                context,
                                HOTSnackbarWidget(
                                  displayText: e is TimeoutException
                                      ? 'Request timed out. Please check your connection and try again.'
                                      : 'Something went wrong, please try again',
                                ).errorSnackbar(),
                              );
                            }
                          }
                        },
                  child: isDeleting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.red,
                          ),
                        )
                      : const Text("VERIFY & DELETE",
                          style: TextStyle(color: Colors.red)),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class MyPrScreen extends ConsumerStatefulWidget {
  const MyPrScreen({super.key});

  @override
  ConsumerState<MyPrScreen> createState() => _MyPrScreenState();
}

class _MyPrScreenState extends ConsumerState<MyPrScreen> {
  List<Map<String, dynamic>> _prUsers = [];
  bool _isLoading = true;
  int? _currentProductId;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _currentProductId = HiveStorageService.getProductId();
    final currentUserId = HiveStorageService.getUserId();
    final businessType = HiveStorageService.getBusinessType();
    HttpLogger.logEvent('MyPrScreen.initState', 'MyPrScreen entered', {
      'productId': _currentProductId,
      'userId': currentUserId,
      'businessType': businessType,
    });
    Future.microtask(() {
      _fetchPrUsers();
      _fetchProductData();
    });
  }

  bool allowPrManageEvents = false;
  bool loading = true;
  bool talent = false;
  Future<void> _fetchProductData() async {
    talent = HiveStorageService.getBusinessType() == 'talent';

    if (!talent) {
      HttpLogger.logEvent('MyPrScreen._fetchProductData', 'User is not talent, skipping talent product fetch', {
        'businessType': HiveStorageService.getBusinessType(),
      });
      setState(() => loading = false);
      return;
    }
    try {
      final productId = HiveStorageService.getProductId();
      if (productId == null) {
        HttpLogger.logEvent('MyPrScreen._fetchProductData', 'No product ID found in storage, skipping data fetch');
        debugPrint('No product ID found, skipping data fetch');
        setState(() => loading = false);
        return;
      }

      HttpLogger.logEvent('MyPrScreen._fetchProductData', 'Fetching talent product record', {
        'productId': productId,
      });

      final response = await TalentService.getTalentById(productId);
      final data = jsonDecode(response.body);

      if (data['success'] == 1 &&
          data['result'] != null &&
          data['result']['data'] != null) {
        final productData = data['result']['data'] is List
            ? (data['result']['data'] as List).isNotEmpty
                ? data['result']['data'][0]
                : null
            : data['result']['data'];

        if (productData != null) {
          final isPrManageAllowed = productData['pr_manage_events'] == true;
          HttpLogger.logEvent('MyPrScreen._fetchProductData', 'Talent product record loaded successfully', {
            'productId': productId,
            'pr_manage_events': isPrManageAllowed,
          });
          setState(() {
            allowPrManageEvents = isPrManageAllowed;
            loading = false;
          });
        } else {
          HttpLogger.logEvent('MyPrScreen._fetchProductData', 'Talent product data is empty', {
            'productId': productId,
          });
          setState(() => loading = false);
        }
      } else {
        HttpLogger.logEvent('MyPrScreen._fetchProductData', 'Talent product fetch returned unsuccessful', {
          'productId': productId,
          'response': data,
        });
        setState(() => loading = false);
      }
    } catch (e) {
      HttpLogger.logEvent('MyPrScreen._fetchProductData', 'Exception fetching product data', {
        'error': e.toString(),
      });
      debugPrint('Error fetching product data: $e');
      setState(() => loading = false);
    }
  }

  Future<void> updateProfile() async {
    Map<String, dynamic>? currentProductData;

    final userId = HiveStorageService.getProductId();
    if (userId == null) {
      HttpLogger.logEvent('MyPrScreen.updateProfile', 'Product ID is null in storage, aborting update');
      debugPrint('user is null');
      return;
    }

    HttpLogger.logEvent('MyPrScreen.updateProfile', 'Starting talent product update for PR manage events', {
      'productId': userId,
      'allowPrManageEvents': allowPrManageEvents,
    });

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
      HttpLogger.logEvent('MyPrScreen.updateProfile', 'Error fetching current product data prior to update', {
        'error': e.toString(),
      });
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
    productUpdate['pr_manage_events'] = allowPrManageEvents;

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

    try {
      final response = await HttpLogger.logRequest(
        tag: 'ProfileScreen.updateTalent',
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
        HttpLogger.logEvent('ProfileScreen.updateTalent', 'PR manage events updated successfully on product record', {
          'allowPrManageEvents': allowPrManageEvents,
          'productId': userId,
        });
        debugPrint('PR manage events updated successfully');
      } else {
        HttpLogger.logEvent('ProfileScreen.updateTalent', 'Failed to update PR manage events on product record', {
          'response': parsed,
        });
      }
    } catch (e) {
      HttpLogger.logEvent('ProfileScreen.updateTalent', 'Exception while updating PR manage events', {
        'error': e.toString(),
      });
      debugPrint('Error updating profile: $e');
    }
  }

  Future<void> _fetchPrUsers() async {
    setState(() => _isLoading = true);

    try {
      _currentProductId = HiveStorageService.getProductId();
      HttpLogger.logEvent('MyPrScreen._fetchPrUsers', 'Fetching all PR users', {
        'currentProductId': _currentProductId,
      });

      final response = await UserServices.getAllPrUsers();
      final data = jsonDecode(response.body);

      if (data['success'] == 1 && data['result']?['data'] != null) {
        _prUsers = List<Map<String, dynamic>>.from(data['result']['data']);
        HttpLogger.logEvent('MyPrScreen._fetchPrUsers', 'Fetched PR users successfully', {
          'totalPrUsers': _prUsers.length,
          'myPrUsersCount': myPrUsers.length,
          'allPrUsersCount': allPrUsers.length,
        });
      } else {
        HttpLogger.logEvent('MyPrScreen._fetchPrUsers', 'Failed to fetch PR users or result empty', {
          'response': data,
        });
        _prUsers = [];
      }
    } catch (e) {
      HttpLogger.logEvent('MyPrScreen._fetchPrUsers', 'Exception fetching PR users', {
        'error': e.toString(),
      });
      debugPrint('Error fetching PR users: $e');
      _prUsers = [];
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  bool _isTalentInPrMyTalents(Map<String, dynamic> prUser) {
    if (_currentProductId == null) return false;

    final myTalents = prUser['my_talents'];

    if (myTalents is List) {
      return myTalents.any((item) {
        if (item is int) {
          return item == _currentProductId;
        }
        if (item is Map<String, dynamic>) {
          return item['talent_id']?.toString() == _currentProductId.toString();
        }
        return false;
      });
    }

    return false;
  }

  List<Map<String, dynamic>> get myPrUsers {
    final list = _prUsers.where(_isTalentInPrMyTalents).toList();
    if (_searchQuery.isEmpty) return list;
    final q = _searchQuery.toLowerCase();
    return list.where((u) {
      final name = (u['name'] ?? '').toString().toLowerCase();
      return name.contains(q);
    }).toList();
  }

  List<Map<String, dynamic>> get allPrUsers {
    final list = _prUsers.where((u) => !_isTalentInPrMyTalents(u)).toList();
    if (_searchQuery.isEmpty) return list;
    final q = _searchQuery.toLowerCase();
    return list.where((u) {
      final name = (u['name'] ?? '').toString().toLowerCase();
      return name.contains(q);
    }).toList();
  }
  Future<void> _togglePrTalent(int prUserId, int index) async {
    if (_currentProductId == null) {
      _currentProductId = HiveStorageService.getProductId();
    }
    if (_currentProductId == null) {
      HttpLogger.logEvent('MyPrScreen._togglePrTalent', 'Cannot toggle PR: currentProductId is null');
      return;
    }

    final currentUserId = HiveStorageService.getUserId();

    try {
      final prIndex = _prUsers.indexWhere((u) =>
          u['id'] == prUserId || u['id']?.toString() == prUserId.toString());
      if (prIndex == -1) {
        HttpLogger.logEvent('MyPrScreen._togglePrTalent', 'PR user not found in local list', {'prUserId': prUserId});
        return;
      }
      final prUser = _prUsers[prIndex];
      final prUserName = prUser['name']?.toString() ?? 'Unknown';
      final rawTalents = prUser['my_talents'];

      List<Map<String, dynamic>> currentMyTalents = [];

      if (rawTalents is List) {
        currentMyTalents = rawTalents
            .map<Map<String, dynamic>>((item) {
              if (item is int) {
                return {
                  "talent_id": item,
                  "customer_id": currentUserId,
                };
              }
              if (item is Map<String, dynamic>) {
                return item;
              }
              return {};
            })
            .where((e) => e.isNotEmpty)
            .toList();
      }

      final isSelected = currentMyTalents.any(
        (talent) =>
            talent['talent_id']?.toString() == _currentProductId.toString(),
      );

      if (isSelected) {
        currentMyTalents.removeWhere(
          (talent) =>
              talent['talent_id']?.toString() == _currentProductId.toString(),
        );
      } else {
        currentMyTalents.add({
          "talent_id": _currentProductId,
          "customer_id": currentUserId,
        });
      }

      HttpLogger.logEvent(
        'ProfileScreen._togglePrTalent',
        'Toggling PR talent relation: prUserId=$prUserId ($prUserName), talentId=$_currentProductId, action=${isSelected ? "remove" : "add"}',
        {
          'prUserId': prUserId,
          'prUserName': prUserName,
          'talentId': _currentProductId,
          'currentUserId': currentUserId,
          'action': isSelected ? "remove" : "add",
          'updatedMyTalents': currentMyTalents,
        },
      );

      final response = await UserServices.updateUserDetails(
        payload: {"my_talents": currentMyTalents},
        userId: prUserId,
      );

      final data = jsonDecode(response.body);

      if (data['success'] == 1) {
        HttpLogger.logEvent('ProfileScreen._togglePrTalent', 'PR talent relation updated successfully', {
          'prUserId': prUserId,
          'prUserName': prUserName,
          'action': isSelected ? "remove" : "add",
          'newTalentsCount': currentMyTalents.length,
        });
        setState(() {
          _prUsers[prIndex]['my_talents'] = currentMyTalents;
        });

        if (mounted) {
          AppMessenger.showSnackBar(context, 
            SnackBar(
              duration: Duration(seconds: 1),
              content:
                  Text(isSelected ? 'Removed from My PR' : 'Added to My PR'),
              backgroundColor: AppColors.rainbowAccent,
            ),
          );
        }
      } else {
        HttpLogger.logEvent('ProfileScreen._togglePrTalent', 'PR relation update failed', {
          'prUserId': prUserId,
          'response': data,
        });
      }
    } catch (e) {
      HttpLogger.logEvent('ProfileScreen._togglePrTalent', 'Exception in _togglePrTalent', {
        'error': e.toString(),
        'prUserId': prUserId,
      });
      debugPrint('Toggle error: $e');
    }
  }

  Widget _buildSectionHeader({
    required String title,
    required int count,
    required Color accentColor,
    required double screenWidth,
    required bool isTablet,
  }) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            color: Colors.white,
            fontSize: isTablet ? 17.0 : 15.sp,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
          textScaler: const TextScaler.linear(1.0),
        ),
        SizedBox(width: 8.w),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.35),
              width: 1.0,
            ),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              color: accentColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyAssignedBox(double screenWidth, bool isTablet) {
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: isTablet ? 22.0 : 18.h,
        horizontal: isTablet ? 18.0 : 14.w,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1B24).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.people_outline_rounded,
              color: Colors.grey,
              size: 22,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No PR Assigned',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isTablet ? 14.5 : 13.5.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                SizedBox(height: 2.h),
                Text(
                  'Choose a representative from Available PRs below to assign.',
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontSize: isTablet ? 12.0 : 11.sp,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrTile({
    required Map<String, dynamic> prUser,
    required int index,
    required bool isChecked,
    required double screenWidth,
    required double screenHeight,
    bool isTablet = false,
  }) {
    final name = prUser['name']?.toString() ?? 'PR Manager';
    final profileImage = prUser['profile_image']?.toString();
    final phone = prUser['mobile_number']?.toString() ??
        prUser['phone_number']?.toString();

    return Container(
      margin: EdgeInsets.only(bottom: isTablet ? 12.0 : 10.h),
      padding: EdgeInsets.all(isTablet ? 14.0 : 12.w),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1B24),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: isChecked
              ? const Color(0xFF16A34A).withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.08),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.20),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Avatar with status ring
          Stack(
            clipBehavior: Clip.none,
            children: [
              ProfileImageWidget(
                imageUrl: profileImage,
                assetPath: profileImage == null || profileImage.isEmpty
                    ? 'assets/images/profile.png'
                    : null,
                size: isTablet ? 50.0 : 44.r,
                borderColor: isChecked
                    ? const Color(0xFF16A34A)
                    : AppColors.rainbowAccent,
                borderWidth: 2,
              ),
              if (isChecked)
                Positioned(
                  bottom: -1,
                  right: -1,
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: const BoxDecoration(
                      color: Color(0xFF16A34A),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check,
                      color: Colors.white,
                      size: 9,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(width: isTablet ? 14.0 : 12.w),

          // Name and info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isTablet ? 15.0 : 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: const TextScaler.linear(1.0),
                ),
                SizedBox(height: 3.h),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: isChecked
                            ? const Color(0xFF16A34A).withValues(alpha: 0.15)
                            : const Color(0xFF60A5FA).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isChecked ? 'Assigned' : 'Available',
                        style: TextStyle(
                          color: isChecked
                              ? const Color(0xFF22C55E)
                              : const Color(0xFF60A5FA),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                    if (phone != null && phone.isNotEmpty) ...[
                      SizedBox(width: 8.w),
                      Icon(Icons.phone_outlined,
                          size: 11, color: Colors.grey[500]),
                      SizedBox(width: 3.w),
                      Flexible(
                        child: Text(
                          phone,
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 11,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),

          // Action Button
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              final id = prUser['id'];
              HttpLogger.logEvent('MyPrScreen.UI', 'PR tile action button tapped', {
                'prUserId': id,
                'prUserName': name,
                'isCurrentlyAssigned': isChecked,
                'action': isChecked ? 'remove' : 'add',
              });
              if (id != null) {
                _togglePrTalent(
                  id is int ? id : int.parse(id.toString()),
                  index,
                );
              }
            },
            child: isChecked
                ? Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 10.w,
                      vertical: 6.h,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10.r),
                      border: Border.all(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.person_remove_rounded,
                          color: Color(0xFFEF4444),
                          size: 14,
                        ),
                        SizedBox(width: 4.w),
                        const Text(
                          'Remove',
                          style: TextStyle(
                            color: Color(0xFFEF4444),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                          textScaler: TextScaler.linear(1.0),
                        ),
                      ],
                    ),
                  )
                : Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 6.h,
                    ),
                    decoration: BoxDecoration(
                      gradient: AppColors.rainbowGradient,
                      borderRadius: BorderRadius.circular(10.r),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.rainbowAccent.withValues(alpha: 0.3),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.person_add_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                        SizedBox(width: 4.w),
                        const Text(
                          'Assign',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                          textScaler: TextScaler.linear(1.0),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;
    const contentMaxWidth = 720.0;

    return Scaffold(
      backgroundColor: const Color(0xFF131313),
      appBar: AppBar(
        toolbarHeight: kToolbarHeight + (isTablet ? 12.0 : 4.0),
        elevation: 0,
        backgroundColor: Colors.transparent,
        centerTitle: true,
        title: Text(
          'MY PR MANAGERS',
          style: TextStyle(
            color: Colors.white,
            fontSize: isTablet ? 17.0 : 15.sp,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
          textScaler: const TextScaler.linear(1.0),
        ),
        leading: Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HttpLogger.logEvent('MyPrScreen.UI', 'Back button tapped');
              Navigator.pop(context);
            },
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF1B1B24),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 1.0,
                ),
              ),
              child: const Icon(
                Icons.chevron_left,
                color: Color(0xFFE8E8E8),
                size: 24,
              ),
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () {
              _fetchPrUsers();
              _fetchProductData();
            },
            icon: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1B24),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: const Icon(
                Icons.refresh_rounded,
                color: Colors.white70,
                size: 18,
              ),
            ),
          ),
          SizedBox(width: 8.w),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: contentMaxWidth),
              child: _isLoading
                  ? const Center(
                      child: GradientCircularProgressIndicator(),
                    )
                  : ListView(
                      padding: EdgeInsets.symmetric(
                        horizontal: isTablet ? 24.0 : 16.w,
                        vertical: 12.h,
                      ),
                      children: [
                        // Hero Feature Card: Allow PR to Manage Events
                        Container(
                          padding: EdgeInsets.all(isTablet ? 18.0 : 16.w),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1B1B24),
                            borderRadius: BorderRadius.circular(20.r),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.08),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          AppColors.rainbowAccent
                                              .withValues(alpha: 0.22),
                                          const Color(0xFFFE931E)
                                              .withValues(alpha: 0.10),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(12.r),
                                      border: Border.all(
                                        color: AppColors.rainbowAccent
                                            .withValues(alpha: 0.35),
                                        width: 1.0,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.admin_panel_settings_rounded,
                                      color: AppColors.rainbowAccent,
                                      size: 22,
                                    ),
                                  ),
                                  SizedBox(width: 12.w),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Event Delegation',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: isTablet ? 16.0 : 15.sp,
                                            fontWeight: FontWeight.w700,
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                        SizedBox(height: 3.h),
                                        Text(
                                          'Allow PR to Manage Events',
                                          style: TextStyle(
                                            color: Colors.grey[400],
                                            fontSize: isTablet ? 13.0 : 12.sp,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: allowPrManageEvents,
                                    onChanged: loading
                                        ? null
                                        : (value) {
                                            HttpLogger.logEvent('MyPrScreen.UI',
                                                'PR manage events switch changed',
                                                {
                                                  'previousValue':
                                                      allowPrManageEvents,
                                                  'newValue': value,
                                                });
                                            setState(() {
                                              allowPrManageEvents = value;
                                            });
                                            updateProfile();
                                          },
                                    activeColor: AppColors.rainbowAccent,
                                    activeTrackColor: AppColors.rainbowAccent
                                        .withValues(alpha: 0.35),
                                    inactiveThumbColor: Colors.grey.shade400,
                                    inactiveTrackColor: const Color(0xFF282834),
                                  ),
                                ],
                              ),
                              SizedBox(height: 10.h),
                              Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 10.w, vertical: 7.h),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(10.r),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      size: 14,
                                      color: Colors.grey[400],
                                    ),
                                    SizedBox(width: 6.w),
                                    Expanded(
                                      child: Text(
                                        'When enabled, assigned PRs can accept or deny booking requests on your behalf.',
                                        style: TextStyle(
                                          color: Colors.grey[400],
                                          fontSize: isTablet ? 12.0 : 11.sp,
                                          height: 1.35,
                                        ),
                                        textScaler:
                                            const TextScaler.linear(1.0),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        SizedBox(height: 16.h),

                        // Search Field
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF1B1B24),
                            borderRadius: BorderRadius.circular(14.r),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.08),
                              width: 1.0,
                            ),
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (val) {
                              setState(() {
                                _searchQuery = val.trim();
                              });
                            },
                            style: const TextStyle(
                                color: Colors.white, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'Search PR managers by name...',
                              hintStyle: TextStyle(
                                  color: Colors.grey[500], fontSize: 13),
                              prefixIcon: const Icon(Icons.search_rounded,
                                  color: Colors.grey, size: 20),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear_rounded,
                                          color: Colors.grey, size: 18),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 14.w, vertical: 12.h),
                            ),
                          ),
                        ),

                        SizedBox(height: 20.h),

                        // Assigned PRs Section
                        _buildSectionHeader(
                          title: 'Assigned PRs',
                          count: myPrUsers.length,
                          accentColor: const Color(0xFF22C55E),
                          screenWidth: screenWidth,
                          isTablet: isTablet,
                        ),
                        SizedBox(height: 10.h),
                        myPrUsers.isEmpty
                            ? _buildEmptyAssignedBox(screenWidth, isTablet)
                            : Column(
                                children: myPrUsers.map((pr) {
                                  final index = _prUsers.indexOf(pr);
                                  return _buildPrTile(
                                    prUser: pr,
                                    index: index,
                                    isChecked: true,
                                    screenWidth: screenWidth,
                                    screenHeight: screenHeight,
                                    isTablet: isTablet,
                                  );
                                }).toList(),
                              ),

                        SizedBox(height: 24.h),

                        // Available PRs Section
                        if (allPrUsers.isNotEmpty) ...[
                          _buildSectionHeader(
                            title: 'Available PRs',
                            count: allPrUsers.length,
                            accentColor: const Color(0xFF60A5FA),
                            screenWidth: screenWidth,
                            isTablet: isTablet,
                          ),
                          SizedBox(height: 10.h),
                          Column(
                            children: allPrUsers.map((pr) {
                              final index = _prUsers.indexOf(pr);
                              return _buildPrTile(
                                prUser: pr,
                                index: index,
                                isChecked: false,
                                screenWidth: screenWidth,
                                screenHeight: screenHeight,
                                isTablet: isTablet,
                              );
                            }).toList(),
                          ),
                        ] else if (_searchQuery.isNotEmpty &&
                            myPrUsers.isEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 30),
                            child: Center(
                              child: Text(
                                'No PR managers found matching "$_searchQuery"',
                                style: TextStyle(
                                  color: Colors.grey[500],
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],

                        SizedBox(height: 30.h),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
