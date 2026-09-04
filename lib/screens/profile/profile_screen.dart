import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:flutter/foundation.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/providers/image_upload_provider.dart';
import 'package:house_of_talent/providers/org_user_provider.dart';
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
import 'package:house_of_talent/screens/profile/complete_profile_personal_info_screen.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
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

  bool _isLoadingImage = false;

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
        final userData = data['result']['data'][0];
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
    final productId = HiveStorageService.getProductId();
    if (productId == null) return;
    try {
      final response = await TalentService.getTalentById(productId);
      final data = jsonDecode(response.body);

      if (data['success'] == 1 && data['result']?['data'] != null) {
        setState(() {
          _talentData = data['result']['data'][0];
          _isLoading = false;
        });
        final categories = _talentData!['categorynames'] as List? ?? [];
        cateNames = categories.isNotEmpty
            ? categories.map((c) => c['name']).join(' | ')
            : 'Host';
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print('Error fetching talent details: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final orgState = ref.watch(orgUserProvider);
    final localBusinessType =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
    final orgUser = localBusinessType == 'org' ? orgState.user : null;

    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    final displayName = (orgUser != null && orgUser.name.isNotEmpty)
        ? orgUser.name
        : (_customerData?['name'] ?? HiveStorageService.getName() ?? 'User')
            .toString();
    final businessType =
        ((orgUser?.businessType ?? _customerData?['business_type']) ??
                HiveStorageService.getBusinessType() ??
                'customer')
            .toString()
            .toLowerCase();
    final alias = (orgUser?.alias ??
            _customerData?['alias'] ??
            HiveStorageService.getAlias())
        ?.toString();
    final talent = businessType == 'talent';
    final org = businessType == 'org';
    final customer = businessType == 'customer';
    String roleLabel = businessType == 'talent'
        ? cateNames
        : businessType == 'pr'
            ? 'PR Manager'
            : 'Customer';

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
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
        elevation: 0,
        backgroundColor: Colors.transparent,
        leadingWidth: screenWidth * 0.18,
        leading: Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              final nav = Navigator.of(context);
              if (nav.canPop()) {
                nav.pop();
              }
            },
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
                        InkWell(
                          borderRadius: BorderRadius.circular(50),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const MyProfileScreen(),
                              ),
                            );
                          },
                          child: Stack(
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

                                          // Actual DP with white border
                                          SizedBox(
                                            width: dpHeight,
                                            height: dpHeight,
                                            child: Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                ProfileImageWidget(
                                                  imageUrl: profileImage
                                                              ?.isNotEmpty ==
                                                          true
                                                      ? profileImage
                                                      : null,
                                                  size: dpHeight,
                                                  borderColor: Colors.white,
                                                  borderWidth: 4,
                                                  backgroundColor:
                                                      const Color(0xFF1C1C1C),
                                                  placeholderIcon: Icons.person,
                                                  placeholderIconColor:
                                                      Colors.grey,
                                                ),
                                                if (_isLoadingImage)
                                                  const GradientCircularProgressIndicator(),
                                              ],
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
                        ),
                        SizedBox(height: screenHeight * 0.02),

                        // Name (use alias if available)
                        Center(
                          child: Text(
                            displayName,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.06,
                              fontWeight: FontWeight.bold,
                            ),
                            textScaleFactor: 1.0,
                          ),
                        ),

                        SizedBox(height: screenHeight * 0.005),

                        // Role
                        Center(
                          child: Text(
                            roleLabel,
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: screenWidth * 0.04,
                            ),
                            textScaleFactor: 1.0,
                          ),
                        ),

                        if (talent) ...[
                          SizedBox(height: screenHeight * 0.02),
                          Center(
                            child: GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const CompleteProfilePersonalInfoScreen(),
                                  ),
                                );
                              },
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: screenWidth * 0.04,
                                  vertical: screenHeight * 0.012,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.rainbowAccent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Update Your Profile',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: screenWidth * 0.035,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  textScaleFactor: 1.0,
                                ),
                              ),
                            ),
                          ),
                        ],

                        // Alias (if available)
                        if (alias != null && alias.isNotEmpty) ...[
                          SizedBox(height: screenHeight * 0.02),
                          Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: screenWidth * 0.08),
                            child: Text(
                              alias,
                              style: TextStyle(
                                color: Colors.grey[300],
                                fontSize: screenWidth * 0.035,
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
                ],
              ),
              // SizedBox(height: screenHeight * 0.04),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildMenuItem(
                      context,
                      imageName: 'assets/images/profileicon.png',
                      title: 'My Profile',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const MyProfileScreen(),
                          ),
                        );
                      },
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                    ),
                    if (businessType == 'talent') ...[
                      SizedBox(height: screenHeight * 0.005),
                      _buildMenuItem(
                        context,
                        imageName: 'assets/images/myprsicon.png',
                        title: "My PR’s",
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => MyPrScreen(),
                            ),
                          );
                        },
                        screenWidth: screenWidth,
                        screenHeight: screenHeight,
                      ),
                    ],
                    SizedBox(height: screenHeight * 0.005),
                    _buildMenuItem(
                      context,
                      imageName: 'assets/images/favicons.png',
                      title: 'Your Plan',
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
                    SizedBox(height: screenHeight * 0.005),
                    // if (businessType == 'talent' || businessType == 'pr') ...[
                    //   _buildMenuItem(
                    //     context,
                    //     imageName: 'assets/images/profileicon.png',
                    //     title: 'Verify Identity',
                    //     onTap: () {
                    //       Navigator.push(
                    //         context,
                    //         MaterialPageRoute(
                    //           builder: (context) =>
                    //               const VerifyIdentityScreen(),
                    //         ),
                    //       );
                    //     },
                    //     screenWidth: screenWidth,
                    //     screenHeight: screenHeight,
                    //   ),
                    //   SizedBox(height: screenHeight * 0.005),
                    // ],
                    if (customer) ...[
                      _buildMenuItem(
                        context,
                        imageName: 'assets/images/favicons.png',
                        title: 'Favorites',
                        onTap: () {},
                        screenWidth: screenWidth,
                        screenHeight: screenHeight,
                      ),
                      SizedBox(height: screenHeight * 0.005),
                    ],
                    // if (kdebugMode) ...[
                    //   _buildMenuItem(
                    //     context,
                    //     imageName: 'assets/images/settingsicon.png',
                    //     title: 'Curved Layout Builder',
                    //     onTap: () {
                    //       Navigator.push(
                    //         context,
                    //         MaterialPageRoute(
                    //           builder: (context) =>
                    //               const CurvedLayoutBuilderScreen(),
                    //         ),
                    //       );
                    //     },
                    //     screenWidth: screenWidth,
                    //     screenHeight: screenHeight,
                    //   ),
                    //   SizedBox(height: screenHeight * 0.005),
                    // ],
                    _buildMenuItem(
                      context,
                      imageName: 'assets/images/settingsicon.png',
                      title: 'Settings',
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
                    SizedBox(height: screenHeight * 0.005),
                    _buildMenuItem(
                      context,
                      imageName: 'assets/images/privacypolicyicon.png',
                      title: 'Privacy Policy',
                      trailing: Icons.open_in_new,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PrivacyPolicyScreen(),
                          ),
                        );
                      },
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                    ),
                    SizedBox(height: screenHeight * 0.005),
                    _buildMenuItem(
                      context,
                      imageName: '',
                      title: 'Logout',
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
  IconData? trailing,
  bool isLogout = false,
  required VoidCallback onTap,
  required double screenWidth,
  required double screenHeight,
}) {
  return GestureDetector(
    onTap: onTap,
    child: Container(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.05,
        vertical: screenHeight * 0.02,
      ),
      decoration: BoxDecoration(
        color: isLogout ? null : Color(0xff313133),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(screenWidth * 0.02),
            child: imageName.trim().isNotEmpty
                ? Image.asset(
                    imageName,
                    scale: 4,
                    errorBuilder: (context, error, stackTrace) {
                      return Container();
                    },
                  )
                : Icon(
                    isLogout ? Icons.logout : Icons.circle,
                    color: Colors.white,
                    size: screenWidth * 0.06,
                  ),
          ),
          SizedBox(width: screenWidth * 0.04),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: Colors.white,
                fontSize: screenWidth * 0.045,
                fontWeight: FontWeight.w500,
              ),
              textScaleFactor: 1.0,
            ),
          ),
          GradientColorize(
            child: Icon(
              trailing ?? Icons.arrow_forward_ios,
              color: Colors.white,
              size: screenWidth * 0.05,
            ),
          ),
        ],
      ),
    ),
  );
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

