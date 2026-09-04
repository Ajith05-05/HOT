import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/audition_availability.dart';
import 'package:house_of_talent/models/audition_model.dart';
import 'package:house_of_talent/models/talent_audition_scheduling.dart';
import 'package:house_of_talent/providers/audition_provider.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';
import 'package:house_of_talent/screens/feed/feed_screen.dart';
import 'package:house_of_talent/screens/organization/org_auditions_screen.dart';
import 'package:house_of_talent/screens/organization/org_events_screen.dart';
import 'package:house_of_talent/screens/profile/profile_screen.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

enum _AuditionTab {
  all,
  upcoming,
  inProgress,
  completed,
}

class TalentAuditionsScreen extends ConsumerStatefulWidget {
  const TalentAuditionsScreen({super.key});

  @override
  ConsumerState<TalentAuditionsScreen> createState() =>
      _TalentAuditionsScreenState();
}

class _TalentAuditionsScreenState extends ConsumerState<TalentAuditionsScreen> {
  final TextEditingController _searchController = TextEditingController();
  _AuditionTab _activeTab = _AuditionTab.all;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrapAuditions();
    });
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

    final filtered = auditionsState.auditions.where(_matchesFilters).toList()
      ..sort((a, b) => _sortDate(a).compareTo(_sortDate(b)));

    return Container(
      decoration:
          const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
      child: SafeArea(
        top: false,
        child: Column(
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
                        subtitle: 'Manage your active and past casting events',
                        screenWidth: screenWidth),
                  ),
                  const SizedBox(height: 18),
                  HorizontalPadding(child: _buildSearchRow(screenWidth)),
                  const SizedBox(height: 12),
                  _buildFilterTabs(screenWidth),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await _bootstrapAuditions();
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
                              0,
                              screenWidth * 0.045,
                              20,
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: _TalentAuditionListCard(
                                  audition: filtered[index],
                                ),
                              );
                            },
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Map<String, dynamic>? _buildFindMap() {
    final talentId = HiveStorageService.getProductId();
    if (talentId == null || talentId <= 0) return null;
    return <String, dynamic>{
      "roles.talents.id": talentId,
    };
  }

  Future<void> _fetchAuditionsForActiveType() async {
    await ref
        .read(auditionProvider.notifier)
        .getAllAuditions(find: _buildFindMap());
  }

  Future<void> _bootstrapAuditions() async {
    await _fetchAuditionsForActiveType();
  }

  Widget _buildHeader(double screenWidth, String profileImage) {
    final isTablet = screenWidth > 600;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'AUDITIONS',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: screenWidth * 0.05,
                  fontWeight: FontWeight.bold,
                ),
                textScaler: const TextScaler.linear(1.0),
              ),
              const SizedBox(height: 4),
              Text(
                'Manage your active and past casting events',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: screenWidth * 0.03,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Stack(
          children: [
            Container(
              width: isTablet ? 56 : 48,
              height: isTablet ? 56 : 48,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF1F1F1F),
              ),
              child: Icon(
                Icons.notifications_outlined,
                color: Colors.white,
                size: isTablet ? 28 : 24,
              ),
            ),
            Positioned(
              right: isTablet ? 8 : 6,
              top: isTablet ? 8 : 6,
              child: GradientDot(
                size: isTablet ? 10 : 9,
              ),
            )
          ],
        ),
        SizedBox(width: isTablet ? 14 : 10),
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
            imageUrl: profileImage.isNotEmpty ? profileImage : null,
            assetPath:
                profileImage.isEmpty ? 'assets/images/profile.png' : null,
            size: isTablet ? 56 : 48,
            borderColor: const Color(0xFF1F1F1F),
            borderWidth: 1.5,
          ),
        ),
      ],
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
            Icons.swap_vert_rounded,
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
        0,
        screenWidth * 0.045,
        20,
      ),
      itemCount: 6,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (_, __) => Shimmer.fromColors(
        baseColor: const Color(0xFF1A1A1A),
        highlightColor: Colors.grey[700]!,
        child: _TalentAuditionListCard(
          audition: Audition(
              is_event: false,
              id: 0,
              isActive: true,
              createdOn: DateTime(1878),
              auditionMode: 'open',
              auditionTypeTitle: 'description',
              auditionTypeIndex: 0,
              currentStep: 0,
              isDraft: false,
              assignedPrs: [],
              detailsVisibleForPr: false,
              prCanRequest: true,
              project: ProjectModel(
                  title: 'title',
                  description: 'description',
                  location: 'location',
                  genres: [],
                  platform: 'platform',
                  languages: []),
              roles: []),
        ),
      ),
    );
  }

  bool _matchesFilters(Audition audition) {
    final talentId = HiveStorageService.getProductId() ?? 0;
    if (talentId > 0 && !audition.hasSubmittedRoleForTalent(talentId)) {
      return false;
    }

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

class _TalentAuditionListCard extends StatelessWidget {
  final Audition audition;
  const _TalentAuditionListCard({required this.audition});

  List<Role> _submittedRolesForCurrentTalent() {
    final talentId = HiveStorageService.getProductId() ?? 0;
    if (talentId <= 0) return const [];
    return audition.submittedRolesForTalent(talentId);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final project = audition.project;
    final displayTitle =
        project.title.trim().isEmpty ? 'Untitled' : project.title.trim();
    final tag = audition.auditionTypeTitle ?? 'Unnamed';
    final eventDate = _formatDate(project.shootStartDate);
    final closeDate = _formatDate(project.lastDateToRespond);
    final submittedRoles = _submittedRolesForCurrentTalent();
    final roleCount = submittedRoles.length;
    final avatars = submittedRoles
        .expand((role) => role.selectedTalents)
        .whereType<dynamic>()
        .take(4)
        .toList();
    final avatarStackWidth =
        avatars.isEmpty ? 0.0 : 28.0 + ((avatars.length - 1) * 23.0);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  TalentAuditionRoleDetailsScreen(audition: audition),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF1D1D1D),
            borderRadius: BorderRadius.circular(18),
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
                        fontSize: screenWidth * 0.05,
                      ),
                    ),
                  ),
                  // from org side need a buton that click need to select multiple accepted only talent status as selected and update the audition that need like ui side is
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
                        color: const Color(0xFF00D26A),
                        fontWeight: FontWeight.w600,
                        fontSize: screenWidth * 0.025,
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
                  GradientColorize(
                    child: Text(
                      eventDate,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.03,
                      ),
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
                          fontSize: screenWidth * 0.023,
                        ),
                      ),
                      GradientColorize(
                        child: Text(
                          closeDate,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: screenWidth * 0.028,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    width: avatarStackWidth,
                    height: 28,
                    child: Stack(
                      children: [
                        for (int i = 0; i < avatars.length; i++)
                          Positioned(
                            left: i * 23,
                            child: CircleAvatar(
                              radius: 14,
                              backgroundColor: Colors.grey[700],
                              backgroundImage: _safeImageProvider(avatars[i]),
                              child: _safeImageProvider(avatars[i]) == null
                                  ? const Icon(Icons.person, size: 11)
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ),
                  GradientColorize(
                    child: Text(
                      '$roleCount Roles',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: screenWidth * 0.025,
                      ),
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

class TalentAuditionRoleDetailsScreen extends ConsumerStatefulWidget {
  final Audition? audition;
  const TalentAuditionRoleDetailsScreen({super.key, required this.audition});

  @override
  ConsumerState<TalentAuditionRoleDetailsScreen> createState() =>
      _TalentAuditionRoleDetailsScreenState();
}

class _TalentAuditionRoleDetailsScreenState
    extends ConsumerState<TalentAuditionRoleDetailsScreen> {
  Audition? _audition;
  bool _isUpdatingStatus = false;
  bool _isUpdatingSlot = false;
  bool _isRefreshingAudition = true;

  @override
  void initState() {
    super.initState();
    _audition = widget.audition;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAuditionDetail();
    });
  }

  Future<void> _refreshAuditionDetail() async {
    final base = _audition;
    final id = base?.id;
    if (id == null || id <= 0) {
      if (mounted) {
        setState(() {
          _isRefreshingAudition = false;
        });
      }
      return;
    }
    await ref.read(auditionProvider.notifier).getAuditionById(id);
    final latest = ref.read(auditionProvider).auditionDetail;
    if (!mounted) return;
    setState(() {
      _audition = latest ?? _audition;
      _isRefreshingAudition = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isRefreshingAudition) {
      return Scaffold(
        backgroundColor: AppColors.homeGradientBottom,
        body: Container(
          decoration:
              const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
          child: const SafeArea(
            child: Center(
              child: GradientCircularProgressIndicator(),
            ),
          ),
        ),
      );
    }

    final audition = _audition;
    if (audition == null) {
      return Scaffold(
        backgroundColor: AppColors.homeGradientBottom,
        body: Container(
          decoration:
              const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 40,
                          height: 40,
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
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Audition',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Expanded(
                  child: Center(
                    child: Text(
                      'Audition details not available',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final talentId = HiveStorageService.getProductId() ?? -1;
    final auditionPublished = audition.isDraft == false;
    final matchedRoleEntries = audition.roles.asMap().entries.where(
      (entry) {
        final role = entry.value;
        if (!role.selectedTalents.any((t) => t.id == talentId)) return false;
        if (role.isSelectionSubmitted) return true;
        if (auditionPublished) return true;
        return role.isVisibleToTalent(talentId);
      },
    );
    final visibleRoles = matchedRoleEntries
        .map((entry) => MapEntry<int, Role>(entry.key, entry.value))
        .toList();
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Container(
        decoration:
            const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            width: 40,
                            height: 40,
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
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            audition.project.title.trim().isEmpty
                                ? 'Audition'
                                : audition.project.title.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1A1A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Row(
                        children: [
                          const GradientColorize(
                            child: Icon(Icons.badge_outlined,
                                color: Colors.white, size: 16),
                          ),
                          const SizedBox(width: 8),
                          GradientColorize(
                            child: Text(
                              '${visibleRoles.length} matched ${visibleRoles.length == 1 ? 'role' : 'roles'}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color:
                                  const Color(0xFF00D26A).withValues(alpha: .2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              audition.auditionStatus.isEmpty
                                  ? 'Upcoming'
                                  : audition.auditionStatus,
                              style: const TextStyle(
                                color: Color(0xFF00D26A),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: visibleRoles.isEmpty
                    ? const Center(
                        child: Text(
                          'No roles found for this talent',
                          style: TextStyle(color: Colors.white70),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                        children: [
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1D1D1D),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.white10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Project Details',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _detailLine(
                                  'Title',
                                  audition.project.title,
                                ),
                                _detailLine(
                                  'Description',
                                  audition.project.description,
                                ),
                                _detailLine(
                                  'Location',
                                  audition.project.location,
                                ),
                                _detailLine(
                                  'Platform',
                                  audition.project.platform,
                                ),
                                _detailLine(
                                  'Audition Starts',
                                  _formatProjectDate(
                                      audition.project.shootStartDate),
                                  gradientValue: true,
                                ),
                                _detailLine(
                                  'Last Date To Respond',
                                  _formatProjectDate(
                                      audition.project.lastDateToRespond),
                                  gradientValue: true,
                                ),
                                _detailLine(
                                  'Shoot Wrap Date',
                                  _formatProjectDate(
                                      audition.project.shootWrapDate),
                                  gradientValue: true,
                                ),
                                _detailLine(
                                  'Languages',
                                  audition.project.languages.join(', '),
                                ),
                                _detailLine(
                                  'Genres',
                                  audition.project.genres.join(', '),
                                ),
                              ],
                            ),
                          ),
                          ...List.generate(visibleRoles.length, (index) {
                            final roleEntry = visibleRoles[index];
                            final role = roleEntry.value;
                            final roleIndex = roleEntry.key;
                            final responseDeadlineIso =
                                audition.project.lastDateToRespond;
                            final isResponseDeadlinePassed =
                                _isResponseDeadlinePassed(responseDeadlineIso);
                            final isTalentViewClosed =
                                isResponseDeadlinePassed ||
                                    role.roleStatus.trim().toLowerCase() ==
                                        'closed';
                            final displayRoleStatus =
                                isTalentViewClosed ? 'Closed' : 'Open';
                            final matchedTalent = _findTalent(role, talentId);
                            final talentSelectionStatus =
                                (role.selectedTalentStatus[
                                            talentId.toString()] ??
                                        '')
                                    .trim()
                                    .toLowerCase();
                            final normalizedTalentStatus =
                                _normalizeTalentResponseStatus(
                                    talentSelectionStatus);
                            final isAccepted =
                                normalizedTalentStatus == 'accepted';
                            final isFinalized =
                                normalizedTalentStatus == 'finalized';
                            final isDenied = normalizedTalentStatus == 'denied';
                            final isInterested =
                                normalizedTalentStatus == 'interested';
                            final scheduling =
                                role.talentScheduling[talentId.toString()];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1D1D1D),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.white10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: GradientColorize(
                                          child: Text(
                                            'Role ${index + 1} - ${role.roleTitle.trim().isEmpty ? role.roleType : role.roleTitle}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 9, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: isTalentViewClosed
                                              ? Colors.redAccent
                                                  .withValues(alpha: 0.2)
                                              : const Color(0xFF00D26A)
                                                  .withValues(alpha: 0.2),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          displayRoleStatus,
                                          style: TextStyle(
                                            color: isTalentViewClosed
                                                ? Colors.redAccent
                                                : const Color(0xFF00D26A),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  if (!isTalentViewClosed) ...[
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.schedule,
                                          size: 14,
                                          color: Colors.white60,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          _responseWindowLabel(
                                              responseDeadlineIso),
                                          style: const TextStyle(
                                            color: Colors.white60,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  Divider(
                                      color:
                                          Colors.white.withValues(alpha: .12),
                                      height: 1),
                                  const SizedBox(height: 8),
                                  _detailLine('Role Type', role.roleType),
                                  _detailLine('Gender', role.gender),
                                  _detailLine('Age',
                                      '${role.ageMin}-${role.ageMax} yrs'),
                                  _detailLine('City', role.city),
                                  _detailLine(
                                      'Category', role.category.join(', ')),
                                  if (role.characterBrief.trim().isNotEmpty)
                                    _detailLine('Character Brief',
                                        role.characterBrief.trim()),
                                  if (matchedTalent != null) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: screenWidth * 0.05,
                                          backgroundColor: Colors.grey[700],
                                          backgroundImage:
                                              matchedTalent.image.isNotEmpty
                                                  ? NetworkImage(
                                                      matchedTalent.image)
                                                  : null,
                                          child: matchedTalent.image.isEmpty
                                              ? const Icon(Icons.person,
                                                  size: 14)
                                              : null,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            matchedTalent.name.isEmpty
                                                ? 'Selected Talent'
                                                : matchedTalent.name,
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 14),
                                  if (isFinalized)
                                    _buildAcceptedSchedulingSection(
                                      roleIndex: roleIndex,
                                      talentId: talentId,
                                      scheduling: scheduling,
                                      statusLabel: 'Finalized',
                                      waitingMessage:
                                          'You\'re finalized. Waiting for audition timings from the organization.',
                                    )
                                  else if (isTalentViewClosed)
                                    SizedBox(
                                      width: double.infinity,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 14),
                                        decoration: BoxDecoration(
                                          color: Colors.white12,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        alignment: Alignment.center,
                                        child: const Text(
                                          'Closed',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                    )
                                  else if (isAccepted)
                                    _buildAcceptedSchedulingSection(
                                      roleIndex: roleIndex,
                                      talentId: talentId,
                                      scheduling: scheduling,
                                      statusLabel: 'Accepted',
                                      waitingMessage:
                                          'Waiting for audition timings from the organization.',
                                    )
                                  else if (isDenied)
                                    SizedBox(
                                      width: double.infinity,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 14),
                                        decoration: BoxDecoration(
                                          color: Colors.redAccent,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        alignment: Alignment.center,
                                        child: const Text(
                                          'Denied',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                    )
                                  else if (isInterested)
                                    SizedBox(
                                      width: double.infinity,
                                      child: GradientButton(
                                        onPressed: null,
                                        borderRadius: 20,
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 14),
                                        child: const Text(
                                          'Marked as Interested',
                                          style: TextStyle(
                                            color: Color(0xFF131313),
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: _isUpdatingStatus
                                                ? null
                                                : () => _updateRoleTalentStatus(
                                                      roleIndex: roleIndex,
                                                      talentId: talentId,
                                                      status: 'denied',
                                                    ),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: Colors.redAccent,
                                              side: const BorderSide(
                                                  color: Colors.redAccent),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                            ),
                                            child: const Text('Deny'),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: GradientButton(
                                            onPressed: _isUpdatingStatus
                                                ? null
                                                : () => _updateRoleTalentStatus(
                                                      roleIndex: roleIndex,
                                                      talentId: talentId,
                                                      status: 'accepted',
                                                    ),
                                            borderRadius: 20,
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 14),
                                            child: const Text(
                                              'Accept',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _updateRoleTalentStatus({
    required int roleIndex,
    required int talentId,
    required String status,
  }) async {
    final audition = _audition;
    if (audition == null) return;
    final auditionId = audition.id;
    if (auditionId == null || auditionId <= 0) return;
    if (roleIndex < 0 || roleIndex >= audition.roles.length) return;
    if (_isResponseDeadlinePassed(audition.project.lastDateToRespond)) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Response deadline is over for this audition.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    final currentRole = audition.roles[roleIndex];
    if (currentRole.roleStatus.trim().toLowerCase() == 'closed') {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('This role is closed and is view-only.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isUpdatingStatus = true;
    });

    final updatedRoles = List<Role>.from(audition.roles);
    final role = updatedRoles[roleIndex];
    final roleTalents = List<TalentModel>.from(role.selectedTalents);
    final hasTalentInList = roleTalents.any((t) => t.id == talentId);
    if (!hasTalentInList) {
      roleTalents.add(await _buildCurrentTalentSnapshot(talentId));
    }
    final updatedStatus = <String, String>{
      ...role.selectedTalentStatus,
      talentId.toString(): status,
    };
    updatedRoles[roleIndex] = Role(
      roleCount: role.roleCount,
      roleType: role.roleType,
      roleTitle: role.roleTitle,
      roleStatus: role.roleStatus,
      characterBrief: role.characterBrief,
      category: role.category,
      gender: role.gender,
      ageMin: role.ageMin,
      ageMax: role.ageMax,
      city: role.city,
      experience: role.experience,
      languages: role.languages,
      eyeColor: role.eyeColor,
      skinTone: role.skinTone,
      selectedTalents: roleTalents,
      selectedTalentStatus: updatedStatus,
      talentScheduling: role.talentScheduling,
    );

    final updatedAudition = Audition(
      is_event: false,
      auditionMode: audition.auditionMode,
      id: audition.id,
      isActive: audition.isActive,
      createdOn: audition.createdOn,
      creatorId: audition.creatorId,
      auditionStatus: audition.auditionStatus,
      type: audition.type,
      auditionTypeTitle: audition.auditionTypeTitle,
      auditionTypeIndex: audition.auditionTypeIndex,
      currentStep: audition.currentStep,
      isDraft: audition.isDraft,
      assignedPrs: audition.assignedPrs,
      detailsVisibleForPr: audition.detailsVisibleForPr,
      prCanRequest: audition.prCanRequest,
      project: audition.project,
      roles: updatedRoles,
      availabilities: audition.availabilities,
    );

    final ok = await ref.read(auditionProvider.notifier).updateAudition(
          model: updatedAudition,
          auditionId: auditionId,
        );

    if (!mounted) return;
    setState(() {
      _isUpdatingStatus = false;
      if (ok) {
        _audition = updatedAudition;
      }
    });

    AppMessenger.showSnackBar(
      context,
      SnackBar(
        content: Text(ok ? 'Status updated' : 'Failed to update status'),
        backgroundColor: ok ? Colors.green : Colors.red,
      ),
    );

    if (ok) {
      final creatorId = audition.creatorId;
      if (creatorId != null && creatorId > 0) {
        final latestRole = updatedRoles[roleIndex];
        final t = _findTalent(latestRole, talentId);
        final fallbackTalentName = (HiveStorageService.getName() ?? '').trim();
        final talentName = (t?.name ?? '').trim().isNotEmpty
            ? t!.name.trim()
            : (fallbackTalentName.isNotEmpty ? fallbackTalentName : 'Talent');
        final roleLabel = latestRole.roleTitle.trim().isEmpty
            ? latestRole.roleType.trim()
            : latestRole.roleTitle.trim();
        final senderImage = (t?.image ?? '').trim().isNotEmpty
            ? t!.image.trim()
            : (HiveStorageService.getProfileImage() ?? '').trim();
        await AuditionNotificationService.sendAuditionTalentResponseToCreator(
          creatorId: creatorId,
          status: status,
          talentName: talentName,
          talentProductId: talentId,
          auditionId: auditionId,
          roleTitle: roleLabel,
          senderImage: senderImage,
        );
      }
    }
  }

  Widget _buildAcceptedSchedulingSection({
    required int roleIndex,
    required int talentId,
    required TalentAuditionScheduling? scheduling,
    String statusLabel = 'Accepted',
    String waitingMessage =
        'Waiting for audition timings from the organization.',
  }) {
    if (scheduling == null || !scheduling.hasOffers) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFF00D26A),
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.center,
            child: Text(
              statusLabel,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            waitingMessage,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
        ],
      );
    }

    if (scheduling.hasChosen && scheduling.chosenSlot != null) {
      final slot = scheduling.chosenSlot!;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF1F2A24),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: const Color(0xFF00D26A).withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.event_available,
                        color: Color(0xFF00D26A), size: 18),
                    const SizedBox(width: 8),
                    Text(
                      statusLabel == 'Finalized'
                          ? 'Finalized · Audition scheduled'
                          : 'Audition scheduled',
                      style: const TextStyle(
                        color: Color(0xFF00D26A),
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.lock_outline,
                        color: Colors.white38, size: 16),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _formatSchedulingDate(slot.date),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  slot.displayRange(),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF00D26A),
            borderRadius: BorderRadius.circular(20),
          ),
          alignment: Alignment.center,
          child: Text(
            statusLabel,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          statusLabel == 'Finalized'
              ? 'You\'re finalized — choose your audition slot'
              : 'Choose your audition timing',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'You can select only one open slot. Locked slots are taken by another talent.',
          style: TextStyle(color: Colors.white54, fontSize: 12),
        ),
        const SizedBox(height: 10),
        ...() {
          final claims = _audition?.slotClaimsByKey() ?? const {};
          return scheduling.offeredSlots.map((slot) {
            final claim = claims[slot.slotKey()];
            final takenByOther =
                claim != null && claim.talentId != talentId;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _isUpdatingSlot || takenByOther
                      ? null
                      : () => _chooseAuditionSlot(
                            roleIndex: roleIndex,
                            talentId: talentId,
                            slot: slot,
                            offeredSlots: scheduling.offeredSlots,
                          ),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: takenByOther
                          ? const Color(0xFF2A2222)
                          : const Color(0xFF252525),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: takenByOther
                            ? Colors.white24
                            : AppColors.notice.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _formatSchedulingDate(slot.date),
                                style: TextStyle(
                                  color: takenByOther
                                      ? Colors.white38
                                      : Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                slot.displayRange(),
                                style: TextStyle(
                                  color: takenByOther
                                      ? Colors.white30
                                      : Colors.white60,
                                  fontSize: 13,
                                ),
                              ),
                              if (takenByOther) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Taken by ${claim.name}',
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Icon(
                          takenByOther
                              ? Icons.lock_outline
                              : Icons.chevron_right,
                          color: takenByOther
                              ? Colors.white24
                              : (_isUpdatingSlot
                                  ? Colors.white24
                                  : AppColors.notice),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          });
        }(),
      ],
    );
  }

  String _formatSchedulingDate(String isoDate) {
    final parsed = DateTime.tryParse(isoDate);
    if (parsed == null) return isoDate;
    return DateFormat('EEE, d MMM yyyy').format(parsed);
  }

  Future<void> _chooseAuditionSlot({
    required int roleIndex,
    required int talentId,
    required AuditionTimeSlot slot,
    required List<AuditionTimeSlot> offeredSlots,
  }) async {
    final allowed = offeredSlots.any((s) => s.matchesSlot(slot));
    if (!allowed) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text(
          'Confirm timing',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Confirm ${_formatSchedulingDate(slot.date)} · ${slot.displayRange()}?\n\nYou cannot change this later.',
          style: const TextStyle(color: Colors.white70, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Confirm',
              style: TextStyle(color: AppColors.notice),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Re-fetch so we never lock a slot another talent just claimed.
    final auditionIdHint = _audition?.id;
    if (auditionIdHint != null && auditionIdHint > 0) {
      await ref.read(auditionProvider.notifier).getAuditionById(auditionIdHint);
      if (!mounted) return;
      final refreshed = ref.read(auditionProvider).auditionDetail;
      if (refreshed != null) {
        setState(() => _audition = refreshed);
      }
    }

    final audition = _audition;
    if (audition == null) return;
    final auditionId = audition.id;
    if (auditionId == null || auditionId <= 0) return;
    if (roleIndex < 0 || roleIndex >= audition.roles.length) return;

    final role = audition.roles[roleIndex];
    final existing = role.talentScheduling[talentId.toString()];
    if (existing?.hasChosen == true) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('You have already chosen an audition timing.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final claim = audition.slotClaimsByKey()[slot.slotKey()];
    if (claim != null && claim.talentId != talentId) {
      AppMessenger.showSnackBar(
        context,
        SnackBar(
          content: Text(
            'This slot was already locked by ${claim.name}. Pick another.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      setState(() {});
      return;
    }

    setState(() => _isUpdatingSlot = true);

    final updatedScheduling = Map<String, TalentAuditionScheduling>.from(
      role.talentScheduling,
    );
    updatedScheduling[talentId.toString()] = TalentAuditionScheduling(
      offeredSlots: offeredSlots,
      chosenSlot: slot,
      chosenAt: DateTime.now().toUtc(),
    );

    final updatedRoles = List<Role>.from(audition.roles);
    updatedRoles[roleIndex] =
        role.copyWith(talentScheduling: updatedScheduling);

    final updatedAudition = Audition(
      is_event: false,
      auditionMode: audition.auditionMode,
      id: audition.id,
      isActive: audition.isActive,
      createdOn: audition.createdOn,
      creatorId: audition.creatorId,
      auditionStatus: audition.auditionStatus,
      type: audition.type,
      auditionTypeTitle: audition.auditionTypeTitle,
      auditionTypeIndex: audition.auditionTypeIndex,
      currentStep: audition.currentStep,
      isDraft: audition.isDraft,
      assignedPrs: audition.assignedPrs,
      detailsVisibleForPr: audition.detailsVisibleForPr,
      prCanRequest: audition.prCanRequest,
      project: audition.project,
      roles: updatedRoles,
      availabilities: audition.availabilities,
    );

    final ok = await ref.read(auditionProvider.notifier).updateAudition(
          model: updatedAudition,
          auditionId: auditionId,
        );

    if (!mounted) return;
    setState(() {
      _isUpdatingSlot = false;
      if (ok) _audition = updatedAudition;
    });

    AppMessenger.showSnackBar(
      context,
      SnackBar(
        content: Text(
          ok ? 'Audition timing confirmed' : 'Failed to save timing',
        ),
        backgroundColor: ok ? Colors.green : Colors.red,
      ),
    );

    if (ok) {
      final creatorId = audition.creatorId;
      if (creatorId != null && creatorId > 0) {
        final latestRole = updatedRoles[roleIndex];
        final t = _findTalent(latestRole, talentId);
        final fallbackTalentName = (HiveStorageService.getName() ?? '').trim();
        final talentName = (t?.name ?? '').trim().isNotEmpty
            ? t!.name.trim()
            : (fallbackTalentName.isNotEmpty ? fallbackTalentName : 'Talent');
        final roleLabel = latestRole.roleTitle.trim().isEmpty
            ? latestRole.roleType.trim()
            : latestRole.roleTitle.trim();
        final senderImage = (t?.image ?? '').trim().isNotEmpty
            ? t!.image.trim()
            : (HiveStorageService.getProfileImage() ?? '').trim();
        final slotLabel =
            '${_formatSchedulingDate(slot.date)} · ${slot.displayRange()}';
        await AuditionNotificationService.sendAuditionSlotChosenToCreator(
          creatorId: creatorId,
          talentName: talentName,
          talentProductId: talentId,
          auditionId: auditionId,
          roleTitle: roleLabel,
          slotLabel: slotLabel,
          senderImage: senderImage,
        );
      }
    }
  }

  TalentModel? _findTalent(Role role, int talentId) {
    for (final talent in role.selectedTalents) {
      if (talent.id == talentId) return talent;
    }
    return null;
  }

  Future<TalentModel> _buildCurrentTalentSnapshot(int talentId) async {
    TalentModel? matched;
    try {
      final response = await TalentService.getTalentById(talentId);
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final result = decoded['result'];
        dynamic row;
        if (result is List && result.isNotEmpty) {
          row = result.first;
        } else if (result is Map && result['data'] is List) {
          final list = result['data'] as List;
          if (list.isNotEmpty) row = list.first;
        } else if (result is Map && result['data'] is Map) {
          row = result['data'];
        }
        if (row is Map) {
          final map = Map<String, dynamic>.from(row);
          final customerId = int.tryParse('${map['customer_id']}') ?? 0;
          matched = TalentModel.fromJson(map, customerId);
        }
      }
    } catch (_) {
      // fallback below
    }

    final fallbackName = (HiveStorageService.getName() ?? '').trim();
    final fallbackImage = (HiveStorageService.getProfileImage() ?? '').trim();
    final resolvedName = (matched?.name ?? '').trim().isNotEmpty
        ? matched!.name.trim()
        : fallbackName;
    final resolvedImage = (matched?.image ?? '').trim().isNotEmpty
        ? matched!.image.trim()
        : (matched?.profileImage ?? '').trim().isNotEmpty
            ? matched!.profileImage.trim()
            : fallbackImage;
    final resolvedCategories = (matched?.categoryNames ?? const <String>[])
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();
    final resolvedExp = matched?.industryExperience ?? 0;
    return TalentModel(
      id: talentId,
      customerId: 0,
      allowPr: false,
      industryExperience: resolvedExp,
      name: resolvedName,
      image: resolvedImage,
      profileImage: resolvedImage,
      categoryNames: resolvedCategories,
      assets: matched?.assets ??
          (resolvedImage.isNotEmpty
              ? [
                  {
                    'image_source': resolvedImage,
                    'image_width': 0,
                    'image_height': 0,
                  },
                ]
              : const []),
      categories: matched?.categories ??
          resolvedCategories
              .map(
                (name) => {
                  'id': 0,
                  'categories': name,
                  'path': '/$name',
                },
              )
              .toList(),
      age: 0,
      about: '',
      gender: '',
      likeCount: 0,
      events: const <EventModel>[],
    );
  }

  String _formatProjectDate(String? iso) {
    if (iso == null || iso.trim().isEmpty) return '-';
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
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  bool _isResponseDeadlinePassed(String? iso) {
    final deadline = _parseResponseDeadline(iso);
    if (deadline == null) return false;
    return DateTime.now().isAfter(deadline);
  }

  String _responseWindowLabel(String? iso) {
    final deadline = _parseResponseDeadline(iso);
    if (deadline == null) return 'No response deadline';
    final diff = deadline.difference(DateTime.now());
    if (diff.inSeconds <= 0) return 'Closed';
    if (diff.inHours < 24) {
      final hours = diff.inMinutes <= 0 ? 1 : (diff.inMinutes / 60).ceil();
      return '$hours hrs remaining';
    }
    final days = (diff.inHours / 24).ceil();
    return '$days days remaining';
  }

  String _normalizeTalentResponseStatus(String status) {
    final raw = status.trim().toLowerCase();
    if (raw == 'finalized') return 'finalized';
    if (raw == 'interested' || raw == 'interest') return 'interested';
    if (raw == 'accepted' || raw == 'accept') return 'accepted';
    if (raw == 'denied' ||
        raw == 'reject' ||
        raw == 'rejected' ||
        raw == 'declined' ||
        raw == 'deny') {
      return 'denied';
    }
    return 'pending';
  }

  DateTime? _parseResponseDeadline(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final raw = value.trim();

    // If API starts sending full datetime, use it directly.
    if (raw.contains('T')) {
      return DateTime.tryParse(raw);
    }

    // Supports date-only formats like "2026-05-7" or "2026-5-07".
    final parts = raw.split('-');
    if (parts.length != 3) return DateTime.tryParse(raw);
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) {
      return DateTime.tryParse(raw);
    }

    // Date-only deadline is treated as end of that day.
    return DateTime(year, month, day, 23, 59, 59, 999);
  }

  Widget _detailLine(String title, String value, {bool gradientValue = false}) {
    final safeValue = value.trim().isEmpty ? '-' : value.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(color: Colors.white70, fontSize: 13),
          children: [
            TextSpan(
              text: '$title: ',
              style: const TextStyle(
                color: Colors.white54,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (gradientValue)
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: GradientColorize(
                  child: Text(
                    safeValue,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                    ),
                  ),
                ),
              )
            else
              TextSpan(text: safeValue),
          ],
        ),
      ),
    );
  }
}
