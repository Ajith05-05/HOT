import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pinput/pinput.dart';

class PinPut extends StatefulWidget {
  const PinPut({super.key,required this.sendOtp,required this.otpStatus});

  final void Function(String otp) sendOtp;
   final bool otpStatus;
  

  @override
  State<PinPut> createState() => _PinPutState();
}

class _PinPutState extends State<PinPut> {
  final _otpController = TextEditingController();
  @override
  Widget build(BuildContext context) {

final defaultPinTheme =  PinTheme(
  width: 50,
  height: 50,
  textStyle: const TextStyle(fontSize: 20, color: Color.fromRGBO(30, 60, 87, 1), fontWeight: FontWeight.w600),
  decoration: BoxDecoration(
    border: Border.all(color: const Color.fromARGB(255, 240, 236, 240)),
    borderRadius: BorderRadius.circular(20),
  ),
);

final focusedPinTheme = defaultPinTheme.copyDecorationWith(
  border: Border.all(color: const Color.fromARGB(255, 197, 199, 201)),
  borderRadius: BorderRadius.circular(8),
);

final submittedPinTheme = defaultPinTheme.copyWith(
  decoration: defaultPinTheme.decoration!.copyWith(
    color: const Color.fromARGB(255, 238, 236, 235),
  ),
);


    return  Pinput(
                length: 5,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                defaultPinTheme: defaultPinTheme,
                focusedPinTheme: focusedPinTheme,
                submittedPinTheme: submittedPinTheme,
                showCursor: true,
                controller: _otpController,
                closeKeyboardWhenCompleted: true,
                onChanged: (value) {
                  widget.sendOtp(value);
                },
                errorText: widget.otpStatus ? null : 'Incorrect OTP',
                errorPinTheme: !widget.otpStatus ? defaultPinTheme.copyWith(
                decoration: defaultPinTheme.decoration!.copyWith(
                color: const Color.fromARGB(255, 143, 155, 165),
                 )
                ) :defaultPinTheme.copyWith(
                decoration: defaultPinTheme.decoration!.copyWith(
                color: const Color.fromARGB(255, 227, 230, 233),
                 )
                ),
                 forceErrorState: !widget.otpStatus ? true :false,
                hapticFeedbackType: HapticFeedbackType.lightImpact,
                slideTransitionBeginOffset:const Offset(25, 45),
                androidSmsAutofillMethod: AndroidSmsAutofillMethod.smsUserConsentApi,       
            );
  }
}