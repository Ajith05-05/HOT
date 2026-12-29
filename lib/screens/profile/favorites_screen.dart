import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/providers/favorites_provider.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';

/// Displays the logged-in user's saved favorite talents.
class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key});

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref.read(favoriteTalentsProvider.notifier).load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final favorites = ref.watch(favoriteTalentsProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        toolbarHeight:
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
        elevation: 0,
        backgroundColor: Colors.transparent,
        leadingWidth: AppBarCircularBackLeading.leadingWidth(screenWidth),
        centerTitle: true,
        title: Text(
          'Favorites',
          style: TextStyle(
            color: Colors.white,
            fontSize: isTablet ? screenWidth * 0.04 : screenWidth * 0.055,
            fontWeight: FontWeight.bold,
          ),
          textScaler: const TextScaler.linear(1.0),
        ),
        leading: AppBarCircularBackLeading(
          onTap: () => Navigator.pop(context),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: favorites.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF74626)
                                .withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.favorite_border_rounded,
                            color: Color(0xFFF74626),
                            size: 34,
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'No favorite talents yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          textScaler: TextScaler.linear(1.0),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tap the heart icon on any talent profile to save them here for quick access.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14,
                            height: 1.4,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ],
                    ),
                  ),
                )
              : Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isTablet ? 720 : double.infinity,
                    ),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: favorites.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final talent = favorites[index];
                        final subtitleParts = [
                          if (talent.category.isNotEmpty) talent.category,
                          if (talent.city.isNotEmpty) talent.city,
                        ];

                        return InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TalentDetailScreen(
                                  talentId: talent.id,
                                ),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1A1A22),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(
                                    width: 58,
                                    height: 58,
                                    child: ProfileImageWidget(
                                      imageUrl: talent.profileImage,
                                      size: 58,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        talent.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        textScaler: const TextScaler.linear(1.0),
                                      ),
                                      if (subtitleParts.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          subtitleParts.join(' • '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.grey[400],
                                            fontSize: 12.5,
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Remove from favorites',
                                  onPressed: () async {
                                    await ref
                                        .read(favoriteTalentsProvider.notifier)
                                        .remove(talent.id);
                                    if (!context.mounted) return;
                                    AppMessenger.showSnackBar(
                                      context,
                                      SnackBar(
                                        content: Text(
                                          '${talent.name} removed from Favorites',
                                        ),
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.favorite_rounded,
                                    color: Color(0xFFFF3366),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
