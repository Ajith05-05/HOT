import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/screens/plans/choose_plan_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:intl/intl.dart';
import 'package:visibility_detector/visibility_detector.dart';

class MyPlanScreen extends ConsumerStatefulWidget {
  const MyPlanScreen({super.key});

  @override
  ConsumerState<MyPlanScreen> createState() => _MyPlanScreenState();
}

class _MyPlanScreenState extends ConsumerState<MyPlanScreen> {
  void initializeState() {
    ref.read(subscriptionProvider.notifier).refreshSubscriptionPlan();
  }

  /// Formats API subscription end date into a readable date & time.
  String _formatSubscriptionDate(String raw) {
    if (raw.isEmpty) return '-';
    try {
      final dt = DateTime.parse(raw).toLocal();
      final datePart = DateFormat('dd MMM yyyy').format(dt);
      final timePart = DateFormat('hh:mm a').format(dt);
      return '$datePart · $timePart';
    } catch (_) {
      // Fallback to raw string if parsing fails
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    final subsState = ref.watch(subscriptionProvider);
    final displayPlan = subsState.plan;
    return VisibilityDetector(
        key: const Key('MyPlanScreen'),
        onVisibilityChanged: (info) {
          if (info.visibleFraction > 0.5) {
            debugPrint("subs refreshed");
            initializeState();
          }
        },
        child: Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            toolbarHeight:
                kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
            elevation: 0,
            backgroundColor: Colors.transparent,
            leadingWidth: screenWidth * 0.18,
            centerTitle: false,
            title: Text(
              'Your Plan',
              style: TextStyle(
                color: Colors.white,
                fontSize: screenWidth * 0.055,
                fontWeight: FontWeight.bold,
              ),
              textScaleFactor: 1.0,
            ),
            leading: Center(
              child: GestureDetector(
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
            ),
          ),
          body: Stack(
            children: [
              Container(
                decoration: const BoxDecoration(
                  gradient: AppColors.screenScaffoldGradient,
                ),
              ),
              subsState.isLoading
                  ? const Center(
                      child: GradientCircularProgressIndicator(),
                    )
                  : subsState.hasActivePlan
                      ? SafeArea(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.start,
                            children: [
                              const SizedBox(height: 16),
                              Stack(children: [
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: screenWidth * 0.04),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: const Color(0xff292929),
                                      image: (displayPlan?.isPro ?? false)
                                          ? const DecorationImage(
                                              image: AssetImage(
                                                  'assets/images/pro_plan.png'),
                                              fit: BoxFit.cover,
                                              colorFilter: ColorFilter.mode(
                                                Colors.black38,
                                                BlendMode.darken,
                                              ),
                                            )
                                          : null,
                                      borderRadius: BorderRadius.circular(20),
                                      border: const Border(
                                        top: BorderSide(
                                          color: AppColors.rainbowAccent,
                                          width: 1,
                                        ),
                                        left: BorderSide(
                                          color: AppColors.rainbowAccent,
                                          width: 1,
                                        ),
                                        right: BorderSide(
                                          color: AppColors.rainbowAccent,
                                          width: 7,
                                        ),
                                        bottom: BorderSide(
                                          color: AppColors.rainbowAccent,
                                          width: 7,
                                        ),
                                      ),
                                    ),
                                    child: Padding(
                                      padding:
                                          EdgeInsets.all(screenWidth * 0.05),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            displayPlan?.title ??
                                                'Processing...',
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 2,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: screenWidth * 0.035,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            textScaleFactor: 1.0,
                                          ),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.start,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.baseline,
                                            textBaseline:
                                                TextBaseline.alphabetic,
                                            children: [
                                              GradientColorize(
                                                child: Text(
                                                  displayPlan?.value
                                                          .toString() ??
                                                      '...',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize:
                                                        screenWidth * 0.08,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                  textScaleFactor: 1.0,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                '/ month',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: screenWidth * 0.035,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                textScaleFactor: 1.0,
                                              ),
                                            ],
                                          ),
                                          Text(
                                            displayPlan?.description ??
                                                'Processing details...',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: screenWidth * 0.035,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            textScaleFactor: 1.0,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                    top: 10,
                                    right: 35,
                                    child: GradientColorize(
                                      child: Icon(
                                        size: 40,
                                        Icons.check_circle_outline_outlined,
                                        color: Colors.white,
                                      ),
                                    )),
                              ]),
                              const SizedBox(height: 16),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: screenWidth * 0.04),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: screenWidth * 0.04,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.06),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: Colors.white24,
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      GradientColorize(
                                        child: Icon(
                                          Icons.timer,
                                          color: Colors.white,
                                          size: screenWidth * 0.08,
                                        ),
                                      ),
                                      SizedBox(width: screenWidth * 0.03),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Subscription details',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: screenWidth * 0.038,
                                                fontWeight: FontWeight.w700,
                                              ),
                                              textScaler:
                                                  const TextScaler.linear(1.0),
                                            ),
                                            const SizedBox(height: 10),
                                            Text(
                                              'Starts at',
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withOpacity(0.75),
                                                fontSize: screenWidth * 0.03,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              textScaler:
                                                  const TextScaler.linear(1.0),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _formatSubscriptionDate(
                                                displayPlan
                                                        ?.subscriptionStartDate ??
                                                    '',
                                              ),
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: screenWidth * 0.034,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              textScaler:
                                                  const TextScaler.linear(1.0),
                                            ),
                                            const SizedBox(height: 10),
                                            Text(
                                              'Valid until',
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withOpacity(0.75),
                                                fontSize: screenWidth * 0.03,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              textScaler:
                                                  const TextScaler.linear(1.0),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _formatSubscriptionDate(
                                                displayPlan
                                                        ?.subscriptionEndDate ??
                                                    '',
                                              ),
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: screenWidth * 0.034,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              textScaler:
                                                  const TextScaler.linear(1.0),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              if ((displayPlan?.requestPerMonth ?? 0) > 0)
                                _requestInfoContainer(
                                  screenWidth: screenWidth,
                                  child: Row(
                                    children: [
                                      GradientColorize(
                                        child: Icon(
                                          Icons.flash_on,
                                          color: Colors.white,
                                          size: screenWidth * 0.07,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      RichText(
                                        textScaler:
                                            const TextScaler.linear(1.0),
                                        text: TextSpan(
                                          children: [
                                            WidgetSpan(
                                              alignment:
                                                  PlaceholderAlignment.baseline,
                                              baseline: TextBaseline.alphabetic,
                                              child: GradientColorize(
                                                child: Text(
                                                  '${displayPlan?.requestPerMonth ?? 0} ',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize:
                                                        screenWidth * 0.07,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            TextSpan(
                                              text: 'requests remaining',
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withOpacity(0.85),
                                                fontSize: screenWidth * 0.035,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else if (displayPlan?.isPro ?? false)
                                _requestInfoContainer(
                                  screenWidth: screenWidth,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: LinearGradient(
                                            colors: [
                                              AppColors.rainbowAccent,
                                              Color(0xFFFF8C42),
                                            ],
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.all_inclusive,
                                          color: Colors.white,
                                          size: screenWidth * 0.06,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Unlimited Requests',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: screenWidth * 0.045,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'No limits. Choose unlimited talents for your events.',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withOpacity(0.75),
                                                fontSize: screenWidth * 0.032,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                            ],
                          ),
                        )
                      : Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.1,
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.asset(
                                  'assets/images/lock.png',
                                  width: screenWidth * 0.35,
                                  height: screenWidth * 0.35,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  'No active subscription',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: screenWidth * 0.05,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Choose a plan to unlock premium features like event creation and better visibility.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.85),
                                    fontSize: screenWidth * 0.036,
                                    height: 1.4,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                                const SizedBox(height: 24),
                                SizedBox(
                                  width: double.infinity,
                                  child: GradientButton(
                                    onPressed: () async {
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const ChoosePlanScreen(),
                                        ),
                                      );

                                      await ref
                                          .read(subscriptionProvider.notifier)
                                          .refreshSubscriptionPlan();
                                    },
                                    borderRadius: 22,
                                    child: Text(
                                      'View subscription plans',
                                      style: TextStyle(
                                        color: Colors.white,
                                        // fontSize: screenWidth * 0.04,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textScaler: const TextScaler.linear(1.0),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
            ],
          ),
        ));
  }

  Widget _requestInfoContainer({
    required Widget child,
    required double screenWidth,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: screenWidth * 0.05,
          vertical: 14,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white24, width: 0.8),
        ),
        child: child,
      ),
    );
  }
}
