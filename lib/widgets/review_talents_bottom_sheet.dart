import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/events/review_talent_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';

/// Customer picks one talent to review after the event has ended.
class ReviewTalentsBottomSheet extends StatefulWidget {
  final String eventName;
  final List<Map<String, dynamic>> talents;
  final int? initialTalentOrderId;

  const ReviewTalentsBottomSheet({
    super.key,
    required this.eventName,
    required this.talents,
    this.initialTalentOrderId,
  });

  static Future<void> show(
    BuildContext context, {
    required String eventName,
    required List<Map<String, dynamic>> talents,
    int? initialTalentOrderId,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ReviewTalentsBottomSheet(
        eventName: eventName,
        talents: talents,
        initialTalentOrderId: initialTalentOrderId,
      ),
    );
  }

  @override
  State<ReviewTalentsBottomSheet> createState() =>
      _ReviewTalentsBottomSheetState();
}

class _ReviewTalentsBottomSheetState extends State<ReviewTalentsBottomSheet> {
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
    Navigator.pop(context);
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

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF1C1C1C),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(w * 0.05, 12, w * 0.05, h * 0.04),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
            SizedBox(
              height: 100,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: widget.talents.length,
                separatorBuilder: (_, __) => SizedBox(width: w * 0.04),
                itemBuilder: (context, index) {
                  final talent = widget.talents[index];
                  final selected = index == _selectedIndex;
                  final name =
                      (talent['talent_name'] ?? talent['name'] ?? 'Talent')
                          .toString();
                  final profile = (talent['profile_image'] as String?)?.trim();
                  return GestureDetector(
                    onTap: () => setState(() => _selectedIndex = index),
                    child: SizedBox(
                      width: 72,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(3),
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
                                  imageUrl:
                                      profile != null && profile.isNotEmpty
                                          ? profile
                                          : null,
                                  size: 56,
                                  backgroundColor: Colors.grey[800],
                                  placeholderIcon: Icons.person,
                                ),
                              ),
                              if (selected)
                                Positioned(
                                  right: -2,
                                  bottom: -2,
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    decoration: const BoxDecoration(
                                      color: AppColors.notice,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.check,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            name.length > 10
                                ? '${name.substring(0, 8)}..'
                                : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.grey[300],
                              fontSize: w * 0.03,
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
            SizedBox(height: h * 0.02),
            Text(
              'Review Event Talents',
              style: TextStyle(
                color: Colors.white,
                fontSize: w * 0.05,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: h * 0.01),
            Text(
              'Share your experience from the ${widget.eventName} for all participating talent.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: w * 0.035,
                height: 1.35,
              ),
            ),
            SizedBox(height: h * 0.02),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (i) {
                final filled = i < _overallStars;
                return IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => setState(() => _overallStars = i + 1),
                  icon: Icon(
                    filled ? Icons.star : Icons.star_border,
                    color: filled ? AppColors.notice : Colors.grey[600],
                    size: w * 0.09,
                  ),
                );
              }),
            ),
            SizedBox(height: h * 0.02),
            SizedBox(
              width: double.infinity,
              child: GradientButton(
                onPressed: widget.talents.isEmpty ? null : _openReviewPage,
                padding: EdgeInsets.symmetric(vertical: h * 0.018),
                borderRadius: 28,
                child: Text(
                  'Write Review',
                  style: TextStyle(
                    fontSize: w * 0.042,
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
                  padding: EdgeInsets.symmetric(vertical: h * 0.018),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: Text(
                  'Maybe Later',
                  style: TextStyle(
                    fontSize: w * 0.042,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
