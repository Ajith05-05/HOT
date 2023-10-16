import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:house_of_talent/widgets/pin_put.dart';
import 'package:house_of_talent/services/all_services.dart' as services;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/providers/customer_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RegistrationScreen extends ConsumerStatefulWidget {
  const RegistrationScreen({super.key});

  @override
  ConsumerState<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends ConsumerState<RegistrationScreen> {
  
  TextEditingController dateInputController = TextEditingController();
  final TextEditingController _passwordConfirmController =
      TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  final _phoneNUmberController = TextEditingController();
  final _emailIdController = TextEditingController();
  final _nameController = TextEditingController();

  bool _otpStatus = true;
  bool _timerStopped = true;
  Timer? countdownTimer;
  Duration myDuration = const Duration(seconds: 5);
  final _formKey = GlobalKey<FormState>();
  bool _disableGetOtpButton = true;
  bool _disablePinPutField = true;
  bool _disableVerifyAndSubmitButton = true;
  late String _receivedOtp;
  bool _passwordVisibleNew = true;
  bool _passwordVisible = true;
  late Map customerFullData;

  void _generateOtp() async {
    dynamic isOtpGenerated =
        await services.AllServices().generateOtp(_phoneNUmberController.text);
    final result = jsonDecode(isOtpGenerated.body);
    if (result["success"] == 1) {}
  }

  void _verfiyOtp() async {
    final  prefs = await SharedPreferences.getInstance();
    final result = await services.AllServices()
        .verfiyOtp(_phoneNUmberController.text, _receivedOtp);

    final verifyOtp = jsonDecode(result.body);
    if (verifyOtp["success"] == 1) {
      setState(() {
         _otpStatus = true;
        Fluttertoast.showToast(
            msg: "OTP Verified Scussefully",
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.TOP_RIGHT,
            timeInSecForIosWeb: 1,
            backgroundColor: Colors.red,
            textColor: Colors.white,
            fontSize: 16.0);
      });

    //ref.read(loginProvider.notifier).checkCustomer(phonenumber);
    customerFullData = {"create_customer":
                                {
                                  "name":_nameController.text,
                                  "email":_emailIdController.text,
                                  "phone_number":_phoneNUmberController.text,
                                  "password":_passwordConfirmController.text,
                                  "data_of_birth":dateInputController.text,
                                  "customer_type":"customer"}};

    final List<Map> customerData = await ref.read(loginProvider.notifier).createCustomer(customerFullData);
    print(customerData);
                                  await prefs.setString('phone_number_local_storage', customerData[0]['phone_number']);
                                  await prefs.setString('email_local_storage', customerData[0]['email']);
                                  await prefs.setString('name_local_storage', customerData[0]['name']);
                                  await prefs.setString('customer_type_local_storage', customerData[0]['customer_type']);
    } else {
      if (verifyOtp["message"] == "Invalid OTP. Please Try Again") {
        setState(() {
        _otpStatus = false;          
        });
      }
    }
  }

  void _submitDetails() {
    if (_formKey.currentState!.validate()) {
      _verfiyOtp();
    } else {
    }
  }

  String? validateEmail(String? value) {
    const pattern = r"(?:[a-z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[a-z0-9!#$%&'"
        r'*+/=?^_`{|}~-]+)*|"(?:[\x01-\x08\x0b\x0c\x0e-\x1f\x21\x23-\x5b\x5d-'
        r'\x7f]|\\[\x01-\x09\x0b\x0c\x0e-\x7f])*")@(?:(?:[a-z0-9](?:[a-z0-9-]*'
        r'[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]*[a-z0-9])?|\[(?:(?:(2(5[0-5]|[0-4]'
        r'[0-9])|1[0-9][0-9]|[1-9]?[0-9]))\.){3}(?:(2(5[0-5]|[0-4][0-9])|1[0-9]'
        r'[0-9]|[1-9]?[0-9])|[a-z0-9-]*[a-z0-9]:(?:[\x01-\x08\x0b\x0c\x0e-\x1f\'
        r'x21-\x5a\x53-\x7f]|\\[\x01-\x09\x0b\x0c\x0e-\x7f])+)\])';
    final regex = RegExp(pattern);

    return value!.isNotEmpty && !regex.hasMatch(value)
        ? 'Enter a valid email address'
        : null;
  }

  void _sendOtp(String otp) {
    _receivedOtp = otp;
    if (_receivedOtp.length == 5) {
      setState(() {
        _disableVerifyAndSubmitButton = false;
      });
    } else {
      setState(() {
        _disableVerifyAndSubmitButton = true;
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

  @override
  Widget build(BuildContext context) {
    String strDigits(int n) => n.toString().padLeft(2, '0');
    // Step 7
    final minutes = strDigits(myDuration.inMinutes.remainder(60));
    final seconds = strDigits(myDuration.inSeconds.remainder(60));
    return Scaffold(
        body: DefaultTabController(
        
          initialIndex: 0,
            length: 2,
            child: Scaffold(
              appBar: AppBar(
            
                  backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                  title:  Text("Create An Account",style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: Theme.of(context).colorScheme.secondary,fontSize: 16
                  ),),
                  bottom:  TabBar(
                    indicatorColor: Colors.amber,
                    dividerColor: const Color.fromARGB(255, 55, 142, 212),
                    indicatorSize: TabBarIndicatorSize.label,
                    unselectedLabelColor: Theme.of(context).colorScheme.primary,
                    labelColor: Colors.amber,
                    labelStyle:const  TextStyle(fontSize: 18),
                    tabs: const [
                     Tab(child: Text('As Public')),
                      Tab(
                      child: Text('As Talent')),
                  ])),
              body: TabBarView(
                children: [
                SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(
                        height: 40,
                      ),
                      Container(
                          width: 125,
                          height: 125,
                          decoration:  BoxDecoration(
                            borderRadius:
                               const BorderRadius.all(Radius.circular(100)),
                            boxShadow: [
                              BoxShadow(
                                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                                  blurStyle: BlurStyle.outer,
                                  spreadRadius: 2,
                                  blurRadius: 10)
                            ],
                            image:const DecorationImage(
                                image: AssetImage(
                                    'assets/images/registration.jpg'),
                                fit: BoxFit.cover),
                          )),
                      const SizedBox(
                        height: 30,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.person_2_sharp,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                  const SizedBox(
                                    width: 10,
                                  ),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _nameController,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall!
                                          .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .secondary,
                                              fontSize: 20),
                                      onChanged: (value) {
                                        _formKey.currentState!.validate();
                                      },
                                      validator: (value) {
                                        if (value!.isEmpty) {
                                          return 'Please enter full name';
                                        }
                                        return null;
                                      },
                                      decoration: InputDecoration(
                                          label: Text(
                                        'Full Name *',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSecondaryContainer,
                                                fontSize: 16),
                                      )),
                                    ),
                                  )
                                ],
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              Row(
                                children: [
                                  Icon(Icons.email_sharp,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                  const SizedBox(
                                    width: 10,
                                  ),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _emailIdController,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall!
                                          .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .secondary,
                                              fontSize: 16),
                                      onChanged: (value) {
                                        _formKey.currentState!.validate();
                                      },
                                      validator: (value) {
                                        if (value!.isEmpty) {
                                          return 'Please enter valid mailId';
                                        }
                                        const pattern =
                                            r"(?:[a-z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[a-z0-9!#$%&'"
                                            r'*+/=?^_`{|}~-]+)*|"(?:[\x01-\x08\x0b\x0c\x0e-\x1f\x21\x23-\x5b\x5d-'
                                            r'\x7f]|\\[\x01-\x09\x0b\x0c\x0e-\x7f])*")@(?:(?:[a-z0-9](?:[a-z0-9-]*'
                                            r'[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]*[a-z0-9])?|\[(?:(?:(2(5[0-5]|[0-4]'
                                            r'[0-9])|1[0-9][0-9]|[1-9]?[0-9]))\.){3}(?:(2(5[0-5]|[0-4][0-9])|1[0-9]'
                                            r'[0-9]|[1-9]?[0-9])|[a-z0-9-]*[a-z0-9]:(?:[\x01-\x08\x0b\x0c\x0e-\x1f\'
                                            r'x21-\x5a\x53-\x7f]|\\[\x01-\x09\x0b\x0c\x0e-\x7f])+)\])';
                                        final regex = RegExp(pattern);

                                        return value.isNotEmpty &&
                                                !regex.hasMatch(value)
                                            ? 'Enter a valid email address'
                                            : null;
                                      },
                                      decoration: InputDecoration(
                                          label: Text(
                                        'Email Id *',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSecondaryContainer,
                                                fontSize: 14),
                                      )),
                                    ),
                                  )
                                ],
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              Row(
                                children: [
                                  Icon(Icons.calendar_month_sharp,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                  const SizedBox(
                                    width: 10,
                                  ),
                                  Expanded(
                                    child: TextFormField(
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall!
                                          .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .secondary,
                                              fontSize: 16),
                                      validator: (value) {
                                        if (value!.isEmpty) {
                                          return 'Please enter your birth date';
                                        }
                                        return null;
                                      },
                                      controller: dateInputController,
                                      readOnly: true,
                                      onTap: () async {
                                        DateTime? pickedDate =
                                            await showDatePicker(
                                                context: context,
                                                initialDate: DateTime.now(),
                                                firstDate: DateTime(1910),
                                                lastDate: DateTime.now());

                                        if (pickedDate != null) {
                                          dateInputController.text =
                                              ((pickedDate.toString())
                                                  .split(' ')[0]);
                                          _formKey.currentState!.validate();
                                        }
                                      },
                                      decoration: InputDecoration(
                                          label: Text(
                                        'Date Of Birth *',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSecondaryContainer,
                                                fontSize: 14),
                                      )),
                                    ),
                                  )
                                ],
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              Row(
                                children: [
                                  Icon(Icons.phone_android,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                  Expanded(
                                    child: TextFormField(
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall!
                                          .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .secondary,
                                              fontSize: 16),
                                      onChanged: (value) {
                                        _formKey.currentState!.validate();
                                        if (value.length == 10) {
                                          FocusScope.of(context).unfocus();
                                          _disableGetOtpButton = false;
                                        } else {
                                          setState(() {
                                            _disableGetOtpButton = true;
                                          });
                                        }
                                      },
                                      validator: (value) {
                                        if (value!.isEmpty) {
                                          return 'Please enter phone number';
                                        }
                                        if (value.length != 10) {
                                          return 'Please enter 10 digit number';
                                        }
                                        return null;
                                      },
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly
                                      ],
                                      controller: _phoneNUmberController,
                                      decoration: InputDecoration(
                                          label: Text(
                                        'Phone Number *',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSecondaryContainer,
                                                fontSize: 14),
                                      )),
                                      maxLength: 10,
                                      keyboardType: TextInputType.phone,
                                      cursorHeight: 30,
                                    ),
                                  ),
                                  ElevatedButton(
                                      onPressed: _disableGetOtpButton
                                          ? null
                                          : () {
                                              _generateOtp();

                                              setState(() {
                                                _disablePinPutField = false;
                                                _timerStopped = false;
                                                _startTimer();
                                                _disableGetOtpButton = true;
                                              });
                                            },
                                      child: const Text('GET OTP'))
                                ],
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              _disablePinPutField
                                  ? const SizedBox(
                                      height: 1,
                                    )
                                  : PinPut(
                                      sendOtp: _sendOtp, otpStatus: _otpStatus),
                              const SizedBox(
                                height: 20,
                              ),
                              _disablePinPutField
                                  ? const SizedBox(
                                      width: 1,
                                    )
                                  : _timerStopped
                                      ? TextButton(
                                          onPressed: () {
                                            _timerStopped = false;
                                            _startTimer();
                                            setState(() {
                                              // generateResendOtp();
                                            });
                                          },
                                          child: Text("RESEND OTP",
                                              textAlign: TextAlign.start,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium!
                                                  .copyWith(
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .onSurfaceVariant)),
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
                              Row(
                                children: [
                                   Icon(Icons.password,color: Theme.of(context).colorScheme.primary,),
                                  const SizedBox(width: 5,),
                                  Expanded(
                                    child: TextFormField(
                                      validator: (value) {
                                        if (value!.isEmpty) {
                                          return '';
                                        }
                                        return null;
                                      },
                                      controller: _passwordController,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium!
                                          .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSecondaryContainer,
                                              fontSize: 20),
                                      obscureText: _passwordVisibleNew,
                                      cursorHeight: 24,
                                      decoration: InputDecoration(
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              // Based on passwordVisible state choose the icon
                                              !_passwordVisibleNew
                                                  ? Icons.visibility
                                                  : Icons.visibility_off,
                                              color:
                                                  Theme.of(context).primaryColorDark,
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
                                            'New Password *',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium!
                                                .copyWith(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onSecondaryContainer,
                                                    fontSize: 15),
                                          ),
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              Row(
                                children: [
                                   Icon(Icons.password,color: Theme.of(context).colorScheme.primary,),
                                  const SizedBox(width: 5,),
                                  Expanded(
                                    child: TextFormField(
                                      validator: (value) {
                                        if (value!.isEmpty) {
                                          return '';
                                        } else {
                                          if (_passwordController.text ==
                                              _passwordConfirmController.text) {
                                            return null;
                                          } else {
                                            return 'Password Not Matching';
                                          }
                                        }
                                      },
                                      controller: _passwordConfirmController,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium!
                                          .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSecondaryContainer,
                                              fontSize: 20),
                                      obscureText: _passwordVisible,
                                      cursorHeight: 24,
                                      decoration: InputDecoration(
                                  
                                  
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              // Based on passwordVisible state choose the icon
                                              !_passwordVisible
                                                  ? Icons.visibility
                                                  : Icons.visibility_off,
                                              color:
                                                  Theme.of(context).primaryColorDark,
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
                                            'Confirm  Password *',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium!
                                                .copyWith(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onSecondaryContainer,
                                                    fontSize: 15),
                                          ),
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: ElevatedButton(
                                      onPressed: _disableVerifyAndSubmitButton
                                          ? null
                                          : _submitDetails,
                                      child: const Text("VERFIY & SUBMIT"))),
                              const SizedBox(
                                height: 20,
                              ),
                            ],
                          ),
                        ),
                      )
                    ],
                  ),
                ),
                
                SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(
                        height: 40,
                      ),
                      Container(
                          width: 125,
                          height: 125,
                          decoration:  BoxDecoration(
                            borderRadius:
                               const BorderRadius.all(Radius.circular(100)),
                            boxShadow: [
                              BoxShadow(
                                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                                  blurStyle: BlurStyle.outer,
                                  spreadRadius: 2,
                                  blurRadius: 10)
                            ],
                            image:const DecorationImage(
                                image: AssetImage(
                                    'assets/images/registration.jpg'),
                                fit: BoxFit.cover),
                          )),
                      const SizedBox(
                        height: 30,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.person_2_sharp,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                  const SizedBox(
                                    width: 10,
                                  ),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _nameController,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall!
                                          .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .secondary,
                                              fontSize: 20),
                                      onChanged: (value) {
                                        _formKey.currentState!.validate();
                                      },
                                      validator: (value) {
                                        if (value!.isEmpty) {
                                          return 'Please enter full name';
                                        }
                                        return null;
                                      },
                                      decoration: InputDecoration(
                                          label: Text(
                                        'Full Name *',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSecondaryContainer,
                                                fontSize: 16),
                                      )),
                                    ),
                                  )
                                ],
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              Row(
                                children: [
                                  Icon(Icons.email_sharp,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                  const SizedBox(
                                    width: 10,
                                  ),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _emailIdController,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall!
                                          .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .secondary,
                                              fontSize: 16),
                                      onChanged: (value) {
                                        _formKey.currentState!.validate();
                                      },
                                      validator: (value) {
                                        if (value!.isEmpty) {
                                          return 'Please enter valid mailId';
                                        }
                                        const pattern =
                                            r"(?:[a-z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[a-z0-9!#$%&'"
                                            r'*+/=?^_`{|}~-]+)*|"(?:[\x01-\x08\x0b\x0c\x0e-\x1f\x21\x23-\x5b\x5d-'
                                            r'\x7f]|\\[\x01-\x09\x0b\x0c\x0e-\x7f])*")@(?:(?:[a-z0-9](?:[a-z0-9-]*'
                                            r'[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]*[a-z0-9])?|\[(?:(?:(2(5[0-5]|[0-4]'
                                            r'[0-9])|1[0-9][0-9]|[1-9]?[0-9]))\.){3}(?:(2(5[0-5]|[0-4][0-9])|1[0-9]'
                                            r'[0-9]|[1-9]?[0-9])|[a-z0-9-]*[a-z0-9]:(?:[\x01-\x08\x0b\x0c\x0e-\x1f\'
                                            r'x21-\x5a\x53-\x7f]|\\[\x01-\x09\x0b\x0c\x0e-\x7f])+)\])';
                                        final regex = RegExp(pattern);

                                        return value.isNotEmpty &&
                                                !regex.hasMatch(value)
                                            ? 'Enter a valid email address'
                                            : null;
                                      },
                                      decoration: InputDecoration(
                                          label: Text(
                                        'Email Id *',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSecondaryContainer,
                                                fontSize: 14),
                                      )),
                                    ),
                                  )
                                ],
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              Row(
                                children: [
                                  Icon(Icons.calendar_month_sharp,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                  const SizedBox(
                                    width: 10,
                                  ),
                                  Expanded(
                                    child: TextFormField(
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall!
                                          .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .secondary,
                                              fontSize: 16),
                                      validator: (value) {
                                        if (value!.isEmpty) {
                                          return 'Please enter your birth date';
                                        }
                                        return null;
                                      },
                                      controller: dateInputController,
                                      readOnly: true,
                                      onTap: () async {
                                        DateTime? pickedDate =
                                            await showDatePicker(
                                                context: context,
                                                initialDate: DateTime.now(),
                                                firstDate: DateTime(1910),
                                                lastDate: DateTime.now());

                                        if (pickedDate != null) {
                                          dateInputController.text =
                                              ((pickedDate.toString())
                                                  .split(' ')[0]);
                                          _formKey.currentState!.validate();
                                        }
                                      },
                                      decoration: InputDecoration(
                                          label: Text(
                                        'Date Of Birth *',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSecondaryContainer,
                                                fontSize: 14),
                                      )),
                                    ),
                                  )
                                ],
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              Row(
                                children: [
                                  Icon(Icons.phone_android,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                  Expanded(
                                    child: TextFormField(
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall!
                                          .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .secondary,
                                              fontSize: 16),
                                      onChanged: (value) {
                                        _formKey.currentState!.validate();
                                        if (value.length == 10) {
                                          FocusScope.of(context).unfocus();
                                          _disableGetOtpButton = false;
                                        } else {
                                          setState(() {
                                            _disableGetOtpButton = true;
                                          });
                                        }
                                      },
                                      validator: (value) {
                                        if (value!.isEmpty) {
                                          return 'Please enter phone number';
                                        }
                                        if (value.length != 10) {
                                          return 'Please enter 10 digit number';
                                        }
                                        return null;
                                      },
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly
                                      ],
                                      controller: _phoneNUmberController,
                                      decoration: InputDecoration(
                                          label: Text(
                                        'Phone Number *',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSecondaryContainer,
                                                fontSize: 14),
                                      )),
                                      maxLength: 10,
                                      keyboardType: TextInputType.phone,
                                      cursorHeight: 30,
                                    ),
                                  ),
                                  ElevatedButton(
                                      onPressed: _disableGetOtpButton
                                          ? null
                                          : () {
                                              _generateOtp();

                                              setState(() {
                                                _disablePinPutField = false;
                                                _timerStopped = false;
                                                _startTimer();
                                                _disableGetOtpButton = true;
                                              });
                                            },
                                      child: const Text('GET OTP'))
                                ],
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              _disablePinPutField
                                  ? const SizedBox(
                                      height: 1,
                                    )
                                  : PinPut(
                                      sendOtp: _sendOtp, otpStatus: _otpStatus),
                              const SizedBox(
                                height: 20,
                              ),
                              _disablePinPutField
                                  ? const SizedBox(
                                      width: 1,
                                    )
                                  : _timerStopped
                                      ? TextButton(
                                          onPressed: () {
                                            _timerStopped = false;
                                            _startTimer();
                                            setState(() {
                                              // generateResendOtp();
                                            });
                                          },
                                          child: Text("RESEND OTP",
                                              textAlign: TextAlign.start,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium!
                                                  .copyWith(
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .onSurfaceVariant)),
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
                              Row(
                                children: [
                                   Icon(Icons.password,color: Theme.of(context).colorScheme.primary,),
                                  const SizedBox(width: 5,),
                                  Expanded(
                                    child: TextFormField(
                                      validator: (value) {
                                        if (value!.isEmpty) {
                                          return '';
                                        }
                                        return null;
                                      },
                                      controller: _passwordController,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium!
                                          .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSecondaryContainer,
                                              fontSize: 20),
                                      obscureText: _passwordVisibleNew,
                                      cursorHeight: 24,
                                      decoration: InputDecoration(
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              // Based on passwordVisible state choose the icon
                                              !_passwordVisibleNew
                                                  ? Icons.visibility
                                                  : Icons.visibility_off,
                                              color:
                                                  Theme.of(context).primaryColorDark,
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
                                            'New Password *',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium!
                                                .copyWith(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onSecondaryContainer,
                                                    fontSize: 15),
                                          ),
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              Row(
                                children: [
                                   Icon(Icons.password,color: Theme.of(context).colorScheme.primary,),
                                  const SizedBox(width: 5,),
                                  Expanded(
                                    child: TextFormField(
                                      validator: (value) {
                                        if (value!.isEmpty) {
                                          return '';
                                        } else {
                                          if (_passwordController.text ==
                                              _passwordConfirmController.text) {
                                            return null;
                                          } else {
                                            return 'Password Not Matching';
                                          }
                                        }
                                      },
                                      controller: _passwordConfirmController,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium!
                                          .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSecondaryContainer,
                                              fontSize: 20),
                                      obscureText: _passwordVisible,
                                      cursorHeight: 24,
                                      decoration: InputDecoration(
                                  
                                  
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              // Based on passwordVisible state choose the icon
                                              !_passwordVisible
                                                  ? Icons.visibility
                                                  : Icons.visibility_off,
                                              color:
                                                  Theme.of(context).primaryColorDark,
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
                                            'Confirm  Password *',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium!
                                                .copyWith(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onSecondaryContainer,
                                                    fontSize: 15),
                                          ),
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: ElevatedButton(
                                      onPressed: _disableVerifyAndSubmitButton
                                          ? null
                                          : _submitDetails,
                                      child: const Text("VERFIY & SUBMIT"))),
                              const SizedBox(
                                height: 20,
                              ),
                            ],
                          ),
                        ),
                      )
                    ],
                  ),
                ),
              ]),
            )));
  }
}
