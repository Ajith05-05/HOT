import 'package:flutter/material.dart';

/// In-app header mark: HOT wordmark + HOUSE OF TALENT.
class HotHeaderLogo extends StatelessWidget {
  const HotHeaderLogo({
    super.key,
    this.height,
  });

  final double? height;

  static const String assetPath = 'assets/images/logo_inside_app.png';

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      height: height ?? 44,
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      filterQuality: FilterQuality.high,
    );
  }
}
