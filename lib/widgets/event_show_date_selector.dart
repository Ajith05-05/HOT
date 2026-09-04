import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/utils/user_org_event_display.dart';

/// Horizontal chips to pick a show date (same UX as customer seat booking).
class EventShowDateSelector extends StatelessWidget {
  final List<String> dates;
  final String? selectedDate;
  final ValueChanged<String> onDateSelected;
  final EdgeInsetsGeometry padding;

  const EventShowDateSelector({
    super.key,
    required this.dates,
    required this.selectedDate,
    required this.onDateSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    if (dates.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: padding,
          child: const Text(
            'Select show date',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: padding,
            itemCount: dates.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final raw = dates[index];
              final isActive = selectedDate != null &&
                  normalizeEventDateKey(selectedDate!) ==
                      normalizeEventDateKey(raw);
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => onDateSelected(raw),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isActive
                          ? AppColors.notice.withValues(alpha: 0.25)
                          : const Color(0xFF242424),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isActive
                            ? AppColors.notice
                            : const Color(0xFF3A3A3A),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        formatEventDateChipLabel(raw, dayNumber: index + 1),
                        style: TextStyle(
                          color: isActive ? AppColors.notice : Colors.white70,
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
