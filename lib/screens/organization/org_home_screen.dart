import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/audition_model.dart';
import 'package:house_of_talent/models/org_user_model.dart';
import 'package:house_of_talent/providers/audition_provider.dart';
import 'package:house_of_talent/providers/org_user_provider.dart';
import 'package:house_of_talent/screens/home/home_screen.dart';
import 'package:house_of_talent/screens/organization/create_audition_screen.dart';
import 'package:house_of_talent/screens/organization/my_managers.dart';
import 'package:house_of_talent/widgets/create_new_bottom_sheet.dart';
import 'package:house_of_talent/screens/organization/org_audition_detail_screen.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:shimmer/shimmer.dart';

class OrganizationHomeScreen extends ConsumerStatefulWidget {
  const OrganizationHomeScreen({super.key});

  @override
  ConsumerState<OrganizationHomeScreen> createState() =>
      _OrganizationHomeScreenState();
}

class _OrganizationHomeScreenState
    extends ConsumerState<OrganizationHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      getOrgHomeData();
    });
  }

  Future<void> getOrgHomeData() async {
    await ref
        .read(auditionProvider.notifier)
        .getAllAuditions(find: _buildOrgAuditionFindMap());
    await ref.read(orgUserProvider.notifier).fetchOrgUser();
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

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;
    final state = ref.watch(auditionProvider);
    final orgState = ref.watch(orgUserProvider);

    final firstAudition = _featuredAudition(state.auditions);

    final activeAuditions = state.auditions.length;
    final rolesFilled =
        state.auditions.fold<int>(0, (p, e) => p + e.roles.length);
    final talentRequests = state.auditions.fold<int>(
      0,
      (p, e) =>
          p +
          e.roles.fold<int>(0, (r, role) => r + role.selectedTalents.length),
    );

    final activities = _buildRecentActivities(state.auditions);

    return Container(
      decoration:
          const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
      child: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () async {
            await getOrgHomeData();
          },
          color: Colors.white,
          child: ListView(
            padding: EdgeInsets.zero,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(screenWidth * 0.04, 0,
                    screenWidth * 0.04, screenWidth * 0.02),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TopHeader(
                      orgUser: orgState.user,
                    ),
                    const SizedBox(height: 8),
                    Divider(color: Colors.white.withOpacity(0.15)),
                    GradientColorize(
                      child: Text(
                        'Your productions',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isTablet
                              ? screenWidth * 0.05
                              : screenWidth * 0.08,
                          fontWeight: FontWeight.w200,
                        ),
                      ),
                    ),
                    GradientColorize(
                      child: Text(
                        'looks great.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isTablet
                              ? screenWidth * 0.05
                              : screenWidth * 0.08,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.02),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          state.isLoading
                              ? Shimmer.fromColors(
                                  baseColor: const Color(0xFF1A1A1A),
                                  highlightColor: Colors.grey[800]!,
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
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => HomeScreen(
                                          key: UniqueKey(),
                                          initialTabIndex: 2,
                                        ),
                                      ),
                                    );
                                  },
                                  index: 0,
                                  count: activeAuditions.toString(),
                                  label: 'Active Events',
                                ),
                          SizedBox(width: screenWidth * 0.02),
                          state.isLoading
                              ? Shimmer.fromColors(
                                  baseColor: const Color(0xFF1A1A1A),
                                  highlightColor: Colors.grey[800]!,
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
                          SizedBox(width: screenWidth * 0.02),
                          state.isLoading
                              ? Shimmer.fromColors(
                                  baseColor: const Color(0xFF1A1A1A),
                                  highlightColor: Colors.grey[800]!,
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
                    SizedBox(height: screenHeight * 0.02),
                    _sectionTitle('Quick Actions', screenWidth),
                  ],
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.04,
                  ),
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    height: screenHeight * .12,
                    child: Row(
                      children: [
                        QuickActionTile(
                          image: 'assets/images/addicon.png',
                          title: 'Create New',
                          onTap: () => CreateNewBottomSheet.show(context),
                        ),
                        SizedBox(width: screenWidth * 0.03),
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
                        SizedBox(width: screenWidth * 0.03),
                        QuickActionTile(
                          image: 'assets/images/browsetalentsicon.png',
                          title: 'Browse Talent',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HomeScreen(
                                  key: UniqueKey(),
                                  initialTabIndex: 1,
                                ),
                              ),
                            );
                          },
                        ),
                        SizedBox(width: screenWidth * 0.03),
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
                  horizontal: screenWidth * 0.05,
                ),
                child: Column(
                  children: [
                    SizedBox(height: screenHeight * 0.02),
                    if (state.isLoading && firstAudition == null) ...[
                      _UpcomingAuditionCardShimmer(screenWidth: screenWidth),
                    ] else if (firstAudition != null) ...[
                      _sectionHeaderWithAction(() {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => HomeScreen(
                              key: UniqueKey(),
                              initialTabIndex: 2,
                            ),
                          ),
                        ).then((_) {
                          if (mounted) getOrgHomeData();
                        });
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
                      _sectionHeaderWithAction(
                          () {}, 'Recent activity', 'See all', screenWidth),
                      SizedBox(height: screenHeight * 0.01),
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
                  ],
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text, double screenWidth) {
    final isTablet = screenWidth > 600;
    return Text(
      text,
      style: TextStyle(
        color: Colors.white70,
        fontSize: isTablet ? 22 : screenWidth * 0.04,
        fontWeight: FontWeight.w600,
      ),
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
          child: Text(
            action,
            style: TextStyle(
              color: AppColors.notice,
              fontSize: isTablet ? 22 : screenWidth * 0.04,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyCard(String text, double screenWidth) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(screenWidth * 0.05),
      decoration: BoxDecoration(
        color: const Color(0xFF153A4A),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white70),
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
    return out;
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
    final isTablet = MediaQuery.sizeOf(context).width > 600;
    final orgName = orgUser?.organizationName ?? 'Loading...';
    final isVerified = orgUser?.isVerified ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _timeBasedGreeting(),
          style: TextStyle(color: Colors.white70, fontSize: isTablet ? 18 : 12),
        ),
        const SizedBox(height: 4),
        Text(
          orgName,
          style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: isTablet ? 27 : 18),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Container(
          padding: EdgeInsets.symmetric(
              horizontal: isTablet ? 12 : 6, vertical: isTablet ? 4 : 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: isVerified
                ? AppColors.notice.withOpacity(.3)
                : Colors.transparent,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: isTablet ? 8 : 4,
            children: [
              Image.asset(
                'assets/images/verifiedicon.png',
                scale: isTablet ? 2 : 4,
                color: isVerified ? AppColors.notice : Colors.transparent,
              ),
              Text(
                'Verified',
                style: TextStyle(
                    color: isVerified ? AppColors.notice : Colors.transparent,
                    fontSize: isTablet ? 20 : 10),
              )
            ],
          ),
        )
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String count;
  final VoidCallback onTap;
  final String label;
  final int index;
  const _MetricTile(
      {required this.count,
      required this.index,
      required this.onTap,
      required this.label});

  @override
  Widget build(BuildContext context) {
    final borderColors = [
      AppColors.notice,
      AppColors.brandBlue,
      Colors.white24,
    ];
    final color = borderColors[index % borderColors.length];

    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minWidth: 100),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(14),
          border: Border(
            top: BorderSide(
              color: color,
              width: 2,
            ),
          ),
        ),
        child: Column(
          children: [
            Text(
              count,
              style: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.w700,
                fontSize: 30,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
          ],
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
        child: AspectRatio(
          aspectRatio: isTablet ? 1.5 : 1,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxH = constraints.maxHeight.isFinite
                  ? constraints.maxHeight
                  : (isTablet ? 120.0 : 96.0);
              final preferredIcon = isTablet ? 52.0 : 42.0;
              final maxIcon = maxH * 0.42;
              final iconSize = preferredIcon > maxIcon
                  ? (maxIcon > 0 ? maxIcon : preferredIcon)
                  : preferredIcon;
              final preferredGap = isTablet ? 12.0 : 10.0;
              final maxGap = maxH * 0.1;
              final gap = preferredGap > maxGap
                  ? (maxGap > 0 ? maxGap : 0.0)
                  : preferredGap;
              return Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A1A),
                  borderRadius: BorderRadius.circular(isTablet ? 18 : 16),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isTablet ? 8 : 6,
                    vertical: isTablet ? 8 : 6,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: iconSize,
                        height: iconSize,
                        child: Image.asset(image),
                      ),
                      SizedBox(height: gap),
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: isTablet ? 13 : 10,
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
    final avatarRadius = isTablet ? 24.0 : 14.0;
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
        padding: EdgeInsets.all(screenWidth * 0.045),
        decoration: BoxDecoration(
          color: const Color(0xff1C4150),
          borderRadius: BorderRadius.circular(20),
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
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 22,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: Color(0xff00D26A).withOpacity(.245),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    audition.auditionStatus,
                    style: TextStyle(color: Color(0xff00D26A), fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.calendar_today_outlined,
                    color: Colors.white54, size: 15),
                const SizedBox(width: 6),
                Text(date, style: const TextStyle(color: Colors.white70)),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xff062531),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  _statRow(
                    'Invites Sent',
                    'assets/images/invitesenticon.png',
                    sent.toString(),
                    valueColor: Colors.blue,
                  ),
                  const SizedBox(height: 8),
                  _statRow(
                    'Accepted',
                    'assets/images/acceptedicon.png',
                    accepted.toString(),
                    valueColor: Colors.blue,
                  ),
                  const SizedBox(height: 8),
                  _statRow(
                    'Finalized',
                    'assets/images/acceptedicon.png',
                    finalized.toString(),
                    valueColor: Colors.green,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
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
                            backgroundColor: Colors.grey[700],
                            backgroundImage: avatars[i].image.isNotEmpty
                                ? NetworkImage(avatars[i].image)
                                : null,
                            child: avatars[i].image.isEmpty
                                ? const Icon(Icons.person, size: 12)
                                : null,
                          ),
                        ),
                    ],
                  ),
                ),
                if (avatars.isNotEmpty) const SizedBox(width: 6),
                const Spacer(),
                Text(
                  '$roleCount Roles',
                  style: const TextStyle(
                    color: Color(0xFFFFA34D),
                    fontWeight: FontWeight.w700,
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
      spacing: 10,
      children: [
        Image.asset(image, scale: 4),
        Expanded(
          child: Text(label, style: const TextStyle(color: Colors.white70)),
        ),
        Text(
          value,
          style: TextStyle(color: valueColor, fontWeight: FontWeight.w700),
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
      baseColor: const Color(0xFF1A1F2B),
      highlightColor: const Color(0xFF2A3142),
      child: Container(
        padding: EdgeInsets.all(screenWidth * 0.045),
        decoration: BoxDecoration(
          color: const Color(0xff1C4150),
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
                color: const Color(0xff062531),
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

class _ActivityTile extends StatelessWidget {
  final _ActivityData activity;
  const _ActivityTile({required this.activity});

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
    final roleName = activity.role.roleTitle.trim().isNotEmpty
        ? activity.role.roleTitle.trim()
        : activity.role.roleType.trim();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrganizationAuditionDetailScreen(
          auditionId: activity.auditionId,
          initialRoleName: roleName.isEmpty ? null : roleName,
          initialRoleResponseFilter: 'pending',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _openAuditionRoleProfile(context),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1B1F),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => TalentDetailScreen(
                      talentId: activity.talentId,
                    ),
                  ),
                );
              },
              child: CircleAvatar(
                radius: 20,
                backgroundColor: Colors.grey[700],
                backgroundImage: activity.imageUrl.isNotEmpty
                    ? NetworkImage(activity.imageUrl)
                    : null,
                child:
                    activity.imageUrl.isEmpty ? const Icon(Icons.person) : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 13),
                      children: [
                        TextSpan(
                          recognizer: TapGestureRecognizer()
                            ..onTap = () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => TalentDetailScreen(
                                    talentId: activity.talentId,
                                  ),
                                ),
                              );
                            },
                          text: activity.name,
                          style: const TextStyle(
                            color: AppColors.notice,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(
                          text: ' ${activity.subtitle}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _timeAgo(activity.createdOn),
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
