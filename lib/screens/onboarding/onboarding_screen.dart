import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart' show AppColors;
import 'package:house_of_talent/screens/shared_preferences.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<OnboardingPage> _pages = [
    OnboardingPage(
      image: 'assets/images/reg1.png',
      title: 'Meet Your\nFavorite Stars!',
      description:
          'Explore, connect, and engage with the celebrities you love — all through trusted PRs.',
    ),
    OnboardingPage(
      image: 'assets/images/reg2.png',
      title: 'Be the Bridge\nBetween\nCelebrities & Fans',
      description:
          'Manage celebrity profiles, handle fan requests, and make every connection seamless',
    ),
    OnboardingPage(
      image: 'assets/images/reg3.png',
      title: 'Showcase Your\nTalent & Connect\nWith Fans!',
      description:
          'Let your PR handle fan interactions while you shine and grow your fanbase.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onNextPressed() async {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      // Mark onboarding as seen
      await SharedPreferencesHelper.instance.prefs
          .setBool('has_seen_onboarding', true);
      // Navigate to login screen
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/login');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenHeight = size.height;
    final screenWidth = size.width;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Stack(
            children: [
              // Main content with PageView
              Column(
                children: [
                  // Progress indicator
                  Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.1,
                        vertical: screenHeight * 0.01),
                    child: Row(
                      children: List.generate(
                        _pages.length,
                        (index) => Expanded(
                          child: Container(
                            height: 4,
                            margin: EdgeInsets.symmetric(
                                horizontal: screenWidth * 0.01),
                            decoration: BoxDecoration(
                              color: index <= _currentPage
                                  ? AppColors.rainbowAccent
                                  : Colors.white.withOpacity(0.3),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: screenHeight * 0.03),

                  // PageView
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: (int page) {
                        setState(() {
                          _currentPage = page;
                        });
                      },
                      itemCount: _pages.length,
                      itemBuilder: (context, index) {
                        return _buildPage(
                            _pages[index], screenWidth, screenHeight);
                      },
                    ),
                  ),
                ],
              ),

              // Next button positioned at the bottom
              Positioned(
                bottom: screenHeight * 0.05,
                left: screenWidth * 0.1,
                right: screenWidth * 0.1,
                child: SizedBox(
                  width: double.infinity,
                  height: screenHeight * 0.07,
                  child: GradientButton(
                    onPressed: _onNextPressed,
                    borderRadius: 50,
                    child: Text(
                      'Next',
                      style: TextStyle(
                        color: Color(0xFF131313),
                        fontSize: screenWidth * 0.05,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaleFactor: 1.0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPage(
      OnboardingPage page, double screenWidth, double screenHeight) {
    final isTablet = screenWidth > 600;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Text(
            page.title,
            style: TextStyle(
              color: Colors.white,
              fontSize: isTablet ? screenWidth * 0.07 : screenWidth * 0.095,
              fontWeight: FontWeight.bold,
              height: 1.2,
            ),
            textScaleFactor: 1.0,
          ),
          SizedBox(height: screenHeight * 0.02),

          // Description
          Text(
            page.description,
            style: TextStyle(
              color: Colors.white.withOpacity(0.9),
              fontSize: isTablet ? screenWidth * 0.03 : screenWidth * 0.045,
              height: 1.5,
            ),
            textScaleFactor: 1.0,
          ),

          SizedBox(height: screenHeight * 0.03),

          // Image - takes remaining space and extends to bottom
          Expanded(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Image.asset(
                page.image,
                fit: BoxFit.cover,
                width: double.infinity,
                alignment: Alignment.bottomCenter,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class OnboardingPage {
  final String image;
  final String title;
  final String description;

  OnboardingPage({
    required this.image,
    required this.title,
    required this.description,
  });
}
