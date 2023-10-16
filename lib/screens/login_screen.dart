import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/providers/customer_provider.dart';
import 'package:house_of_talent/screens/otp_password_screen.dart';
import 'package:animated_text_kit/animated_text_kit.dart';
import 'package:house_of_talent/screens/registration_screen.dart';
import 'package:house_of_talent/services/all_services.dart' as services;
//import 'package:shared_preferences/shared_preferences.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() {
    return _LoginScreenState();
  }
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phoneNUmberController = TextEditingController();
  bool _validate = true;
  bool _isLoader = false;
  dynamic _snackbar;
  String _buttonValue = 'otp';

  Future<bool> _getCustomerDetails(String phonenumber) async {
    final List<Map> customerDetails =
        await ref.read(loginProvider.notifier).checkCustomer(phonenumber);

    if (customerDetails.isNotEmpty) {
      return true;
    } else {
      return false;
    }
  }

  void _saveLogin(String value) async {

//final  prefs = await SharedPreferences.getInstance();
 
 
 // final String? phoneNumberValue  =  await prefs.getString('phone_number_device');

    _buttonValue = value;
      _snackbar = SnackBar(
      backgroundColor: Colors.amber.shade300,
      dismissDirection: DismissDirection.horizontal,
      content: Text(
        'Account is not available,Register Now',
        // ignore: use_build_context_synchronously
        style: Theme.of(context).textTheme.bodySmall!.copyWith(
              // ignore: use_build_context_synchronously
              color: Theme.of(context).colorScheme.onPrimary,
              fontSize: 10,
            ),
      ),
      action: SnackBarAction(
        label: 'REGISTER',
        textColor: Colors.purple,
        onPressed: () {
          Navigator.of(context).push(MaterialPageRoute(builder: (ctx) => const RegistrationScreen()));
          // Some code to undo the change.
        },
      ),
    );

    if (_phoneNUmberController.text.isEmpty ||
        _phoneNUmberController.text.length <= 9) {
      setState(() {
        _validate = false;
      });
    } else {
      setState(() {
        _validate = true;
        _isLoader = true;
      });

      final bool isCustomerAvailable =
          await _getCustomerDetails(_phoneNUmberController.text);

      if (isCustomerAvailable) {
        if (value == 'otp') {
          final isOtpGenerated = await services.AllServices().generateOtp(_phoneNUmberController.text);
          final result = jsonDecode(isOtpGenerated.body);
          if (result["success"] == 1) {
            setState(() {
              _isLoader = false;
            });
            // ignore: use_build_context_synchronously
            Navigator.of(context).push(MaterialPageRoute(
                builder: (ctx) => OtpPasswordScreen(
                    screenType: value,
                    phoneNumber: _phoneNUmberController.text)));
           }
        }else{
          setState(() {
              _isLoader = false;
            });
            // ignore: use_build_context_synchronously
            Navigator.of(context).push(MaterialPageRoute(
                builder: (ctx) => OtpPasswordScreen(
                    screenType: value,
                    phoneNumber: _phoneNUmberController.text)));
        }
      } else {
        setState(() {
          _isLoader = false;
        });
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(context).showSnackBar(_snackbar);
        //ScaffoldMessenger.of(context).clearSnackBars();
      }
    }
  }

  @override
  void dispose() {
    _phoneNUmberController.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
  

    return Scaffold(
      appBar: AppBar(
          title: Center(
            child: TextLiquidFill(
              waveDuration: const Duration(milliseconds: 1000),
              text: 'House Of Talent',
              waveColor: Theme.of(context).colorScheme.onPrimaryContainer,
              boxBackgroundColor: Theme.of(context).colorScheme.onPrimary,
              textStyle: const TextStyle(
                fontSize: 32.0,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          toolbarHeight: 100,
          backgroundColor: Theme.of(context).colorScheme.onPrimary),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(
                height: 55,
              ),
              Text(
                'Login Account',
                style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                    fontSize: 24),
              ),
              const SizedBox(
                height: 15,
              ),
              Text(
                "Hello, Welcome back to your account",
                style: Theme.of(context).textTheme.bodySmall!.copyWith(
                    color: Theme.of(context).colorScheme.secondary,
                    fontSize: 12),
              ),
              const SizedBox(
                height: 50,
              ),
              Text(
                "Phone number",
                style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                    color: Theme.of(context).colorScheme.secondary,
                    fontSize: 20),
              ),
              const SizedBox(
                height: 10,
              ),
              TextFormField(
                onChanged: (value) {
                  if (value.length == 10) {
                    FocusScope.of(context).unfocus();
                  }
                },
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
                maxLength: 10,
                keyboardType: TextInputType.phone,
                cursorHeight: 30,
                style: Theme.of(context).textTheme.bodySmall!.copyWith(
                    color: Theme.of(context).colorScheme.secondary,
                    fontSize: 20),
              ),
              const SizedBox(
                height: 30,
              ),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () {
                    _saveLogin('otp');
                  },
                  icon: const Icon(Icons.numbers),
                  label: _buttonValue == 'otp'
                      ? _isLoader
                          ? const CircularProgressIndicator()
                          : Text(
                              "LOGIN",
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyLarge!
                                  .copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .secondary,
                                      fontSize: 16),
                            )
                      : Text(
                          "LOGIN",
                          style: Theme.of(context)
                              .textTheme
                              .bodyLarge!
                              .copyWith(
                                  color:
                                      Theme.of(context).colorScheme.secondary,
                                  fontSize: 16),
                        ),
                ),
              ),
              const SizedBox(
                height: 20,
              ),
              Align(
                alignment: Alignment.center,
                child: GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(MaterialPageRoute(
                builder: (ctx) => OtpPasswordScreen(
                    screenType: 'password',
                    phoneNumber: _phoneNUmberController.text)));
                  },
                  child: Text(
                    "OR",
                    style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                          color: Theme.of(context).colorScheme.secondary,
                          fontSize: 20,
                        ),
                  ),
                ),
              ),
              const SizedBox(
                height: 20,
              ),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () {
                    //_saveLogin('password');
                    Navigator.of(context).push(MaterialPageRoute(builder: (ctx) => const RegistrationScreen()));
                  },
                  icon: const Icon(Icons.password),
                  label: _buttonValue == 'password'
                      ? _isLoader
                          ? const CircularProgressIndicator()
                          : Text(
                              "REGISTER",
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyLarge!
                                  .copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .secondary,
                                      fontSize: 16),
                            )
                      : Text(
                          "REGISTER",
                          style: Theme.of(context)
                              .textTheme
                              .bodyLarge!
                              .copyWith(
                                  color:
                                      Theme.of(context).colorScheme.secondary,
                                  fontSize: 16),
                        ),
                ),
              ),
              const SizedBox(
                height: 55,
              ),
              const Divider(
                thickness: 5,
              ),
              const SizedBox(
                height: 10,
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: RichText(
                  text: TextSpan(children: [
                    TextSpan(
                      text: "Don't have an account? ",
                      style: Theme.of(context).textTheme.bodySmall!.copyWith(
                          color: Theme.of(context).colorScheme.secondary,
                          fontSize: 12),
                    ),
                    TextSpan(
                      text: "Register ",
                      style: Theme.of(context).textTheme.bodySmall!.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 16),
                    ),
                    TextSpan(
                      text: "here",
                      style: Theme.of(context).textTheme.bodySmall!.copyWith(
                          color: Theme.of(context).colorScheme.secondary,
                          fontSize: 12),
                    ),
                  ]),
                ),
              ),
              const SizedBox(
                height: 30,
              ),
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(children: [
                  TextSpan(
                    text: "By Registering, You agree to Hot's ",
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                        color: Theme.of(context).colorScheme.secondary,
                        fontSize: 10),
                  ),
                  TextSpan(
                    text: "Terms of use ",
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 12),
                  ),
                  TextSpan(
                    text: "and",
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                        color: Theme.of(context).colorScheme.secondary,
                        fontSize: 10),
                  ),
                  TextSpan(
                    text: " Privacy Policy",
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 12),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
