import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class TalentCardShimmer extends StatelessWidget {
  const TalentCardShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: const Color(0xFF1A1A1A),
      highlightColor: Colors.grey[800]!,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double width = constraints.maxWidth;
          final double height = constraints.maxHeight;

          return Container(
            decoration: BoxDecoration(
              color: Colors.grey[900],
              borderRadius: BorderRadius.circular(20),
            ),
            padding: EdgeInsets.all(height * 0.05),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      color: Colors.grey[850],
                    ),
                  ),
                ),
                SizedBox(height: height * 0.08),
                Container(
                  height: height * 0.08,
                  width: width * 0.6,
                  decoration: BoxDecoration(
                    color: Colors.grey[850],
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                SizedBox(height: height * 0.05),
                Container(
                  height: height * 0.07,
                  width: width * 0.4,
                  decoration: BoxDecoration(
                    color: Colors.grey[850],
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class TalentListingSchimmer extends StatelessWidget {
  final double screenWidth;

  const TalentListingSchimmer({
    super.key,
    required this.screenWidth,
  });

  @override
  Widget build(BuildContext context) {
    const cardRadius = 14.0;
    final isTablet = screenWidth > 600;
    final shimmerHPad = isTablet ? 20.0 : screenWidth * 0.028;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF171A1F),
        borderRadius: BorderRadius.circular(cardRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 100,
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(cardRadius - 2),
                    child: const ShimmerWidget.rectangular(
                      height: double.infinity,
                      width: double.infinity,
                      borderRadius: cardRadius,
                    ),
                  ),
                  const Positioned(
                    top: 6,
                    right: 6,
                    child: ShimmerWidget.rectangular(
                      height: 22,
                      width: 52,
                      borderRadius: 16,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: shimmerHPad),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerWidget.rectangular(
                    height: 16,
                    width: 100,
                    borderRadius: 6,
                  ),
                  SizedBox(height: 8),
                  ShimmerWidget.rectangular(
                    height: 12,
                    width: 88,
                    borderRadius: 6,
                  ),
                  SizedBox(height: 8),
                  ShimmerWidget.rectangular(
                    height: 10,
                    width: 128,
                    borderRadius: 6,
                  ),
                  SizedBox(height: 5),
                  ShimmerWidget.rectangular(
                    height: 10,
                    width: 116,
                    borderRadius: 6,
                  ),
                ],
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

class TalentDetailHeaderShimmer extends StatelessWidget {
  const TalentDetailHeaderShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Shimmer.fromColors(
      baseColor: const Color(0xFF1A1A1A),
      highlightColor: Colors.grey[800]!,
      child: Container(
        height: size.height * 0.5,
        decoration: const BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(30),
            bottomRight: Radius.circular(30),
          ),
        ),
      ),
    );
  }
}

Widget shimmerLine(
    {required double width, required double height, double borderRadius = 8}) {
  return Shimmer.fromColors(
    baseColor: const Color(0xFF1A1A1A),
    highlightColor: Colors.grey[800]!,
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    ),
  );
}

class ShimmerWidget extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;

  const ShimmerWidget.rectangular({
    super.key,
    required this.height,
    this.width = double.infinity,
    this.borderRadius = 8,
  });

  const ShimmerWidget.circular({
    super.key,
    required this.width,
    required this.height,
  }) : borderRadius = width / 2;

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: const Color(0xFF1A1A1A),
      highlightColor: Colors.grey[800]!,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      ),
    );
  }
}

class EventCardShimmer extends StatelessWidget {
  final double screenWidth;
  final double screenHeight;

  const EventCardShimmer({
    super.key,
    required this.screenWidth,
    required this.screenHeight,
  });

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: const Color(0xFF1A1A1A),
      highlightColor: Colors.grey[800]!,
      child: Container(
        margin: EdgeInsets.only(bottom: screenHeight * 0.02),
        padding: EdgeInsets.all(screenWidth * 0.04),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(screenWidth * 0.04),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: screenWidth * 0.12,
                  height: screenWidth * 0.12,
                  decoration: BoxDecoration(
                    color: Colors.grey[850],
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(width: screenWidth * 0.03),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: screenHeight * 0.015,
                        width: screenWidth * 0.3,
                        decoration: BoxDecoration(
                          color: Colors.grey[850],
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      SizedBox(height: screenHeight * 0.005),
                      Container(
                        height: screenHeight * 0.02,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.grey[850],
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      SizedBox(height: screenHeight * 0.005),
                      Container(
                        height: screenHeight * 0.018,
                        width: screenWidth * 0.25,
                        decoration: BoxDecoration(
                          color: Colors.grey[850],
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: screenHeight * 0.025,
                  width: screenWidth * 0.15,
                  decoration: BoxDecoration(
                    color: Colors.grey[850],
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
            SizedBox(height: screenHeight * 0.015),
            Container(
              height: 1,
              color: Colors.grey[850],
            ),
            SizedBox(height: screenHeight * 0.015),
            Row(
              children: [
                Container(
                  width: screenWidth * 0.1,
                  height: screenWidth * 0.1,
                  decoration: BoxDecoration(
                    color: Colors.grey[850],
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(width: screenWidth * 0.03),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: screenHeight * 0.018,
                        width: screenWidth * 0.3,
                        decoration: BoxDecoration(
                          color: Colors.grey[850],
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      SizedBox(height: screenHeight * 0.005),
                      Container(
                        height: screenHeight * 0.015,
                        width: screenWidth * 0.2,
                        decoration: BoxDecoration(
                          color: Colors.grey[850],
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: screenWidth * 0.05,
                  height: screenWidth * 0.05,
                  decoration: BoxDecoration(
                    color: Colors.grey[850],
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
