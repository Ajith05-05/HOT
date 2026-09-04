import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/login_and_registration/register_organization_screen.dart';
import 'package:house_of_talent/screens/login_and_registration/register_user_screen.dart';
import 'package:house_of_talent/screens/login_and_registration/register_talent_screen.dart';
import 'package:house_of_talent/screens/login_and_registration/register_pr_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';

final selectedIndexProvider = StateProvider<int>((ref) => -1);

class AccountTypeSelectionScreen extends ConsumerStatefulWidget {
  const AccountTypeSelectionScreen({super.key});
  @override
  ConsumerState<AccountTypeSelectionScreen> createState() =>
      _AccountTypeSelectionScreen();
}

class _AccountTypeSelectionScreen
    extends ConsumerState<AccountTypeSelectionScreen> {
  void _toggleSelection(int index) {
    final notifier = ref.read(selectedIndexProvider.notifier);
    final currentIndex = notifier.state;
    notifier.state = currentIndex == index ? -1 : index;
  }

  void _onContinueTap(BuildContext context) {
    final selectedIndex = ref.read(selectedIndexProvider.notifier).state;

    if (selectedIndex == 0) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const RegisterUserScreen(),
        ),
      );
      return;
    }

    if (selectedIndex == 1) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const RegisterTalentScreen(),
        ),
      );
      return;
    }

    if (selectedIndex == 2) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const RegisterPRScreen(),
        ),
      );
      return;
    }

    if (selectedIndex == 3) {
      final draftRaw =
          HiveStorageService.box.get(registerOrgDraftPayloadKey) as String?;
      final hasDraft = draftRaw != null && draftRaw.isNotEmpty;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => RegisterOrganizationScreen(
            loadFromDraft: hasDraft,
          ),
        ),
      );
      return;
    }
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(selectedIndexProvider.notifier).state = -1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenHeight = size.height;
    final screenWidth = size.width;
    final padding = MediaQuery.paddingOf(context);
    final toolbarHeight = kToolbarHeight + padding.top * 0.3;
    final contentTopInset = padding.top + toolbarHeight;
    final selectedIndex = ref.watch(selectedIndexProvider);
    final isTablet = screenWidth > 600;
    return Scaffold(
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
          leftInset: 16,
          onTap: () => Navigator.pop(context),
        ),
        title: Text(
          'Welcome to HOT!',
          style: TextStyle(
            color: Colors.white,
            fontSize: isTablet ? screenWidth * 0.04 : screenWidth * 0.06,
            fontWeight: FontWeight.bold,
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
          SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                screenWidth * 0.04,
                contentTopInset,
                screenWidth * 0.04,
                padding.bottom + screenHeight * 0.02,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Text(
                  //   'Welcome to HOT!',
                  //   style: TextStyle(
                  //     color: Colors.white,
                  //     fontSize: screenWidth * 0.06,
                  //     fontWeight: FontWeight.bold,
                  //   ),
                  //   textScaleFactor: 1.0,
                  // ),
                  // SizedBox(height: screenHeight * 0.01),
                  Text(
                    'Select your role and we’ll shape HOT around your needs.',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize:
                          isTablet ? screenWidth * 0.02 : screenWidth * 0.03,
                    ),
                    textScaleFactor: 1.0,
                  ),
                  SizedBox(height: screenHeight * 0.02),
                  SelectUserTypeTab(
                    type: 'User',
                    logoPath: 'assets/images/userlogo.png',
                    description:
                        'Connect with celebrity and get exclusive content',
                    onTap: () {
                      _toggleSelection(0);
                    },
                    isSelected: selectedIndex == 0,
                    imagePath: 'assets/images/userimage.jpg',
                    ratioChange: false,
                  ),
                  SizedBox(height: 10),
                  SelectUserTypeTab(
                    logoPath: 'assets/images/talentlogo.png',
                    type: 'Celebrity',
                    description: 'Showcase and get booked',
                    onTap: () {
                      _toggleSelection(1);
                    },
                    isSelected: selectedIndex == 1,
                    imagePath: 'assets/images/talentimage.jpg',
                    ratioChange: false,
                  ),
                  SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SelectUserTypeTab(
                          logoPath: 'assets/images/prmanagerlogo.png',
                          type: 'Talent Manger',
                          description: 'Manage talent & bookings',
                          onTap: () {
                            _toggleSelection(2);
                          },
                          isSelected: selectedIndex == 2,
                          imagePath: 'assets/images/primage.jpg',
                          ratioChange: true,
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: SelectUserTypeTab(
                          logoPath: 'assets/images/productionlogo.png',
                          type: 'Production House',
                          description:
                              'Handle production,\ncasting, and execution',
                          onTap: () {
                            _toggleSelection(3);
                          },
                          isSelected: selectedIndex == 3,
                          imagePath: 'assets/images/productionimage.jpg',
                          ratioChange: true,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: screenHeight * 0.06),
                  // Center(
                  //   child: Row(
                  //     mainAxisAlignment: MainAxisAlignment.center,
                  //     children: [
                  //       Text('Already have an account . ',
                  //           style: TextStyle(
                  //             color: Colors.grey,
                  //             fontSize: screenWidth * 0.04,
                  //           ),
                  //           textScaleFactor: 1.0),
                  //       GestureDetector(
                  //         onTap: () {
                  //           Navigator.pop(context);
                  //         },
                  //         child: GradientColorize(
                  //           child: Text(
                  //             'Log in',
                  //             style: TextStyle(
                  //               color: Colors.white,
                  //               fontSize: screenWidth * 0.04,
                  //               fontWeight: FontWeight.bold,
                  //             ),
                  //             textScaleFactor: 1.0,
                  //           ),
                  //         ),
                  //       ),
                  //     ],
                  //   ),
                  // ),

                  SizedBox(height: screenHeight * 0.03),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButtonAnimator: FloatingActionButtonAnimator.noAnimation,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: selectedIndex == -1 ? null : () => _onContinueTap(context),
          child: Container(
            height: 44,
            width: double.infinity,
            decoration: BoxDecoration(
              color: selectedIndex == -1 ? Color(0xff313133) : AppColors.notice,
              borderRadius: BorderRadius.circular(22),
            ),
            alignment: Alignment.center,
            child: Text(
              'Continue',
              style: TextStyle(
                color: selectedIndex == -1
                    ? Colors.white.withOpacity(.4)
                    : Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SelectUserTypeTab extends StatelessWidget {
  final void Function() onTap;
  final String imagePath;
  final String type;
  final String description;
  final String logoPath;
  final bool ratioChange;
  final bool isSelected;
  const SelectUserTypeTab(
      {super.key,
      required this.onTap,
      required this.ratioChange,
      required this.type,
      required this.logoPath,
      required this.description,
      required this.isSelected,
      required this.imagePath});

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).width > 600;

    final double aspectRatio;
    if (ratioChange) {
      aspectRatio = isTablet ? 4 / 3 : 1;
    } else {
      aspectRatio = isTablet ? 21 / 9 : 16 / 9;
    }

    return InkWell(
      enableFeedback: true,
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: ClipRRect(
        borderRadius: BorderRadiusGeometry.circular(16),
        clipBehavior: Clip.hardEdge,
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: Container(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: isSelected
                        ? AppColors.notice
                        : Colors.white.withOpacity(.15),
                    width: isSelected ? 3 : 2),
                image: DecorationImage(
                    fit: BoxFit.cover, image: AssetImage(imagePath))),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withOpacity(0.6),
                    Colors.black.withOpacity(0.2),
                  ],
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                ),
              ),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isTablet ? 16 : 8,
                    vertical: isTablet ? 8 : 0,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        logoPath,
                        height: isTablet ? 48 : 40,
                      ),
                      SizedBox(height: isTablet ? 6 : 4),
                      Text(
                        type,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: isTablet ? 24 : 16,
                        ),
                      ),
                      SizedBox(height: isTablet ? 6 : 4),
                      Text(
                        description,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w200,
                          fontSize: isTablet ? 18 : 12,
                        ),
                      )
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
