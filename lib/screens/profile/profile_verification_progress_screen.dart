import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';

class ProfileVerificationProgressScreen extends StatelessWidget {
  const ProfileVerificationProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header with back button
              // Padding(
              //   padding: EdgeInsets.symmetric(
              //     horizontal: screenWidth * 0.04,
              //     vertical: screenHeight * 0.02,
              //   ),
              //   child: Row(
              //     children: [
              //       GestureDetector(
              //         onTap: () => Navigator.pop(context),
              //         child: Container(
              //           padding: EdgeInsets.all(screenWidth * 0.02),
              //           decoration: const BoxDecoration(
              //             gradient: AppColors.rainbowGradient,
              //             shape: BoxShape.circle,
              //           ),
              //           child: Icon(
              //             Icons.arrow_back_ios_new,
              //             color: Colors.white,
              //             size: screenWidth * 0.05,
              //           ),
              //         ),
              //       ),
              //     ],
              //   ),
              // ),

              // Content
              Expanded(
                child: Center(
                  child: Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: screenWidth * 0.08),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Bell Icon
                        Image.asset(
                          'assets/images/notification_bell.png',
                          fit: BoxFit.contain,
                          scale: 2,
                        ),

                        // SizedBox(height: screenHeight * 0.05),

                        // Title
                        Text(
                          'Verification in Progress',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.07,
                            fontWeight: FontWeight.bold,
                          ),
                          textScaleFactor: 1.0,
                          textAlign: TextAlign.center,
                        ),

                        SizedBox(height: screenHeight * 0.03),

                        // Description
                        Text(
                          'Your profile has been submitted for verification. The admin will inform you once your account is approved.',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: screenWidth * 0.04,
                            height: 1.5,
                          ),
                          textScaleFactor: 1.0,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Back to Home Button
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.08,
                  vertical: screenHeight * 0.03,
                ),
                child: GestureDetector(
                  onTap: () {
                    // Navigate back to home (remove all routes until first)
                    Navigator.popUntil(context, (route) => route.isFirst);
                  },
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      vertical: screenHeight * 0.015,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: Colors.white,
                          width: 2,
                        ),
                      ),
                    ),
                    child: Text(
                      'Back to Home',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.045,
                        fontWeight: FontWeight.w600,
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
}
