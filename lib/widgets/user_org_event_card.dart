import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/utils/user_org_event_display.dart';

/// 16:9 card — details overlaid bottom-left on image with dark scrim for readability.
class UserOrgEventCard extends StatelessWidget {
  final OrgEventModel event;
  final double width;
  final VoidCallback? onTap;

  const UserOrgEventCard({
    super.key,
    required this.event,
    required this.width,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bannerUrl = userOrgEventBannerUrl(event);
    final location = userOrgEventLocationLine(event);
    final dateLine = userOrgEventDateLine(event);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: width,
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
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.35),
                          Colors.black.withValues(alpha: 0.82),
                        ],
                        stops: const [0.45, 0.72, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            event.displayTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 13,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          // const SizedBox(height: 2),
                          // Row(
                          //   children: [
                          //     Icon(
                          //       Icons.calendar_today_outlined,
                          //       size: 12,
                          //       color: AppColors.notice.withValues(alpha: 0.95),
                          //     ),
                          //     const SizedBox(width: 4),
                          //     Expanded(
                          //       child: Text(
                          //         dateLine,
                          //         maxLines: 1,
                          //         overflow: TextOverflow.ellipsis,
                          //         style: const TextStyle(
                          //           color: AppColors.notice,
                          //           fontSize: 11,
                          //           fontWeight: FontWeight.w600,
                          //         ),
                          //       ),
                          //     ),
                          //   ],
                          // ),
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
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      color: const Color(0xFF252525),
      alignment: Alignment.center,
      child: const Icon(Icons.image_outlined, color: Colors.white24, size: 36),
    );
  }
}
