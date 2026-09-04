import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';

/// Shared size for bottom floating / primary action bars.
/// Matches create-audition Back / Continue.
abstract final class AppBottomActionSize {
  static const double height = 44;
  static const double radius = 22;
  static const double fontSize = 14;
  static const double iconSize = 14;
}

/// A full-width action button with the hot-red fill (#F74626).
///
/// Default height matches create-audition Back / Continue floating actions.
class GradientButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final double? height;
  final double? width;

  const GradientButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.borderRadius = AppBottomActionSize.radius,
    this.padding,
    this.height,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;
    return SizedBox(
      height: height ?? AppBottomActionSize.height,
      width: width,
      child: Material(
        color: disabled ? Colors.grey[700] : AppColors.rainbowAccent,
        borderRadius: BorderRadius.circular(borderRadius),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(borderRadius),
          child: Padding(
            padding: padding ??
                const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
            child: Center(
              child: DefaultTextStyle.merge(
                style: AppFonts.boldStyle(
                  color: Colors.white,
                  fontSize: AppBottomActionSize.fontSize,
                ),
                child: IconTheme.merge(
                  data: const IconThemeData(
                    color: Colors.white,
                    size: AppBottomActionSize.iconSize,
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small circular tick/check icon with the rainbow gradient.
class GradientTickIcon extends StatelessWidget {
  final double size;

  const GradientTickIcon({super.key, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.rainbowGradient,
      ),
      child: Icon(Icons.check, color: Colors.white, size: size * 0.65),
    );
  }
}

/// Renders child text and icons in white (replaces the former rainbow text).
class GradientColorize extends StatelessWidget {
  final Widget child;

  const GradientColorize({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return IconTheme.merge(
      data: const IconThemeData(color: Colors.white),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: child,
      ),
    );
  }
}

/// Notification / page indicator dot with the rainbow fill.
class GradientDot extends StatelessWidget {
  final double size;

  const GradientDot({super.key, this.size = 10});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.rainbowGradient103,
      ),
      child: const DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.rainbowOverlay,
        ),
      ),
    );
  }
}

/// White circular loading spinner.
class GradientCircularProgressIndicator extends StatelessWidget {
  final double strokeWidth;
  final double? size;
  final double? value;

  const GradientCircularProgressIndicator({
    super.key,
    this.strokeWidth = 4,
    this.size,
    this.value,
  });

  @override
  Widget build(BuildContext context) {
    final indicator = CircularProgressIndicator(
      strokeWidth: strokeWidth,
      value: value,
      color: Colors.white,
    );
    if (size == null) return indicator;
    return SizedBox(width: size, height: size, child: indicator);
  }
}
