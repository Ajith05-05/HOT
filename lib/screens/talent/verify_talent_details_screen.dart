import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/profile/complete_profile_personal_info_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';

class VerifyTalentDetailsScreen extends StatelessWidget {
  const VerifyTalentDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Immediately navigate to complete profile screen
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const CompleteProfilePersonalInfoScreen(),
        ),
      );
    });

    // Return empty scaffold as placeholder
    return const Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Center(
        child: GradientCircularProgressIndicator(),
      ),
    );
  }
}

