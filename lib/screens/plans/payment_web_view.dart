import 'dart:io';

import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/screens/plans/payment_response_screen.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class PaymentWebView extends ConsumerStatefulWidget {
  final Map<String, String> paymentData;
  const PaymentWebView({required this.paymentData, super.key});

  @override
  ConsumerState<PaymentWebView> createState() => _PaymentWebViewState();
}

class _PaymentWebViewState extends ConsumerState<PaymentWebView> {
  late final WebViewController controller;

  @override
  void initState() {
    super.initState();

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            _checkRedirect(url);
          },
          onNavigationRequest: (NavigationRequest request) async {
            final url = request.url;
            print("Navigation request to: $url");

            //  Always check for success / failure redirect
            _checkRedirect(url);

            //  Intercept UPI deep links
            if (url.startsWith("upi://") ||
                url.startsWith("phonepe://") ||
                url.startsWith("tez://") ||
                url.startsWith("gpay://")) {
              final uri = Uri.parse(url);

              if (Platform.isIOS) {
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                } else {
                  if (context.mounted) {
                    AppMessenger.showSnackBar(context, 
                      const SnackBar(
                        content: Text("No UPI app found to handle payment."),
                      ),
                    );
                  }
                }
              } else {
                //  Android intent
                try {
                  final intent = AndroidIntent(
                    action: 'action_view',
                    data: url,
                  );
                  await intent.launch();
                  print("UPI intent launched successfully");
                } catch (e) {
                  print("Failed to launch UPI intent: $e");
                  if (context.mounted) {
                    AppMessenger.showSnackBar(context, 
                      const SnackBar(
                        content: Text("No UPI app found to handle payment."),
                      ),
                    );
                  }
                }
              }

              // Prevent WebView from loading UPI URL
              return NavigationDecision.prevent;
            }

            // Normal web navigation
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadHtmlString(_generateAutoSubmitForm());
  }

  void _checkRedirect(String url) async {
    if (!mounted) return;

    if (url.contains("payment-success/")) {
      // Let the caller decide what to do on success (update order,
      // refresh subscription, navigate to a response screen, etc.).
      Navigator.of(context).pop('success');
    }

    if (url.contains("payment-failure/")) {
      Navigator.of(context).pop('failed');
    }
  }

  String _generateAutoSubmitForm() {
    final url =
        "${PrimaryConfigData.domainNameForPayment}:${ApiEndPoints.paymentUrl}";

    String inputs = widget.paymentData.entries.map((e) {
      return '<input type="hidden" name="${e.key}" value="${e.value}"/>';
    }).join();

    return '''
    <html>
      <body onload="document.forms[0].submit()">
        <form method="POST" action="$url">
          $inputs
        </form>
      </body>
    </html>
    ''';
  }

  Future<bool> _showCancelDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Please avoid going back, payment process is underway.',
            style: TextStyle(fontSize: 18, color: Colors.black),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Continue',
                style: TextStyle(
                  color: AppColors.rainbowAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                'Back',
                style: TextStyle(
                  color: Colors.grey[800],
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Processing Payment ⏳"),
        elevation: 0,
        leadingWidth: 64,
        leading: Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () async {
              if (!mounted) return;

              final shouldCancel = await _showCancelDialog();
              if (!shouldCancel) return;

              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => const PaymentResponseScreen(
                    success: false,
                  ),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(10),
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
        ),
      ),
      body: WillPopScope(
        onWillPop: () async {
          final shouldCancel = await _showCancelDialog();
          if (!shouldCancel) return false;

          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => const PaymentResponseScreen(
                success: false,
              ),
            ),
          );
          return false;
        },
        child: WebViewWidget(controller: controller),
      ),
    );
  }
}

// class PaymentResponseScreen extends ConsumerStatefulWidget {
//   final bool success;
//   final String result;
//   const PaymentResponseScreen({
//     super.key,
//     this.result = '',
//     required this.success,
//   });

//   @override
//   ConsumerState<PaymentResponseScreen> createState() =>
//       _PaymentResponseScreenState();
// }

// class _PaymentResponseScreenState extends ConsumerState<PaymentResponseScreen>
//     with TickerProviderStateMixin {
//   late AnimationController _iconController;
//   late Animation<double> _scaleAnimation;
//   late Animation<double> _fadeAnimation;

//   bool showContent = false;
//   @override
//   void initState() {
//     super.initState();

//     _iconController = AnimationController(
//       vsync: this,
//       duration: const Duration(milliseconds: 900),
//     );

//     _scaleAnimation = CurvedAnimation(
//       parent: _iconController,
//       curve: Curves.elasticOut,
//     );

//     _fadeAnimation = CurvedAnimation(
//       parent: _iconController,
//       curve: Curves.easeIn,
//     );

//     Future.delayed(const Duration(seconds: 2), () {
//       if (!mounted) return;
//       setState(() => showContent = true);
//       _iconController.forward();
//     });

//     Future.delayed(const Duration(seconds: 10), () {
//       if (!mounted) return;
//       Navigator.of(context).pushReplacementNamed('/navbar');
//     });
//   }

//   @override
//   Widget build(BuildContext context) {
//     return WillPopScope(
//       onWillPop: () async {
//         Navigator.of(context).pushReplacementNamed('/navbar');
//         return false;
//       },
//       child: Scaffold(
//         backgroundColor: Colors.white,
//         body: !showContent
//             ? const Center(child: GradientCircularProgressIndicator())
//             : Center(
//                 child: Column(
//                   mainAxisAlignment: MainAxisAlignment.center,
//                   children: [
//                     ScaleTransition(
//                       scale: _scaleAnimation,
//                       child: Icon(
//                         widget.success
//                             ? Icons.check_circle_rounded
//                             : Icons.cancel_rounded,
//                         size: 120,
//                         color: widget.success ? Colors.green : Colors.redAccent,
//                       ),
//                     ),
//                     const SizedBox(height: 25),
//                     FadeTransition(
//                       opacity: _fadeAnimation,
//                       child: Text(
//                         widget.result.isNotEmpty
//                             ? widget.result
//                             : widget.success
//                                 ? 'Payment Successful'
//                                 : 'Payment Failed',
//                         style: const TextStyle(
//                           fontSize: 24,
//                           fontWeight: FontWeight.bold,
//                           color: Colors.black,
//                         ),
//                       ),
//                     ),
//                     const SizedBox(height: 12),
//                     FadeTransition(
//                       opacity: _fadeAnimation,
//                       child: Text(
//                         widget.success
//                             ? 'Your order has been confirmed successfully.'
//                             : 'Your payment could not be completed.',
//                         style: TextStyle(fontSize: 16, color: Colors.black),
//                         textAlign: TextAlign.center,
//                       ),
//                     ),
//                     const SizedBox(height: 40),
//                     SizedBox(
//                       width: MediaQuery.of(context).size.width * 0.6,
//                       height: 50,
//                       child: ElevatedButton(
//                         onPressed: () {
//                           // 👉 Button also goes to navbar
//                           Navigator.of(context).pushReplacementNamed('/navbar');
//                         },
//                         style: ElevatedButton.styleFrom(
//                           backgroundColor: widget.success
//                               ? AppColors.rainbowAccent
//                               : Colors.grey[800],
//                           shape: RoundedRectangleBorder(
//                             borderRadius: BorderRadius.circular(30),
//                           ),
//                         ),
//                         child: const Text(
//                           'Go to Home',
//                           style: TextStyle(
//                             fontSize: 18,
//                             fontWeight: FontWeight.bold,
//                             color: Colors.white,
//                           ),
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//       ),
//     );
//   }
// }
