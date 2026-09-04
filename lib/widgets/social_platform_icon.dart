import 'package:flutter/material.dart';

class SocialPlatformAssets {
  static const instagram = 'assets/images/social/instagramicon.png';
  static const youtube = 'assets/images/social/youtubeicon.png';
  static const twitter = 'assets/images/social/twittericon.png';
  static const facebook = 'assets/images/social/facebookicon.png';
  static const imdb = 'assets/images/social/imdbicon.png';

  static const double defaultSize = 40;
  static const double defaultRadius = 10;
}

class SocialPlatformIcon extends StatelessWidget {
  final String assetPath;
  final double size;
  final double borderRadius;

  const SocialPlatformIcon({
    super.key,
    required this.assetPath,
    this.size = SocialPlatformAssets.defaultSize,
    this.borderRadius = SocialPlatformAssets.defaultRadius,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          assetPath,
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

class SocialPlatformLinkIcon extends StatelessWidget {
  final String assetPath;
  final String label;
  final VoidCallback onTap;
  final double size;
  final double borderRadius;
  final bool showLabel;

  const SocialPlatformLinkIcon({
    super.key,
    required this.assetPath,
    required this.label,
    required this.onTap,
    this.size = SocialPlatformAssets.defaultSize,
    this.borderRadius = SocialPlatformAssets.defaultRadius,
    this.showLabel = true,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SocialPlatformIcon(
              assetPath: assetPath,
              size: size,
              borderRadius: borderRadius,
            ),
            if (showLabel) ...[
              const SizedBox(height: 6),
              SizedBox(
                width: size + 12,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: size * 0.28,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
