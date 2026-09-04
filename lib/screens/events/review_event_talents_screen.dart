import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/events/review_talent_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/utils/app_size.dart';

/// Customer picks one talent to review after the event has ended.
class ReviewEventTalentsScreen extends StatefulWidget {
  final String eventName;
  final List<Map<String, dynamic>> talents;
  final int? initialTalentOrderId;

  const ReviewEventTalentsScreen({
    super.key,
    required this.eventName,
    required this.talents,
    this.initialTalentOrderId,
  });

  @override
  State<ReviewEventTalentsScreen> createState() =>
      _ReviewEventTalentsScreenState();
}

class _ReviewEventTalentsScreenState extends State<ReviewEventTalentsScreen> {
  late int _selectedIndex;
  int _overallStars = 0;

  @override
  void initState() {
    super.initState();
    _selectedIndex = 0;
    if (widget.initialTalentOrderId != null) {
      final idx = widget.talents.indexWhere(
        (t) => t['id'] == widget.initialTalentOrderId,
      );
      if (idx >= 0) _selectedIndex = idx;
    }
  }

  void _openReviewPage() {
    if (widget.talents.isEmpty) return;
    final talent = widget.talents[_selectedIndex];
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReviewTalentScreen(
          talent: talent,
          eventName: widget.eventName,
          initialOverallRating: _overallStars,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final w = size.width;
    final h = size.height;

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: w * 0.04),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: AppColors.notice),
                    ),
                    Expanded(
                      child: Text(
                        'Review Event Talents',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: w * 0.045.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(width: w * 0.12),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    w * 0.05,
                    h * 0.02,
                    w * 0.05,
                    h * 0.04,
                  ),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 100.h,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: widget.talents.length,
                          separatorBuilder: (_, __) =>
                              SizedBox(width: w * 0.04),
                          itemBuilder: (context, index) {
                            final talent = widget.talents[index];
                            final selected = index == _selectedIndex;
                            final name = (talent['talent_name'] ??
                                    talent['name'] ??
                                    'Talent')
                                .toString();
                            final profile =
                                (talent['profile_image'] as String?)?.trim();
                            return GestureDetector(
                              onTap: () =>
                                  setState(() => _selectedIndex = index),
                              child: SizedBox(
                                width: 72.w,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      alignment: Alignment.center,
                                      children: [
                                        Container(
                                          padding:  EdgeInsets.all(3.w),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: selected
                                                  ? AppColors.notice
                                                  : Colors.transparent,
                                              width: 2.5,
                                            ),
                                          ),
                                          child: ProfileImageWidget(
                                            imageUrl: profile != null &&
                                                    profile.isNotEmpty
                                                ? profile
                                                : null,
                                            size: 56.r,
                                            backgroundColor: Colors.grey[800],
                                            placeholderIcon: Icons.person,
                                          ),
                                        ),
                                        if (selected)
                                          Positioned(
                                            right: -2.w,
                                            bottom: -2.h,
                                            child: Container(
                                              width: 22.w,
                                              height: 22.h,
                                              decoration: const BoxDecoration(
                                                color: AppColors.notice,
                                                shape: BoxShape.circle,
                                              ),
                                              child:  Icon(
                                                Icons.check,
                                                color: Colors.white,
                                                size: 14.r,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                     SizedBox(height: 4.h),
                                    Text(
                                      name.length > 10
                                          ? '${name.substring(0, 8)}..'
                                          : name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.grey[300],
                                        fontSize: w * 0.03.sp,
                                        height: 1.1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      SizedBox(height: h * 0.03),
                      Text(
                        'Share your experience from the ${widget.eventName} for all participating talent.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: w * 0.035.sp,
                          height: 1.35,
                        ),
                      ),
                      SizedBox(height: h * 0.03),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(5, (i) {
                          final filled = i < _overallStars;
                          return IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () =>
                                setState(() => _overallStars = i + 1),
                            icon: Icon(
                              filled ? Icons.star : Icons.star_border,
                              color: filled
                                  ? AppColors.notice
                                  : Colors.grey[600],
                              size: w * 0.09,
                            ),
                          );
                        }),
                      ),
                      SizedBox(height: h * 0.03),
                      SizedBox(
                        width: double.infinity,
                        child: GradientButton(
                          onPressed:
                              widget.talents.isEmpty ? null : _openReviewPage,
                          padding: EdgeInsets.symmetric(vertical: h * 0.018),
                          borderRadius: 28,
                          child: Text(
                            'Write Review',
                            style: TextStyle(
                              fontSize: w * 0.042.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: h * 0.012),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(color: Colors.grey[600]!),
                            padding:
                                EdgeInsets.symmetric(vertical: h * 0.018),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28.r),
                            ),
                          ),
                          child: Text(
                            'Maybe Later',
                            style: TextStyle(
                              fontSize: w * 0.042.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
