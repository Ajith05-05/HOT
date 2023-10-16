import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:house_of_talent/screens/forgot_password_screen.dart';
import 'package:house_of_talent/screens/public_home_screen.dart';
import 'package:house_of_talent/services/all_services.dart' as services;
import '../widgets/pin_put.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:shared_preferences/shared_preferences.dart';


class OtpPasswordScreen extends StatefulWidget {
  const OtpPasswordScreen(
      {super.key, required this.screenType, required this.phoneNumber});
  final String screenType;
  final String phoneNumber;

  @override
  State<OtpPasswordScreen> createState() => _OtpPasswordScreenState();
}

class _OtpPasswordScreenState extends State<OtpPasswordScreen> {
  late bool _passwordVisible;
  final _passwordController = TextEditingController();
  bool _isValidate = true;
  bool _timerStopped = false;
  dynamic _snackbar;
  Timer? countdownTimer;
  Duration myDuration = const Duration(seconds: 5);
  bool _isLoader = false;
  late String _receivedOtp;
  bool _otpStatus = true;
    bool _disableButton = true;



  Future<dynamic> generateResendOtp() async {
   _snackbar = SnackBar(
      backgroundColor: Colors.amber.shade300,
      dismissDirection: DismissDirection.horizontal,
      content: Text(
        'OTP  sent to the mobile number',
        style: Theme.of(context).textTheme.bodySmall!.copyWith(
              color: Theme.of(context).colorScheme.onPrimary,
              fontSize: 10,
            ),
      ),
    );
 setState(() {
   _isLoader = true;
               ScaffoldMessenger.of(context).showSnackBar(_snackbar);
             });


    dynamic isOtpGenerated = await services.AllServices().generateOtp(widget.phoneNumber);
           final result = jsonDecode(isOtpGenerated.body);
           if (result["success"] == 1) {
             setState(() {
               _isLoader = false;
             });
           }
  }


void _getOtp(String otp){
  _receivedOtp = otp;
  if(_receivedOtp.length == 5){
    setState(() {
      _disableButton = false;
    });
  }else{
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

  void _checkPassword() async {
    final result = await services.AllServices()
        .loginPassword(widget.phoneNumber, _passwordController.text);
    final passwordVerification = jsonDecode(result.body);
    if (passwordVerification["message"] == "login successfull") {
      setState(() {
        Fluttertoast.showToast(
        msg: "Logged in Scussefully",
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.TOP_RIGHT,
        timeInSecForIosWeb: 1,
        backgroundColor: Colors.amber,
        textColor: Colors.white,
        fontSize: 16.0
    );
        _isValidate = true;
      });
         // ignore: use_build_context_synchronously
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (ctx) => const PublicHomeScreen()));
    }else{
       setState(() {
        _isValidate = false;
      });
    }
  }

  void _verfiyOtp() async {
    setState(() {
      _isLoader=true;
    });
    final result = await services.AllServices().verfiyOtp(widget.phoneNumber,_receivedOtp);
     
    final verifyOtp = jsonDecode(result.body);
   if (verifyOtp["success"] == 1) {

      final loginOtpCustomerResult = await services.AllServices().loginOTP(widget.phoneNumber);
      final login = jsonDecode(loginOtpCustomerResult.body);
      if(login["success"] == 1){
         final  prefs = await SharedPreferences.getInstance();
         await prefs. clear();
         await prefs.setString('phone_number_local_storage', login["user"]['phoneNumber']);
         await prefs.setString('email_local_storage', login["user"]['email']);
         await prefs.setString('name_local_storage', login["user"]['name']);
         await prefs.setString('customer_type_local_storage', login["user"]['customerType']);                                                                          
      }
       setState(() {
        _otpStatus = true;
      _isLoader=false;
       Fluttertoast.showToast(
        msg: "Logged in Scussefully",
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.TOP_RIGHT,
        timeInSecForIosWeb: 1,
        backgroundColor: Colors.red,
        textColor: Colors.white,
        fontSize: 16.0
    );
    });

    // ignore: use_build_context_synchronously
    Navigator.of(context).push(MaterialPageRoute(builder: (ctx) => const PublicHomeScreen()));

  }else{
    if(verifyOtp["message"] == "Invalid OTP. Please Try Again"){
      _otpStatus = false;
         setState(() {
      _isLoader=false;
      
    });
    }
  }
  }

