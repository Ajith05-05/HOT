import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/audition_model.dart';
import 'package:house_of_talent/providers/audition_provider.dart';
import 'package:house_of_talent/screens/feed/feed_screen.dart';
import 'package:house_of_talent/screens/organization/org_events_screen.dart';
import 'package:house_of_talent/services/manager_service.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class OrganizationAssignManagersScreen extends ConsumerStatefulWidget {
  final Audition audition;
  const OrganizationAssignManagersScreen({
    super.key,
    required this.audition,
  });

  @override
  ConsumerState<OrganizationAssignManagersScreen> createState() =>
      _OrganizationAssignManagersScreenState();
}

bool _assignManagersIsTablet(double screenWidth) => screenWidth > 600;

/// Same horizontal gutter ratio on phone and tablet — full width, no “phone column”.
double _assignManagersHorizontalInset(double screenWidth) {
  return screenWidth * 0.04;
}

/// Typography tuned per form factor: phone follows width; tablet uses stable readable sizes.
class _AssignScreenTypography {
  _AssignScreenTypography({
    required this.title,
    required this.subtitle,
    required this.section,
    required this.body,
    required this.caption,
    required this.buttonPrimary,
    required this.buttonSecondary,
    required this.textButton,
    required this.hint,
    required this.searchInput,
    required this.permissionTitle,
    required this.permissionSubtitle,
    required this.chipName,
    required this.chipRole,
  });

  final double title;
  final double subtitle;
  final double section;
  final double body;
  final double caption;
  final double buttonPrimary;
  final double buttonSecondary;
  final double textButton;
  final double hint;
  final double searchInput;
  final double permissionTitle;
  final double permissionSubtitle;
  final double chipName;
  final double chipRole;

  factory _AssignScreenTypography.fromWidth(double w) {
    final tablet = _assignManagersIsTablet(w);
    if (!tablet) {
      return _AssignScreenTypography(
        title: (w * 0.05).clamp(20.0, 24.0),
        subtitle: (w * 0.033).clamp(13.0, 15.5),
        section: (w * 0.033).clamp(12.5, 15.0),
        body: (w * 0.038).clamp(14.0, 16.0),
        caption: (w * 0.032).clamp(12.0, 13.5),
        buttonPrimary: (w * 0.043).clamp(15.0, 17.0),
        buttonSecondary: (w * 0.036).clamp(13.5, 15.0),
        textButton: (w * 0.036).clamp(13.5, 15.0),
        hint: (w * 0.035).clamp(13.0, 15.0),
        searchInput: (w * 0.038).clamp(14.0, 16.0),
        permissionTitle: (w * 0.038).clamp(14.0, 16.0),
        permissionSubtitle: (w * 0.032).clamp(12.0, 13.5),
        chipName: (w * 0.031).clamp(11.5, 13.0),
        chipRole: (w * 0.024).clamp(9.5, 11.0),
      );
    }
    return _AssignScreenTypography(
      title: (w * 0.038).clamp(26.0, 34.0),
      subtitle: (w * 0.022).clamp(15.0, 18.0),
      section: (w * 0.02).clamp(14.0, 17.0),
      body: (w * 0.02).clamp(15.0, 18.0),
      caption: (w * 0.018).clamp(13.0, 15.0),
      buttonPrimary: (w * 0.022).clamp(16.0, 19.0),
      buttonSecondary: (w * 0.02).clamp(14.5, 17.0),
      textButton: (w * 0.02).clamp(15.0, 17.5),
      hint: (w * 0.019).clamp(14.0, 16.5),
      searchInput: (w * 0.021).clamp(15.0, 18.0),
      permissionTitle: (w * 0.021).clamp(15.5, 18.5),
      permissionSubtitle: (w * 0.018).clamp(13.5, 16.0),
      chipName: (w * 0.02).clamp(13.0, 15.0),
      chipRole: (w * 0.016).clamp(11.0, 13.0),
    );
  }
}

