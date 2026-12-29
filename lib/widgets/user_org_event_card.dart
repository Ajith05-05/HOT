import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/utils/user_org_event_display.dart';

/// Premium interactive Event Card featuring smooth morphing between:
/// - State 1 (Collapsed): Framed image top, date badge top-right, dark info panel bottom.
/// - State 2 (Expanded / Full Screen): Edge-to-edge image, animated slide-down
///   text overlay, dark gradient scrim, and radiant border glow.
class UserOrgEventCard extends StatefulWidget {
  final OrgEventModel event;
  final double width;
  final double? height;
  final FutureOr<void> Function()? onTap;
  final bool? isExpanded;
  final VoidCallback? onToggleExpand;

  const UserOrgEventCard({
    super.key,
    required this.event,
    required this.width,
    this.height,
    this.onTap,
    this.isExpanded,
    this.onToggleExpand,
  });

  @override
  State<UserOrgEventCard> createState() => _UserOrgEventCardState();
}

class _UserOrgEventCardState extends State<UserOrgEventCard>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;
  late final AnimationController _borderController;
  bool _isExpanded = false;
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.isExpanded ?? false;

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
      value: _isExpanded ? 1.0 : 0.0,
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.fastOutSlowIn,
      reverseCurve: Curves.easeInOutCubic,
    );

    // Continuous rotating gradient border animation for the selected card
    _borderController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );

    if (_isExpanded) {
      _borderController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant UserOrgEventCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isExpanded != null && widget.isExpanded != _isExpanded) {
      _applyExpansion(widget.isExpanded!);
    }
  }

  void _applyExpansion(bool expanded) {
    if (_isExpanded == expanded) return;
    setState(() {
      _isExpanded = expanded;
      if (_isExpanded) {
        _controller.forward();
        _borderController.repeat();
      } else {
        _controller.reverse().then((_) {
          if (!_isExpanded && mounted) {
            _borderController.stop();
            _borderController.reset();
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _borderController.dispose();
    super.dispose();
  }

  /// Tapping card ONLY toggles the expansion animation (does not navigate)
  void _toggleCard() {
    HapticFeedback.lightImpact();
    if (widget.onToggleExpand != null) {
      widget.onToggleExpand!();
    } else {
      _applyExpansion(!_isExpanded);
    }
  }

  /// ONLY the top-right Apple-style arrow button directly navigates without animation delay
  void _handleArrowTap() {
    HapticFeedback.mediumImpact();
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight.isFinite && constraints.maxHeight < 200) {
          return _buildCompactFallback(context);
        }

        return _buildAnimatedPortraitCard(context);
      },
    );
  }

  Widget _buildAnimatedPortraitCard(BuildContext context) {
    final cardWidth = widget.width;
    final cardHeight = widget.height ?? (cardWidth * 0.65).clamp(215.0, 260.0);
    final bannerUrl = userOrgEventBannerUrl(widget.event);
    final location = userOrgEventLocationLine(widget.event);
    final dateLine = userOrgEventDateLine(widget.event);

    final String rawDescription =
        widget.event.eventBasics?.description?.trim() ?? '';
    final String category = widget.event.eventBasics?.eventType?.trim() ?? '';
    final String descriptionText = rawDescription.isNotEmpty
        ? rawDescription
        : (location.isNotEmpty
            ? location
            : (category.isNotEmpty
                ? category
                : 'Live Concert & Stage Performance'));

    // Date badge text at top-end of image
    final String dateBadgeText =
        dateLine.isNotEmpty && dateLine != 'Date not set'
            ? dateLine
            : 'Upcoming';

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, _) {
        final t = _animation.value;

        // Image frame interpolation with uniform interior padding inside the card border
        const imageInset = 8.0;
        final imageTop = imageInset;
        final imageLeft = imageInset;
        final imageRight = imageInset;
        final imageHeight =
            lerpDouble(cardHeight * 0.53, cardHeight - (2 * imageInset), t)!;
        final imageRadius = lerpDouble(14.0, 16.0, t)!;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _toggleCard, // Card tap ONLY toggles expansion animation, does not navigate
            borderRadius: BorderRadius.circular(22),
            splashColor: Colors.white.withOpacity(0.06),
            highlightColor: Colors.transparent,
            child: Container(
              width: cardWidth,
              height: cardHeight,
              decoration: BoxDecoration(
                color: const Color(0xFF16161B),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: Color.lerp(
                    Colors.white.withOpacity(0.08),
                    Colors.transparent,
                    t,
                  )!,
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.40 + (0.25 * t)),
                    blurRadius: 14 + (6 * t),
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Expanding Banner Image
                  Positioned(
                    top: imageTop,
                    left: imageLeft,
                    right: imageRight,
                    height: imageHeight,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(imageRadius),
                      child: bannerUrl.isNotEmpty
                          ? Image.network(
                              bannerUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _imagePlaceholder(),
                            )
                          : _imagePlaceholder(),
                    ),
                  ),

                  // 2. Animated Dark Gradient Scrim (deep black mask behind event name and bottom content)
                  if (t > 0)
                    Positioned(
                      top: imageTop,
                      left: imageLeft,
                      right: imageRight,
                      height: imageHeight,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: t,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(imageRadius),
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: [0.08, 0.28, 0.50, 0.75, 1.0],
                                colors: [
                                  Colors.transparent,
                                  Color(0x73000000), // 45% black transition
                                  Color(0x73000000),
                                  Color(0x73000000),
                                  Color(0x73000000),
                                  Color(0x73000000),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // 4. Sliding Text & Info Container with dedicated bottom black mask
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    top: lerpDouble(
                        cardHeight * 0.44 + 4, cardHeight * 0.26, t)!,
                    child: Container(
                      decoration: t > 0
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: const [0.0, 0.22, 0.52, 1.0],
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withOpacity(0.65 * t),
                                  Colors.black.withOpacity(0.90 * t),
                                  Colors.black.withOpacity(0.98 * t),
                                ],
                              ),
                            )
                          : null,
                      padding: EdgeInsets.fromLTRB(
                        lerpDouble(12, 16, t)!,
                        lerpDouble(6, 8, t)!,
                        lerpDouble(12, 16, t)!,
                        lerpDouble(10, 18,
                            t)!, // Generous bottom space in full screen state
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          // Event Title (Crisp white with black backing)
                          Text(
                            widget.event.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15.5,
                              letterSpacing: -0.2,
                              shadows: t > 0.1
                                  ? [
                                      Shadow(
                                        color:
                                            Colors.black.withOpacity(0.85 * t),
                                        blurRadius: 8,
                                        offset: const Offset(0, 1.5),
                                      ),
                                    ]
                                  : null,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                          const SizedBox(height: 4),

                          // Date Badge shown below the Event Name
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7.5,
                              vertical: 3.0,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFFFFDF7A), // Radiant light gold highlight
                                  Color(0xFFE5C158), // Brand gold
                                  Color(0xFFB8860B), // Rich amber gold
                                ],
                              ),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.40),
                                width: 0.8,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.35),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1.5),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.calendar_today_rounded,
                                  size: 10,
                                  color: Color(0xFF16161B),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  dateBadgeText,
                                  style: const TextStyle(
                                    color: Color(0xFF16161B),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.1,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),

                          // Subtitle / Description Text
                          Text(
                            descriptionText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color.lerp(
                                Colors.grey[400],
                                Colors.white.withOpacity(0.90),
                                t,
                              )!,
                              fontSize: 11.5,
                              height: 1.25,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                          const SizedBox(height: 6),

                          // Bottom Row: Location Line
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 13,
                                color: Color.lerp(
                                  Colors.grey[400],
                                  const Color(0xFFFE931E),
                                  t,
                                )!,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  location.isNotEmpty
                                      ? location
                                      : descriptionText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Color.lerp(
                                      Colors.grey[400],
                                      Colors.white,
                                      t,
                                    )!,
                                    fontSize: 11.0,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 4. Moving Gradient Border on Selected / Expanded Card (50% lite opacity)
                  if (t > 0)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: t * 0.50, // 50% lite opacity
                          child: AnimatedBuilder(
                            animation: _borderController,
                            builder: (context, _) {
                              return CustomPaint(
                                painter: MovingGradientBorderPainter(
                                  animationValue: _borderController.value,
                                  strokeWidth: 1.0, // 2dp border width
                                  radius: 22.0,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),

                  // 5. Apple UI Arrow Button (Top-most Layer: Clickable in BOTH normal and focus states)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _handleArrowTap, // Direct navigation on any state click
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Color.lerp(
                                Colors.transparent,
                                const Color(0xFFFE931E),
                                t,
                              )!,
                              width: lerpDouble(0.0, 1.5, t)!,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.35 + 0.15 * t),
                                blurRadius: lerpDouble(8, 12, t)!,
                                offset: const Offset(0, 2),
                              ),
                              if (t > 0)
                                BoxShadow(
                                  color: const Color(0xFFFE931E)
                                      .withOpacity(0.40 * t),
                                  blurRadius: 8 * t,
                                  offset: const Offset(0, 1),
                                ),
                            ],
                          ),
                          child: Center(
                            child: Transform.translate(
                              offset: Offset(
                                lerpDouble(0.0, 4.0, t)!,
                                lerpDouble(0.0, -4.0, t)!,
                              ),
                              child: Icon(
                                Icons.north_east_rounded,
                                color: Color.lerp(
                                  const Color(0xFF141418),
                                  const Color(0xFFFE931E),
                                  t,
                                )!,
                                size: 19,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Compact Fallback for constrained contexts (like 16:9 carousels)
  Widget _buildCompactFallback(BuildContext context) {
    final bannerUrl = userOrgEventBannerUrl(widget.event);
    final location = userOrgEventLocationLine(widget.event);
    final dateLine = userOrgEventDateLine(widget.event);
    final String dateBadgeText =
        dateLine.isNotEmpty && dateLine != 'Date not set'
            ? dateLine
            : 'Upcoming';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onTap?.call();
        },
        borderRadius: BorderRadius.circular(16),
        splashColor: Colors.white.withOpacity(0.08),
        highlightColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withOpacity(0.08),
              width: 1.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: widget.width,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    bannerUrl.isNotEmpty
                        ? Image.network(
                            bannerUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _imagePlaceholder(),
                          )
                        : _imagePlaceholder(),

                    // 1. Full-card dark gradient scrim (matches organization card scrim)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.30, 0.60, 1.0],
                          colors: [
                            Colors.transparent,
                            const Color(0x33000000), // 20% dark
                            const Color(0x73000000), // 45% black transition
                            const Color(0x8C000000), // 55% dark
                          ],
                        ),
                      ),
                    ),

                    // 2. Dedicated Deep Black Mask behind event title and info (referencing organization card black mask)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [0.0, 0.22, 0.52, 1.0],
                            colors: [
                              Colors.transparent,
                              Color(0xA6000000), // 65% black
                              Color(0xE6000000), // 90% black
                              Color(0xFA000000), // 98% solid pitch black
                            ],
                          ),
                        ),
                        padding: const EdgeInsets.fromLTRB(12, 28, 12, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.event.displayTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                                letterSpacing: -0.2,
                                shadows: [
                                  Shadow(
                                    color: Colors.black,
                                    blurRadius: 6,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFFFDF7A),
                                        Color(0xFFE5C158),
                                        Color(0xFFB8860B),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black45,
                                        blurRadius: 4,
                                        offset: Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    dateBadgeText,
                                    style: const TextStyle(
                                      color: Color(0xFF16161B),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    location,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black87,
                                          blurRadius: 4,
                                          offset: Offset(0, 1),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      color: const Color(0xFF222227),
      alignment: Alignment.center,
      child: const Icon(Icons.image_outlined, color: Colors.white24, size: 36),
    );
  }
}

