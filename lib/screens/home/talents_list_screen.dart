import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';
import 'package:house_of_talent/screens/feed/feed_screen.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/widgets/shimmer_widgets.dart';
import 'dart:ui';

class TalentsListScreen extends StatelessWidget {
  final String title;
  final List<Map<String, dynamic>> talents;
  final bool isLoading;

  const TalentsListScreen({
    super.key,
    required this.title,
    required this.talents,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    final isTablet = screenWidth > 600;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header with back button
              Padding(
                padding: EdgeInsets.all(screenWidth * 0.04),
                child: Row(
                  children: [
                    Center(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: EdgeInsets.all(screenWidth * 0.03),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1B1B1D),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.chevron_left,
                            color: Color(0xFFE8E8E8),
                            size: 27,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: screenWidth * 0.04),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.05,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                  ],
                ),
              ),

              // Talents grid
              Expanded(
                child: isLoading
                    ? Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                          vertical: screenHeight * 0.02,
                        ),
                        child: GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: screenWidth * 0.04,
                            mainAxisSpacing: screenHeight * 0.02,
                            childAspectRatio: 0.75,
                          ),
                          itemCount: 6,
                          itemBuilder: (context, index) {
                            return TalentListingSchimmer(
                                screenWidth: screenWidth);
                          },
                        ),
                      )
                    : talents.isEmpty
                        ? Center(
                            child: Text(
                              'No talents available',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenWidth * 0.045,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                          )
                        : GridView.builder(
                            padding: EdgeInsets.symmetric(
                              horizontal: screenWidth * 0.04,
                              // vertical: screenHeight * 0.02,
                            ),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: isTablet ? 3 : 2,
                              crossAxisSpacing: isTablet
                                  ? screenWidth * 0.02
                                  : screenWidth * 0.03,
                              mainAxisSpacing: isTablet
                                  ? screenWidth * 0.02
                                  : screenWidth * 0.03,
                              childAspectRatio: isTablet ? 0.7 : 0.65,
                            ),
                            itemCount: talents.length,
                            itemBuilder: (context, index) {
                              final talent = talents[index];
                              return TalentCard(
                                talent: TalentModel.fromJson(talent, 0),
                                screenWidth: screenWidth,
                                screenHeight: screenHeight,
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTalentCard(
    BuildContext context,
    Map<String, dynamic> talent,
    double screenWidth,
    double screenHeight,
  ) {
    final name = talent['name'] ?? 'Unknown';
    final category = _getCategory(talent);

    String? imageUrl;
    if (talent['assets'] != null && talent['assets'] is List) {
      final assets = talent['assets'] as List;
      if (assets.isNotEmpty && assets[0]['image_source'] != null) {
        imageUrl = assets[0]['image_source'];
      }
    }

    int likeCount = 90;
    if (talent['like_count'] != null) {
      likeCount = talent['like_count'] is int
          ? talent['like_count']
          : int.tryParse(talent['like_count'].toString()) ?? 90;
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TalentDetailScreen(
              talentId: talent['id'],
            ),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.grey[900]?.withOpacity(0.3),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Background image
              imageUrl != null
                  ? Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Image.asset(
                          'assets/images/placeholder.png',
                          fit: BoxFit.cover,
                        );
                      },
                    )
                  : Image.asset(
                      'assets/images/placeholder.png',
                      fit: BoxFit.cover,
                    ),

              // Gradient overlay
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: screenHeight * 0.15,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.8),
                      ],
                    ),
                  ),
                ),
              ),

              // Like badge
              Positioned(
                top: screenHeight * 0.01,
                right: screenWidth * 0.02,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.02,
                    vertical: screenHeight * 0.005,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.favorite,
                        color: Colors.red,
                        size: 14,
                      ),
                      SizedBox(width: screenWidth * 0.01),
                      Text(
                        likeCount.toString(),
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: screenWidth * 0.03,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ],
                  ),
                ),
              ),

              // Talent info
              Positioned(
                bottom: screenHeight * 0.015,
                left: screenWidth * 0.03,
                right: screenWidth * 0.03,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.045,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    SizedBox(height: screenHeight * 0.002),
                    Text(
                      category,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: screenWidth * 0.032,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getCategory(Map<String, dynamic> talent) {
    if (talent['categorynames'] != null && talent['categorynames'] is List) {
      final categories = talent['categorynames'] as List;
      if (categories.isNotEmpty && categories[0]['name'] != null) {
        return categories[0]['name'];
      }
    }
    return 'Host';
  }
}