class _OrganizationAssignManagersScreenState
    extends ConsumerState<OrganizationAssignManagersScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _canViewDetails = true;
  bool _canSendRequest = false;

  List<_ManagerItem> _allManagers = <_ManagerItem>[];
  bool _isLoadingManagers = true;
  String? _managerError;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _canViewDetails = widget.audition.detailsVisibleForPr;
    _canSendRequest = widget.audition.prCanRequest;
    _loadManagers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _horizontalInset(
      {required double screenWidth, required Widget child}) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: _assignManagersHorizontalInset(screenWidth),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final isTablet = _assignManagersIsTablet(screenWidth);
    final hInset = _assignManagersHorizontalInset(screenWidth);
    final managers = _allManagers.where(_matchesSearch).toList();
    final selectedManagers =
        managers.where((manager) => manager.assigned).toList(growable: false);
    final unselectedManagers =
        managers.where((manager) => !manager.assigned).toList(growable: false);

    final typ = _AssignScreenTypography.fromWidth(screenWidth);

    final titleStyle = TextStyle(
      color: Colors.white,
      fontSize: typ.title,
      fontWeight: FontWeight.bold,
    );
    final subtitleStyle = TextStyle(
      color: Colors.white60,
      fontSize: typ.subtitle,
    );
    final sectionStyle = TextStyle(
      color: Colors.white.withValues(alpha: 0.45),
      fontSize: typ.section,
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
                  hInset,
                  screenWidth * 0.02,
                  hInset,
                  10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            width: isTablet ? 48 : 42,
                            height: isTablet ? 48 : 42,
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
                        // const SizedBox(width: 14),
                        // Text(
                        //   'Managers',
                        //   style: TextStyle(
                        //     color: Colors.white,
                        //     fontSize: screenWidth * 0.055,
                        //     fontWeight: FontWeight.bold,
                        //   ),
                        //   textScaleFactor: 1.0,
                        // ),
                        // const Spacer(),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Assign Managers',
                      style: titleStyle,
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Add mangers to help you handle this event',
                      style: subtitleStyle,
                    ),
                    const SizedBox(height: 12),
                    Container(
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
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: typ.searchInput,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search by name...',
                          hintStyle: TextStyle(
                            color: Colors.white38,
                            fontSize: typ.hint,
                          ),
                          prefixIcon: Icon(
                            Icons.search,
                            color: Colors.white38,
                            size: isTablet ? 24 : 22,
                          ),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: isTablet ? 14 : 10,
                            vertical: isTablet ? 16 : 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  // padding: EdgeInsets.fromLTRB(
                  //   screenWidth * 0.045,
                  //   0,
                  //   screenWidth * 0.045,
                  //   12,
                  // ),
                  children: [
                    const SizedBox(height: 4),
                    if (selectedManagers.isNotEmpty) ...[
                      _horizontalInset(
                        screenWidth: screenWidth,
                        child: Text(
                          'Selected Managers (${selectedManagers.length})',
                          style: sectionStyle,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_isLoadingManagers)
                      const Padding(
                        padding: EdgeInsets.only(top: 20),
                        child: Center(
                          child: GradientCircularProgressIndicator(),
                        ),
                      )
                    else if (selectedManagers.isNotEmpty) ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
                          SizedBox(width: hInset),
                          ...selectedManagers.map((manager) => Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: _buildSelectedManagerChip(
                                  manager,
                                  typ: typ,
                                  isTablet: isTablet,
                                ),
                              ))
                        ]),
                      ),
                    ],
                    _horizontalInset(
                      screenWidth: screenWidth,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Available Managers (${unselectedManagers.length})',
                              style: sectionStyle,
                            ),
                          ),
                          if (selectedManagers.isNotEmpty)
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.symmetric(
                                  horizontal: isTablet ? 14 : 10,
                                  vertical: isTablet ? 10 : 8,
                                ),
                                minimumSize: Size(0, isTablet ? 44 : 40),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                setState(() {
                                  for (final manager in _allManagers) {
                                    manager.assigned = false;
                                  }
                                });
                              },
                              child: Text(
                                'Clear All',
                                style: TextStyle(
                                  color: AppColors.notice,
                                  fontSize: typ.textButton,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_isLoadingManagers)
                      const SizedBox.shrink()
                    else if (managers.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 20),
                        child: Center(
                          child: Text(
                            'No manager found',
                            style: TextStyle(
                              color: Colors.white60,
                              fontSize: typ.body,
                            ),
                          ),
                        ),
                      )
                    else if (unselectedManagers.isEmpty)
                      _horizontalInset(
                        screenWidth: screenWidth,
                        child: Text(
                          'All managers are selected',
                          style: TextStyle(
                            color: Colors.white60,
                            fontSize: typ.body,
                          ),
                        ),
                      )
                    else
                      _horizontalInset(
                        screenWidth: screenWidth,
                        child: _buildUnselectedManagersBlock(
                          unselectedManagers,
                          typ: typ,
                          isTablet: isTablet,
                        ),
                      ),
                    if (unselectedManagers.isEmpty) const SizedBox(height: 14),
                    _horizontalInset(
                      screenWidth: screenWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Set Permissions (optional)',
                            style: sectionStyle,
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: EdgeInsets.all(isTablet ? 18 : 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1F1F1F),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              children: [
                                _permissionTile(
                                  typ: typ,
                                  isTablet: isTablet,
                                  title: 'View Event Details',
                                  subtitle:
                                      'Can view information and talent list',
                                  value: _canViewDetails,
                                  onChanged: (v) =>
                                      setState(() => _canViewDetails = v),
                                ),
                                SizedBox(height: isTablet ? 12 : 10),
                                _permissionTile(
                                  typ: typ,
                                  isTablet: isTablet,
                                  title: 'Send Request',
                                  subtitle:
                                      'Can send audition requests to talents',
                                  value: _canSendRequest,
                                  onChanged: (v) =>
                                      setState(() => _canSendRequest = v),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  hInset,
                  0,
                  hInset,
                  12,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: GradientButton(
                    height: isTablet ? 52 : 48,
                    borderRadius: 22,
                    padding: EdgeInsets.symmetric(
                      horizontal: isTablet ? 28 : 22,
                      vertical: isTablet ? 16 : 14,
                    ),
                    onPressed: () {
                      _saveAndContinue();
                    },
                    child: Text(
                      'Save & Continue',
                      style: TextStyle(
                        fontSize: typ.buttonPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnselectedManagersBlock(
    List<_ManagerItem> unselectedManagers, {
    required _AssignScreenTypography typ,
    required bool isTablet,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final crossAxisCount = unselectedManagers.length <= 1
            ? 1
            : w >= 1000
                ? 3
                : w >= 560
                    ? 2
                    : 1;
        if (crossAxisCount == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: unselectedManagers
                .map((m) => _buildManagerRow(
                      m,
                      typ: typ,
                      isTablet: isTablet,
                    ))
                .toList(),
          );
        }
        final rowExtent = isTablet
            ? (crossAxisCount >= 3 ? 92.0 : 94.0)
            : (crossAxisCount >= 3 ? 86.0 : 88.0);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: unselectedManagers.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 8,
            mainAxisExtent: rowExtent,
          ),
          itemBuilder: (context, index) {
            return HorizontalPadding(
              child: _buildManagerRow(
                unselectedManagers[index],
                typ: typ,
                isTablet: isTablet,
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildManagerRow(
    _ManagerItem manager, {
    required _AssignScreenTypography typ,
    required bool isTablet,
  }) {
    final avatarR = isTablet ? 24.0 : 20.0;
    final iconSz = isTablet ? 20.0 : 18.0;
    return Padding(
      padding: EdgeInsets.only(bottom: isTablet ? 14 : 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: avatarR,
            backgroundColor: Colors.grey[700],
            backgroundImage: manager.imageUrl.isNotEmpty
                ? NetworkImage(manager.imageUrl)
                : null,
            child: manager.imageUrl.isEmpty
                ? Icon(Icons.person, size: iconSz)
                : null,
          ),
          SizedBox(width: isTablet ? 12 : 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  manager.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: typ.body,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Talent manager',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: typ.caption,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.notice,
              backgroundColor: AppColors.notice.withValues(alpha: 0.3),
              side: const BorderSide(color: AppColors.notice),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: isTablet ? 16 : 12,
                vertical: isTablet ? 10 : 8,
              ),
              minimumSize: Size(0, isTablet ? 44 : 40),
            ),
            onPressed: () {
              setState(() {
                manager.assigned = true;
              });
            },
            icon: Icon(
              Icons.add,
              size: isTablet ? 20 : 18,
            ),
            label: Text(
              'Add',
              style: TextStyle(
                fontSize: typ.buttonSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedManagerChip(
    _ManagerItem manager, {
    required _AssignScreenTypography typ,
    required bool isTablet,
  }) {
    final avR = isTablet ? 17.0 : 14.0;
    final closePad = isTablet ? 6.0 : 2.0;
    return Container(
      constraints: BoxConstraints(minHeight: isTablet ? 54 : 50),
      padding: EdgeInsets.symmetric(
        horizontal: isTablet ? 12 : 10,
        vertical: isTablet ? 8 : 6,
      ),
      decoration: BoxDecoration(
        color: AppColors.notice.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: AppColors.notice.withValues(alpha: 0.9),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: avR,
            backgroundColor: Colors.grey[700],
            backgroundImage: manager.imageUrl.isNotEmpty
                ? NetworkImage(manager.imageUrl)
                : null,
            child: manager.imageUrl.isEmpty
                ? Icon(Icons.person, size: isTablet ? 14 : 12)
                : null,
          ),
          SizedBox(width: isTablet ? 10 : 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                manager.name,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: typ.chipName,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Talent manager',
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: typ.chipRole,
                ),
              ),
            ],
          ),
          SizedBox(width: isTablet ? 8 : 6),
          InkWell(
            onTap: () {
              setState(() {
                manager.assigned = false;
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: EdgeInsets.all(closePad),
              child: Icon(
                Icons.close,
                size: isTablet ? 16 : 14,
                color: AppColors.notice,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _permissionTile({
    required _AssignScreenTypography typ,
    required bool isTablet,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: typ.permissionTitle,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: typ.permissionSubtitle,
                ),
              ),
            ],
          ),
        ),
        Transform.scale(
          scale: isTablet ? 1.08 : 1.0,
          child: Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: const Color(0xFF9CFF8C),
            activeTrackColor: const Color(0xFF2C7F3A),
            inactiveThumbColor: Colors.grey[300],
            inactiveTrackColor: Colors.grey[700],
          ),
        ),
      ],
    );
  }

  bool _matchesSearch(_ManagerItem item) {
    if (_query.isEmpty) return true;
    return item.name.toLowerCase().contains(_query);
  }

  Future<void> _loadManagers() async {
    if (!mounted) return;
    setState(() {
      _isLoadingManagers = true;
      _managerError = null;
    });

    try {
      // Duplicate service method intentionally used here,
      // so extra find fields can be added later.
      final response = await ManagerService.getAllManagersDuplicate();
      final decoded = jsonDecode(response.body);
      final body = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{'raw': decoded};
      final rows = _extractRows(body);

      final managersFromApi = rows
          .map(_toManagerItem)
          .whereType<_ManagerItem>()
          .toList(growable: false);

      if (!mounted) return;
      final assignedIds = widget.audition.assignedPrs.toSet();
      setState(() {
        final loaded = managersFromApi.isNotEmpty
            ? managersFromApi
            : _seedManagers(widget.audition);
        for (final manager in loaded) {
          manager.assigned = assignedIds.contains(manager.id);
        }
        _allManagers = loaded;
        _isLoadingManagers = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _allManagers = _seedManagers(widget.audition);
        _managerError = 'Failed to load managers!';
        _isLoadingManagers = false;
      });
    }
  }

  List<Map<String, dynamic>> _extractRows(Map<String, dynamic> body) {
    final result = body['result'];
    if (result is List) {
      return result.whereType<Map<String, dynamic>>().toList();
    }
    if (result is Map && result['data'] is List) {
      return (result['data'] as List)
          .whereType<Map<String, dynamic>>()
          .toList();
    }
    return const <Map<String, dynamic>>[];
  }

  _ManagerItem? _toManagerItem(Map<String, dynamic> row) {
    final id = int.tryParse('${row['id']}') ?? 0;
    final name = (row['name'] ??
            row['manager_name'] ??
            row['full_name'] ??
            row['user_name'] ??
            '')
        .toString()
        .trim();
    if (name.isEmpty) return null;

    final image = (row['image'] ??
            row['profile_image'] ??
            row['image_url'] ??
            row['avatar'] ??
            '')
        .toString()
        .trim();

    return _ManagerItem(id: id, name: name, imageUrl: image);
  }

  List<_ManagerItem> _seedManagers(Audition audition) {
    final managers = <_ManagerItem>[];
    final seen = <int>{};
    for (final role in audition.roles) {
      for (final talent in role.selectedTalents) {
        if (seen.add(talent.id)) {
          managers.add(
            _ManagerItem(
              id: talent.id,
              name: talent.name.isEmpty ? 'Manager' : talent.name,
              imageUrl: talent.image,
              assigned: false,
            ),
          );
        }
      }
    }

    if (managers.isNotEmpty) return managers.take(6).toList();
    return <_ManagerItem>[
      _ManagerItem(id: 0, name: 'Santhosh', imageUrl: ''),
      _ManagerItem(id: 0, name: 'Ganesh', imageUrl: ''),
      _ManagerItem(id: 0, name: 'Priya', imageUrl: ''),
    ];
  }

  Future<void> _saveAndContinue() async {
    final auditionId = widget.audition.id;
    if (auditionId == null || auditionId <= 0) {
      Navigator.pop(context, widget.audition);
      return;
    }

    final assignedPrs = _allManagers
        .where((m) => m.assigned && m.id > 0)
        .map((m) => m.id)
        .toSet()
        .toList();

    final updated = Audition(
      is_event: false,
      id: widget.audition.id,
      isActive: widget.audition.isActive,
      createdOn: widget.audition.createdOn,
      creatorId: widget.audition.creatorId,
      auditionStatus: widget.audition.auditionStatus,
      type: widget.audition.type,
      auditionTypeTitle: widget.audition.auditionTypeTitle,
      auditionTypeIndex: widget.audition.auditionTypeIndex,
      currentStep: widget.audition.currentStep,
      isDraft: widget.audition.isDraft,
      auditionMode: widget.audition.auditionMode,
      assignedPrs: assignedPrs,
      detailsVisibleForPr: _canViewDetails,
      prCanRequest: _canSendRequest,
      project: widget.audition.project,
      roles: widget.audition.roles,
      availabilities: widget.audition.availabilities,
    );

    final ok = await ref.read(auditionProvider.notifier).updateAudition(
          model: updated,
          auditionId: auditionId,
        );
    if (!mounted) return;
    if (!ok) {
      final err = ref.read(auditionProvider).error;
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text(
            'Failed to update audition',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.red,
        ),
      );

      return;
    } else {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text(
            'Audition updated.',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
    Navigator.pop(context, updated);
  }
}

class _ManagerItem {
  final int id;
  final String name;
  final String imageUrl;
  bool assigned;
  _ManagerItem({
    required this.id,
    required this.name,
    required this.imageUrl,
    this.assigned = false,
  });
}
