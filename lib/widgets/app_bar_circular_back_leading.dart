import 'package:flutter/material.dart';

/// Dark rounded-square back control used in app bars and headers.
class AppBarCircularBackLeading extends StatelessWidget {
  const AppBarCircularBackLeading({
    super.key,
    required this.onTap,
    this.leftInset = 8,
    this.size = 44,
  });

  final VoidCallback onTap;
  final double leftInset;
  final double size;

  static double leadingWidth(double screenWidth) =>
      (screenWidth * 0.18).clamp(56.0, 72.0);

  static const Color _fill = Color(0xFF1B1B1D);
  static const Color _icon = Color(0xFFE8E8E8);

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.28);
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: leftInset),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Ink(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: _fill,
                borderRadius: radius,
              ),
              child: Icon(
                Icons.chevron_left,
                color: _icon,
                size: size * 0.62,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
