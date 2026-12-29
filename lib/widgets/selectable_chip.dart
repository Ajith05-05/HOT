import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';

/// Pill tab / category chip.
///
/// Selected: white title, rainbow gradient border, dark fill.
/// Unselected: grey title, solid dark-grey fill, no border.
class SelectableChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Widget? trailing;

  /// 0–1 selection amount. When set, the chip follows this value instead of
  /// snapping with [isSelected] (used to sync with TabBarView slides).
  final double? selectionProgress;

  const SelectableChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    this.borderRadius = 999,
    this.trailing,
    this.selectionProgress,
  });

  static const Color _unselectedFill = Color(0xFF2A2A2A);
  static const Color _selectedFill = Color(0xFF131313);
  static const Color _unselectedText = Color(0xFF9E9E9E);
  static const double _borderWidth = 1.5;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isTablet = screenWidth > 600;
    final resolvedPadding = isTablet
        ? const EdgeInsets.symmetric(horizontal: 18, vertical: 9)
        : padding;
    final resolvedFontSize = isTablet ? 15.0 : 13.0;
    final radius = BorderRadius.circular(
      isTablet ? borderRadius + 4 : borderRadius,
    );
    final t = (selectionProgress ?? (isSelected ? 1.0 : 0.0)).clamp(0.0, 1.0);
    final selected = t > 0.5;
    final fill = Color.lerp(_unselectedFill, _selectedFill, t)!;
    final textColor = Color.lerp(_unselectedText, Colors.white, t)!;
    final Gradient? borderGradient = t <= 0
        ? null
        : LinearGradient(
            colors: AppColors.rainbowGradient.colors
                .map((c) => Color.lerp(_unselectedFill, c, t)!)
                .toList(),
            stops: AppColors.rainbowGradient.stops,
          );

    final chip = Container(
      padding: const EdgeInsets.all(_borderWidth),
      decoration: BoxDecoration(
        gradient: borderGradient,
        color: borderGradient == null ? _unselectedFill : null,
        borderRadius: radius,
      ),
      child: Container(
        padding: resolvedPadding,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: radius,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: screenWidth * 0.88),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    fontSize: resolvedFontSize,
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );

    return GestureDetector(
      onTap: onTap,
      child: selectionProgress != null
          ? chip
          : AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(_borderWidth),
              decoration: BoxDecoration(
                gradient: isSelected ? AppColors.rainbowGradient : null,
                color: isSelected ? null : _unselectedFill,
                borderRadius: radius,
              ),
              child: Container(
                padding: resolvedPadding,
                decoration: BoxDecoration(
                  color: isSelected ? _selectedFill : _unselectedFill,
                  borderRadius: radius,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: screenWidth * 0.88),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isSelected ? Colors.white : _unselectedText,
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.w500,
                            fontSize: resolvedFontSize,
                          ),
                        ),
                      ),
                      if (trailing != null) ...[
                        const SizedBox(width: 8),
                        trailing!,
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
