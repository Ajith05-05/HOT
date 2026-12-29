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
            centerTitle: true,
            title: const Text(
              'Your Plan',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
              textScaler: TextScaler.linear(1.0),
            ),
            leading: Center(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: EdgeInsets.all(screenWidth * 0.026),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E26),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.08),
                    ),
                  ),
                  child: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: Colors.white,
                    size: 19,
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
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: EdgeInsets.symmetric(
                              horizontal: screenWidth * 0.045,
                              vertical: 12,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Hero Plan Card
                                Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.all(screenWidth * 0.05),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF23232D),
                                        Color(0xFF16161D),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(
                                      color: (displayPlan?.isPro ?? false)
                                          ? const Color(0xFFFE931E)
                                              .withOpacity(0.5)
                                          : Colors.white.withOpacity(0.08),
                                      width: 1.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: (displayPlan?.isPro ?? false)
                                            ? const Color(0xFFFE931E)
                                                .withOpacity(0.18)
                                            : Colors.black.withOpacity(0.35),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              gradient:
                                                  AppColors.rainbowGradient,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              (displayPlan?.isPro ?? false)
                                                  ? 'PRO MEMBERSHIP'
                                                  : 'ACTIVE PLAN',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.8,
                                              ),
                                              textScaler:
                                                  const TextScaler.linear(1.0),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: const Color(0xFF22C55E)
                                                  .withOpacity(0.15),
                                              border: Border.all(
                                                color: const Color(0xFF22C55E),
                                                width: 1.2,
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.check_rounded,
                                              color: Color(0xFF22C55E),
                                              size: 16,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 14),
                                      Text(
                                        displayPlan?.title ??
                                            'Membership Plan',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: screenWidth * 0.05,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: -0.2,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        textScaler:
                                            const TextScaler.linear(1.0),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          GradientColorize(
                                            child: Text(
                                              displayPlan?.value.toString() ??
                                                  '...',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: screenWidth * 0.085,
                                                fontWeight: FontWeight.bold,
                                              ),
                                              textScaler:
                                                  const TextScaler.linear(1.0),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            '/ month',
                                            style: TextStyle(
                                              color: Colors.grey[400],
                                              fontSize: screenWidth * 0.035,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            textScaler:
                                                const TextScaler.linear(1.0),
                                          ),
                                        ],
                                      ),
                                      if ((displayPlan?.description ?? '')
                                          .isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          displayPlan!.description,
                                          style: TextStyle(
                                            color: Colors.grey[400],
                                            fontSize: screenWidth * 0.033,
                                            height: 1.35,
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 16),

                                // Subscription Details Card
                                Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.all(screenWidth * 0.045),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF202028),
                                        Color(0xFF15151B),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.08),
                                      width: 1.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.25),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            padding: const EdgeInsets.all(1.5),
                                            decoration: const BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient:
                                                  AppColors.rainbowGradient,
                                            ),
                                            child: Container(
                                              decoration: const BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: Color(0xFF17171D),
                                              ),
                                              child: const Center(
                                                child: Icon(
                                                  Icons.timer_outlined,
                                                  color: Colors.white,
                                                  size: 18,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            'Subscription Period',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: screenWidth * 0.04,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            textScaler:
                                                const TextScaler.linear(1.0),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 14),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.04),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.05),
                                            width: 1,
                                          ),
                                        ),
                                        child: Column(
                                          children: [
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.calendar_today_rounded,
                                                  size: 13,
                                                  color: Color(0xFFFE931E),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  'Started on',
                                                  style: TextStyle(
                                                    color: Colors.grey[400],
                                                    fontSize: 12,
                                                  ),
                                                  textScaler:
                                                      const TextScaler.linear(
                                                          1.0),
                                                ),
                                                const Spacer(),
                                                Text(
                                                  _formatSubscriptionDate(
                                                    displayPlan
                                                            ?.subscriptionStartDate ??
                                                        '',
                                                  ),
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                  textScaler:
                                                      const TextScaler.linear(
                                                          1.0),
                                                ),
                                              ],
                                            ),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 8,
                                              ),
                                              child: Divider(
                                                color: Colors.white
                                                    .withOpacity(0.06),
                                                height: 1,
                                              ),
                                            ),
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.event_available_rounded,
                                                  size: 13,
                                                  color: Color(0xFFFE931E),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  'Valid until',
                                                  style: TextStyle(
                                                    color: Colors.grey[400],
                                                    fontSize: 12,
                                                  ),
                                                  textScaler:
                                                      const TextScaler.linear(
                                                          1.0),
                                                ),
                                                const Spacer(),
                                                Text(
                                                  _formatSubscriptionDate(
                                                    displayPlan
                                                            ?.subscriptionEndDate ??
                                                        '',
                                                  ),
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                  textScaler:
                                                      const TextScaler.linear(
                                                          1.0),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 16),

                                // Quota / Requests Container
                                if ((displayPlan?.requestPerMonth ?? 0) > 0)
                                  Container(
                                    width: double.infinity,
                                    padding:
                                        EdgeInsets.all(screenWidth * 0.045),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF202028),
                                          Color(0xFF15151B),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.08),
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 38,
                                          height: 38,
                                          padding: const EdgeInsets.all(1.5),
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: AppColors.rainbowGradient,
                                          ),
                                          child: Container(
                                            decoration: const BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Color(0xFF17171D),
                                            ),
                                            child: Center(
                                              child: GradientColorize(
                                                child: const Icon(
                                                  Icons.flash_on_rounded,
                                                  color: Colors.white,
                                                  size: 20,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  GradientColorize(
                                                    child: Text(
                                                      '${displayPlan?.requestPerMonth ?? 0}',
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: screenWidth *
                                                            0.052,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  const Text(
                                                    'Requests Remaining',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'Monthly quota for event talent bookings',
                                                style: TextStyle(
                                                  color: Colors.grey[400],
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else if (displayPlan?.isPro ?? false)
                                  Container(
                                    width: double.infinity,
                                    padding:
                                        EdgeInsets.all(screenWidth * 0.045),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF202028),
                                          Color(0xFF15151B),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: const Color(0xFFFE931E)
                                            .withOpacity(0.35),
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 42,
                                          height: 42,
                                          padding: const EdgeInsets.all(2),
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: AppColors.rainbowGradient,
                                          ),
                                          child: Container(
                                            decoration: const BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Color(0xFF17171D),
                                            ),
                                            child: const Center(
                                              child: Icon(
                                                Icons.all_inclusive_rounded,
                                                color: Color(0xFFFE931E),
                                                size: 22,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Unlimited Requests',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'No request limits. Book as many talents as you need for your events.',
                                                style: TextStyle(
                                                  color: Colors.grey[400],
                                                  fontSize: 12,
                                                  height: 1.3,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                const SizedBox(height: 24),

                                // Upgrade or Change Plan Button
                                GradientButton(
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
                                  height: 48,
                                  width: double.infinity,
                                  borderRadius: 24,
                                  child: const Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.upgrade_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Change or Upgrade Plan',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                            ),
                          ),
                        )
                      : Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.08,
                          ),
                          child: Center(
                            child: Container(
                              padding: EdgeInsets.all(screenWidth * 0.06),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF22222B),
                                    Color(0xFF16161D),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.08),
                                  width: 1.2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.4),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 70,
                                    height: 70,
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: AppColors.rainbowGradient,
                                    ),
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Color(0xFF17171D),
                                      ),
                                      child: const Center(
                                        child: Icon(
                                          Icons.lock_rounded,
                                          color: Color(0xFFFE931E),
                                          size: 32,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  Text(
                                    'No Active Subscription',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: screenWidth * 0.05,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: -0.2,
                                    ),
                                    textScaler:
                                        const TextScaler.linear(1.0),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Choose a plan to unlock premium features like event talent bookings and priority support.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.grey[400],
                                      fontSize: screenWidth * 0.035,
                                      height: 1.4,
                                    ),
                                    textScaler:
                                        const TextScaler.linear(1.0),
                                  ),
                                  const SizedBox(height: 24),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 48,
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
                                            .read(
                                                subscriptionProvider.notifier)
                                            .refreshSubscriptionPlan();
                                      },
                                      borderRadius: 24,
                                      child: const Text(
                                        'Explore Membership Plans',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        textScaler:
                                            TextScaler.linear(1.0),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
            ],
          ),
        ));
  }
}