  @override
  void initState() {
    _startTimer();
    _passwordVisible = true;
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    String strDigits(int n) => n.toString().padLeft(2, '0');
    // Step 7
    final minutes = strDigits(myDuration.inMinutes.remainder(60));
    final seconds = strDigits(myDuration.inSeconds.remainder(60));
    Widget content = widget.screenType == 'otp'
        ? SingleChildScrollView(
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  height: 350,
                  decoration: const BoxDecoration(
                    image: DecorationImage(
                        image: AssetImage('assets/images/password1.jpg'),
                        fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(
                  height: 20,
                ),
                Align(
                  alignment: Alignment.center,
                  child: Text(
                    "Verification Code",
                    style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                        color:
                            Theme.of(context).colorScheme.onSecondaryContainer,
                        fontSize: 24),
                  ),
                ),
                const SizedBox(
                  height: 20,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    "We have sent the code verification to your mobile number",
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(
                  height: 20,
                ),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    widget.phoneNumber,
                    style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                        color: Theme.of(context).colorScheme.secondary,
                        fontSize: 20),
                   
                  ),
                  const SizedBox(
                    width: 10,
                  ),
                  Container(
                    decoration: BoxDecoration(
                        color: const Color.fromARGB(255, 223, 199, 128),
                        borderRadius: BorderRadius.circular(20)),
                    width: 35,
                    height: 35,
                    child: GestureDetector(
                      onTap: () {
                        Navigator.of(context).pop();
                      },
                      child: const Icon(
                        Icons.edit,
                        color: Colors.white,
                      ),
                    ),
                  )
                ]),
                const SizedBox(
                  height: 20,
                ),
                 PinPut(otpStatus:_otpStatus,sendOtp:_getOtp),
                const SizedBox(
                  height: 10,
                ),
                
                    _timerStopped
                        ? TextButton(
                           
                            onPressed: () {
                              _timerStopped = false;
                              _startTimer();
                              setState(() {
                                generateResendOtp();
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
                SizedBox(
                  width: 280,
                  height: 50,
                  child: ElevatedButton(
                      onPressed: 
                         _disableButton ? null :() =>  _verfiyOtp(),
                      child: _isLoader ? const CircularProgressIndicator() : Text(
                        'Log In',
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
                      )),
                )
              ],
            ),
          )
        : SingleChildScrollView(
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  height: 350,
                  decoration: const BoxDecoration(
                    image: DecorationImage(
                        image: AssetImage('assets/images/password.jpg'),
                        fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(
                  height: 20,
                ),
                Align(
                  alignment: Alignment.center,
                  child: Text(
                    "Your Password",
                    style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                        color:
                            Theme.of(context).colorScheme.onSecondaryContainer,
                        fontSize: 24),
                  ),
                ),
                const SizedBox(
                  height: 20,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    "Please enter your password for the below phone number",
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(
                  height: 20,
                ),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    widget.phoneNumber,
                    style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                        color: Theme.of(context).colorScheme.secondary,
                        fontSize: 20),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(
                    width: 10,
                  ),
                  Container(
                    decoration: BoxDecoration(
                        color: const Color.fromARGB(255, 223, 199, 128),
                        borderRadius: BorderRadius.circular(20)),
                    width: 35,
                    height: 35,
                    child: GestureDetector(
                      onTap: () {
                        Navigator.of(context).pop();
                      },
                      child: const Icon(
                        Icons.edit,
                        color: Colors.white,
                      ),
                    ),
                  )
                ]),
                const SizedBox(
                  height: 20,
                ),
                TextFormField(
                  controller: _passwordController,
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                      fontSize: 20),
                  obscureText: _passwordVisible,
                  cursorHeight: 24,
                  decoration: InputDecoration(
                      errorText: _isValidate ?  null : _passwordController.text.isEmpty ? 'Enter Password' : 'Wrong Password',
                      suffixIcon: IconButton(
                        icon: Icon(
                          // Based on passwordVisible state choose the icon
                          !_passwordVisible
                              ? Icons.visibility
                              : Icons.visibility_off,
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
                        'Type password',
                        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSecondaryContainer,
                            fontSize: 15),
                      ),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20))),
                ),
                const SizedBox(
                  height: 10,
                ),
                GestureDetector(onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(builder: (ctx) =>  ForgotPasswordScreen(phoneNumber: widget.phoneNumber)));
                }, child: const Text('Forgot Password ?')),
                const SizedBox(
                  height: 20,
                ),
                SizedBox(
                  width: 280,
                  height: 50,
                  child: ElevatedButton(
                      onPressed: () {
                        if(_passwordController.text.isEmpty){
                          setState(() {
                            
                          });
                          return;
                        }
                        _checkPassword();
                      },
                      child: Text(
                        'Log In',
                        style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSecondaryContainer,
                            fontSize: 18),
                      )),
                )
              ],
            ),
          );

    return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.background,
        appBar: AppBar(
          title: Text(widget.screenType,
              style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                  fontSize: 18)),
          backgroundColor: Theme.of(context).colorScheme.background,
        ),
        body: content);
  }
}
