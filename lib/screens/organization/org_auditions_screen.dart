import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/audition_model.dart';
import 'package:house_of_talent/providers/audition_provider.dart';
import 'package:house_of_talent/providers/org_user_provider.dart';
import 'package:house_of_talent/screens/feed/feed_screen.dart';
import 'package:house_of_talent/screens/organization/org_audition_detail_screen.dart';
import 'package:house_of_talent/screens/organization/create_audition_screen.dart';
import 'package:house_of_talent/screens/organization/org_events_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:shimmer/shimmer.dart';

enum _AuditionTab { all, upcoming, inProgress, completed }

class OrganizationAuditionsScreen extends ConsumerStatefulWidget {
  const OrganizationAuditionsScreen({super.key});

  @override
  ConsumerState<OrganizationAuditionsScreen> createState() =>
      _OrganizationAuditionsScreenState();
}

class _OrganizationAuditionsScreenState
    extends ConsumerState<OrganizationAuditionsScreen> {
  final TextEditingController _searchController = TextEditingController();
  _AuditionTab _activeTab = _AuditionTab.all;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(auditionProvider.notifier)
          .getAllAuditions(find: _buildOrgAuditionFindMap());
      ref.read(orgUserProvider.notifier).fetchOrgUser();
    });
  }

  Map<String, dynamic>? _buildOrgAuditionFindMap() {
    final creatorId = HiveStorageService.getUserId();
    if (creatorId == null || creatorId <= 0) return null;
    return <String, dynamic>{"creator_id": creatorId};
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final auditionsState = ref.watch(auditionProvider);
    ref.watch(orgUserProvider);
    final filtered = auditionsState.auditions.where(_matchesFilters).toList()
      ..sort((a, b) => _sortDate(a).compareTo(_sortDate(b)));

    return Container(
      decoration:
          const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
      child: SafeArea(
        top: false,
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    0,
                    screenWidth * 0.02,
                    0,
                    8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      HorizontalPadding(
                        child: PageHeader(
                            title: 'AUDITIONS',
                            subtitle:
                                'Manage your active and past casting events',
                            screenWidth: screenWidth),
                      ),
                      const SizedBox(height: 18),
                      HorizontalPadding(child: _buildSearchRow(screenWidth)),
                      const SizedBox(height: 12),
                      _buildFilterTabs(screenWidth),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      await ref
                          .read(auditionProvider.notifier)
                          .getAllAuditions(find: _buildOrgAuditionFindMap());
                    },
                    color: Colors.white,
                    child: auditionsState.isLoading
                        ? _buildLoadingCards(screenWidth)
                        : filtered.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: const [
                                  SizedBox(height: 120),
                                  Center(
                                    child: Text(
                                      'No auditions found',
                                      style: TextStyle(color: Colors.white70),
                                    ),
                                  ),
                                ],
                              )
                            : ListView.builder(
                                padding: EdgeInsets.fromLTRB(
                                  screenWidth * 0.045,
                                  8,
                                  screenWidth * 0.045,
                                  120,
                                ),
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: _AuditionListCard(
                                      audition: filtered[index],
                                    ),
                                  );
                                },
                              ),
                  ),
                ),
              ],
            ),
            Positioned(
              right: 16,
              bottom: 16,
              child: GradientButton(
                borderRadius: 999,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CreateAuditionScreen(),
                    ),
                  );
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, color: Colors.white, size: 20),
                    SizedBox(width: 6),
                    Text(
                      'New Audition',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchRow(double screenWidth) {
    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF242424),
              borderRadius: BorderRadius.circular(14),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {
                  _query = value.trim().toLowerCase();
                });
              },
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: 'Search audition',
                hintStyle: TextStyle(color: Colors.white38),
                prefixIcon: Icon(Icons.search, color: Colors.white38),
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFF242424),
            borderRadius: BorderRadius.circular(24),
          ),
          child: const Icon(
            Icons.swap_vert_outlined,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  Widget _buildFilterTabs(double screenWidth) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            SizedBox(
              width: screenWidth * 0.04,
            ),
            _chip('All', _AuditionTab.all),
            _chip('Upcoming', _AuditionTab.upcoming),
            _chip('In Progress', _AuditionTab.inProgress),
            _chip('Completed', _AuditionTab.completed),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, _AuditionTab tab) {
    final selected = _activeTab == tab;
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: SelectableChip(
        label: label,
        isSelected: selected,
        onTap: () {
          setState(() {
            _activeTab = tab;
          });
        },
      ),
    );
  }

  Widget _buildLoadingCards(double screenWidth) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        screenWidth * 0.045,
        8,
        screenWidth * 0.045,
        120,
      ),
      itemCount: 6,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (_, __) => Shimmer.fromColors(
        baseColor: const Color(0xFF1A1A1A),
        highlightColor: Colors.grey[700]!,
        child: _AuditionListCard(
          audition: Audition(
            id: 0,
            is_event: false,
            isActive: true,
            createdOn: DateTime(1878),
            creatorId: 0,
            auditionStatus: 'upcoming',
            type: '',
            auditionTypeTitle: 'description',
            auditionMode: 'open',
            auditionTypeIndex: 0,
            currentStep: 0,
            isDraft: false,
            assignedPrs: const <int>[],
            detailsVisibleForPr: false,
            prCanRequest: true,
            project: const ProjectModel(
              title: 'title',
              description: 'description',
              location: 'location',
              genres: <String>[],
              platform: 'platform',
              languages: <String>[],
            ),
            roles: const <Role>[],
          ),
        ),
      ),
    );
  }

  bool _matchesFilters(Audition audition) {
    if (_query.isNotEmpty) {
      final title = audition.project.title.toLowerCase();
      final platform = audition.project.platform.toLowerCase();
      if (!title.contains(_query) && !platform.contains(_query)) {
        return false;
      }
    }

    switch (_activeTab) {
      case _AuditionTab.all:
        return true;
      case _AuditionTab.upcoming:
        return _isUpcoming(audition);
      case _AuditionTab.inProgress:
        return _isInProgress(audition);

      case _AuditionTab.completed:
        return _isCompleted(audition);
    }
  }

  bool _isCompleted(Audition audition) {
    final status = audition.auditionStatus.toLowerCase();
    return status.contains('completed') || status.contains('closed');
  }

  bool _isUpcoming(Audition audition) {
    if (_isCompleted(audition)) return false;
    final closeDate =
        DateTime.tryParse(audition.project.lastDateToRespond ?? '');
    if (closeDate == null) return true;
    final now = DateTime.now();
    return closeDate.isAfter(DateTime(now.year, now.month, now.day));
  }

  bool _isInProgress(Audition audition) {
    if (_isCompleted(audition)) return false;
    final start = DateTime.tryParse(audition.project.shootStartDate ?? '');
    final end = DateTime.tryParse(audition.project.shootWrapDate ?? '');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (start != null && end != null) {
      final startDay = DateTime(start.year, start.month, start.day);
      final endDay = DateTime(end.year, end.month, end.day);
      return !today.isBefore(startDay) && !today.isAfter(endDay);
    }
    if (start != null) {
      final startDay = DateTime(start.year, start.month, start.day);
      return !today.isBefore(startDay);
    }
    if (end != null) {
      final endDay = DateTime(end.year, end.month, end.day);
      return !today.isAfter(endDay);
    }
    return false;
  }

  DateTime _sortDate(Audition audition) {
    final shootDate = DateTime.tryParse(audition.project.shootStartDate ?? '');
    if (shootDate != null) return shootDate;
    return audition.createdOn ?? DateTime(9999);
  }
}

