import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';

/// Full-width banner carousel for user event detail (not in app bar).
class UserEventBannerCarousel extends StatefulWidget {
  final List<String> imageUrls;
  final double height;
  final void Function(int index)? onOpenGallery;

  const UserEventBannerCarousel({
    super.key,
    required this.imageUrls,
    required this.height,
    this.onOpenGallery,
  });

  @override
  State<UserEventBannerCarousel> createState() =>
      _UserEventBannerCarouselState();
}

class _UserEventBannerCarouselState extends State<UserEventBannerCarousel> {
  late final PageController _pageController;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.imageUrls;
    if (urls.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: Container(
          color: const Color(0xFF252525),
          alignment: Alignment.center,
          child:
              const Icon(Icons.image_outlined, color: Colors.white24, size: 48),
        ),
      );
    }

    return SizedBox(
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: urls.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, index) {
              return GestureDetector(
                onTap: widget.onOpenGallery == null
                    ? null
                    : () => widget.onOpenGallery!(index),
                child: Image.network(
                  urls[index],
                  fit: BoxFit.cover,
                  width: double.infinity,
                  errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xFF252525),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white24,
                      size: 40,
                    ),
                  ),
                ),
              );
            },
          ),
          if (urls.length > 1)
            Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(urls.length, (i) {
                  final active = i == _page;
                  return Container(
                    width: active ? 18 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: active
                          ? AppColors.notice
                          : Colors.white.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }
}
