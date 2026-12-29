import 'dart:io';
import 'package:flutter/material.dart';

import 'package:house_of_talent/widgets/gradient_button.dart';
/// A common widget for displaying profile images with round borders.
/// This widget can handle images from network URLs, local assets, or file paths.
///
/// Usage examples:
/// ```dart
/// // Network image
/// ProfileImageWidget(
///   imageUrl: 'https://example.com/image.jpg',
///   size: 100,
/// )
///
/// // Asset image
/// ProfileImageWidget(
///   assetPath: 'assets/images/profile.png',
///   size: 100,
/// )
///
/// // File image
/// ProfileImageWidget(
///   imageFile: File('/path/to/image.jpg'),
///   size: 100,
/// )
///
/// // With border
/// ProfileImageWidget(
///   imageUrl: 'https://example.com/image.jpg',
///   size: 100,
///   borderColor: Colors.orange,
///   borderWidth: 2,
/// )
/// ```
class ProfileImageWidget extends StatelessWidget {
  /// Network URL of the image
  final String? imageUrl;

  /// Asset path of the image
  final String? assetPath;

  /// File object containing the image
  final File? imageFile;

  /// Size of the widget (both width and height)
  final double size;

  /// Border color (optional)
  final Color? borderColor;

  /// Border width (optional, defaults to 0)
  final double borderWidth;

  /// Background color when no image is available
  final Color? backgroundColor;

  /// Icon to show when no image is available
  final IconData placeholderIcon;

  /// Icon color for placeholder
  final Color? placeholderIconColor;

  /// Whether to use circular shape (true) or rounded square (false)
  final bool isCircular;

  /// Border radius for rounded square (only used when isCircular is false)
  final double borderRadius;

  /// Auto-adapt compact avatars on tablets.
  final bool autoTabletAdapt;

  /// How the image should be inscribed into the box (defaults to BoxFit.cover)
  final BoxFit fit;

  const ProfileImageWidget({
    Key? key,
    this.imageUrl,
    this.assetPath,
    this.imageFile,
    required this.size,
    this.borderColor,
    this.borderWidth = 0,
    this.backgroundColor,
    this.placeholderIcon = Icons.person,
    this.placeholderIconColor,
    this.isCircular = true,
    this.borderRadius = 12,
    this.autoTabletAdapt = true,
    this.fit = BoxFit.cover,
  }) : super(key: key);

  double _resolvedSize(BuildContext context) {
    if (!autoTabletAdapt) return size;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isTablet = screenWidth > 600;
    if (!isTablet) return size;
    // Keep compact circular avatars balanced on tablets.
    if (isCircular && size <= 90) {
      return size.clamp(44.0, 64.0);
    }
    return size;
  }

  @override
  Widget build(BuildContext context) {
    final resolvedSize = _resolvedSize(context);
    // Determine which image source to use
    ImageProvider? imageProvider;

    if (imageUrl != null && imageUrl!.isNotEmpty) {
      imageProvider = NetworkImage(imageUrl!);
    } else if (assetPath != null && assetPath!.isNotEmpty) {
      imageProvider = AssetImage(assetPath!);
    } else if (imageFile != null) {
      imageProvider = FileImage(imageFile!);
    } else {
      imageProvider = const AssetImage('assets/images/placeholder.png');
    }

    return Container(
      width: resolvedSize,
      height: resolvedSize,
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.grey[800],
        shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircular ? null : BorderRadius.circular(borderRadius),
        border: borderWidth > 0 && borderColor != null
            ? Border.all(
                color: Colors.white,
                width: 1,
              )
            : null,
        image: DecorationImage(
          image: imageProvider,
          fit: fit,
        ),
      ),
    );
  }
}

/// A variant of ProfileImageWidget that shows a loading indicator while loading
/// network images and handles errors gracefully.
class ProfileImageWidgetWithLoading extends StatelessWidget {
  /// Network URL of the image
  final String? imageUrl;

  /// Asset path of the image
  final String? assetPath;

  /// File object containing the image
  final File? imageFile;

  /// Size of the widget (both width and height)
  final double size;

  /// Border color (optional)
  final Color? borderColor;

  /// Border width (optional, defaults to 0)
  final double borderWidth;

  /// Background color when no image is available
  final Color? backgroundColor;

  /// Icon to show when no image is available
  final IconData placeholderIcon;

  /// Icon color for placeholder
  final Color? placeholderIconColor;

  /// Whether to use circular shape (true) or rounded square (false)
  final bool isCircular;

  /// Border radius for rounded square (only used when isCircular is false)
  final double borderRadius;

  /// Auto-adapt compact avatars on tablets.
  final bool autoTabletAdapt;

  const ProfileImageWidgetWithLoading({
    Key? key,
    this.imageUrl,
    this.assetPath,
    this.imageFile,
    required this.size,
    this.borderColor,
    this.borderWidth = 0,
    this.backgroundColor,
    this.placeholderIcon = Icons.person,
    this.placeholderIconColor,
    this.isCircular = true,
    this.borderRadius = 12,
    this.autoTabletAdapt = true,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final resolvedSize = ProfileImageWidget(
      size: size,
      isCircular: isCircular,
      autoTabletAdapt: autoTabletAdapt,
    )._resolvedSize(context);
    // If using network image, show loading indicator
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      return Container(
        width: resolvedSize,
        height: resolvedSize,
        decoration: BoxDecoration(
          color: backgroundColor ?? Colors.grey[800],
          shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: isCircular ? null : BorderRadius.circular(borderRadius),
          border: borderWidth > 0 && borderColor != null
              ? Border.all(
                  color: borderColor!,
                  width: borderWidth,
                )
              : null,
        ),
        child: ClipRRect(
          borderRadius: isCircular
              ? BorderRadius.circular(resolvedSize / 2)
              : BorderRadius.circular(borderRadius),
          child: Image.network(
            imageUrl!,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Center(
                child: GradientCircularProgressIndicator(
                  value: loadingProgress.expectedTotalBytes != null
                      ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                      : null,
                  strokeWidth: 2,
                ),
              );
            },
            errorBuilder: (context, error, stackTrace) {
              return Image.asset(
                'assets/images/placeholder.png',
                fit: BoxFit.cover,
              );
            },
          ),
        ),
      );
    }

    // For asset or file images, use the simpler version
    return ProfileImageWidget(
      imageUrl: imageUrl,
      assetPath: assetPath,
      imageFile: imageFile,
      size: size,
      borderColor: borderColor,
      borderWidth: borderWidth,
      backgroundColor: backgroundColor,
      placeholderIcon: placeholderIcon,
      placeholderIconColor: placeholderIconColor,
      isCircular: isCircular,
      borderRadius: borderRadius,
      autoTabletAdapt: autoTabletAdapt,
    );
  }
}
