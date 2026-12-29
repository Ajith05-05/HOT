import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/audition_model.dart';
import 'package:house_of_talent/models/org_user_model.dart';
import 'package:house_of_talent/providers/audition_provider.dart';
import 'package:house_of_talent/providers/org_user_provider.dart';
import 'package:house_of_talent/screens/feed/feed_screen.dart';
import 'package:house_of_talent/screens/organization/create_audition_screen.dart';
import 'package:house_of_talent/screens/organization/my_managers.dart';
import 'package:house_of_talent/screens/organization/org_auditions_screen.dart';
import 'package:house_of_talent/widgets/create_new_bottom_sheet.dart';
import 'package:house_of_talent/screens/organization/org_audition_detail_screen.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/notifications/notification_service.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:shimmer/shimmer.dart';

class OrganizationHomeScreen extends ConsumerStatefulWidget {
  final void Function(int tabIndex)? onNavigateToTab;
  const OrganizationHomeScreen({super.key, this.onNavigateToTab});

  @override
  ConsumerState<OrganizationHomeScreen> createState() =>
      _OrganizationHomeScreenState();
}

class _OrganizationHomeScreenState
    extends ConsumerState<OrganizationHomeScreen> {
  bool _isFetching = false;
  List<Audition>? _lastAuditions;
  List<_ActivityData> _cachedActivities = const [];
  Audition? _cachedFeaturedAudition;
  int _cachedRolesFilled = 0;
  int _cachedTalentRequests = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      getOrgHomeData();
      PushNotificationService.syncDeviceFcmToken();
    });
  }

  Future<void> getOrgHomeData() async {
    if (_isFetching) return;
    _isFetching = true;
    try {
      await Future.wait([
        ref
            .read(auditionProvider.notifier)
            .getAllAuditions(find: _buildOrgAuditionFindMap()),
        ref.read(orgUserProvider.notifier).fetchOrgUser(),
      ]);
    } catch (_) {
      // Handled in provider states
    } finally {
      _isFetching = false;
    }
  }

  DateTime _createdSortDate(Audition audition) {
    return audition.createdOn ??
        DateTime.tryParse(audition.project.shootStartDate ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }

  bool _isCompleted(Audition audition) {
    final status = audition.auditionStatus.toLowerCase();
    return status.contains('completed') || status.contains('closed');
  }

  /// Active audition to feature on home (latest created, not completed/draft).
  Audition? _featuredAudition(List<Audition> auditions) {
    final active = auditions.where((a) {
      if (_isCompleted(a)) return false;
      if (a.isDraft == true) return false;
      return true;
    }).toList()
      ..sort((a, b) => _createdSortDate(b).compareTo(_createdSortDate(a)));
    if (active.isNotEmpty) return active.first;

    // Fallback: any non-completed (incl. drafts) so home isn't empty if API
    // only returned drafts / missing is_draft.
    final open = auditions.where((a) => !_isCompleted(a)).toList()
      ..sort((a, b) => _createdSortDate(b).compareTo(_createdSortDate(a)));
    return open.isNotEmpty ? open.first : null;
  }

  Map<String, dynamic>? _buildOrgAuditionFindMap() {
    final creatorId = HiveStorageService.getUserId();
    if (creatorId == null || creatorId <= 0) return null;
    return <String, dynamic>{"creator_id": creatorId};
  }

  void _syncAuditionDerivedState(List<Audition> auditions) {
    if (identical(_lastAuditions, auditions)) return;
    _lastAuditions = auditions;
    _cachedFeaturedAudition = _featuredAudition(auditions);

    int roles = 0;
    int requests = 0;
    for (final a in auditions) {
      roles += a.roles.length;
      for (final r in a.roles) {
        requests += r.selectedTalents.length;
      }
    }
    _cachedRolesFilled = roles;
    _cachedTalentRequests = requests;

    _cachedActivities = _buildRecentActivities(auditions);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;
    final state = ref.watch(auditionProvider);
    final orgState = ref.watch(orgUserProvider);

    _syncAuditionDerivedState(state.auditions);

    final firstAudition = _cachedFeaturedAudition;
    final activeAuditions = state.auditions.length;
    final rolesFilled = _cachedRolesFilled;
    final talentRequests = _cachedTalentRequests;
    final activities = _cachedActivities;

    return Container(
      decoration:
          const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
      child: SafeArea(
        top: true,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isTablet ? 720.0 : double.infinity,
            ),
            child: RefreshIndicator(
              onRefresh: () async {
                await getOrgHomeData();
              },
              color: AppColors.rainbowAccent,
              child: ListView(
                padding: EdgeInsets.zero,
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      isTablet ? 24.0 : screenWidth * 0.04,
                      isTablet ? 12.0 : 8.0,
                      isTablet ? 24.0 : screenWidth * 0.04,
                      screenWidth * 0.02,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _TopHeader(
                          orgUser: orgState.user,
                        ),
                        const SizedBox(height: 10),
                        Divider(
                          color: Colors.white.withValues(alpha: 0.08),
                          height: 1,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Your productions',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: isTablet
                                ? screenWidth * 0.042
                                : screenWidth * 0.075,
                            fontWeight: FontWeight.w300,
                            letterSpacing: -0.4,
                          ),
                        ),
                        ShaderMask(
                          shaderCallback: (bounds) =>
                              AppColors.rainbowGradient.createShader(bounds),
                          child: Text(
                            'looks great.',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isTablet
                                  ? screenWidth * 0.045
                                  : screenWidth * 0.08,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.02),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: [
                              state.isLoading
                                  ? Shimmer.fromColors(
                                      baseColor: const Color(0xFF1E1E28),
                                      highlightColor: const Color(0xFF2A2A38),
                                      child: _MetricTile(
                                        onTap: () {},
                                        index: 0,
                                        count: activeAuditions.toString(),
                                        label: 'Active Events',
                                      ),
                                    )
                                  : _MetricTile(
                                      onTap: () {
                                        if (!mounted) return;
                                        if (widget.onNavigateToTab != null) {
                                          widget.onNavigateToTab!(2);
                                        } else {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const OrganizationAuditionsScreen(),
                                            ),
                                          );
                                        }
                                      },
                                      index: 0,
                                      count: activeAuditions.toString(),
                                      label: 'Active Events',
                                    ),
                              SizedBox(width: isTablet ? 12 : screenWidth * 0.025),
                              state.isLoading
                                  ? Shimmer.fromColors(
                                      baseColor: const Color(0xFF1E1E28),
                                      highlightColor: const Color(0xFF2A2A38),
                                      child: _MetricTile(
                                        onTap: () {},
                                        index: 1,
                                        count: rolesFilled.toString(),
                                        label: 'Roles Filled',
                                      ),
                                    )
                                  : _MetricTile(
                                      onTap: () {},
                                      index: 1,
                                      count: rolesFilled.toString(),
                                      label: 'Roles Filled',
                                    ),
                              SizedBox(width: isTablet ? 12 : screenWidth * 0.025),
                              state.isLoading
                                  ? Shimmer.fromColors(
                                      baseColor: const Color(0xFF1E1E28),
                                      highlightColor: const Color(0xFF2A2A38),
                                      child: _MetricTile(
                                        onTap: () {},
                                        index: 2,
                                        count: talentRequests.toString(),
                                        label: 'Talent Request Sent',
                                      ),
                                    )
                                  : _MetricTile(
                                      onTap: () {},
                                      index: 2,
                                      count: talentRequests.toString(),
                                      label: 'Talent Request Sent',
                                    ),
                            ],
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.022),
                        _sectionTitle('Quick Actions', screenWidth),
                      ],
                    ),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: isTablet ? 24.0 : screenWidth * 0.04,
                      ),
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: SizedBox(
                        height: isTablet ? 110 : screenHeight * .12,
                        child: Row(
                          children: [
                            QuickActionTile(
                              image: 'assets/images/addicon.png',
                              title: 'Create New',
                              onTap: () => CreateNewBottomSheet.show(context),
                            ),
                            SizedBox(width: isTablet ? 14 : screenWidth * 0.03),
                            QuickActionTile(
                              image: 'assets/images/managersicon.png',
                              title: 'Your Managers',
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => MyManagers(),
                                  ),
                                );
                              },
                            ),
                            SizedBox(width: isTablet ? 14 : screenWidth * 0.03),
                            QuickActionTile(
                              image: 'assets/images/browsetalentsicon.png',
                              title: 'Browse Talent',
                              onTap: () {
                                if (!mounted) return;
                                if (widget.onNavigateToTab != null) {
                                  widget.onNavigateToTab!(1);
                                } else {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const FeedScreen(
                                        openTalentsInitially: true,
                                      ),
                                    ),
                                  );
                                }
                              },
                            ),
                            SizedBox(width: isTablet ? 14 : screenWidth * 0.03),
                            QuickActionTile(
                              image: 'assets/images/analyticsicon.png',
                              title: 'Analytics',
                              onTap: () {},
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isTablet ? 24.0 : screenWidth * 0.04,
                    ),
                    child: Column(
                      children: [
                        SizedBox(height: screenHeight * 0.022),
                        if (state.isLoading && firstAudition == null) ...[
                          _UpcomingAuditionCardShimmer(screenWidth: screenWidth),
                        ] else if (firstAudition != null) ...[
                          _sectionHeaderWithAction(() {
                            if (!mounted) return;
                            if (widget.onNavigateToTab != null) {
                              widget.onNavigateToTab!(2);
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const OrganizationAuditionsScreen(),
                                ),
                              ).then((_) {
                                if (mounted) getOrgHomeData();
                              });
                            }
                          }, 'Your Audition', 'View all', screenWidth),
                          SizedBox(height: screenHeight * 0.012),
                          _UpcomingAuditionCard(
                            audition: firstAudition,
                            screenWidth: screenWidth,
                          ),
                        ] else ...[
                          GradientButton(
                            borderRadius: 999,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const CreateAuditionScreen(),
                                ),
                              ).then((_) {
                                if (mounted) getOrgHomeData();
                              });
                            },
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.add_circle_outline_rounded,
                                    color: Colors.white, size: 16),
                                SizedBox(width: 8),
                                Text(
                                  'You Can Create Audition here..',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        SizedBox(height: screenHeight * 0.025),
                        if (activities.isNotEmpty) ...[
                          _sectionHeaderWithAction(() {
                            if (!mounted) return;
                            if (widget.onNavigateToTab != null) {
                              widget.onNavigateToTab!(2);
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const OrganizationAuditionsScreen(),
                                ),
                              );
                            }
                          }, 'Recent activity', 'See all', screenWidth),
                          SizedBox(height: screenHeight * 0.012),
                          if (activities.isEmpty)
                            _emptyCard('No recent activity', screenWidth)
                          else
                            ...activities.map((a) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _ActivityTile(activity: a),
                                )),
                        ],
                        if (state.error != null && state.error!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            "An error occurred",
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
                  )
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text, double screenWidth) {
    final isTablet = screenWidth > 600;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 3.5,
          height: 16,
          decoration: BoxDecoration(
            gradient: AppColors.rainbowGradient,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: TextStyle(
            color: Colors.white,
            fontSize: isTablet ? 20 : 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }

  Widget _sectionHeaderWithAction(
      VoidCallback onTap, String title, String action, double screenWidth) {
    final isTablet = screenWidth > 600;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _sectionTitle(title, screenWidth),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  action,
                  style: TextStyle(
                    color: AppColors.rainbowAccent,
                    fontSize: isTablet ? 15 : 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 3),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: isTablet ? 13 : 11,
                  color: AppColors.rainbowAccent,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyCard(String text, double screenWidth) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.05,
        vertical: 24,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF22222E), Color(0xFF161622)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.history_rounded,
            size: 30,
            color: Colors.white.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  List<_ActivityData> _buildRecentActivities(List<Audition> auditions) {
    final out = <_ActivityData>[];
    for (final a in auditions) {
      final auditionId = a.id ?? 0;
      if (auditionId <= 0) continue;
      final title =
          a.project.title.trim().isEmpty ? 'Audition' : a.project.title.trim();
      for (final r in a.roles) {
        for (final t in r.selectedTalents) {
          out.add(
            _ActivityData(
              auditionId: auditionId,
              role: r,
              talentId: t.id,
              name: t.name.isEmpty ? 'Talent' : t.name,
              subtitle:
                  'audition request sent for ${r.roleTitle.isEmpty ? 'a role' : r.roleTitle} in $title',
              imageUrl: t.image,
              createdOn: a.createdOn,
            ),
          );
        }
      }
    }
    out.sort(
      (a, b) => (b.createdOn ?? DateTime(1970))
          .compareTo(a.createdOn ?? DateTime(1970)),
    );
    return out.take(15).toList();
  }
}

class _TopHeader extends ConsumerWidget {
  final OrgUserModel? orgUser;
  const _TopHeader({
    required this.orgUser,
  });

  String _timeBasedGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning 👋';
    if (hour < 17) return 'Good afternoon 👋';
    return 'Good evening 👋';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isTablet = screenWidth > 600;
    final orgName = orgUser?.organizationName ?? 'Loading...';
    final isVerified = orgUser?.isVerified ?? false;
    final profileImage = orgUser?.profileImage;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _timeBasedGreeting(),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: isTablet ? 16 : 13,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                orgName,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: isTablet ? 26 : 20,
                  letterSpacing: -0.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isTablet ? 10 : 8,
                  vertical: isTablet ? 4 : 3,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: isVerified
                      ? const Color(0xFF10B981).withValues(alpha: 0.15)
                      : Colors.white.withValues(alpha: 0.06),
                  border: Border.all(
                    color: isVerified
                        ? const Color(0xFF10B981).withValues(alpha: 0.35)
                        : Colors.white.withValues(alpha: 0.08),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/images/verifiedicon.png',
                      scale: isTablet ? 2.5 : 4,
                      color: isVerified
                          ? const Color(0xFF10B981)
                          : Colors.grey[500],
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isVerified ? 'Verified Org' : 'Unverified',
                      style: TextStyle(
                        color: isVerified
                            ? const Color(0xFF10B981)
                            : Colors.grey[400],
                        fontSize: isTablet ? 12 : 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (profileImage != null && profileImage.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.rainbowGradient,
            ),
            child: CircleAvatar(
              radius: isTablet ? 28 : 22,
              backgroundColor: const Color(0xFF1A1A24),
              backgroundImage: NetworkImage(profileImage),
            ),
          ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String count;
  final VoidCallback onTap;
  final String label;
  final int index;
  const _MetricTile({
    required this.count,
    required this.index,
    required this.onTap,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final accentColors = [
      AppColors.rainbowAccent,
      const Color(0xFF38BDF8),
      const Color(0xFFA855F7),
    ];
    final iconData = [
      Icons.event_available_rounded,
      Icons.how_to_reg_rounded,
      Icons.send_rounded,
    ];
    final accent = accentColors[index % accentColors.length];
    final icon = iconData[index % iconData.length];

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        splashColor: accent.withValues(alpha: 0.12),
        highlightColor: Colors.white.withValues(alpha: 0.03),
        child: Container(
          constraints: const BoxConstraints(minWidth: 112),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF22222E), Color(0xFF161622)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.07),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: accent, size: 12),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    count,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 26,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class QuickActionTile extends StatelessWidget {
  final String image;
  final String title;
  final VoidCallback onTap;

  const QuickActionTile({
    super.key,
    required this.image,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isTablet = screenWidth > 600;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(isTablet ? 18 : 16),
        splashColor: AppColors.rainbowAccent.withValues(alpha: 0.12),
        highlightColor: Colors.white.withValues(alpha: 0.04),
        child: AspectRatio(
          aspectRatio: isTablet ? 1.4 : 1,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxH = constraints.maxHeight.isFinite
                  ? constraints.maxHeight
                  : (isTablet ? 120.0 : 96.0);
              final preferredIcon = isTablet ? 40.0 : 32.0;
              final maxIcon = maxH * 0.42;
              final iconSize = preferredIcon > maxIcon
                  ? (maxIcon > 0 ? maxIcon : preferredIcon)
                  : preferredIcon;

              return Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF22222E), Color(0xFF161622)],
                  ),
                  borderRadius: BorderRadius.circular(isTablet ? 18 : 16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.07),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isTablet ? 10 : 8,
                    vertical: isTablet ? 10 : 8,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox(
                          width: iconSize,
                          height: iconSize,
                          child: Image.asset(image),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: isTablet ? 13 : 11,
                            fontWeight: FontWeight.w600,
                          ),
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
    );
  }
}

class _UpcomingAuditionCard extends StatelessWidget {
  final Audition audition;
  final double screenWidth;
  const _UpcomingAuditionCard(
      {required this.audition, required this.screenWidth});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final isTablet = screenWidth > 600;
    final title = audition.project.title.trim().isEmpty
        ? 'Audition'
        : audition.project.title;
    final date = _formatDate(audition.project.shootStartDate);
    final sent =
        audition.roles.fold<int>(0, (p, e) => p + e.selectedTalents.length);
    final accepted = audition.roles.fold<int>(0, (total, role) {
      return total +
          role.selectedTalentStatus.values
              .where((status) => status == 'accepted')
              .length;
    });
    final finalized = audition.roles.fold<int>(0, (total, role) {
      return total +
          role.selectedTalentStatus.values
              .where((status) => status == 'finalized')
              .length;
    });
    final roleCount = audition.roles.length;
    final avatars =
        audition.roles.expand((e) => e.selectedTalents).take(5).toList();
    final avatarRadius = isTablet ? 22.0 : 15.0;
    const avatarOverlap = 8.0;
    final avatarDiameter = avatarRadius * 2;
    final avatarStackWidth = avatars.isEmpty
        ? 0.0
        : avatarDiameter +
            (avatars.length - 1) * (avatarDiameter - avatarOverlap);

    return GestureDetector(
      onTap: () {
        if ((audition.id ?? 0) <= 0) return;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                OrganizationAuditionDetailScreen(auditionId: audition.id!),
          ),
        );
      },
      child: Container(
        padding: EdgeInsets.all(isTablet ? 20 : screenWidth * 0.045),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF242434), Color(0xFF181824)],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.32),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: isTablet ? 24 : 20,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF10B981),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        audition.auditionStatus.toUpperCase(),
                        style: const TextStyle(
                          color: Color(0xFF10B981),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  color: AppColors.rainbowAccent,
                  size: 13,
                ),
                const SizedBox(width: 6),
                Text(
                  date,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A24),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.05),
                ),
              ),
              child: Column(
                children: [
                  _statRow(
                    'Invites Sent',
                    'assets/images/invitesenticon.png',
                    sent.toString(),
                    valueColor: const Color(0xFF38BDF8),
                  ),
                  Divider(
                    color: Colors.white.withValues(alpha: 0.05),
                    height: 16,
                  ),
                  _statRow(
                    'Accepted',
                    'assets/images/acceptedicon.png',
                    accepted.toString(),
                    valueColor: AppColors.rainbowAccent,
                  ),
                  Divider(
                    color: Colors.white.withValues(alpha: 0.05),
                    height: 16,
                  ),
                  _statRow(
                    'Finalized',
                    'assets/images/acceptedicon.png',
                    finalized.toString(),
                    valueColor: const Color(0xFF10B981),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: avatarStackWidth,
                  height: avatarDiameter,
                  child: Stack(
                    children: [
                      for (int i = 0; i < avatars.length; i++)
                        Positioned(
                          left: i * (avatarDiameter - avatarOverlap),
                          child: CircleAvatar(
                            radius: avatarRadius,
                            backgroundColor: const Color(0xFF222230),
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF181824),
                                  width: 1.8,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: avatarRadius - 1.8,
                                backgroundColor: Colors.grey[800],
                                backgroundImage: avatars[i].image.isNotEmpty
                                    ? NetworkImage(avatars[i].image)
                                    : null,
                                child: avatars[i].image.isEmpty
                                    ? const Icon(Icons.person,
                                        size: 12, color: Colors.white54)
                                    : null,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (avatars.isNotEmpty) const SizedBox(width: 8),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.rainbowAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.rainbowAccent.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.theater_comedy_rounded,
                        size: 12,
                        color: AppColors.rainbowAccent,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '$roleCount Roles',
                        style: const TextStyle(
                          color: AppColors.rainbowAccent,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return 'Date TBD';
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  Widget _statRow(String label, String image, String value,
      {Color valueColor = Colors.white}) {
    return Row(
      children: [
        Image.asset(image, scale: 4),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 13,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}

class _UpcomingAuditionCardShimmer extends StatelessWidget {
  final double screenWidth;

  const _UpcomingAuditionCardShimmer({required this.screenWidth});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: const Color(0xFF22222E),
      highlightColor: const Color(0xFF2E2E3E),
      child: Container(
        padding: EdgeInsets.all(screenWidth * 0.045),
        decoration: BoxDecoration(
          color: const Color(0xFF22222E),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 74,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: 130,
              height: 14,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF181822),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  _shimmerStatLine(),
                  const SizedBox(height: 8),
                  _shimmerStatLine(),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Row(
                  children: List.generate(
                    3,
                    (index) => Container(
                      width: 28,
                      height: 28,
                      margin: EdgeInsets.only(right: index == 2 ? 0 : 6),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  width: 70,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _shimmerStatLine() {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 12,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          width: 28,
          height: 12,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ],
    );
  }
}

class _ActivityData {
  final int auditionId;
  final int talentId;
  final String name;
  final String subtitle;
  final Role role;
  final String imageUrl;
  final DateTime? createdOn;
  const _ActivityData({
    required this.auditionId,
    required this.name,
    required this.talentId,
    required this.subtitle,
    required this.role,
    required this.imageUrl,
    required this.createdOn,
  });
}

class _ActivityTile extends StatefulWidget {
  final _ActivityData activity;
  const _ActivityTile({required this.activity});

  @override
  State<_ActivityTile> createState() => _ActivityTileState();
}

class _ActivityTileState extends State<_ActivityTile> {
  late final TapGestureRecognizer _nameTapRecognizer;

  @override
  void initState() {
    super.initState();
    _nameTapRecognizer = TapGestureRecognizer()..onTap = _navigateToTalent;
  }

  @override
  void dispose() {
    _nameTapRecognizer.dispose();
    super.dispose();
  }

  void _navigateToTalent() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TalentDetailScreen(
          talentId: widget.activity.talentId,
        ),
      ),
    );
  }

  String _timeAgo(DateTime? dt) {
    if (dt == null) return 'Recently';
    final now = DateTime.now();
    final diff = now.difference(dt.toLocal());
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hours ago';
    return '${diff.inDays} days ago';
  }

  void _openAuditionRoleProfile(BuildContext context) {
    final roleName = widget.activity.role.roleTitle.trim().isNotEmpty
        ? widget.activity.role.roleTitle.trim()
        : widget.activity.role.roleType.trim();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrganizationAuditionDetailScreen(
          auditionId: widget.activity.auditionId,
          initialRoleName: roleName.isEmpty ? null : roleName,
          initialRoleResponseFilter: 'pending',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    return InkWell(
      onTap: () => _openAuditionRoleProfile(context),
      borderRadius: BorderRadius.circular(14),
      splashColor: AppColors.rainbowAccent.withValues(alpha: 0.12),
      highlightColor: Colors.white.withValues(alpha: 0.03),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF22222E), Color(0xFF171722)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.06),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            InkWell(
              onTap: _navigateToTalent,
              borderRadius: BorderRadius.circular(22),
              child: Container(
                padding: const EdgeInsets.all(1.5),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.rainbowGradient,
                ),
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0xFF1B1B1F),
                  backgroundImage: activity.imageUrl.isNotEmpty
                      ? NetworkImage(activity.imageUrl)
                      : null,
                  child: activity.imageUrl.isEmpty
                      ? const Icon(Icons.person,
                          size: 18, color: Colors.white70)
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 13,
                        height: 1.3,
                      ),
                      children: [
                        TextSpan(
                          recognizer: _nameTapRecognizer,
                          text: activity.name,
                          style: const TextStyle(
                            color: AppColors.rainbowAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(
                          text: ' ${activity.subtitle}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(
                        Icons.access_time_rounded,
                        size: 11,
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _timeAgo(activity.createdOn),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.4),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: Colors.white.withValues(alpha: 0.25),
            ),
          ],
        ),
      ),
    );
  }
}
