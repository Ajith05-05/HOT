import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/models/talent_profile_extended_data.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/screens/events/event_edit_review_bottom_sheet.dart';
import 'package:house_of_talent/screens/events/review_event_details_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/data/india_locations.dart';
import 'package:house_of_talent/widgets/india_city_picker.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/services/category_service.dart';
import 'package:house_of_talent/services/talent_service.dart';

class TalentSelectionScreen extends ConsumerStatefulWidget {
  final List<Map<String, dynamic>> talents;
  final String eventName;
  final int eventCategoryId;
  final String eventCategoryName;
  final String eventDate;
  final Map<String, dynamic> eventDetails;
  final Set<int> initialSelectedTalentIds;
  final Set<int> lockedTalentIds;
  final bool isInviteMode;

  const TalentSelectionScreen({
    super.key,
    required this.talents,
    required this.eventName,
    required this.eventCategoryId,
    required this.eventCategoryName,
    required this.eventDate,
    required this.eventDetails,
    this.initialSelectedTalentIds = const <int>{},
    this.lockedTalentIds = const <int>{},
    this.isInviteMode = false,
  });

  @override
  ConsumerState<TalentSelectionScreen> createState() =>
      _TalentSelectionScreenState();
}

class _TalentSelectionScreenState extends ConsumerState<TalentSelectionScreen> {
  final Set<int> _selectedTalentIds = {};
  late List<Map<String, dynamic>> _allTalents;
  late List<Map<String, dynamic>> _talents;
  late String _eventName;
  late int _eventCategoryId;
  late String _eventCategoryName;
  late String _eventDate;
  late Map<String, dynamic> _eventDetails;
  Set<String> _savedFilterCategories = {};
  RangeValues _savedFilterAgeRange = const RangeValues(0, 120);
  String _savedFilterExperience = '';
  Set<String> _savedFilterLanguages = {};
  RangeValues _savedFilterPriceRange = const RangeValues(0, 1000000);
  String _savedFilterEyeColor = '';
  String _savedFilterSkinTone = '';
  String _savedFilterCity = '';
  String _savedFilterState = '';

  @override
  void initState() {
    super.initState();
    _allTalents = List<Map<String, dynamic>>.from(widget.talents);
    _eventName = widget.eventName;
    _eventCategoryId = widget.eventCategoryId;
    _eventCategoryName = widget.eventCategoryName;
    _eventDate = widget.eventDate;
    _eventDetails = Map<String, dynamic>.from(widget.eventDetails);
    _talents = _allTalents
        .where((talent) => _eventPriceForTalent(talent) != null)
        .toList();
    _selectedTalentIds.addAll(widget.initialSelectedTalentIds);
    // Refresh subscription plan when entering talent selection
    Future.microtask(() {
      ref.read(subscriptionProvider.notifier).refreshSubscriptionPlan();
    });
  }

  List<Map<String, dynamic>> _getSelectedTalentsList() {
    if (_selectedTalentIds.isEmpty) return [];
    final seenIds = <int>{};
    final selected = <Map<String, dynamic>>[];
    for (final talent in _talents) {
      final rawId = talent['id'];
      final int? id =
          rawId is int ? rawId : int.tryParse(rawId?.toString().trim() ?? '');
      if (id == null || !_selectedTalentIds.contains(id)) continue;
      if (seenIds.add(id)) {
        selected.add(talent);
      }
    }
    return selected;
  }

  Future<List<Map<String, dynamic>>> _filterProductsByCategories(
    Set<String> categories,
  ) async {
    final response = await FilterService.getFilterProductsWithParams({
      'categories': categories.toList(),
    });
    final parsed = jsonDecode(response.body);
    final result = parsed['result'];
    final rawTalents = result is Map ? result['data'] : result;
    if (rawTalents is! List) return <Map<String, dynamic>>[];
    final list = rawTalents
        .whereType<Map>()
        .map((talent) => Map<String, dynamic>.from(talent));
    if (widget.isInviteMode && widget.lockedTalentIds.isNotEmpty) {
      return list
          .where((t) => !widget.lockedTalentIds.contains(t['id']))
          .toList();
    }
    return list.toList();
  }

  int? _eventPriceForTalent(Map<String, dynamic> talent) {
    int? parsePrice(dynamic value) {
      if (value is num) return value.toInt();
      final cleaned =
          value?.toString().replaceAll(',', '').replaceAll('₹', '').trim() ??
              '';
      return int.tryParse(cleaned);
    }

    final events = talent['available_events'];
    final targetName = _eventCategoryName.trim().toLowerCase();
    int? firstValidPrice;

    if (events is List) {
      for (final item in events) {
        if (item is! Map) continue;
        final name = (item['name'] ?? '').toString().trim().toLowerCase();
        final eventId = item['event_id'] ?? item['id'];
        final details = item['details'];
        final parsedPrice =
            parsePrice(details is Map ? details['price'] : item['price']);
        if (parsedPrice == null) continue;

        if (firstValidPrice == null) {
          firstValidPrice = parsedPrice;
        }

        final bool idMatch = eventId?.toString() == _eventCategoryId.toString();
        final bool nameMatch = name == targetName;
        if (idMatch || nameMatch) {
          return parsedPrice;
        }
      }
    }

    if (firstValidPrice != null) {
      return firstValidPrice;
    }

    final generalPrice = parsePrice(talent['price']);
    if (generalPrice != null) {
      return generalPrice;
    }

    // Default fallback so all talents are displayed in the list
    return 0;
  }

