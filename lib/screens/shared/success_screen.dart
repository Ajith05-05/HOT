import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/home/home_screen.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';

class SuccessScreen extends StatefulWidget {
  final bool isAuditionSuccess;
  final bool isEventSuccess;
  final int requestCount;
  final String projectName;

  const SuccessScreen({
    super.key,
    this.isAuditionSuccess = false,
    this.isEventSuccess = false,
    this.requestCount = 0,
    this.projectName = '',
  });

  @override
  State<SuccessScreen> createState() => _SuccessScreenState();
}

class _SuccessScreenState extends State<SuccessScreen> {
  bool _isNavigating = false;
  bool _canPop = false;

  void _goNext() {
    if (_isNavigating || !mounted) return;
    _isNavigating = true;

    if (widget.isAuditionSuccess || widget.isEventSuccess) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const HomeScreen(initialTabIndex: 0),
        ),
        (route) => false,
      );
      return;
    }

    setState(() {
      _canPop = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.popUntil(context, (route) => route.isFirst);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    AppSize.init(context);
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    return PopScope(
      canPop: _canPop,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        _goNext();
      },
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: AppColors.screenScaffoldGradient,
                ),
              ),
            ),
            SafeArea(
              child: widget.isEventSuccess
                  ? _buildEventSuccess(context, screenWidth, screenHeight)
                  : widget.isAuditionSuccess
                      ? _buildAuditionSuccess(
                          context, screenWidth, screenHeight)
                      : _buildRegistrationSuccess(
                          context, screenWidth, screenHeight),
            ),
          ],
        ),
      ),
    );
  }

  Widget _successBackHeader(
    BuildContext context,
    String title,
  ) {
    return Row(
      children: [
        GestureDetector(
          onTap: _isNavigating ? null : () => _goNext(),
          child: Container(
            width: 36.r,
            height: 36.r,
            decoration: BoxDecoration(
              color: const Color(0xFF1B1B1D),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Icon(
              Icons.chevron_left,
              color: const Color(0xFFE8E8E8),
              size: 22.r,
            ),
          ),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 18.sp,
              fontWeight: FontWeight.w700,
            ),
            textScaler: TextScaler.linear(1.0),
          ),
        ),
        SizedBox(width: 36.r),
      ],
    );
  }

  Widget _dashboardButton(
    BuildContext context, {
    String label = 'Go to Dashboard',
  }) {
    return SizedBox(
      width: double.infinity,
      height: 44.h,
      child: GradientButton(
        onPressed: _isNavigating ? null : () => _goNext(),
        borderRadius: 22.r,
        child: Text(
          label,
          style: TextStyle(
            color: Colors.white,
            fontSize: 14.sp,
            fontWeight: FontWeight.w700,
          ),
          textScaler: TextScaler.linear(1.0),
        ),
      ),
    );
  }

  Widget _buildEventSuccess(
    BuildContext context,
    double screenWidth,
    double screenHeight,
  ) {
    final eventName =
        widget.projectName.trim().isEmpty ? 'your event' : widget.projectName.trim();

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Column(
        children: [
          _successBackHeader(context, 'Event Created'),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GradientColorize(
                      child: Icon(
                        Icons.check_circle_outline_rounded,
                        size: 64.r,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      'Event Published',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22.sp,
                        fontWeight: FontWeight.w700,
                      ),
                      textScaler: TextScaler.linear(1.0),
                    ),
                    SizedBox(height: 10.h),
                    Text(
                      '$eventName has been created successfully. You can manage '
                      'tickets and visibility from your dashboard.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13.sp,
                        height: 1.4,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _dashboardButton(context),
          SizedBox(height: 12.h),
        ],
      ),
    );
  }

  Widget _buildAuditionSuccess(
    BuildContext context,
    double screenWidth,
    double screenHeight,
  ) {
    final cleanName = widget.projectName.trim().isEmpty ? 'this project' : widget.projectName;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _successBackHeader(context, 'Request Sent'),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GradientColorize(
                      child: Icon(
                        Icons.check_circle_outline_rounded,
                        size: 64.r,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      'Request Sent',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22.sp,
                        fontWeight: FontWeight.w700,
                      ),
                      textScaler: TextScaler.linear(1.0),
                    ),
                    SizedBox(height: 10.h),
                    Text(
                      'Your direct audition requests have been sent to '
                      '${widget.requestCount} talent for $cleanName. They will be notified right away.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13.sp,
                        height: 1.4,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    SizedBox(height: 16.h),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(12.r),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'What Happens Next?',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w600,
                            ),
                            textScaler: TextScaler.linear(1.0),
                          ),
                          SizedBox(height: 6.h),
                          Text(
                            '1. Talent receive the role brief + NDA to sign\n'
                            '2. Accepted talent submit a self-tape audition\n'
                            '3. You review, shortlist & invite to in-person R2\n'
                            '4. Finalise talent & manage contracts on platform',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.sp,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _dashboardButton(context),
          SizedBox(height: 12.h),
        ],
      ),
    );
  }

  Widget _buildRegistrationSuccess(
    BuildContext context,
    double screenWidth,
    double screenHeight,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 24.w),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/images/regsuccesslogo.png',
                      height: 88.h,
                      fit: BoxFit.contain,
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      'Registration\nSuccessful!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24.sp,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      'Your production profile has been successfully created. Our team '
                      'will review your details and get back to you within 2-3 business days.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey[300],
                        fontSize: 13.sp,
                        height: 1.4,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    SizedBox(height: 20.h),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 14.w,
                        vertical: 12.h,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Text(
                        'You will receive a confirmation email shortly with next steps '
                        'and additional information.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 12.sp,
                          height: 1.4,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            height: 44.h,
            child: GradientButton(
              onPressed: _isNavigating ? null : () => _goNext(),
              borderRadius: 22.r,
              child: Text(
                'Done',
                style: TextStyle(
                  color: const Color(0xFF131313),
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w700,
                ),
                textScaler: const TextScaler.linear(1.0),
              ),
            ),
          ),
          SizedBox(height: 16.h),
        ],
      ),
    );
  }
}
