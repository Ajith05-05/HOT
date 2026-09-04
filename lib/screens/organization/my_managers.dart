import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/providers/org_user_provider.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/manager_service.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class MyManagers extends ConsumerStatefulWidget {
  const MyManagers({super.key});

  @override
  ConsumerState<MyManagers> createState() => _MyManagersState();
}

class _MyManagersState extends ConsumerState<MyManagers> {
  final TextEditingController _searchController = TextEditingController();

  List<_PrManagerItem> _allManagers = <_PrManagerItem>[];
  bool _isLoading = true;
  bool _isAssigning = false;
  String? _error;
  String _query = '';

  bool _isTablet(double screenWidth) => screenWidth > 600;

  double _hInset(double screenWidth) => screenWidth * 0.04;

  Set<String> get _orgAssignedPrIds {
    final myPrs = ref.read(orgUserProvider).user?.myPrs ?? const <String>[];
    return myPrs.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrap(); 
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await ref.read(orgUserProvider.notifier).fetchOrgUser();
    await _loadManagers();
  }

  void _syncAssignedFlagsFromOrg() {
    final assignedIds = _orgAssignedPrIds;
    for (final manager in _allManagers) {
      manager.assigned = assignedIds.contains(manager.id.toString());
    }
  }
  
  Future<void> _loadManagers() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await ManagerService.getAllManagers();
      final decoded = jsonDecode(response.body);
      final body = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{'raw': decoded};
      final rows = _extractRows(body);
      final assignedIds = _orgAssignedPrIds;
      final managers = rows
          .map(_toManagerItem)
          .whereType<_PrManagerItem>()
          .map((manager) {
        manager.assigned = assignedIds.contains(manager.id.toString());
        return manager;
      }).toList(growable: false);

