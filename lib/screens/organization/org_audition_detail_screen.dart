import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/audition_availability.dart';
import 'package:house_of_talent/widgets/audition_availability_calendar_sheet.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/models/audition_model.dart';
import 'package:house_of_talent/providers/audition_provider.dart';
import 'package:house_of_talent/services/audition_service.dart';
import 'package:house_of_talent/screens/organization/org_assign_managers_screen.dart';
import 'package:house_of_talent/screens/organization/audition_casting_roles_screen.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/utils/serial_queue.dart';

class OrganizationAuditionDetailScreen extends ConsumerStatefulWidget {
  final int auditionId;
  final String? initialRoleName;
  final String? initialRoleResponseFilter;
  const OrganizationAuditionDetailScreen({
    super.key,
    required this.auditionId,
    this.initialRoleName,
    this.initialRoleResponseFilter,
  });

  @override
  ConsumerState<OrganizationAuditionDetailScreen> createState() =>
      _OrganizationAuditionDetailScreenState();
}

class _OrganizationAuditionDetailScreenState
    extends ConsumerState<OrganizationAuditionDetailScreen> {
  Audition? _audition;
  bool _isLoading = true;
  bool _hasHandledInitialRoleOpen = false;
  int _selectedCastingRoleIndex = 0;
  String? _initialPipelineFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadLatestAudition();
    });
  }

  Future<void> _loadLatestAudition() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });
    final endpoint =
        "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionGetall}";
    AuditionService.logTraffic(
      tag: 'OrgAuditionDetailScreen',
      action: 'FETCH AUDITION DETAIL (ID: ${widget.auditionId})',
      endpoint: endpoint,
      payload: {
        "find": {"id": widget.auditionId}
      },
    );
    await ref
        .read(auditionProvider.notifier)
        .getAuditionById(widget.auditionId);
    if (!mounted) return;
    final latest = ref.read(auditionProvider).auditionDetail;
    setState(() {
      _audition = latest;
      _isLoading = false;
    });
    await _maybeOpenInitialRoleFromNotification();
  }

  Future<void> _maybeOpenInitialRoleFromNotification() async {
    if (_hasHandledInitialRoleOpen || !mounted || _audition == null) return;
    _hasHandledInitialRoleOpen = true;
    final roleName = (widget.initialRoleName ?? '').trim().toLowerCase();
    if (roleName.isEmpty) return;
    final roleIndex = _audition!.roles.indexWhere((role) {
      final title = role.roleTitle.trim().toLowerCase();
      final type = role.roleType.trim().toLowerCase();
      return title == roleName ||
          type == roleName ||
          title.contains(roleName) ||
          type.contains(roleName);
    });
    if (roleIndex < 0) return;
    if (!mounted) return;
    setState(() {
      _selectedCastingRoleIndex = roleIndex;
      final filter =
          (widget.initialRoleResponseFilter ?? '').trim().toLowerCase();
      _initialPipelineFilter =
          filter == 'sent' || filter.isEmpty ? 'pending' : filter;
    });
  }

  final SerialQueue _rolesSaveQueue = SerialQueue();

  /// One action in the casting pipeline can trigger several overlapping saves.
  /// Each save diffs against `_audition` to decide which pushes to send, so
  /// running them in parallel makes every one of them see the same stale roles
  /// and send the same request/rejected push again. Saves run one at a time.
  Future<bool> _updateAuditionRoles(
    List<Role> roles, {
    bool showFeedback = true,
  }) {
    return _rolesSaveQueue.run(
      () => _saveAuditionRoles(roles, showFeedback: showFeedback),
    );
  }

  Future<bool> _saveAuditionRoles(
    List<Role> roles, {
    bool showFeedback = true,
  }) async {
    if (_audition == null) return false;
    final id = _audition!.id;
    if (id == null || id <= 0) return false;
    final previousRoles = _audition!.roles;
    final updated = _copyAudition(roles: roles);

    final endpoint =
        "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionEdit}";
    AuditionService.logTraffic(
      tag: 'OrgAuditionDetailScreen',
      action: 'UPDATE AUDITION ROLES (ID: $id)',
      endpoint: endpoint,
      payload: updated.toJson(),
    );

    final ok = await ref.read(auditionProvider.notifier).updateAudition(
          model: updated,
          auditionId: id,
        );

    if (!mounted) return false;
    if (!ok) {
      final err = ref.read(auditionProvider).error;
      AppMessenger.showSnackBar(
        context,
        SnackBar(content: Text(err ?? 'Failed to update audition')),
      );
      return false;
    }

    setState(() {
      _audition = updated;
      if (_selectedCastingRoleIndex >= roles.length) {
        _selectedCastingRoleIndex =
            roles.isEmpty ? 0 : roles.length - 1;
      }
    });
    if (!mounted) return false;
    if (showFeedback) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text(
            'Audition updated.',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
    await ref.read(auditionProvider.notifier).getAllAuditions();

    ref
        .read(auditionProvider.notifier)
        .sendNotificationsForNewlyAddedTalentsInBackground(
          oldRoles: previousRoles,
          newRoles: roles,
          auditionId: id,
        );

    await _sendRejectedRoleNotificationsForStatusChange(
      oldRoles: previousRoles,
      newRoles: roles,
      audition: updated,
    );
    return true;
  }

  Audition _copyAudition({
    List<Role>? roles,
    Map<String, AuditionDateAvailability>? availabilities,
  }) {
    final current = _audition!;
    return Audition(
      is_event: current.is_event,
      id: current.id,
      isActive: current.isActive,
      createdOn: current.createdOn,
      creatorId: current.creatorId,
      auditionStatus: current.auditionStatus,
      type: current.type,
      auditionTypeTitle: current.auditionTypeTitle,
      auditionMode: current.auditionMode,
      auditionTypeIndex: current.auditionTypeIndex,
      currentStep: current.currentStep,
      isDraft: current.isDraft,
      assignedPrs: current.assignedPrs,
      detailsVisibleForPr: current.detailsVisibleForPr,
      prCanRequest: current.prCanRequest,
      project: current.project,
      roles: roles ?? current.roles,
      availabilities: availabilities ?? current.availabilities,
    );
  }

  Future<bool> _updateAuditionAvailabilities(
    Map<String, AuditionDateAvailability> availabilities, {
    bool showFeedback = true,
  }) async {
    if (_audition == null) return false;
    final id = _audition!.id;
    if (id == null || id <= 0) return false;

    final updated = _copyAudition(availabilities: availabilities);
    final endpoint =
        "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionEdit}";
    AuditionService.logTraffic(
      tag: 'OrgAuditionDetailScreen',
      action: 'UPDATE AUDITION AVAILABILITIES (ID: $id)',
      endpoint: endpoint,
      payload: updated.toJson(),
    );

    final ok = await ref.read(auditionProvider.notifier).updateAudition(
          model: updated,
          auditionId: id,
        );

    if (!mounted) return false;
    if (!ok) {
      final err = ref.read(auditionProvider).error;
      AppMessenger.showSnackBar(
        context,
        SnackBar(content: Text(err ?? 'Failed to save availability')),
      );
      return false;
    }

    setState(() {
      _audition = updated;
    });
    if (showFeedback && mounted) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text(
            'Availability saved.',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
    await ref.read(auditionProvider.notifier).getAuditionById(id);
    if (!mounted) return false;
    final latest = ref.read(auditionProvider).auditionDetail;
    if (latest != null) {
      setState(() => _audition = latest);
    }
    return true;
  }

  Future<void> _openAvailabilityCalendar() async {
    if (_audition == null) return;
    await showAuditionAvailabilityCalendar(
      context,
      initialAvailabilities: _audition!.availabilities,
      slotClaims: _audition!.slotClaimsByKey(),
      onPersist: (availabilities) =>
          _updateAuditionAvailabilities(availabilities, showFeedback: false),
    );
  }

  Future<void> _sendRejectedRoleNotificationsForStatusChange({
    required List<Role> oldRoles,
    required List<Role> newRoles,
    required Audition audition,
  }) async {
    final orgName = (HiveStorageService.getName() ?? '').trim().isNotEmpty
        ? HiveStorageService.getName()!.trim()
        : 'Organization';
    final orgLogo = (HiveStorageService.getProfileImage() ?? '').trim();
    final creatorId = HiveStorageService.getUserId() ?? 0;
    final auditionName = audition.project.title.trim().isNotEmpty
        ? audition.project.title.trim()
        : 'Audition';
    final auditionId = audition.id;

    final roleCount =
        oldRoles.length < newRoles.length ? oldRoles.length : newRoles.length;
    for (var i = 0; i < roleCount; i++) {
      final oldRole = oldRoles[i];
      final newRole = newRoles[i];
      final roleName = newRole.roleTitle.trim().isNotEmpty
          ? newRole.roleTitle.trim()
          : newRole.roleType;
      for (final t in newRole.selectedTalents) {
        if (t.id <= 0) continue;
        final before = (oldRole.selectedTalentStatus[t.id.toString()] ?? '')
            .trim()
            .toLowerCase();
        final now = (newRole.selectedTalentStatus[t.id.toString()] ?? '')
            .trim()
            .toLowerCase();
        final becameRejected =
            now == 'rejected' && before != 'rejected' && before != 'denied';
        if (!becameRejected) continue;
        await AuditionNotificationService
            .sendAuditionRejectedNotificationToTalent(
          talentId: t.id,
          roleName: roleName,
          auditionName: auditionName,
          creatorId: creatorId,
          senderImage: orgLogo,
          senderName: orgName,
          auditionId: auditionId,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.homeGradientBottom,
        body: Container(
          decoration:
              const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
          child: SafeArea(
            child: Center(
              child: GradientCircularProgressIndicator(),
            ),
          ),
        ),
      );
    }
    if (_audition == null) {
      return Scaffold(
        backgroundColor: AppColors.homeGradientBottom,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Unable to load audition',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _loadLatestAudition,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final isTablet = screenWidth > 600;
    final title = _audition!.project.title.trim();
    final roles = _audition!.roles;
    final totalRoles = roles.length;
    final totalRequests =
        roles.fold<int>(0, (sum, role) => sum + role.selectedTalents.length);
    final accepted = roles.fold<int>(
      0,
      (sum, role) =>
          sum +
          role.selectedTalentStatus.values
              .where((status) => status.toLowerCase() == 'accepted')
              .length,
    );

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Container(
        decoration:
            const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  screenWidth * 0.04,
                  screenWidth * 0.02,
                  screenWidth * 0.04,
                  8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            width: 42,
                            height: 42,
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
                            title.isEmpty ? 'Audition' : title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isTablet ? 18 : screenWidth * 0.045,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: _openAvailabilityCalendar,
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B1B1D),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.calendar_month_outlined,
                              color: Color(0xFFE8E8E8),
                              size: 22,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.more_vert,
                          color: Colors.white70,
                          size: 22,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openProjectDetailsSheet(
                        screenWidth: screenWidth,
                        isTablet: isTablet,
                        totalRoles: totalRoles,
                        totalRequests: totalRequests,
                        accepted: accepted,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Text(
                              '',
                              style: TextStyle(
                                color: AppColors.notice,
                                fontSize: screenWidth * 0.032,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '$totalRoles roles · $totalRequests sent · $accepted accepted',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white38,
                                  fontSize: screenWidth * 0.028,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              color: Colors.white54,
                              size: 22,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_draftRoleMessages(_audition!).isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        _draftRoleMessages(_audition!).join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFFFFB37A),
                          fontSize: screenWidth * 0.026,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: AuditionCastingRolesScreen(
                  // Stable key — do not remount when role count changes or
                  // deleting one draft will wipe sibling unsubmitted roles.
                  key: ValueKey('detail-casting-${_audition!.id}'),
                  embedded: true,
                  useDetailPipeline: true,
                  initialRoles: roles,
                  initialRoleIndex: _selectedCastingRoleIndex,
                  defaultSelectionFolder: 'draft',
                  allowAddRole: true,
                  allowRemoveRole: true,
                  initialPipelineFilter: _initialPipelineFilter,
                  onRolesUpdated: (updated) =>
                      _updateAuditionRoles(updated, showFeedback: false),
                  auditionAvailabilities: _audition!.availabilities,
                  auditionId: _audition!.id,
                  projectTitle: _audition!.project.title,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openProjectDetailsSheet({
    required double screenWidth,
    required bool isTablet,
    required int totalRoles,
    required int totalRequests,
    required int accepted,
  }) async {
    final audition = _audition;
    if (audition == null) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1B1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              screenWidth * 0.04,
              12,
              screenWidth * 0.04,
              16,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.82,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Project details',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close, color: Colors.white70),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildProjectDetailsCard(
                            audition: audition,
                            screenWidth: screenWidth,
                            isTablet: isTablet,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _MetricCard(
                                  value: totalRoles.toString(),
                                  label: 'Total Roles',
                                  compact: true,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _MetricCard(
                                  value: totalRequests.toString(),
                                  label: 'Talent Request Sent',
                                  compact: true,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _MetricCard(
                                  value: accepted.toString(),
                                  label: 'Accepted',
                                  compact: true,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _MetricCard(
                                  icon: Icons.groups_outlined,
                                  label: 'Managers',
                                  compact: true,
                                  onTap: () async {
                                    Navigator.pop(ctx);
                                    final updatedAudition =
                                        await Navigator.push<Audition>(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            OrganizationAssignManagersScreen(
                                          audition: audition,
                                        ),
                                      ),
                                    );
                                    if (updatedAudition != null && mounted) {
                                      setState(() {
                                        _audition = updatedAudition;
                                      });
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildProjectDetailsCard({
    required Audition audition,
    required double screenWidth,
    required bool isTablet,
  }) {
    final project = audition.project;
    final typeLabel = (audition.auditionTypeTitle ?? audition.type).trim();
    final shootPeriod = _dateRangeDisplay(
      project.shootStartDate,
      project.shootWrapDate,
    );
    final lastRespond = _formatFullDate(project.lastDateToRespond);
    final frequency = (project.frequency ?? '').trim();
    final isSeries = frequency.isNotEmpty ||
        (project.episodeCount != null && project.episodeCount! > 0);
    final periodLabel =
        frequency.toLowerCase() == 'monthly' ? 'Months' : 'Weeks';
    final periodValue = frequency.toLowerCase() == 'monthly'
        ? (project.months ?? project.weeks)
        : (project.weeks ?? project.months);
    final roleTitles = audition.roles
        .map((r) {
          final title = r.roleTitle.trim().isNotEmpty
              ? r.roleTitle.trim()
              : r.roleType.trim();
          return title;
        })
        .where((t) => t.isNotEmpty)
        .toList();

    Widget row(String label, String value) {
      if (value.trim().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: isTablet ? 140 : screenWidth * 0.28,
              child: Text(
                label,
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: isTablet ? 14 : screenWidth * 0.03,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isTablet ? 14 : screenWidth * 0.032,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1E24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row('Title', project.title),
          if (project.description.trim().isNotEmpty)
            row('Description', project.description.trim()),
          row('Type', typeLabel),
          row('Genre', project.genres.join(', ')),
          row('Languages', project.languages.join(', ')),
          row('Platform', project.platform),
          if (isSeries) ...[
            row('Frequency', frequency),
            if (periodValue != null) row(periodLabel, '$periodValue'),
            if (project.episodeCount != null)
              row('Episodes', '${project.episodeCount}'),
            row('Slot', project.slot ?? ''),
          ],
          if (project.plannedRoleCount != null)
            row('Planned roles', '${project.plannedRoleCount}'),
          row('Shoot period', shootPeriod),
          row('Last date to respond', lastRespond),
          row('Location', project.location),
          row('Roles filled', '${audition.roles.length}'),
          if (roleTitles.isNotEmpty) row('Role titles', roleTitles.join(', ')),
          // ..._draftRoleMessages(audition).map(
          //   (message) => Padding(
          //     padding: const EdgeInsets.only(top: 4),
          //     child: Text(
          //       message,
          //       style: TextStyle(
          //         color: const Color(0xFFFFB37A),
          //         fontSize: isTablet ? 13 : screenWidth * 0.028,
          //         fontWeight: FontWeight.w600,
          //       ),
          //     ),
          //   ),
          // ),
        ],
      ),
    );
  }

  List<String> _draftRoleMessages(Audition audition) {
    final messages = <String>[];
    for (var i = 0; i < audition.roles.length; i++) {
      final role = audition.roles[i];
      if (!role.isSelectionDraft) continue;
      final named = role.roleTitle.trim().isNotEmpty
          ? role.roleTitle.trim()
          : role.roleType.trim();
      final label = named.isNotEmpty ? named : 'Role ${i + 1}';
      messages.add('$label is still in draft');
    }
    return messages;
  }

  String _dateRangeDisplay(String? startIso, String? endIso) {
    final start = _formatFullDate(startIso);
    final end = _formatFullDate(endIso);
    if (start.isEmpty && end.isEmpty) return '';
    if (start.isEmpty) return end;
    if (end.isEmpty) return start;
    return '$start - $end';
  }

  String _formatFullDate(String? iso) {
    if (iso == null || iso.trim().isEmpty) return '';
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
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

class _MetricCard extends StatelessWidget {
  final String? value;
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool compact;

  const _MetricCard({
    this.value,
    required this.label,
    this.icon,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final isTablet = screenWidth > 600;
    final minHeight =
        compact ? (isTablet ? 72.0 : 56.0) : (isTablet ? 140.0 : 90.0);
    final valueSize =
        compact ? (isTablet ? 22.0 : 18.0) : (isTablet ? 34.0 : 28.0);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(
            minHeight: minHeight,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: isTablet ? 16 : 8,
            vertical: compact ? 8 : (isTablet ? 14 : 10),
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF222222),
            borderRadius: BorderRadius.circular(isTablet ? 20 : 14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: value != null
                    ? Text(
                        value!,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: valueSize,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : icon != null
                        ? Icon(
                            icon,
                            color: AppColors.notice,
                            size: isTablet ? 32 : 22,
                          )
                        : const SizedBox(),
              ),
              SizedBox(height: compact ? 4 : (isTablet ? 10 : 6)),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: isTablet ? 14 : 11,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
