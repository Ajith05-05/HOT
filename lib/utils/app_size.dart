import 'package:flutter/material.dart';

/// Scales layout from the phone design size (390 x 844) to the current device.
///
/// Use on numeric literals that were designed in logical pixels:
/// - `16.w`  width, horizontal padding, horizontal gaps
/// - `16.h`  height, vertical padding, vertical gaps
/// - `14.sp` font size
/// - `24.r`  radius, icon size, circular controls
///
/// Width and height use the same width-based scale so buttons keep their
/// proportions on short and tall phones. Scale is clamped so tablets do not
/// blow up UI that already uses a max content width.
class AppSize {
  AppSize._();

  static const double designWidth = 390;
  static const double designHeight = 844;
  static const double minScale = 0.85;
  /// Do not enlarge past design size — only scale down on smaller phones.
  static const double maxScale = 1.0;

  static double _screenWidth = designWidth;
  static double _screenHeight = designHeight;
  static double _scale = 1;
  static bool ready = false;

  static double get screenWidth => _screenWidth;
  static double get screenHeight => _screenHeight;
  static double get scale => _scale;

  static void init(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    _screenWidth = size.width;
    _screenHeight = size.height;
    _scale = (_screenWidth / designWidth).clamp(minScale, maxScale);
    ready = true;
  }

  static double w(num px) => px * _scale;
  static double h(num px) => px * _scale;
  static double sp(num px) => px * _scale;
  static double r(num px) => px * _scale;

  /// Height that still tracks screen height for full-bleed areas (banners).
  static double vh(num fraction) => _screenHeight * fraction;

  /// Width that still tracks screen width for full-bleed areas.
  static double vw(num fraction) => _screenWidth * fraction;
}

extension AppSizeNum on num {
  double get w => AppSize.w(this);
  double get h => AppSize.h(this);
  double get sp => AppSize.sp(this);
  double get r => AppSize.r(this);
}