/// Custom painter for a continuously moving / rotating gradient border
/// along the rounded rectangle perimeter of the selected card.
/// Features the signature Google Gemini color palette blended with deep black
/// and a 2dp stroke width.
class MovingGradientBorderPainter extends CustomPainter {
  final double animationValue; // 0.0 to 1.0
  final double strokeWidth;
  final double radius;
  final List<Color>? colors;

  const MovingGradientBorderPainter({
    required this.animationValue,
    this.strokeWidth = 2.0, // 2dp border width
    this.radius = 22.0,
    this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final halfStroke = strokeWidth / 2;
    final rect = Rect.fromLTWH(
      halfStroke,
      halfStroke,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(math.max(0, radius - halfStroke)),
    );

    // Continuous 360-degree rotation angle
    final angle = animationValue * 2 * math.pi;

    // Google Gemini luminous spectrum blended with deep black for the signature orbiting beam effect
    final gradientColors = colors ??
        const [
          Color(0xFF000000), // Deep Black
          Color(0xFF000000), // Deep Black (contrast zone)
          Color(0xFF1A73E8), // Gemini Electric Blue
          Color(0xFF00E5FF), // Gemini Cyan / Aqua
          Color(0xFF9C27B0), // Gemini Violet / Purple
          Color(0xFFFF3B80), // Gemini Coral / Neon Pink
          Color(0xFFFFB300), // Gemini Warm Amber highlight
          Color(0xFF1A73E8), // Gemini Blue trailing edge
          Color(0xFF000000), // Deep Black
          Color(0xFF000000), // Deep Black
        ];

    final sweepGradient = SweepGradient(
      center: Alignment.center,
      colors: gradientColors,
      transform: GradientRotation(angle),
    );

    // 1. Subtle perimeter neon glow
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 2.2
      ..shader = sweepGradient.createShader(rect)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5);
    canvas.drawRRect(rrect, glowPaint);

    // 2. Crisp 2dp foreground stroke
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = sweepGradient.createShader(rect);
    canvas.drawRRect(rrect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant MovingGradientBorderPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.radius != radius ||
        oldDelegate.colors != colors;
  }
}
