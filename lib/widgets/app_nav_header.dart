import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/profile/profile_screen.dart';
import 'package:house_of_talent/screens/notifications/notification_screen.dart';
import 'package:house_of_talent/services/notifications/notification_storage_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/hot_logo.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';

/// Shared header for bottom-nav tab pages: HOT logo, notifications, profile.
class AppNavHeader extends ConsumerWidget {
  const AppNavHeader({
    super.key,
    this.includeTopInset = true,
    this.profileImageUrl,
  });

  /// When false, skip status-bar padding (parent already has [SafeArea]).
  final bool includeTopInset;

  /// Optional override (organization logo, etc.).
  final String? profileImageUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isTablet = screenWidth > 600;
    final watched = ref.watch(profileImageProvider);
    final override = profileImageUrl?.trim() ?? '';
    final image = override.isNotEmpty ? override : (watched ?? '').trim();

    final bar = ColoredBox(
      color: AppColors.homeGradientBottom,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          screenWidth * 0.04,
          includeTopInset ? screenWidth * 0.04 : screenWidth * 0.02,
          screenWidth * 0.04,
          screenWidth * 0.02,
        ),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: HotHeaderLogo(height: isTablet ? 56 : 44),
              ),
            ),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const NotificationScreen(),
                  ),
                );
              },
              behavior: HitTestBehavior.opaque,
              child: Stack(
                children: [
                  Container(
                    padding: EdgeInsets.all(isTablet ? 14 : screenWidth * 0.03),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1B1D),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.notifications_outlined,
                      color: Colors.white,
                      size: isTablet ? 28 : screenWidth * 0.06,
                    ),
                  ),
                  ValueListenableBuilder<List<Map<String, dynamic>>>(
                    valueListenable:
                        NotificationStorageService.notificationsNotifier,
                    builder: (context, notifications, _) {
                      final hasUnread =
                          notifications.any((n) => n['isRead'] != true);
                      if (!hasUnread && notifications.isNotEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Positioned(
                        right: isTablet ? 8 : screenWidth * 0.02,
                        top: isTablet ? 8 : screenWidth * 0.02,
                        child: GradientDot(
                          size: isTablet ? 10 : screenWidth * 0.025,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            SizedBox(width: isTablet ? 14 : screenWidth * 0.03),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ProfileScreen(),
                  ),
                );
              },
              child: ProfileImageWidget(
                imageUrl: image.isNotEmpty ? image : null,
                assetPath: image.isEmpty ? 'assets/images/profile.png' : null,
                size: isTablet ? 56 : screenWidth * 0.12,
                borderColor: AppColors.rainbowAccent,
                borderWidth: 2,
              ),
            ),
          ],
        ),
      ),
    );

    if (!includeTopInset) return bar;

    return ColoredBox(
      color: AppColors.homeGradientBottom,
      child: Padding(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: bar,
      ),
    );
  }
}
