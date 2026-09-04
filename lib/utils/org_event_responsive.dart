import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:house_of_talent/screens/organization/widgets/concert_event_form_widgets.dart';

/// Same breakpoint as register / legacy event screens.
bool orgEventIsTablet(double screenWidth) => screenWidth > 600;

/// Tablet portrait or landscape — center content like [CreateEventScreen].
bool orgEventUseConstrainedLayout(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  return orgEventIsTablet(width) || concertIsLandscape(context);
}

/// Matches create-event body cap (640px) on tablet / landscape.
double orgEventMaxContentWidth(
  BuildContext context, {
  double max = 640,
}) {
  if (!orgEventUseConstrainedLayout(context)) return double.infinity;
  return max;
}

/// Full-width list card inside the responsive column.
double orgEventListCardWidth(BuildContext context) {
  final screenWidth = MediaQuery.sizeOf(context).width;
  final maxW = orgEventMaxContentWidth(context);
  if (maxW.isFinite) return maxW - 32;
  return screenWidth - screenWidth * 0.09;
}

/// Home / carousel card width on phone vs tablet.
double orgEventCarouselCardWidth(BuildContext context) {
  final screenWidth = MediaQuery.sizeOf(context).width;
  if (orgEventIsTablet(screenWidth)) {
    return math.min(screenWidth * 0.36, 360);
  }
  return screenWidth * 0.72;
}

double orgEventDetailBannerHeight(BuildContext context) {
  final screenWidth = MediaQuery.sizeOf(context).width;
  if (orgEventUseConstrainedLayout(context)) {
    final contentW = math.min(screenWidth, orgEventMaxContentWidth(context));
    return math.min(contentW * (9 / 21), 280);
  }
  return screenWidth * (9 / 21);
}

EdgeInsets orgEventListPadding(
  BuildContext context, {
  double bottom = 24,
}) {
  final screenWidth = MediaQuery.sizeOf(context).width;
  final horizontal =
      orgEventIsTablet(screenWidth) ? 16.0 : screenWidth * 0.045;
  return EdgeInsets.fromLTRB(horizontal, 8, horizontal, bottom);
}

/// Centers event list / detail scroll content on tablet and landscape.
class OrgEventResponsiveBody extends StatelessWidget {
  final Widget child;
  final double maxContentWidth;

  const OrgEventResponsiveBody({
    super.key,
    required this.child,
    this.maxContentWidth = 640,
  });

  @override
  Widget build(BuildContext context) {
    final maxW = orgEventMaxContentWidth(
      context,
      max: maxContentWidth,
    );
    if (!maxW.isFinite) return child;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW),
        child: child,
      ),
    );
  }
}