      if (!mounted) return;
      setState(() {
        _allManagers = managers;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load managers. Please try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshAll() async {
    await ref.read(orgUserProvider.notifier).fetchOrgUser();
    await _loadManagers();
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    AppMessenger.showSnackBar(context, 
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? Colors.red.shade700 : AppColors.rainbowAccent,
        duration: const Duration(seconds: 2),
      ),
    );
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

  _PrManagerItem? _toManagerItem(Map<String, dynamic> row) {
    final id = int.tryParse('${row['id']}') ??
        int.tryParse('${row['publicrelation_id']}') ??
        0;
    final name = (row['name'] ??
            row['manager_name'] ??
            row['full_name'] ??
            row['user_name'] ??
            row['alias'] ??
            '')
        .toString()
        .trim();
    if (name.isEmpty) return null;

    final image = (row['profile_image'] ??
            row['image'] ??
            row['image_url'] ??
            row['avatar'] ??
            '')
        .toString()
        .trim();

    final phone = (row['phone_number'] ?? row['phone'] ?? '').toString().trim();
    final email = (row['email'] ?? '').toString().trim();
    final about = (row['about_me'] ?? row['alias'] ?? '').toString().trim();

    final eventCategories = row['pr_event_categories'] as List<dynamic>? ?? [];
    final categories = eventCategories
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();

    return _PrManagerItem(
      id: id,
      name: name,
      imageUrl: image,
      phone: phone,
      email: email,
      about: about,
      categories: categories,
    );
  }

  List<_PrManagerItem> get _filteredManagers {
    if (_query.isEmpty) return _allManagers;
    return _allManagers.where((m) {
      final haystack = [
        m.name,
        m.phone,
        m.email,
        m.about,
        ...m.categories,
      ].join(' ').toLowerCase();
      return haystack.contains(_query);
    }).toList();
  }

  Future<_OrgMyPrsSnapshot?> _fetchLatestOrgMyPrs() async {
    final phone = (HiveStorageService.getPhoneNumber() ?? '').trim();
    if (phone.isEmpty) return null;

    final response = await UserServices.getUserDetailsByPhoneNumber(phone);
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) return null;

    final body = Map<String, dynamic>.from(decoded);
    final rows = _extractRows(body);
    if (rows.isEmpty) return null;

    final orgRow = rows.first;
    final userId = int.tryParse('${orgRow['id']}') ?? 0;
    final rawMyPrs = orgRow['myprs'] ?? orgRow['my_prs'];
    final myPrs = <String>[];
    if (rawMyPrs is List) {
      for (final item in rawMyPrs) {
        final id = item.toString().trim();
        if (id.isNotEmpty) myPrs.add(id);
      }
    }

    return _OrgMyPrsSnapshot(
      userId: userId > 0
          ? userId
          : (ref.read(orgUserProvider).user?.id ??
              HiveStorageService.getUserId() ??
              0),
      myPrs: myPrs,
    );
  }

  Future<bool> _persistMyPrs({
    required List<String> myprs,
    required int userId,
  }) async {
    final response = await UserServices.updateUserDetails(
      payload: {'myprs': myprs},
      userId: userId,
    );

    final decoded = jsonDecode(response.body);
    return decoded is Map &&
        (decoded['success'] == 1 ||
            decoded['status_code'] == 200 ||
            decoded['status_code'] == 201);
  }

  Future<void> _applyMyPrsUpdate({
    required _PrManagerItem manager,
    required bool isUndo,
  }) async {
    if (_isAssigning) return;

    if (manager.id <= 0) {
      _showMessage('Invalid PR selected.', isError: true);
      return;
    }

    setState(() => _isAssigning = true);
    try {
      final latest = await _fetchLatestOrgMyPrs();
      if (latest == null || latest.userId <= 0) {
        if (!mounted) return;
        setState(() => _isAssigning = false);
        _showMessage(
          'Unable to load organization details. Please try again.',
          isError: true,
        );
        return;
      }

      final prId = manager.id.toString();
      final updatedMyPrs = List<String>.from(latest.myPrs);

      if (isUndo) {
        if (!updatedMyPrs.contains(prId)) {
          // Already absent — sync UI and exit without update call.
          ref.read(orgUserProvider.notifier).patchOrgUser(myPrs: updatedMyPrs);
          if (!mounted) return;
          setState(() {
            _syncAssignedFlagsFromOrg();
            _isAssigning = false;
          });
          return;
        }
        updatedMyPrs.removeWhere((id) => id == prId);
      } else {
        if (updatedMyPrs.contains(prId)) {
          ref.read(orgUserProvider.notifier).patchOrgUser(myPrs: updatedMyPrs);
          if (!mounted) return;
          setState(() {
            _syncAssignedFlagsFromOrg();
            _isAssigning = false;
          });
          _showMessage('${manager.name} is already assigned.');
          return;
        }
        updatedMyPrs.add(prId);
      }

      final success = await _persistMyPrs(
        myprs: updatedMyPrs,
        userId: latest.userId,
      );

      if (!mounted) return;

      if (success) {
        ref.read(orgUserProvider.notifier).patchOrgUser(myPrs: updatedMyPrs);
        await ref.read(orgUserProvider.notifier).fetchOrgUser();
        if (!mounted) return;
        setState(() {
          _syncAssignedFlagsFromOrg();
          _isAssigning = false;
        });
        _showMessage(
          isUndo
              ? '${manager.name} removed successfully'
              : '${manager.name} assigned successfully',
        );  
      } else {
        setState(() => _isAssigning = false);
        _showMessage(
          isUndo
              ? 'Failed to undo assignment. Please try again.'
              : 'Failed to assign PR. Please try again.',
          isError: true,
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isAssigning = false);
      _showMessage(
        isUndo
            ? 'Something went wrong while undoing assignment.'
            : 'Something went wrong while assigning PR.',
        isError: true,
      );
    }
  }

  Future<void> _onAssign(_PrManagerItem manager) {
    return _applyMyPrsUpdate(manager: manager, isUndo: false);
  }

  Future<void> _onUndo(_PrManagerItem manager) {
    return _applyMyPrsUpdate(manager: manager, isUndo: true);
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild when org myprs changes so Assign/Undo labels stay in sync.
    final orgMyPrs = ref.watch(
      orgUserProvider.select((s) => s.user?.myPrs ?? const <String>[]),
    );
    final assignedIds = orgMyPrs
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    for (final manager in _allManagers) {
      manager.assigned = assignedIds.contains(manager.id.toString());
    }

    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = _isTablet(screenWidth);
    final hInset = _hInset(screenWidth);
    final managers = _filteredManagers;

    final titleSize = isTablet
        ? (screenWidth * 0.038).clamp(26.0, 34.0)
        : (screenWidth * 0.05).clamp(20.0, 24.0);
    final subtitleSize = isTablet
        ? (screenWidth * 0.022).clamp(15.0, 18.0)
        : (screenWidth * 0.033).clamp(13.0, 15.5);
    final bodySize = isTablet
        ? (screenWidth * 0.02).clamp(15.0, 18.0)
        : (screenWidth * 0.038).clamp(14.0, 16.0);
    final captionSize = isTablet
        ? (screenWidth * 0.018).clamp(13.0, 15.0)
        : (screenWidth * 0.032).clamp(12.0, 13.5);
    final buttonSize = isTablet
        ? (screenWidth * 0.02).clamp(14.5, 17.0)
        : (screenWidth * 0.036).clamp(13.5, 15.0);

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Container(
        decoration:
            const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                    AppBarCircularBackLeading(
                      onTap: () => Navigator.pop(context),
                      leftInset: 0,
                    ),
                    SizedBox(height: screenHeight * 0.015),
                    Text(
                      'Your Managers',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: titleSize,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Browse PRs and assign them to your team',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: subtitleSize,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    SizedBox(height: screenHeight * 0.015),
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
                          fontSize: bodySize,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search by name...',
                          hintStyle: TextStyle(
                            color: Colors.white38,
                            fontSize: captionSize,
                          ),
                          prefixIcon: Icon(
                            Icons.search,
                            color: Colors.white38,
                            size: isTablet ? 24 : 22,
                          ),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.03,
                            vertical: isTablet ? 16 : 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    _buildBody(
                      managers: managers,
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                      isTablet: isTablet,
                      hInset: hInset,
                      bodySize: bodySize,
                      captionSize: captionSize,
                      buttonSize: buttonSize,
                    ),
                    if (_isAssigning)
                      Positioned.fill(
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: 0.35),
                          child: const Center(
                            child: GradientCircularProgressIndicator(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody({
    required List<_PrManagerItem> managers,
    required double screenWidth,
    required double screenHeight,
    required bool isTablet,
    required double hInset,
    required double bodySize,
    required double captionSize,
    required double buttonSize,
  }) {
    if (_isLoading) {
      return const Center(
        child: GradientCircularProgressIndicator(),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hInset),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: bodySize,
                ),
                textScaler: const TextScaler.linear(1.0),
              ),
              SizedBox(height: screenHeight * 0.02),
              GradientButton(
                onPressed: _refreshAll,
                borderRadius: 20,
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.06,
                  vertical: screenHeight * 0.014,
                ),
                child: Text(
                  'Retry',
                  style: TextStyle(
                    fontSize: buttonSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (managers.isEmpty) {
      return Center(
        child: Text(
          _query.isEmpty ? 'No PRs found.' : 'No matching PRs.',
          style: TextStyle(
            color: Colors.white60,
            fontSize: bodySize,
          ),
          textScaler: const TextScaler.linear(1.0),
        ),
      );
    }

    return RefreshIndicator(
      color: Colors.white,
      backgroundColor: const Color(0xFF2A2A2A),
      onRefresh: _refreshAll,
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(
          hInset,
          screenHeight * 0.005,
          hInset,
          screenHeight * 0.03,
        ),
        itemCount: managers.length,
        itemBuilder: (context, index) {
          return _buildManagerCard(
            manager: managers[index],
            screenWidth: screenWidth,
            screenHeight: screenHeight,
            isTablet: isTablet,
            bodySize: bodySize,
            captionSize: captionSize,
            buttonSize: buttonSize,
          );
        },
      ),
    );
  }

  Widget _buildManagerCard({
    required _PrManagerItem manager,
    required double screenWidth,
    required double screenHeight,
    required bool isTablet,
    required double bodySize,
    required double captionSize,
    required double buttonSize,
  }) {
    final subtitle = manager.categories.isNotEmpty
        ? manager.categories.join(', ')
        : (manager.about.isNotEmpty
            ? manager.about
            : (manager.phone.isNotEmpty ? manager.phone : 'Talent manager'));

    final isAssigned = manager.assigned;

    return Container(
      margin: EdgeInsets.only(bottom: screenHeight * 0.015),
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.035,
        vertical: isTablet ? 16 : 14,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          ProfileImageWidget(
            imageUrl: manager.imageUrl.isNotEmpty ? manager.imageUrl : null,
            size: isTablet ? 56 : screenWidth * 0.13,
            backgroundColor: Colors.grey[800],
            placeholderIcon: Icons.person,
            placeholderIconColor: Colors.grey[600],
            borderColor: AppColors.notice,
            borderWidth: 1.5,
          ),
          SizedBox(width: screenWidth * 0.03),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  manager.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: bodySize,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                const SizedBox(height: 3),
                Text(
                  'Public Relations',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: captionSize,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.notice.withValues(alpha: 0.9),
                      fontSize: captionSize,
                      fontWeight: FontWeight.w500,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: screenWidth * 0.02),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: isAssigned ? Colors.white : AppColors.notice,
              backgroundColor: isAssigned
                  ? AppColors.notice
                  : AppColors.notice.withValues(alpha: 0.3),
              disabledForegroundColor: Colors.white70,
              disabledBackgroundColor: Colors.grey.shade800,
              side: BorderSide(
                color: _isAssigning ? Colors.grey : AppColors.notice,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: isTablet ? 16 : 12,
                vertical: isTablet ? 10 : 8,
              ),
              minimumSize: Size(0, isTablet ? 44 : 40),
              elevation: 0,
            ),
            onPressed: _isAssigning
                ? null
                : () => isAssigned ? _onUndo(manager) : _onAssign(manager),
            child: Text(
              isAssigned ? 'Undo' : 'Assign',
              style: TextStyle(
                fontSize: buttonSize,
                fontWeight: FontWeight.w600,
              ),
              textScaler: const TextScaler.linear(1.0),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrManagerItem {
  _PrManagerItem({
    required this.id,
    required this.name,
    required this.imageUrl,
    this.phone = '',
    this.email = '',
    this.about = '',
    this.categories = const <String>[],
  });

  final int id;
  final String name;
  final String imageUrl;
  final String phone;
  final String email;
  final String about;
  final List<String> categories;
  bool assigned = false;
}

class _OrgMyPrsSnapshot {
  const _OrgMyPrsSnapshot({
    required this.userId,
    required this.myPrs,
  });

  final int userId;
  final List<String> myPrs;
}
