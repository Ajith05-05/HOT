import 'package:flutter/material.dart';
import 'dart:async';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/home/home_screen.dart';

class EventRequestSuccessScreen extends StatefulWidget {
  const EventRequestSuccessScreen({super.key});

  @override
  State<EventRequestSuccessScreen> createState() =>
      _EventRequestSuccessScreenState();
}

class _EventRequestSuccessScreenState extends State<EventRequestSuccessScreen> {
  @override
  void initState() {
    super.initState();
    // Auto-navigate after 5 seconds
    Timer(const Duration(seconds: 5), () {
      if (mounted) {
        // Navigate to My Events page (home screen with tab index 3)
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => const HomeScreen(initialTabIndex: 2),
          ),
          (route) => false,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Stack(
        children: [
          // Ellipse 14
          Positioned(
            top: -screenHeight * 0.222,
            left: -screenWidth * 0.421,
            child: Container(
              width: screenWidth * 1.248,
              height: screenHeight * 0.576,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.4193, 1.0],
                  colors: [
                    const Color(0xFFD9D9D9).withOpacity(0.18),
                    const Color(0xFFD9D9D9).withOpacity(0.18),
                    const Color(0xFFD9D9D9),
                  ],
                ),
              ),
            ),
          ),

          // Ellipse 13
          Positioned(
            top: screenHeight * 0.712,
            left: screenWidth * 0.397,
            child: Container(
              width: screenWidth * 1.072,
              height: screenHeight * 0.495,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFD9D9D9).withOpacity(0.08),
              ),
            ),
          ),

          // Main Content
          SafeArea(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Success Icon
                  Container(
                    width: screenWidth * 0.25,
                    height: screenWidth * 0.25,
                    decoration: const BoxDecoration(
                      gradient: AppColors.rainbowGradient,
                      
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check,
                      color: Colors.white,
                      size: screenWidth * 0.15,
                    ),
                  ),

                  SizedBox(height: screenHeight * 0.04),

                  // Success Message
                  Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: screenWidth * 0.1),
                    child: Text(
                      'Your request has been sent\nsuccessfully to the talent.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.05,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ),

                  SizedBox(height: screenHeight * 0.15),

                  // Home Link
                  // GestureDetector(
                  //   onTap: () {
                  //     Navigator.pushAndRemoveUntil(
                  //       context,
                  //       MaterialPageRoute(
                  //         builder: (context) =>
                  //             const HomeScreen(initialTabIndex: 2),
                  //       ),
                  //       (route) => false,
                  //     );
                  //   },
                  //   child: Text(
                  //     'Home',
                  //     style: TextStyle(
                  //       color: Colors.white,
                  //       fontSize: screenWidth * 0.045,
                  //       decoration: TextDecoration.underline,
                  //       decorationColor: Colors.white,
                  //     ),
                  //     textScaler: const TextScaler.linear(1.0),
                  //   ),
                  // ),
              
              
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
