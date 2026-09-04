import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:pinput/pinput.dart';
import 'package:smart_auth/smart_auth.dart';

class PinPut extends StatefulWidget {
  const PinPut(
      {super.key,
      required this.enabled,
      required this.sendOtp,
      required this.otpStatus});

  final void Function(String otp) sendOtp;
  final bool otpStatus;
  final bool enabled;

  @override
  State<PinPut> createState() => _PinPutState();
}

class _PinPutState extends State<PinPut> {
  final _otpController = TextEditingController();
  final SmartAuth _smartAuth = SmartAuth.instance;

  @override
  void initState() {
    super.initState();
    _listenForSms();
  }

  Future<void> _listenForSms() async {
    // Auto SMS consent is best-effort; timeout/failure should never block OTP UI.
    if (!widget.enabled || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    try {
      // Optional: get and print app signature
      final signatureResult = await _smartAuth.getAppSignature();
      debugPrint("App Signature: ${signatureResult.data}");

      // Start User Consent API listener
      final result = await _smartAuth.getSmsWithUserConsentApi();

      if (result.hasData) {
        final code = result.requireData.code;

        if (code != null && code.isNotEmpty) {
          _otpController.text = code;
          widget.sendOtp(code); // Notify parent with the auto-filled OTP
        } else {
          debugPrint("OTP code not found in SMS.");
        }
      } else if (result.isCanceled) {
        debugPrint("User canceled SMS consent.");
      } else {
        final error = (result.error ?? '').toString();
        if (error.toLowerCase().contains('timeout')) {
          debugPrint("User Consent API timed out, waiting manual OTP.");
        } else {
          debugPrint("User Consent API failed, waiting manual OTP.");
        }
      }
    } catch (e) {
      debugPrint('Error retrieving SMS: $e');
    }
  }

  @override
  void dispose() {
    _smartAuth.removeUserConsentApiListener();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final defaultPinTheme = PinTheme(
      width: 50,
      height: 50,
      textStyle: const TextStyle(
        fontSize: 20,
        color: Color.fromRGBO(30, 60, 87, 1),
        fontWeight: FontWeight.w600,
      ),
      decoration: BoxDecoration(
        border: Border.all(color: Color.fromARGB(255, 240, 236, 240)),
        borderRadius: BorderRadius.circular(20),
      ),
    );

    final focusedPinTheme = defaultPinTheme.copyDecorationWith(
      border: Border.all(color: Color.fromARGB(255, 197, 199, 201)),
      borderRadius: BorderRadius.circular(8),
    );

    final submittedPinTheme = defaultPinTheme.copyWith(
      decoration: defaultPinTheme.decoration!.copyWith(
        color: Color.fromARGB(255, 238, 236, 235),
      ),
    );

    return Pinput(
      enabled: widget.enabled,
      length: 5,
      controller: _otpController,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      defaultPinTheme: defaultPinTheme,
      focusedPinTheme: focusedPinTheme,
      submittedPinTheme: submittedPinTheme,
      showCursor: true,
      closeKeyboardWhenCompleted: true,
      onChanged: widget.sendOtp,
      errorText: widget.otpStatus ? null : 'Incorrect OTP',
      errorPinTheme: !widget.otpStatus
          ? defaultPinTheme.copyWith(
              decoration: defaultPinTheme.decoration!.copyWith(
                color: const Color.fromARGB(255, 143, 155, 165),
              ),
            )
          : defaultPinTheme.copyWith(
              decoration: defaultPinTheme.decoration!.copyWith(
                color: const Color.fromARGB(255, 227, 230, 233),
              ),
            ),
      forceErrorState: !widget.otpStatus,
      hapticFeedbackType: HapticFeedbackType.lightImpact,
      slideTransitionBeginOffset: const Offset(25, 45),
    );
  }
}
