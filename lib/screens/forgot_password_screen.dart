import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/providers/customer_provider.dart';
import 'package:house_of_talent/widgets/pin_put.dart';
import 'package:house_of_talent/services/all_services.dart' as services;

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key,required this.phoneNumber});
  final String phoneNumber;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  
  final _phoneNUmberController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordConfirmController = TextEditingController();
  bool _validate = true;
  bool _isShowWidgets = false;
  String _receivedOtp = '';
  bool _otpStatus = true;
  bool _isLoader = false;
  bool _passwordVisible = true;
  bool _passwordVisibleNew = true;

  bool _timerStopped = false;
  bool _isValidate = true;
  bool _isConfirmValidate = true;
  Timer? countdownTimer;
  Duration myDuration = const Duration(seconds: 5);
  bool _passwordMatchValidate = true;
  late FocusNode myFocusNode;
  bool _disableButton = true;
  dynamic _snackbar;
  late int _customerId;

  @override
  void initState() {
    super.initState();

    myFocusNode = FocusNode();
  }

  @override
  void dispose() {
    // Clean up the focus node when the Form is disposed.
    myFocusNode.dispose();

    super.dispose();
  }

  void _getOtp(String otp) {
    if (otp.length == 5) {
      setState(() {
        _receivedOtp = otp;
        _disableButton = false;
      });
    } else {
      setState(() {
        _disableButton = true;
      });
    }
  }

  void _startTimer() {
    countdownTimer =
        Timer.periodic(const Duration(seconds: 1), (_) => _setCountDown());
  }

  void _stopTimer() {
    setState(() => countdownTimer!.cancel());
  }

  void _resetTimer() {
    _stopTimer();
    setState(() => myDuration = const Duration(seconds: 5));
  }

  void _setCountDown() {
    const reduceSecondsBy = 1;
    setState(() {
      final seconds = myDuration.inSeconds - reduceSecondsBy;
      if (seconds < 0) {
        _resetTimer();

        _timerStopped = true;
      } else {
        myDuration = Duration(seconds: seconds);
      }
    });
  }

  void _verfiyOtp() async {
    setState(() {
      _isLoader = true;
    });
    final result = await services.AllServices()
        .verfiyOtp(_phoneNUmberController.text, _receivedOtp);

    final verifyOtp = jsonDecode(result.body);
    if (verifyOtp["success"] == 1) {
      _otpStatus = true;
      final secondResult = await services.AllServices()
          .resetCustomerPassword(_passwordConfirmController.text, _customerId);
      final updatePassword = jsonDecode(secondResult.body);
      if (updatePassword["success"] == 1) {
        setState(() {
          _isLoader = false;
        });
      }
    } else {
      if (verifyOtp["message"] == "Invalid OTP. Please Try Again") {
        _otpStatus = false;
        setState(() {
          _isLoader = false;
        });
      }
    }
  }

  bool _checkMatchPassword()  {
    if (_passwordController.text == _passwordConfirmController.text) {
      _passwordMatchValidate = true;
      return true;
    } else {
      _passwordMatchValidate = false;
      return false;
    }
  }

  void _submitNewPassword() async {
    if (_passwordController.text == '') {
      setState(() {
        _isValidate = false;
      });
      return;
    } else {
      setState(() {
        _isValidate = true;
      });
    }
    if (_passwordConfirmController.text == '') {
      setState(() {
        _isConfirmValidate = false;
      });
      return;
    } else {
      // ignore: await_only_futures
      final  bool matchPassword = await _checkMatchPassword();
      setState(() {
        _isConfirmValidate = true;
      });
      if(matchPassword){
        _verfiyOtp();
      }else{
        return;
      }
      
    }
  }

  Future<List<Map>> _checkCustomerData() async {
    final List<Map> customerDetails = await ref
        .read(loginProvider.notifier)
        .checkCustomer(_phoneNUmberController.text);

    if (customerDetails.isNotEmpty) {
      return customerDetails;
    } else {
      // ignore: use_build_context_synchronously

      return [];
    }
  }

  String? _validateConfirmPassword() {
    if (_isConfirmValidate) {
      if (_passwordMatchValidate) {
        return null;
      } else {
        return 'Password Not Matching';
      }
    } else {
      return '';
    }
  }

  void _generateOtp() async {
    _isLoader = true;
    final isOtpGenerated =
        await services.AllServices().generateOtp(_phoneNUmberController.text);
    final result = jsonDecode(isOtpGenerated.body);
    if (result["success"] == 1) {
      setState(() {
      _isLoader = false;
        
      });
    }
  }

  List<Widget> _returnWidgets() {
    String strDigits(int n) => n.toString().padLeft(2, '0');

    final minutes = strDigits(myDuration.inMinutes.remainder(60));
    final seconds = strDigits(myDuration.inSeconds.remainder(60));

    if (_isShowWidgets == true) {
      return [
        const SizedBox(
          height: 20,
        ),
        const Center(
            child: Text(
          'Enter the received otp and reset the password',
          textAlign: TextAlign.center,
        )),
        const SizedBox(
          height: 20,
        ),
        Center(child: PinPut(sendOtp: _getOtp, otpStatus: _otpStatus)),
        const SizedBox(
          height: 10,
        ),
        _timerStopped
            ? TextButton(
                onPressed: () {
                  _timerStopped = false;
                  _startTimer();
                  _generateOtp();
                  setState(() {
                    // generateResendOtp();
                  });
                },
                child: Text("RESEND OTP",
                    textAlign: TextAlign.start,
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
              )
            : Text(
                'Resend OTP in $minutes:$seconds',
                textAlign: TextAlign.left,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.amber.shade300,
                    fontSize: 14),
              ),
        const SizedBox(
          height: 10,
        ),
        const SizedBox(
          height: 20,
        ),
        TextFormField(
          controller: _passwordController,
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              color: Theme.of(context).colorScheme.onSecondaryContainer,
              fontSize: 20),
          obscureText: _passwordVisibleNew,
          cursorHeight: 24,
          decoration: InputDecoration(
              errorText: _isValidate ? null : '',
              suffixIcon: IconButton(
                icon: Icon(
                  // Based on passwordVisible state choose the icon
                  !_passwordVisibleNew
                      ? Icons.visibility
                      : Icons.visibility_off,
                  color: Theme.of(context).primaryColorDark,
                ),
                onPressed: () {
                  const AlertDialog();
                  if (_passwordVisibleNew) {
                    _passwordVisibleNew = false;
                  } else {
                    _passwordVisibleNew = true;
                  }
                  setState(() {});
                },
              ),
              label: Text(
                'New Password',
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: Theme.of(context).colorScheme.onSecondaryContainer,
                    fontSize: 15),
              ),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(20))),
        ),
        const SizedBox(
          height: 20,
        ),
        TextFormField(
          controller: _passwordConfirmController,
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              color: Theme.of(context).colorScheme.onSecondaryContainer,
              fontSize: 20),
          obscureText: _passwordVisible,
          cursorHeight: 24,
          decoration: InputDecoration(
              //  errorText: _isValidate ? null :'',

              errorText: _validateConfirmPassword(),
              suffixIcon: IconButton(
                icon: Icon(
                  // Based on passwordVisible state choose the icon
                  !_passwordVisible ? Icons.visibility : Icons.visibility_off,
                  color: Theme.of(context).primaryColorDark,
                ),
                onPressed: () {
                  const AlertDialog();
                  if (_passwordVisible) {
                    _passwordVisible = false;
                  } else {
                    _passwordVisible = true;
                  }
                  setState(() {});
                },
              ),
              label: Text(
                'Confirm  password',
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: Theme.of(context).colorScheme.onSecondaryContainer,
                    fontSize: 15),
              ),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(20))),
        ),
        const SizedBox(
          height: 40,
        ),
        SizedBox(
            height: 50,
            width: double.infinity,
            child: ElevatedButton(
                onPressed: _disableButton ? null : () => _submitNewPassword(),
                child: Text(
                  'Set New Password',
                  style: _disableButton
                      ? Theme.of(context)
                          .textTheme
                          .bodyLarge!
                          .copyWith(color: Colors.grey.shade700, fontSize: 18)
                      : Theme.of(context).textTheme.bodyLarge!.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSecondaryContainer,
                          fontSize: 18),
                )))
      ];
    }
    return [
      const SizedBox(
        height: 20,
      )
    ];
  }

  @override
  Widget build(BuildContext context) {
    // Step 7
print(widget.phoneNumber);
 _phoneNUmberController.text= widget.phoneNumber;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      appBar: AppBar(
        title: Text('Forgot Password',
            style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                color: Theme.of(context).colorScheme.onSecondaryContainer,
                fontSize: 18)),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              const SizedBox(
                height: 25,
              ),
              Text(
                "Phone Number which associated with your account",
                textAlign: TextAlign.start,
                style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                    color: Theme.of(context).colorScheme.secondary,
                    fontSize: 16),
              ),
              const SizedBox(
                height: 10,
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: null,
                      focusNode: myFocusNode,
                      onChanged: (value) {
                        if (value.length == 10) {
                          FocusScope.of(context).unfocus();
                        }
                      },

                      readOnly: _isShowWidgets ? true : false,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      controller: _phoneNUmberController,
                      decoration: InputDecoration(
                          errorText: !_validate
                              ? _phoneNUmberController.text.isEmpty
                                  ? 'Enter the valid phone number'
                                  : _phoneNUmberController.text.length <= 9
                                      ? 'Phone number should be 10 digit'
                                      : null
                              : null,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20))),
                      //maxLength: 10,
                      keyboardType: TextInputType.phone,
                      cursorHeight: 30,
                      style: Theme.of(context).textTheme.bodySmall!.copyWith(
                          color: Theme.of(context).colorScheme.secondary,
                          fontSize: 20),
                    ),
                  ),
                  const SizedBox(
                    width: 5,
                  ),
                  _isShowWidgets
                      ? GestureDetector(
                          onTap: () {
                            _isShowWidgets = false;
                            setState(() {
                              _timerStopped = false;
                              myFocusNode.requestFocus();
                              _resetTimer();
                            });
                          },
                          child: Icon(
                            Icons.edit,
                            color: Theme.of(context).colorScheme.inversePrimary,
                            size: 35,
                          ))
                      : const SizedBox(
                          width: 1,
                        )
                ],
              ),
              ..._returnWidgets(),
              const SizedBox(
                height: 50,
              ),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: _isShowWidgets
                    ? null
                    : ElevatedButton(
                        onPressed: () async {
                          if (_phoneNUmberController.text.isEmpty ||
                              _phoneNUmberController.text.length <= 9) {
                            _validate = false;
                            setState(() {});
                            return;
                          } else {
                            
                            _snackbar = SnackBar(
                              backgroundColor: Colors.amber.shade300,
                              dismissDirection: DismissDirection.horizontal,
                              content: Text(
                                'Account is not available,Register Now',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall!
                                    .copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onPrimary,
                                      fontSize: 10,
                                    ),
                              ),
                              action: SnackBarAction(
                                label: 'REGISTER',
                                textColor: Colors.purple,
                                onPressed: () {
                                  // Some code to undo the change.
                                },
                              ),
                            );
                            List<Map> customerAvailable =
                                await _checkCustomerData();
                            if (customerAvailable.isNotEmpty) {
                              _customerId = customerAvailable[0]["id"];

                              _generateOtp();
                              _isShowWidgets = true;
                              _disableButton = true;
                              setState(() {
                                _returnWidgets();
                                _startTimer();
                              });
                            } else {
                              // ignore: use_build_context_synchronously
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(_snackbar);
                            }
                          }
                        },
                        child: _isLoader
                            ? const CircularProgressIndicator()
                            : Text(
                                'CONTINUE',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyLarge!
                                    .copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSecondaryContainer,
                                        fontSize: 18),
                              )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
