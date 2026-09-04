import 'package:flutter/material.dart';
import 'package:flutter_digilocker_aadhar_pan/flutter_digilocker_aadhar_pan.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class VerifyIdentityScreen extends StatefulWidget {
  const VerifyIdentityScreen({super.key});

  @override
  State<VerifyIdentityScreen> createState() => _VerifyIdentityScreenState();
}

class _VerifyIdentityScreenState extends State<VerifyIdentityScreen> {
  // TODO: Replace these with your real DigiLocker credentials.
  static const _digiLockerConfig = DigiLockerConfig(
    companyName: 'your-company-name',
    secretToken: 'your-secret-token',
    redirectUrl: 'https://your-redirect-url.com',
    documents: 'aadhaar,pan',
  );

  bool _showDigiLocker = false;

  void _startVerification() {
    setState(() => _showDigiLocker = true);
  }

  void _handleSuccess(DigiLockerResponse response) {
    setState(() => _showDigiLocker = false);
    print('DigiLocker Success: ${response.toJson()}');
    print('Name: ${response.data?.name}');
    print('Aadhar: ${response.data?.aadharNo}');
    print('PAN: ${response.data?.panNumber}');
    if (!mounted) return;
    AppMessenger.showSnackBar(context, 
      SnackBar(
        content: Text(
          'Identity verified${response.data?.name != null ? ' for ${response.data!.name}' : ''}.',
        ),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _handleError(String error) {
    setState(() => _showDigiLocker = false);
    print('DigiLocker Error: $error');
    if (!mounted) return;
    AppMessenger.showSnackBar(context, 
      SnackBar(
        content: Text('Verification failed: $error'),
        backgroundColor: Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
            child: SafeArea(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.all(screenWidth * 0.04),
                child: Row(
                  children: [
                    GestureDetector(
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
                    SizedBox(width: screenWidth * 0.04),
                    Text(
                      'Verify your identity',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.06,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.06),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: screenHeight * 0.02),
                      Text(
                        'Why we ask for this',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.05,
                          fontWeight: FontWeight.w600,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      SizedBox(height: screenHeight * 0.01),
                      Text(
                        'To keep bookings safe, we verify that your face matches '
                        'your Aadhaar details before enabling certain features.',
                        style: TextStyle(
                          color: Colors.grey[300],
                          fontSize: screenWidth * 0.038,
                          height: 1.4,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      SizedBox(height: screenHeight * 0.03),
                      Text(
                        'Before you start',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.045,
                          fontWeight: FontWeight.w600,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      SizedBox(height: screenHeight * 0.015),
                      _buildBullet(
                        screenWidth,
                        'Sit in a bright place with your face clearly visible.',
                      ),
                      _buildBullet(
                        screenWidth,
                        'Remove caps, sunglasses and heavy face filters or makeup.',
                      ),
                      _buildBullet(
                        screenWidth,
                        'Hold the phone at eye level, arm-length away.',
                      ),
                      _buildBullet(
                        screenWidth,
                        'Have your Aadhaar-linked phone number nearby for any OTP.',
                      ),
                      SizedBox(height: screenHeight * 0.04),
                      // Center(
                      //   child: Container(
                      //     width: screenWidth * 0.6,
                      //     height: screenWidth * 0.6,
                      //     decoration: BoxDecoration(
                      //       shape: BoxShape.circle,
                      //       border: Border.all(
                      //         color: Colors.white.withOpacity(0.2),
                      //         width: 4,
                      //       ),
                      //       color: Colors.black.withOpacity(0.3),
                      //     ),
                      //     child: Icon(
                      //       Icons.face_retouching_natural_outlined,
                      //       color: Colors.white.withOpacity(0.9),
                      //       size: screenWidth * 0.25,
                      //     ),
                      //   ),
                      // ),
                      // SizedBox(height: screenHeight * 0.05),
                      SizedBox(
                        width: double.infinity,
                        height: screenHeight * 0.065,
                        child: GradientButton(
                          onPressed: _startVerification,
                          borderRadius: 22,
                          child: Text(
                            'Aadhaar eKYC Face Verify',
                            style: TextStyle(
                              color: Color(0xFF131313),
                              fontSize: screenWidth * 0.045,
                              fontWeight: FontWeight.bold,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ),
                      ),
                      SizedBox(height: screenHeight * 0.03),
                    ],
                  ),
                ),
              ),
                ],
              ),
            ),
          ),
          if (_showDigiLocker)
            DigiLockerWidget(
              config: _digiLockerConfig,
              onSuccess: _handleSuccess,
              onError: _handleError,
              onClose: () => setState(() => _showDigiLocker = false),
            ),
        ],
      ),
    );
  }

  Widget _buildBullet(double screenWidth, String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: screenWidth * 0.02),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: EdgeInsets.only(top: screenWidth * 0.015),
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              gradient: AppColors.rainbowGradient,
              
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: screenWidth * 0.03),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.grey[300],
                fontSize: screenWidth * 0.037,
                height: 1.4,
              ),
              textScaler: const TextScaler.linear(1.0),
            ),
          ),
        ],
      ),
    );
  }
}
