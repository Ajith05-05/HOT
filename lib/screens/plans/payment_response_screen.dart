import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';

class PaymentResponseScreen extends ConsumerStatefulWidget {
  final bool success;

  const PaymentResponseScreen({
    super.key,
    required this.success,
  });

  @override
  ConsumerState<PaymentResponseScreen> createState() =>
      _PaymentResponseScreenState();
}

class _PaymentResponseScreenState extends ConsumerState<PaymentResponseScreen>
    with TickerProviderStateMixin {
  late AnimationController _iconController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  bool showContent = false;

  @override
  void initState() {
    super.initState();

    _iconController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _scaleAnimation = CurvedAnimation(
      parent: _iconController,
      curve: Curves.elasticOut,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _iconController,
      curve: Curves.easeIn,
    );

    // Refresh subscription after the first frame to avoid
    // mutating Riverpod providers during widget build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      refreshSubs();
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;

      setState(() {
        showContent = true;
      });

      _iconController.forward();
    });
  }

  Future<void> refreshSubs() async {
    if (widget.success) {
      await ref.read(subscriptionProvider.notifier).refreshSubscriptionPlan();
    }
  }

  @override
  void dispose() {
    _iconController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async =>
          false, // disable system back/swipe; only button controls nav
      child: Scaffold(
        backgroundColor: AppColors.homeGradientBottom,
        body: Stack(children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          !showContent
              ? const Center(
                  child: GradientCircularProgressIndicator(),
                )
              : Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ScaleTransition(
                        scale: _scaleAnimation,
                        child: Icon(
                          widget.success
                              ? Icons.check_circle_rounded
                              : Icons.cancel_rounded,
                          size: 120,
                          color: widget.success
                              ? Colors.greenAccent
                              : Colors.redAccent,
                        ),
                      ),
                      const SizedBox(height: 25),
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: Text(
                          widget.success
                              ? 'Payment completed'
                              : 'Payment cancelled',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: Text(
                          widget.success
                              ? 'Your payment was processed successfully.'
                              : 'Your payment was cancelled.',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[400],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 40),
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: SizedBox(
                          width: MediaQuery.of(context).size.width * 0.6,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(context,
                                  widget.success ? 'success' : 'failed');
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: widget.success
                                  ? AppColors.rainbowAccent
                                  : Colors.grey[800],
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.arrow_back, color: Colors.white),
                                SizedBox(width: 10),
                                Text(
                                  'Go Back',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ]),
      ),
    );
  }
}
