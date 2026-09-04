import 'dart:math' as math;

/// Same breakpoint as the rest of the app’s “tablet” layout.
bool registerIsTablet(double screenWidth) => screenWidth > 600;

/// Reference width (~phone) for turning legacy px into width fractions.
const double registerLayoutRefWidth = 390;

/// Phone: `screenWidth * widthFraction`. Tablet: same, capped for readability.
double registerFont(
  double screenWidth,
  double widthFraction, {
  double maxOnTablet = 22,
}) {
  final v = screenWidth * widthFraction;
  if (!registerIsTablet(screenWidth)) return v;
  return math.min(v, maxOnTablet);
}

/// Legacy nominal px at [registerLayoutRefWidth] → scaled font, capped on tablet.
double registerFontFromPx(
  double screenWidth,
  double pxAtRef, {
  double maxOnTablet = 22,
}) {
  return registerFont(
    screenWidth,
    pxAtRef / registerLayoutRefWidth,
    maxOnTablet: maxOnTablet,
  );
}

double registerIconSize(
  double screenWidth,
  double widthFraction, {
  double maxOnTablet = 28,
}) {
  final v = screenWidth * widthFraction;
  if (!registerIsTablet(screenWidth)) return v;
  return math.min(v, maxOnTablet);
}

/// Horizontal padding for full-screen register forms (user / talent / PR).
double registerFormHorizontalPadding(double screenWidth) {
  if (!registerIsTablet(screenWidth)) return screenWidth * 0.08;
  return math.min(screenWidth * 0.14, 160);
}

/// Organization wizard uses a slightly tighter phone gutter.
double registerOrgHorizontalPadding(double screenWidth) {
  if (!registerIsTablet(screenWidth)) return screenWidth * 0.055;
  return math.min(screenWidth * 0.12, 160);
}

double registerProfileImageDiameter(
  double screenWidth, {
  required double phoneFraction,
}) {
  final raw = screenWidth * phoneFraction;
  if (!registerIsTablet(screenWidth)) return raw;
  return math.min(raw * 0.72, 300);
}

double registerOtpCellExtent(
  double screenWidth,
  double phoneFraction, {
  double maxOnTablet = 56,
}) {
  final v = screenWidth * phoneFraction;
  if (!registerIsTablet(screenWidth)) return v;
  return math.min(v, maxOnTablet);
}