class _AuditionListCard extends StatelessWidget {
  final Audition audition;
  const _AuditionListCard({required this.audition});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;
    final project = audition.project;
    final displayTitle =
        project.title.trim().isEmpty ? 'Untitled' : project.title.trim();
    final tag = audition.auditionTypeTitle ?? 'Unnamed';
    final eventDate = _formatDate(project.shootStartDate);
    final closeDate = _formatDate(project.lastDateToRespond);
    final roleCount = audition.roles.length;
    final avatars = audition.roles
        .expand((role) => role.selectedTalents)
        .whereType<dynamic>()
        .take(4)
        .toList();
    final avatarRadius = isTablet ? 24.0 : 14.0;
    final avatarDiameter = avatarRadius * 2;
    final avatarStep = avatarRadius * (isTablet ? 1.45 : 1.35);
    final avatarStackWidth = avatars.isEmpty
        ? 0.0
        : avatarDiameter + ((avatars.length - 1) * avatarStep);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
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
          padding: EdgeInsets.all(isTablet ? 24 : 16),
          decoration: BoxDecoration(
            color: const Color(0xFF1D1D1D),
            borderRadius: BorderRadius.circular(isTablet ? 27 : 18),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 10,
                offset: Offset(0, 6),
              )
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: isTablet ? 24 : screenWidth * 0.05,
                      ),
                    ),
                  ),
                  if (audition.isDraft == true) ...[
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF7A1A).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        'Draft',
                        style: TextStyle(
                          color: const Color(0xFFFFB37A),
                          fontWeight: FontWeight.w700,
                          fontSize: isTablet ? 13 : screenWidth * 0.025,
                        ),
                      ),
                    ),
                  ],
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00D26A).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      tag,
                      style: TextStyle(
                        color: Color(0xFF00D26A),
                        fontWeight: FontWeight.w600,
                        fontSize: isTablet ? 13 : screenWidth * 0.025,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.calendar_today_outlined,
                      color: Colors.white54, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    eventDate,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: isTablet ? 14 : screenWidth * 0.03,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        'Closes  ',
                        style: TextStyle(
                          color: Colors.grey[500],
                          fontSize: isTablet ? 12 : screenWidth * 0.023,
                        ),
                      ),
                      Text(
                        closeDate,
                        style: TextStyle(
                          color: AppColors.notice,
                          fontWeight: FontWeight.w600,
                          fontSize: isTablet ? 14 : screenWidth * 0.028,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    width: avatarStackWidth,
                    height: avatarDiameter,
                    child: Stack(
                      children: [
                        for (int i = 0; i < avatars.length; i++)
                          Positioned(
                            left: i * avatarStep,
                            child: CircleAvatar(
                              radius: avatarRadius,
                              backgroundColor: Colors.grey[700],
                              backgroundImage: _safeImageProvider(avatars[i]),
                              child: _safeImageProvider(avatars[i]) == null
                                  ? Icon(
                                      Icons.person,
                                      size: avatarRadius * 0.8,
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    '$roleCount Roles',
                    style: TextStyle(
                      color: AppColors.notice,
                      fontWeight: FontWeight.w700,
                      fontSize: isTablet ? 13 : screenWidth * 0.025,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String? iso) {
    if (iso == null || iso.trim().isEmpty) return 'TBD';
    final date = DateTime.tryParse(iso);
    if (date == null) return iso;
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
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}';
  }

  ImageProvider? _safeImageProvider(dynamic talent) {
    final image = (talent?.image ?? '').toString().trim();
    if (image.isEmpty || image.toLowerCase() == 'null') return null;
    return NetworkImage(image);
  }
}

class PageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final double screenWidth;

  const PageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.screenWidth,
  });

  @override
  Widget build(BuildContext context) {
    final isTablet = screenWidth > 600;
    final titleFont = isTablet ? 30.0 : screenWidth * 0.05;
    final subtitleFont = isTablet ? 16.0 : screenWidth * 0.03;
    final subtitleTopGap = isTablet ? 8.0 : 4.0;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: titleFont,
                  fontWeight: FontWeight.bold,
                ),
                textScaler: const TextScaler.linear(1.0),
              ),
              SizedBox(height: subtitleTopGap),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: subtitleFont,
                ),
                textScaler: const TextScaler.linear(1.0),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