bool loading = false;

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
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
                        _showDeleteAccountDialog(context);
                      },
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                    ),
                    SizedBox(height: screenHeight * 0.005),
                  ],
                ),
              ),
            )
          ],
        ));
  }

  Future<void> _showDeleteAccountDialog(BuildContext context) async {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;

    showDialog(
      context: context,
      builder: (BuildContext context) => AlertDialog(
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
            onPressed: () => Navigator.pop(context),
            child: Text("CANCEL", style: TextStyle(color: Colors.grey[400])),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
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
        AppMessenger.showSnackBar(context, 
          const HOTSnackbarWidget(displayText: 'Phone number not found')
              .errorSnackbar(),
        );
      }
      return;
    }

    // 1. Generate OTP
    setState(() => loading = true);
    try {
      final response = await OtpServices.generateOtp(phoneNumber);
      final data = jsonDecode(response.body);
      setState(() => loading = false);

      if (data['success'] == 1) {
        // 2. Show OTP Input Dialog
        if (mounted) {
          _showOtpVerifyDialog(phoneNumber);
        }
      } else {
        if (mounted) {
          AppMessenger.showSnackBar(context, 
            HOTSnackbarWidget(displayText: 'Failed to send OTP')
                .errorSnackbar(),
          );
        }
      }
    } catch (e) {
      setState(() => loading = false);
      if (mounted) {
        AppMessenger.showSnackBar(context, 
          const HOTSnackbarWidget(
                  displayText: 'Something went wrong, please try again')
              .errorSnackbar(),
        );
      }
    }
  }

  void _showOtpVerifyDialog(String phoneNumber) {
    String receivedOtp = '';
    bool otpError = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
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
                    enabled: true,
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
                  onPressed: () => Navigator.pop(context),
                  child:
                      Text("CANCEL", style: TextStyle(color: Colors.grey[400])),
                ),
                TextButton(
                  onPressed: () async {
                    if (receivedOtp.length < 5) {
                      setDialogState(() => otpError = true);
                      return;
                    }

                    // 3. Verify OTP and Delete
                    final verifyResp =
                        await OtpServices.verfiyOtp(phoneNumber, receivedOtp);
                    final verifyData = jsonDecode(verifyResp.body);

                    if (verifyData['success'] == 1) {
                      final customerId = HiveStorageService.getUserId() ?? 0;
                      final deleteResp =
                          await UserServices.deleteCustomer(customerId);
                      final deleteData = jsonDecode(deleteResp.body);

                      if (deleteData['success'] == 1) {
                        await UserServices.logout();
                        if (context.mounted) {
                          Navigator.pushNamedAndRemoveUntil(
                              context, '/welcomescreen', (route) => false);
                          AppMessenger.showSnackBar(context, 
                            const HOTSnackbarWidget(
                                    displayText: 'Account deleted successfully')
                                .successSnackbar(),
                          );
                        }
                      } else {
                        if (context.mounted) {
                          AppMessenger.showSnackBar(context, 
                            HOTSnackbarWidget(
                                    displayText: deleteData['message'] ??
                                        'Something went wrong, please try again')
                                .errorSnackbar(),
                          );
                        }
                      }
                    } else {
                      setDialogState(() => otpError = true);
                      if (context.mounted) {
                        AppMessenger.showSnackBar(context, 
                          HOTSnackbarWidget(
                                  displayText:
                                      verifyData['message'] ?? 'Invalid OTP')
                              .errorSnackbar(),
                        );
                      }
                    }
                  },
                  child: const Text("VERIFY & DELETE",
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

  @override
  void initState() {
    super.initState();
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
      setState(() => loading = false);
      return;
    }
    try {
      final productId = HiveStorageService.getProductId();
      if (productId == null) {
        debugPrint('No product ID found, skipping data fetch');
        return;
      }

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
          setState(() {
            allowPrManageEvents = productData['pr_manage_events'] == true;
            loading = false;
          });
        }
      } else {
        setState(() => loading = false);
      }
    } catch (e) {
      debugPrint('Error fetching product data: $e');
      setState(() => loading = false);
    }
  }

  Future<void> updateProfile() async {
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

    final response = await http.post(
      uri,
      body: jsonEncode(requestBody),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
    );

    final parsed = jsonDecode(response.body);

    if (parsed['success'] == 1 && parsed['status_code'] == 200) {
      debugPrint('PR manage events updated successfully');
    }
  }

  Future<void> _fetchPrUsers() async {
    setState(() => _isLoading = true);

    try {
      _currentProductId = HiveStorageService.getProductId();

      final response = await UserServices.getAllPrUsers();
      final data = jsonDecode(response.body);

      if (data['success'] == 1 && data['result']?['data'] != null) {
        _prUsers = List<Map<String, dynamic>>.from(data['result']['data']);
      } else {
        _prUsers = [];
      }
    } catch (e) {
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

  List<Map<String, dynamic>> get myPrUsers =>
      _prUsers.where(_isTalentInPrMyTalents).toList();

  List<Map<String, dynamic>> get allPrUsers =>
      _prUsers.where((u) => !_isTalentInPrMyTalents(u)).toList();
  Future<void> _togglePrTalent(int prUserId, int index) async {
    if (_currentProductId == null) return;

    _currentProductId = HiveStorageService.getProductId();
    final currentUserId = HiveStorageService.getUserId();

    try {
      final prUser = _prUsers[index];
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

      final response = await UserServices.updateUserDetails(
        payload: {"my_talents": currentMyTalents},
        userId: prUserId,
      );

      final data = jsonDecode(response.body);

      if (data['success'] == 1) {
        setState(() {
          _prUsers[index]['my_talents'] = currentMyTalents;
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
      }
    } catch (e) {
      debugPrint('Toggle error: $e');
    }
  }

  Widget _buildPrTile({
    required Map<String, dynamic> prUser,
    required int index,
    required bool isChecked,
    required double screenWidth,
    required double screenHeight,
  }) {
    final name = prUser['name']?.toString() ?? 'Unknown';
    final profileImage = prUser['profile_image']?.toString();

    return Container(
      margin: EdgeInsets.only(bottom: screenHeight * 0.015),
      padding: EdgeInsets.all(screenWidth * 0.03),
      decoration: BoxDecoration(
        color: const Color(0xFF484848),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          ProfileImageWidget(
            imageUrl: profileImage,
            assetPath: profileImage == null || profileImage.isEmpty
                ? 'assets/images/profile.png'
                : null,
            size: screenWidth * 0.12,
            borderColor: AppColors.rainbowAccent,
            borderWidth: 2,
          ),
          SizedBox(width: screenWidth * 0.03),
          Expanded(
            child: Text(
              name,
              style: TextStyle(
                color: Colors.white,
                fontSize: screenWidth * 0.045,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          GestureDetector(
            onTap: () {
              final id = prUser['id'];
              if (id != null) {
                _togglePrTalent(
                  id is int ? id : int.parse(id.toString()),
                  index,
                );
              }
            },
            child: isChecked
                ? Icon(Icons.remove_circle_outline,
                    color: isChecked ? Colors.red : Colors.green,
                    size: screenWidth * 0.07)
                : Icon(Icons.add_circle_outline,
                    color: isChecked ? Colors.red : Colors.green,
                    size: screenWidth * 0.07),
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
          SafeArea(
            child: Padding(
              padding: EdgeInsets.all(screenWidth * 0.04),
              child: _isLoading
                  ? const Center(
                      child: GradientCircularProgressIndicator(),
                    )
                  : ListView(
                      children: [
                        InkWell(
                          onTap: () {
                            setState(() {
                              allowPrManageEvents = !allowPrManageEvents;
                            });
                            updateProfile();
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              vertical: screenHeight * 0.02,
                              horizontal: screenWidth * 0.04,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Allow PR to Manage Event Requests',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: screenWidth * 0.043,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      SizedBox(height: screenHeight * 0.006),
                                      Text(
                                        'PR can accept or deny events when the talent is busy.',
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.7),
                                          fontSize: screenWidth * 0.034,
                                          fontWeight: FontWeight.w400,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: allowPrManageEvents,
                                  onChanged: loading
                                      ? null
                                      : (value) {
                                          setState(() {
                                            allowPrManageEvents = value;
                                          });
                                          updateProfile();
                                        },
                                  activeColor: AppColors.notice,
                                  inactiveThumbColor: Colors.grey.shade400,
                                  inactiveTrackColor: Colors.grey.shade600,
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.015),
                        Text(
                          'My PR’s',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.06,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.015),
                        myPrUsers.isEmpty
                            ? Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 26.0),
                                child: Text(
                                  'Select PR to Assign.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: screenWidth * 0.04,
                                  ),
                                ),
                              )
                            : Column(
                                children: myPrUsers.map((pr) {
                                  final index = _prUsers.indexOf(pr);
                                  return _buildPrTile(
                                    prUser: pr,
                                    index: index,
                                    isChecked: true,
                                    screenWidth: screenWidth,
                                    screenHeight: screenHeight,
                                  );
                                }).toList(),
                              ),
                        SizedBox(height: screenHeight * 0.03),
                        if (allPrUsers.isNotEmpty) ...[
                          Text(
                            'All PR’s',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.06,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: screenHeight * 0.015),
                          Column(
                            children: allPrUsers.map((pr) {
                              final index = _prUsers.indexOf(pr);
                              return _buildPrTile(
                                prUser: pr,
                                index: index,
                                isChecked: false,
                                screenWidth: screenWidth,
                                screenHeight: screenHeight,
                              );
                            }).toList(),
                          ),
                        ]
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