  void _navigateToReview() {
    if (widget.isInviteMode) {
      final newlySelected = _getSelectedTalentsList()
          .where((t) => !widget.lockedTalentIds.contains(t['id']))
          .toList();

      if (newlySelected.isEmpty) {
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Please select at least one new talent to invite'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      Navigator.pop(context, newlySelected);
      return;
    }

    if (_selectedTalentIds.isEmpty) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Please select at least one talent'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReviewEventDetailsScreen(
          eventName: _eventName,
          eventCategoryId: _eventCategoryId,
          eventCategoryName: _eventCategoryName,
          eventDate: _eventDate,
          eventDetails: _eventDetails,
          selectedTalents: _getSelectedTalentsList(),
        ),
      ),
    );
  }

  void _openEditSheet() {
    EventEditReviewBottomSheet.show(
      context: context,
      eventName: _eventName,
      eventCategoryId: _eventCategoryId,
      eventCategoryName: _eventCategoryName,
      eventDate: _eventDate,
      eventDetails: _eventDetails,
      onSaved: _handleEventUpdated,
    );
  }

  void _handleEventUpdated({
    required String eventName,
    required int eventCategoryId,
    required String eventCategoryName,
    required String eventDate,
    required Map<String, dynamic> eventDetails,
  }) {
    setState(() {
      _eventName = eventName;
      _eventCategoryId = eventCategoryId;
      _eventCategoryName = eventCategoryName;
      _eventDate = eventDate;
      _eventDetails = Map<String, dynamic>.from(eventDetails);
      _selectedTalentIds.removeWhere(
        (id) => !_talents.any((t) => t['id'] == id),
      );
      if (_talents.isEmpty) {
        _selectedTalentIds.clear();
      }
    });
  }

  bool get _hasActiveFilters {
    return _savedFilterCategories.isNotEmpty ||
        _savedFilterLanguages.isNotEmpty ||
        _savedFilterExperience.isNotEmpty ||
        _savedFilterCity.isNotEmpty ||
        _savedFilterState.isNotEmpty ||
        _savedFilterEyeColor.isNotEmpty ||
        _savedFilterSkinTone.isNotEmpty ||
        _savedFilterAgeRange.start > 0 ||
        _savedFilterAgeRange.end < 120 ||
        _savedFilterPriceRange.start > 0 ||
        _savedFilterPriceRange.end < 1000000;
  }

  Widget _infoChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: const Color(0xFFFE931E)),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[300],
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ],
      ),
    );
  }

  Widget _miniSocialBadge({
    required Color color,
    required IconData icon,
    required int count,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.28), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            TalentProfileExtendedData.formatFollowerCount(count),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Top Bar
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04,
                  vertical: screenWidth * 0.03,
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: EdgeInsets.all(screenWidth * 0.026),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E26),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.08),
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                    ),
                    SizedBox(width: screenWidth * 0.035),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.isInviteMode ? 'Invite Talents' : 'Select Talents',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.052,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.3,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.isInviteMode
                                ? 'Choose additional talents for your event'
                                : 'Select talents to book for your event',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: screenWidth * 0.031,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Filter Button with active indicator
                        GestureDetector(
                          onTap: _showTalentFilterSheet,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                padding: EdgeInsets.all(screenWidth * 0.026),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1E1E26),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _hasActiveFilters
                                        ? const Color(0xFFFE931E)
                                        : Colors.white.withOpacity(0.08),
                                    width: _hasActiveFilters ? 1.4 : 1.0,
                                  ),
                                ),
                                child: Icon(
                                  Icons.tune_rounded,
                                  color: _hasActiveFilters
                                      ? const Color(0xFFFE931E)
                                      : Colors.white,
                                  size: screenWidth * 0.054,
                                ),
                              ),
                              if (_hasActiveFilters)
                                Positioned(
                                  top: -3,
                                  right: -3,
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: AppColors.rainbowGradient,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(width: screenWidth * 0.02),
                        // Edit Event Button
                        GestureDetector(
                          onTap: _openEditSheet,
                          child: Container(
                            padding: EdgeInsets.all(screenWidth * 0.026),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E1E26),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.08),
                              ),
                            ),
                            child: Icon(
                              Icons.edit_outlined,
                              color: Colors.white,
                              size: screenWidth * 0.054,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Event Hero Overview Card
              Container(
                margin: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04,
                  vertical: screenWidth * 0.015,
                ),
                padding: EdgeInsets.all(screenWidth * 0.038),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF22222B), Color(0xFF16161D)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.08),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            gradient: AppColors.rainbowGradient,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'EVENT',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                            textScaler: TextScaler.linear(1.0),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _eventName,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.043,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _infoChip(
                          icon: Icons.calendar_today_rounded,
                          label: _eventDate,
                        ),
                        if ((_eventDetails['event_time'] ?? '')
                            .toString()
                            .isNotEmpty)
                          _infoChip(
                            icon: Icons.access_time_rounded,
                            label: _eventDetails['event_time'],
                          ),
                        if (_eventCategoryName.isNotEmpty)
                          _infoChip(
                            icon: Icons.category_rounded,
                            label: _eventCategoryName,
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 6),

              // Talents List
              Expanded(
                child: _talents.isEmpty
                    ? Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.08,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF22222B),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.08),
                                  ),
                                ),
                                child: const Center(
                                  child: Icon(
                                    Icons.person_search_rounded,
                                    color: Color(0xFFFE931E),
                                    size: 38,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No Talents Found',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: screenWidth * 0.048,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                                textScaler: const TextScaler.linear(1.0),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'No talents match your criteria or active filters. Try adjusting your search or editing event details.',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: screenWidth * 0.034,
                                  height: 1.4,
                                ),
                                textAlign: TextAlign.center,
                                textScaler: const TextScaler.linear(1.0),
                              ),
                              const SizedBox(height: 20),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _showTalentFilterSheet,
                                    icon: const Icon(
                                      Icons.tune_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                    label: const Text(
                                      'Filters',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: BorderSide(
                                        color: Colors.white.withOpacity(0.2),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 10,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  ElevatedButton.icon(
                                    onPressed: _openEditSheet,
                                    icon: const Icon(
                                      Icons.edit_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                    label: const Text(
                                      'Edit Event',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.notice,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          screenWidth * 0.04,
                          screenWidth * 0.02,
                          screenWidth * 0.04,
                          _selectedTalentIds.isNotEmpty ? 130 : 24,
                        ),
                        itemCount: _talents.length,
                        itemBuilder: (context, index) {
                          final talent = _talents[index];
                          final talentId = talent['id'] as int;
                          final social =
                              TalentProfileExtendedData.fromProductJson(
                            Map<String, dynamic>.from(talent),
                          );
                          final isSelected =
                              _selectedTalentIds.contains(talentId);
                          final isLocked = widget.lockedTalentIds.contains(
                            talentId,
                          );
                          final hasSocial = social.instagramFollowers > 0 ||
                              social.youtubeSubscribers > 0 ||
                              social.twitterFollowers > 0 ||
                              social.facebookFollowers > 0;

                          return GestureDetector(
                            onTap: () async {
                              final currentTalentId =
                                  HiveStorageService.getProductId();
                              final businessType =
                                  (HiveStorageService.getBusinessType() ?? '')
                                      .toLowerCase()
                                      .trim();
                              final isTalentUser = businessType == 'talent';
                              final isPrUser = businessType == 'pr';
                              final subscriptionState =
                                  ref.read(subscriptionProvider);
                              final plan = subscriptionState.plan;

                              if (!isTalentUser && currentTalentId == talentId) {
                                final messenger = ScaffoldMessenger.of(context);
                                messenger.clearSnackBars();
                                Future.delayed(
                                    const Duration(milliseconds: 800), () {
                                  AppMessenger.showSnackBar(
                                    context,
                                    const SnackBar(
                                      content:
                                          Text('You Cannot Book Yourself!'),
                                      backgroundColor: Colors.orange,
                                    ),
                                  );
                                });
                                return;
                              }

                              setState(() {
                                if (isSelected) {
                                  if (isLocked) {
                                    final messenger =
                                        ScaffoldMessenger.of(context);
                                    messenger.clearSnackBars();
                                    AppMessenger.showSnackBar(
                                      context,
                                      const SnackBar(
                                        content: Text(
                                            'Selected talent cannot be unselected'),
                                        backgroundColor: Colors.orange,
                                      ),
                                    );
                                    return;
                                  }
                                  _selectedTalentIds.remove(talentId);
                                } else {
                                  if (!isTalentUser && !isPrUser && plan != null && !plan.isPro) {
                                    final int maxRequests =
                                        plan.requestPerMonth;
                                    if (maxRequests > 0 &&
                                        _selectedTalentIds.length >=
                                            maxRequests) {
                                      final messenger =
                                          ScaffoldMessenger.of(context);
                                      messenger.clearSnackBars();
                                      AppMessenger.showSnackBar(
                                        context,
                                        const SnackBar(
                                          duration: Duration(seconds: 1),
                                          content: Text(
                                              style: TextStyle(
                                                  color: Colors.white),
                                              'Request limit reached for this plan'),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                      Future.delayed(
                                          const Duration(milliseconds: 800),
                                          () {
                                        AppMessenger.showSnackBar(
                                          context,
                                          const SnackBar(
                                            content: Text(
                                                'Upgrade your plan to get more requests'),
                                            backgroundColor: Colors.orange,
                                          ),
                                        );
                                      });
                                      return;
                                    }
                                  }

                                  _selectedTalentIds.add(talentId);
                                }
                              });
                            },
                            child: Container(
                              margin: EdgeInsets.only(
                                bottom: screenHeight * 0.014,
                              ),
                              padding: EdgeInsets.all(screenWidth * 0.032),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF22222B),
                                    Color(0xFF17171E),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(16),
                                border: isSelected
                                    ? Border.all(
                                        color: const Color(0xFFFE931E),
                                        width: 1.8,
                                      )
                                    : Border.all(
                                        color: Colors.white.withOpacity(0.06),
                                        width: 1.0,
                                      ),
                                boxShadow: [
                                  BoxShadow(
                                    color: isSelected
                                        ? const Color(0xFFFE931E)
                                            .withOpacity(0.2)
                                        : Colors.black.withOpacity(0.25),
                                    blurRadius: isSelected ? 12 : 6,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Profile Image with badge
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      GestureDetector(
                                        onTap: () {
                                          final img = _extractTalentImage(talent);
                                          _showFullImageDialog(
                                            context,
                                            img,
                                            talent['name'] ?? 'Talent',
                                          );
                                        },
                                        child: Container(
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                              color: isSelected
                                                  ? const Color(0xFFFE931E)
                                                  : Colors.white
                                                      .withOpacity(0.1),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: ProfileImageWidget(
                                              imageUrl: _extractTalentImage(talent),
                                              size: screenWidth * 0.19,
                                              isCircular: false,
                                              borderRadius: 12,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (isSelected)
                                        Positioned(
                                          top: -4,
                                          right: -4,
                                          child: Container(
                                            padding: const EdgeInsets.all(3.5),
                                            decoration: const BoxDecoration(
                                              gradient:
                                                  AppColors.rainbowGradient,
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black54,
                                                  blurRadius: 4,
                                                ),
                                              ],
                                            ),
                                            child: const Icon(
                                              Icons.check,
                                              color: Colors.white,
                                              size: 13,
                                            ),
                                          ),
                                        ),
                                      if (isLocked)
                                        Positioned(
                                          bottom: -5,
                                          left: 0,
                                          right: 0,
                                          child: Center(
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF1B1B22),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                border: Border.all(
                                                  color:
                                                      const Color(0xFFFE931E),
                                                  width: 0.8,
                                                ),
                                              ),
                                              child: const Text(
                                                'Invited',
                                                style: TextStyle(
                                                  color: Color(0xFFFE931E),
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                textScaler:
                                                    TextScaler.linear(1.0),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  SizedBox(width: screenWidth * 0.032),

                                  // Talent Info
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                talent['name'] ?? 'Unknown',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: screenWidth * 0.043,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textScaler:
                                                    const TextScaler.linear(
                                                        1.0),
                                              ),
                                            ),
                                            // View Profile button
                                            GestureDetector(
                                              onTap: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (context) =>
                                                        TalentDetailScreen(
                                                      talentId: talentId,
                                                      hideBookNow: true,
                                                    ),
                                                  ),
                                                );
                                              },
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.all(5),
                                                decoration: BoxDecoration(
                                                  color: Colors.white
                                                      .withOpacity(0.06),
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.chevron_right_rounded,
                                                  color: Colors.white70,
                                                  size: 19,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          _getCategoriesText(
                                              talent['categories']),
                                          style: TextStyle(
                                            color: Colors.grey[400],
                                            fontSize: screenWidth * 0.031,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Text(
                                              'Event price: ',
                                              style: TextStyle(
                                                color: Colors.grey[500],
                                                fontSize: screenWidth * 0.029,
                                              ),
                                              textScaler:
                                                  const TextScaler.linear(1.0),
                                            ),
                                            GradientColorize(
                                              child: Text(
                                                _getPriceText(talent),
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: screenWidth * 0.036,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                textScaler:
                                                    const TextScaler.linear(
                                                        1.0),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (hasSocial) ...[
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: [
                                              if (social.instagramFollowers > 0)
                                                _miniSocialBadge(
                                                  color:
                                                      const Color(0xFFE1306C),
                                                  icon: Icons.camera_alt,
                                                  count: social
                                                      .instagramFollowers,
                                                ),
                                              if (social.youtubeSubscribers > 0)
                                                _miniSocialBadge(
                                                  color:
                                                      const Color(0xFFFF0000),
                                                  icon: Icons
                                                      .play_arrow_rounded,
                                                  count: social
                                                      .youtubeSubscribers,
                                                ),
                                              if (social.twitterFollowers > 0)
                                                _miniSocialBadge(
                                                  color:
                                                      const Color(0xFF1DA1F2),
                                                  icon: Icons.flutter_dash,
                                                  count:
                                                      social.twitterFollowers,
                                                ),
                                              if (social.facebookFollowers > 0)
                                                _miniSocialBadge(
                                                  color:
                                                      const Color(0xFF1877F2),
                                                  icon: Icons.facebook,
                                                  count:
                                                      social.facebookFollowers,
                                                ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),

              // Bottom Send Request Dock
              if (_selectedTalentIds.isNotEmpty)
                Container(
                  padding: EdgeInsets.fromLTRB(
                    screenWidth * 0.045,
                    screenWidth * 0.032,
                    screenWidth * 0.045,
                    screenWidth * 0.04,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF1F1F27),
                        Color(0xFF141419),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withOpacity(0.12),
                        width: 1,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.55),
                        blurRadius: 18,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          // Profile images of selected talents (preview stack)
                          GestureDetector(
                            onTap: _showSelectedTalentsSheet,
                            child: SizedBox(
                              width: screenWidth * 0.28,
                              height: 48,
                              child: Stack(
                                children: [
                                  for (int i = 0;
                                      i < _selectedTalentIds.length && i < 3;
                                      i++)
                                    Positioned(
                                      left: i * 22.0,
                                      child: Container(
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: AppColors.rainbowGradient,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black45,
                                              blurRadius: 4,
                                            ),
                                          ],
                                        ),
                                        padding: const EdgeInsets.all(1.5),
                                        child: ClipOval(
                                          child: ProfileImageWidget(
                                            imageUrl:
                                                _getSelectedTalentImageUrl(i),
                                            size: 34,
                                            borderColor: Colors.transparent,
                                            borderWidth: 0,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (_selectedTalentIds.length > 3)
                                    Positioned(
                                      left: 3 * 22.0,
                                      top: 1,
                                      child: Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: const LinearGradient(
                                            colors: [
                                              Color(0xFFFE931E),
                                              Color(0xFFFF5E00),
                                            ],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          ),
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 1.5,
                                          ),
                                          boxShadow: const [
                                            BoxShadow(
                                              color: Colors.black45,
                                              blurRadius: 4,
                                            ),
                                          ],
                                        ),
                                        child: Center(
                                          child: Text(
                                            '+${_selectedTalentIds.length - 3}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            textScaler:
                                                const TextScaler.linear(1.0),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(width: screenWidth * 0.02),
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _showSelectedTalentsSheet,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.isInviteMode
                                        ? '${_selectedTalentIds.difference(widget.lockedTalentIds).length} New Talent(s) Selected'
                                        : '${_selectedTalentIds.length} Talent(s) Selected',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: screenWidth * 0.036,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.isInviteMode
                                        ? 'Tap to view selected talent profiles'
                                        : 'Tap to view selected talent profiles',
                                    style: TextStyle(
                                      color: const Color(0xFFFE931E),
                                      fontSize: screenWidth * 0.028,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: screenHeight * 0.015),
                      GradientButton(
                        onPressed: _navigateToReview,
                        height: 48,
                        width: double.infinity,
                        borderRadius: 24,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              widget.isInviteMode
                                  ? 'Send Invite(s)'
                                  : 'Review Details',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              widget.isInviteMode
                                  ? Icons.send_rounded
                                  : Icons.arrow_forward_rounded,
                              color: Colors.white,
                              size: 18,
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
      ),
    );
  }

  Future<void> _showTalentFilterSheet() async {
    final profiles =
        <MapEntry<Map<String, dynamic>, TalentProfileExtendedData>>[
      for (final talent in _allTalents)
        MapEntry(
          talent,
          TalentProfileExtendedData.fromProductJson(
            Map<String, dynamic>.from(talent),
          ),
        ),
    ];
    final responseCategoryOptions = profiles
        .expand((entry) => entry.value.category)
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    List<String> categoryOptions;
    try {
      categoryOptions = await CategoryService.fetchCategoryNames();
    } catch (_) {
      categoryOptions = const [];
    }
    if (!mounted) return;
    if (categoryOptions.isEmpty) {
      categoryOptions = responseCategoryOptions;
    }
    final categories = {..._savedFilterCategories};
    var ageRange = _savedFilterAgeRange;
    var priceRange = _savedFilterPriceRange;
    var experience = _savedFilterExperience;
    final languages = {..._savedFilterLanguages};
    var eyeColor = _savedFilterEyeColor;
    var skinTone = _savedFilterSkinTone;
    var city = _savedFilterCity;
    var state = _savedFilterState;
    var selectedSection = 0;

    const sections = <String>[
      'Category',
      'Age',
      'Experience',
      'Language',
      'Price Range',
      'Location',
    ];
    const experienceOptions = [
      'Fresher',
      '0-1 yrs',
      '1-3 yrs',
      '3-7 yrs',
      '7+ yrs',
    ];
    const languageOptions = [
      'Tamil',
      'English',
      'Hindi',
      'Telugu',
      'Malayalam',
      'Kannada',
    ];
    bool sectionHasValue(int index) {
      switch (index) {
        case 0:
          return categories.isNotEmpty;
        case 1:
          return ageRange.start > 0 || ageRange.end < 120;
        case 2:
          return experience.isNotEmpty;
        case 3:
          return languages.isNotEmpty;
        case 4:
          return priceRange.start > 0 || priceRange.end < 1000000;
        case 5:
          return state.isNotEmpty || city.isNotEmpty;
        default:
          return false;
      }
    }

    bool containsIgnoreCase(Iterable<String> values, String expected) {
      final target = expected.trim().toLowerCase();
      return values.any((value) => value.trim().toLowerCase() == target);
    }

    bool matchesExperience(int years) {
      switch (experience) {
        case 'Fresher':
          return years == 0;
        case '0-1 yrs':
          return years >= 0 && years <= 1;
        case '1-3 yrs':
          return years > 1 && years <= 3;
        case '3-7 yrs':
          return years > 3 && years <= 7;
        case '7+ yrs':
          return years >= 7;
        default:
          return true;
      }
    }

    int ageFromDateOfBirth(String value) {
      final date = DateTime.tryParse(value);
      if (date == null) return -1;
      final today = DateTime.now();
      var age = today.year - date.year;
      if (today.month < date.month ||
          (today.month == date.month && today.day < date.day)) {
        age--;
      }
      return age;
    }

    bool matches(Map<String, dynamic> talent) {
      final profile = TalentProfileExtendedData.fromProductJson(
        Map<String, dynamic>.from(talent),
      );
      if (categories.isNotEmpty &&
          !categories.any(
              (category) => containsIgnoreCase(profile.category, category))) {
        return false;
      }
      final eventPrice = _eventPriceForTalent(talent);
      if (eventPrice == null) return false;
      if (eventPrice < priceRange.start || eventPrice > priceRange.end) {
        return false;
      }
      final age = ageFromDateOfBirth(profile.dateOfBirth);
      if ((ageRange.start > 0 || ageRange.end < 120) &&
          (age < 0 || age < ageRange.start || age > ageRange.end)) {
        return false;
      }
      if (!matchesExperience(profile.yearsOfExperience)) return false;
      final talentLanguages = [
        ...profile.languageSpoken,
        ...profile.performanceLanguage,
      ];
      if (languages.isNotEmpty &&
          !languages.any(
              (language) => containsIgnoreCase(talentLanguages, language))) {
        return false;
      }
      if (eyeColor.isNotEmpty &&
          profile.eyeColor.trim().toLowerCase() != eyeColor.toLowerCase()) {
        return false;
      }
      if (skinTone.isNotEmpty &&
          profile.skinTone.trim().toLowerCase() != skinTone.toLowerCase()) {
        return false;
      }
      if (state.isNotEmpty &&
          profile.state.trim().toLowerCase() != state.toLowerCase()) {
        return false;
      }
      if (city.isNotEmpty &&
          profile.city.trim().toLowerCase() != city.toLowerCase()) {
        return false;
      }
      return true;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1C1E24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            top: 10,
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: SafeArea(
            child: StatefulBuilder(
              builder: (context, setSheetState) {
                Widget buildRightPane() {
                  switch (selectedSection) {
                    case 0:
                      return categoryOptions.isEmpty
                          ? const Text(
                              'No categories available.',
                              style: TextStyle(color: Colors.white54),
                            )
                          : Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: categoryOptions.map((value) {
                                return SelectableChip(
                                  label: value,
                                  isSelected: categories.contains(value),
                                  onTap: () => setSheetState(() {
                                    if (!categories.add(value)) {
                                      categories.remove(value);
                                    }
                                  }),
                                );
                              }).toList(),
                            );
                    case 1:
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Age range',
                                style: TextStyle(color: Colors.white70),
                              ),
                              Text(
                                '${ageRange.start.round()}-${ageRange.end.round()} yrs',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                          RangeSlider(
                            values: ageRange,
                            min: 0,
                            max: 120,
                            activeColor: AppColors.rainbowAccent,
                            inactiveColor: Colors.white24,
                            onChanged: (value) =>
                                setSheetState(() => ageRange = value),
                          ),
                        ],
                      );
                    case 2:
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: experienceOptions.map((value) {
                          return SelectableChip(
                            label: value,
                            isSelected: experience == value,
                            onTap: () => setSheetState(
                              () =>
                                  experience = experience == value ? '' : value,
                            ),
                          );
                        }).toList(),
                      );
                    case 3:
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: languageOptions.map((value) {
                          return SelectableChip(
                            label: value,
                            isSelected: languages.contains(value),
                            onTap: () => setSheetState(() {
                              if (!languages.add(value)) {
                                languages.remove(value);
                              }
                            }),
                          );
                        }).toList(),
                      );
                    case 4:
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'price Range',
                                style: TextStyle(color: Colors.white70),
                              ),
                              Text(
                                '₹${priceRange.start.round()}-₹${priceRange.end.round()}',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                          RangeSlider(
                            values: priceRange,
                            min: 0,
                            max: 1000000,
                            divisions: 1000000,
                            activeColor: AppColors.rainbowAccent,
                            inactiveColor: Colors.white24,
                            onChanged: (value) =>
                                setSheetState(() => priceRange = value),
                          ),
                        ],
                      );
                    default:
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () async {
                              final picked = await showIndiaStatePicker(
                                sheetContext,
                                selected: state,
                              );
                              if (!sheetContext.mounted) return;
                              if (picked != null) {
                                setSheetState(() {
                                  state = picked;
                                  city = IndiaLocations.stateCities[state]
                                              ?.contains(city) ==
                                          true
                                      ? city
                                      : '';
                                });
                              }
                            },
                            child: _filterFieldTile(
                              state.isEmpty ? 'State' : state,
                            ),
                          ),
                          const SizedBox(height: 12),
                          InkWell(
                            onTap: state.isEmpty
                                ? null
                                : () async {
                                    final picked =
                                        await showIndiaCityPickerForState(
                                      sheetContext,
                                      state: state,
                                      selected: city,
                                    );
                                    if (!sheetContext.mounted) return;
                                    if (picked != null) {
                                      setSheetState(() => city = picked);
                                    }
                                  },
                            child: _filterFieldTile(
                              state.isEmpty
                                  ? 'Select state first'
                                  : (city.isEmpty ? 'City' : city),
                            ),
                          ),
                        ],
                      );
                  }
                }

                return DraggableScrollableSheet(
                  expand: false,
                  initialChildSize: 0.72,
                  minChildSize: 0.45,
                  maxChildSize: 0.95,
                  builder: (_, scrollController) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Column(
                        children: [
                          Container(
                            width: 42,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Filter Talents',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Expanded(
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 118,
                                  child: ListView.builder(
                                    itemCount: sections.length,
                                    itemBuilder: (_, index) {
                                      final selected = selectedSection == index;
                                      final active = sectionHasValue(index);
                                      return InkWell(
                                        onTap: () => setSheetState(
                                          () => selectedSection = index,
                                        ),
                                        child: Container(
                                          margin:
                                              const EdgeInsets.only(bottom: 2),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 14,
                                          ),
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? AppColors.rainbowAccent
                                                    .withOpacity(0.18)
                                                : Colors.transparent,
                                            borderRadius:
                                                const BorderRadius.horizontal(
                                              left: Radius.circular(8),
                                            ),
                                            border: Border(
                                              left: BorderSide(
                                                color: selected || active
                                                    ? AppColors.rainbowAccent
                                                    : Colors.transparent,
                                                width: selected ? 3 : 2,
                                              ),
                                            ),
                                          ),
                                          child: Text(
                                            sections[index],
                                            style: TextStyle(
                                              color: selected || active
                                                  ? Colors.white
                                                  : Colors.white54,
                                              fontSize: 13,
                                              fontWeight: selected || active
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                Container(width: 1, color: Colors.white12),
                                Expanded(
                                  child: SingleChildScrollView(
                                    controller: scrollController,
                                    padding:
                                        const EdgeInsets.fromLTRB(14, 4, 4, 8),
                                    child: buildRightPane(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => setSheetState(() {
                                    categories.clear();
                                    ageRange = const RangeValues(0, 120);
                                    priceRange = const RangeValues(0, 1000000);
                                    experience = '';
                                    languages.clear();
                                    eyeColor = '';
                                    skinTone = '';
                                    state = '';
                                    city = '';
                                  }),
                                  child: const Text('Clear'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton(
                                  onPressed: () async {
                                    try {
                                      final filteredProducts =
                                          await _filterProductsByCategories(
                                        categories,
                                      );
                                      final filtered = filteredProducts
                                          .where(matches)
                                          .toList();
                                      final selectedTalents =
                                          filteredProducts.where(
                                        (talent) =>
                                            _selectedTalentIds
                                                .contains(talent['id']) &&
                                            !filtered.any((item) =>
                                                item['id'] == talent['id']),
                                      );
                                      if (!mounted || !sheetContext.mounted) {
                                        return;
                                      }
                                      setState(() {
                                        _savedFilterCategories = {
                                          ...categories
                                        };
                                        _savedFilterAgeRange = ageRange;
                                        _savedFilterPriceRange = priceRange;
                                        _savedFilterExperience = experience;
                                        _savedFilterLanguages = {...languages};
                                        _savedFilterEyeColor = eyeColor;
                                        _savedFilterSkinTone = skinTone;
                                        _savedFilterState = state;
                                        _savedFilterCity = city;
                                        _allTalents = filteredProducts;
                                        _talents = [
                                          ...selectedTalents,
                                          ...filtered,
                                        ];
                                      });
                                      Navigator.pop(sheetContext);
                                    } catch (_) {
                                      if (!sheetContext.mounted) return;
                                      AppMessenger.showSnackBar(
                                        sheetContext,
                                        const SnackBar(
                                          content: Text(
                                            'Failed to filter talents',
                                          ),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.rainbowAccent,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Apply'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _filterFieldTile(String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF2F3135),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        value,
        style: TextStyle(
          color: value.startsWith('Select') ? Colors.white38 : Colors.white,
          fontSize: 14,
        ),
      ),
    );
  }

  String _getCategoriesText(dynamic categories) {
    if (categories == null || categories is! List || categories.isEmpty) {
      return 'Unknown';
    }
    return categories
        .map((cat) => cat['categories'] ?? '')
        .where((name) => name.isNotEmpty)
        .join(' | ');
  }

  String _getPriceText(Map<String, dynamic> talent) {
    final events = talent['available_events'];

    if (events is List) {
      for (var event in events) {
        if (event is Map<String, dynamic>) {
          final name = event['name']?.toString();

          if (name == _eventCategoryName) {
            final price = event['details']?['price'];

            final priceInt =
                (price is int) ? price : int.tryParse(price?.toString() ?? '');

            if (priceInt == null) {
              return 'Price not available';
            }

            if (priceInt >= 1000) {
              return '₹${(priceInt / 1000).toStringAsFixed(0)}k';
            }

            return '₹$priceInt';
          }
        }
      }
    }

    return 'Price not available';
  }

  String? _extractTalentImage(Map<String, dynamic> talent) {
    final direct = (talent['profile_image'] ?? '').toString().trim();
    if (direct.isNotEmpty) return direct;

    final assets = talent['assets'];
    if (assets is List && assets.isNotEmpty && assets.first is Map) {
      final first = Map<String, dynamic>.from(assets.first as Map);
      final fromAsset = (first['image_source'] ?? '').toString().trim();
      if (fromAsset.isNotEmpty) return fromAsset;
    }
    return null;
  }

  void _showFullImageDialog(
    BuildContext context,
    String? imageUrl,
    String talentName,
  ) {
    if (imageUrl == null || imageUrl.isEmpty) return;

    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      talentName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.65,
                    maxWidth: MediaQuery.of(ctx).size.width,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16161D),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.12),
                      width: 1,
                    ),
                  ),
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 3.5,
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          height: 250,
                          alignment: Alignment.center,
                          child: const GradientCircularProgressIndicator(),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          height: 250,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.person_rounded,
                            color: Colors.white38,
                            size: 64,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Pinch to zoom • Full Uncropped Profile',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String? _getSelectedTalentImageUrl(int index) {
    final selectedIds = _selectedTalentIds.toList();
    if (index >= selectedIds.length) return null;

    final talentId = selectedIds[index];
    final talent = _allTalents.firstWhere(
      (t) => t['id'] == talentId,
      orElse: () => _talents.firstWhere(
        (t) => t['id'] == talentId,
        orElse: () => {},
      ),
    );

    if (talent.isNotEmpty) {
      return _extractTalentImage(talent);
    }
    return null;
  }

  void _showSelectedTalentsSheet() {
    if (_selectedTalentIds.isEmpty) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final size = MediaQuery.of(ctx).size;
            final selectedList = _selectedTalentIds.map((id) {
              return _allTalents.firstWhere(
                (t) => t['id'] == id,
                orElse: () => _talents.firstWhere(
                  (t) => t['id'] == id,
                  orElse: () => <String, dynamic>{'id': id},
                ),
              );
            }).where((t) => t.isNotEmpty).toList();

            return Container(
              height: size.height * 0.72,
              decoration: BoxDecoration(
                color: const Color(0xFF141419),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withOpacity(0.12),
                    width: 1,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.6),
                    blurRadius: 20,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              padding: EdgeInsets.symmetric(
                horizontal: size.width * 0.05,
                vertical: size.height * 0.016,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.25),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  SizedBox(height: size.height * 0.016),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Selected Talents',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: size.width * 0.046,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: AppColors.rainbowGradient,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${selectedList.length}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              widget.isInviteMode
                                  ? 'Full profiles of talents chosen for invitation'
                                  : 'Full profiles of talents chosen for event',
                              style: TextStyle(
                                color: Colors.grey[400],
                                fontSize: size.width * 0.03,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.08),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white70,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: size.height * 0.012),
                  Divider(
                    color: Colors.white.withOpacity(0.08),
                    thickness: 1,
                  ),
                  SizedBox(height: size.height * 0.01),
                  Expanded(
                    child: selectedList.isEmpty
                        ? Center(
                            child: Text(
                              'No talents selected',
                              style: TextStyle(
                                color: Colors.grey[500],
                                fontSize: 14,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: selectedList.length,
                            separatorBuilder: (_, __) =>
                                SizedBox(height: size.height * 0.014),
                            itemBuilder: (context, index) {
                              final talent = selectedList[index];
                              final int talentId = talent['id'] is int
                                  ? talent['id']
                                  : int.tryParse(
                                          talent['id']?.toString() ?? '') ??
                                      0;
                              final imageUrl = _extractTalentImage(talent);
                              final talentName = (talent['name'] ??
                                      talent['talent_name'] ??
                                      'Talent')
                                  .toString();
                              final categoryText =
                                  _getCategoriesText(talent['categories']);
                              final priceText = _getPriceText(talent);

                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF22222B),
                                      Color(0xFF17171E),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.08),
                                    width: 1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    // Profile Image with full view on tap
                                    GestureDetector(
                                      onTap: () => _showFullImageDialog(
                                        context,
                                        imageUrl,
                                        talentName,
                                      ),
                                      child: Stack(
                                        children: [
                                          Container(
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              gradient:
                                                  AppColors.rainbowGradient,
                                              boxShadow: const [
                                                BoxShadow(
                                                  color: Colors.black45,
                                                  blurRadius: 4,
                                                ),
                                              ],
                                            ),
                                            padding: const EdgeInsets.all(1.5),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(12.5),
                                              child: Container(
                                                width: 68,
                                                height: 68,
                                                color: const Color(0xFF1F1F26),
                                                child: imageUrl != null &&
                                                        imageUrl.isNotEmpty
                                                    ? Image.network(
                                                        imageUrl,
                                                        fit: BoxFit.cover,
                                                        errorBuilder: (_, __,
                                                                ___) =>
                                                            const Icon(
                                                          Icons.person_rounded,
                                                          color: Colors.white38,
                                                          size: 34,
                                                        ),
                                                      )
                                                    : const Icon(
                                                        Icons.person_rounded,
                                                        color: Colors.white38,
                                                        size: 34,
                                                      ),
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            right: 4,
                                            bottom: 4,
                                            child: Container(
                                              padding: const EdgeInsets.all(3),
                                              decoration: BoxDecoration(
                                                color: Colors.black
                                                    .withOpacity(0.7),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.fullscreen_rounded,
                                                color: Colors.white,
                                                size: 11,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    // Talent Details
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            talentName,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: size.width * 0.04,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (categoryText.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              categoryText,
                                              style: TextStyle(
                                                color: Colors.grey[400],
                                                fontSize: size.width * 0.03,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                          const SizedBox(height: 5),
                                          Row(
                                            children: [
                                              GradientColorize(
                                                child: Text(
                                                  priceText,
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize:
                                                        size.width * 0.034,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              const Spacer(),
                                              // View Full Profile Button
                                              GestureDetector(
                                                onTap: () {
                                                  if (talentId > 0) {
                                                    Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (context) =>
                                                            TalentDetailScreen(
                                                          talentId: talentId,
                                                          hideBookNow: true,
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                },
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 9,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFFE931E)
                                                            .withOpacity(0.12),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                    border: Border.all(
                                                      color: const Color(
                                                              0xFFFE931E)
                                                          .withOpacity(0.5),
                                                      width: 1,
                                                    ),
                                                  ),
                                                  child: const Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.person_rounded,
                                                        color:
                                                            Color(0xFFFE931E),
                                                        size: 13,
                                                      ),
                                                      SizedBox(width: 4),
                                                      Text(
                                                        'View Profile',
                                                        style: TextStyle(
                                                          color:
                                                              Color(0xFFFE931E),
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // Remove Talent button
                                    GestureDetector(
                                      onTap: () {
                                        setSheetState(() {
                                          _selectedTalentIds.remove(talentId);
                                        });
                                        setState(() {});
                                        if (_selectedTalentIds.isEmpty) {
                                          Navigator.pop(sheetContext);
                                        }
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(7),
                                        decoration: BoxDecoration(
                                          color: Colors.red.withOpacity(0.15),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.red.withOpacity(0.35),
                                            width: 1,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: Color(0xFFFF5E5E),
                                          size: 17,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  SizedBox(height: size.height * 0.015),
                  GradientButton(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _navigateToReview();
                    },
                    height: 48,
                    width: double.infinity,
                    borderRadius: 24,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          widget.isInviteMode
                              ? 'Proceed to Send Invite(s) (${selectedList.length})'
                              : 'Proceed to Review (${selectedList.length})',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          widget.isInviteMode
                              ? Icons.send_rounded
                              : Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _miniSocialCount({
    required double screenWidth,
    required double screenHeight,
    required Color color,
    required IconData icon,
    required int count,
  }) {
    return _miniSocialBadge(
      color: color,
      icon: icon,
      count: count,
    );
  }
}
