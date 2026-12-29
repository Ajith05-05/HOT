import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/chat/chat_screen.dart';
import 'package:house_of_talent/screens/chat/group_chat_options_screen.dart';
import 'package:house_of_talent/screens/events/events_providers.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/utils/event_date_utils.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/screens/events/review_talent_screen.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:shimmer/shimmer.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/screens/events/talent_selection_screen.dart';
import 'package:house_of_talent/services/event_services.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
 
class EventDetailScreen extends ConsumerStatefulWidget {
  final int eventId;
  final int? userIdFromTalent;

  const EventDetailScreen({
    super.key,
    required this.eventId,
    this.userIdFromTalent,
  });

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen>
    with SingleTickerProviderStateMixin {
  static const String _openChatIconAsset = 'assets/images/openchat.png';
  static const String _payNowIconAsset = 'assets/images/paynow.png';

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    // Initialize Riverpod state for this event detail so it can be refreshed anywhere.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final userIdFromHive = HiveStorageService.getUserId();
      final id = widget.userIdFromTalent ?? userIdFromHive;
      ref.read(eventDetailProvider.notifier).loadForEvent(id!, widget.eventId);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  final List<String> tabs = [
    'Interested',
    'Pending',
    'Rejected',
  ];
  @override
  Widget build(BuildContext context) {
    final detailState = ref.watch(eventDetailProvider);
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;
    const contentMaxWidth = 720.0;

    final pr = HiveStorageService.getBusinessType() == 'pr';
    // Until data is loaded, show a loader with the same gradient background
    if (detailState == null || detailState.isLoading) {
      return Scaffold(
        backgroundColor: AppColors.homeGradientBottom,
        body: Container(
          decoration: const BoxDecoration(
            gradient: AppColors.screenScaffoldGradient,
          ),
          child: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isTablet ? contentMaxWidth : double.infinity,
                ),
                child: Column(
                  children: [
                    _buildHeaderShimmer(screenWidth, screenHeight),
                    SizedBox(height: screenHeight * 0.02),
                    Expanded(
                        child: _buildSubscriptionDetailShimmer(
                            screenWidth, screenHeight)),
                    SizedBox(height: screenHeight * 0.02),
                    Expanded(
                        child: _buildSubscriptionDetailShimmer(
                            screenWidth, screenHeight)),
                    SizedBox(height: screenHeight * 0.02),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Extract event details
    final eventData = detailState.eventData;
    if (eventData == null) {
      return Scaffold(
        backgroundColor: AppColors.homeGradientBottom,
        body: Container(
          decoration: const BoxDecoration(
            gradient: AppColors.screenScaffoldGradient,
          ),
          child: const Center(child: GradientCircularProgressIndicator()),
        ),
      );
    }
    final eventName = eventData['user_event_name'] ?? 'Event';
    final eventDate = eventData['event_date'] ?? '';
    final eventLocation = _getEventAddress();
    final horizontalPad = isTablet ? 20.0 : screenWidth * 0.04;

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isTablet ? contentMaxWidth : double.infinity,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPad,
                      vertical: isTablet ? 12.0 : screenHeight * 0.01,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Top bar
                        Row(
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => Navigator.pop(context),
                              child: Container(
                                padding: EdgeInsets.all(
                                    isTablet ? 10.0 : screenWidth * 0.028),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1B1B20),
                                  borderRadius: BorderRadius.circular(12.r),
                                  border: Border.all(
                                    color: const Color(0xFF2C2C36),
                                  ),
                                ),
                                child: Icon(
                                  Icons.chevron_left_rounded,
                                  color: const Color(0xFFE8E8E8),
                                  size: isTablet ? 24.0 : 26.r,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Event Details',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isTablet ? 18.0 : 16.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            if (!pr)
                              GestureDetector(
                                onTap: () => _openInviteTalentFlow(detailState),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFE5C158),
                                        Color(0xFFC7A03C),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFE5C158)
                                            .withOpacity(0.35),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.person_add_alt_1_rounded,
                                        color: Colors.black,
                                        size: 15,
                                      ),
                                      SizedBox(width: 5),
                                      Text(
                                        'Invite Talent',
                                        style: TextStyle(
                                          color: Colors.black,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        // Event Overview Card
                        Container(
                          margin: EdgeInsets.only(
                            top: isTablet ? 16.0 : screenHeight * 0.015,
                          ),
                          padding: EdgeInsets.all(
                            isTablet ? 20.0 : screenWidth * 0.04,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF22222A),
                                Color(0xFF17171C),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(20.r),
                            border: Border.all(
                              color: const Color(0xFFE5C158).withOpacity(0.24),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.35),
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
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE5C158)
                                          .withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color(0xFFE5C158)
                                            .withOpacity(0.35),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFE5C158),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'EVENT OVERVIEW',
                                          style: TextStyle(
                                            color: const Color(0xFFE5C158),
                                            fontSize: 10.5.sp,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF282832),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: const Color(0xFF383844),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.group_outlined,
                                          color: Colors.white70,
                                          size: 13,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${detailState.interestedTalents.length + detailState.pendingTalents.length + detailState.rejectedTalents.length} Invited',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11.sp,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: isTablet ? 12.0 : 10.h),
                              Text(
                                eventName,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isTablet ? 22.0 : 19.sp,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.2,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              SizedBox(height: isTablet ? 10.0 : 8.h),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (eventDate.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1E1E26),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: const Color(0xFF2E2E3A),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.calendar_today_rounded,
                                            color: Color(0xFFE5C158),
                                            size: 13,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            eventDate,
                                            style: TextStyle(
                                              color: Colors.grey[300],
                                              fontSize: 12.sp,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (eventLocation.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1E1E26),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: const Color(0xFF2E2E3A),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.location_on_rounded,
                                            color: Color(0xFF60A5FA),
                                            size: 14,
                                          ),
                                          const SizedBox(width: 5),
                                          ConstrainedBox(
                                            constraints: BoxConstraints(
                                              maxWidth: screenWidth * 0.45,
                                            ),
                                            child: Text(
                                              eventLocation,
                                              style: TextStyle(
                                                color: Colors.grey[300],
                                                fontSize: 12.sp,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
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
                      ],
                    ),
                  ),
                  SizedBox(height: isTablet ? 6.0 : screenHeight * 0.005),
                  Padding(
                    padding: EdgeInsets.only(left: horizontalPad),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(
                            tabs.length,
                            (index) {
                              final int count;
                              if (index == 0) {
                                count = detailState.interestedTalents.length;
                              } else if (index == 1) {
                                count = detailState.pendingTalents.length;
                              } else {
                                count = detailState.rejectedTalents.length;
                              }
                              return Padding(
                                padding: EdgeInsets.only(
                                  right: index < tabs.length - 1.w
                                      ? (isTablet ? 14.0 : screenWidth * 0.025)
                                      : 0,
                                ),
                                child: _buildCustomTab(
                                  tabs[index],
                                  index,
                                  screenWidth,
                                  count,
                                  isTablet: isTablet,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: isTablet ? 16.0 : screenHeight * 0.02),

                  // Talent List
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildTalentList(detailState.interestedTalents,
                            screenWidth, screenHeight,
                            isTablet: isTablet),
                        _buildTalentList(detailState.pendingTalents,
                            screenWidth, screenHeight,
                            isTablet: isTablet),
                        _buildTalentList(detailState.rejectedTalents,
                            screenWidth, screenHeight,
                            isTablet: isTablet),
                      ],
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

  Widget _buildCustomTab(
    String label,
    int index,
    double screenWidth,
    int count, {
    bool isTablet = false,
  }) {
    return AnimatedBuilder(
      animation: _tabController.animation!,
      builder: (context, _) {
        final progress = (1.0 - (_tabController.animation!.value - index).abs())
            .clamp(0.0, 1.0);
        final isSelected = progress > 0.5;
        return SelectableChip(
          label: label,
          isSelected: isSelected,
          selectionProgress: progress,
          trailing: Container(
            margin: const EdgeInsets.only(left: 6),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFFE5C158)
                  : const Color(0xFF383842),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                color: isSelected ? Colors.black : Colors.white70,
                fontSize: 11.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: isTablet ? 16.0 : 15.w,
            vertical: isTablet ? 10.0 : 9.h,
          ),
          onTap: () => _tabController.animateTo(index),
        );
      },
    );
  }

  Future<void> _openInviteTalentFlow(EventDetailState detailState) async {
    final eventData = detailState.eventData;
    if (eventData == null) return;

    // Collect all talent IDs and names currently invited to this event across all statuses
    final allCurrentTalents = [
      ...detailState.interestedTalents,
      ...detailState.pendingTalents,
      ...detailState.rejectedTalents,
      if (detailState.eventData?['talents'] is List)
        ...(detailState.eventData!['talents'] as List)
            .whereType<Map<String, dynamic>>(),
    ];

    final Set<int> invitedTalentIds = {};
    final Set<String> invitedTalentNames = {};

    for (final t in allCurrentTalents) {
      final dynamic rawId = t['id'] ?? t['talent_id'] ?? t['product_id'];
      final int? id =
          rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      if (id != null) invitedTalentIds.add(id);

      final String name = (t['name'] ?? t['talent_name'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      if (name.isNotEmpty) invitedTalentNames.add(name);
    }

    // Show loading dialog while fetching candidate talents
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: GradientCircularProgressIndicator(),
      ),
    );

    List<Map<String, dynamic>> candidateTalents = [];
    try {
      final response = await FilterService.getFilterProducts(isEvent: true);
      final parsed = jsonDecode(response.body);
      if (parsed['success'] == 1 &&
          parsed['result'] != null &&
          parsed['result']['data'] is List) {
        candidateTalents = (parsed['result']['data'] as List)
            .whereType<Map<String, dynamic>>()
            .map((t) => Map<String, dynamic>.from(t))
            .toList();
      }
    } catch (e) {
      debugPrint('Error fetching talents for invite: $e');
    }

    if (!mounted) return;
    if (Navigator.canPop(context)) {
      Navigator.pop(context); // Dismiss loading
    }

    // Filter candidate talents to ONLY show remaining talents that have not been invited
    final remainingTalents = candidateTalents.where((talent) {
      final dynamic rawId =
          talent['id'] ?? talent['talent_id'] ?? talent['product_id'];
      final int? id =
          rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      if (id != null && invitedTalentIds.contains(id)) return false;

      final String name = (talent['name'] ?? talent['talent_name'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      if (name.isNotEmpty && invitedTalentNames.contains(name)) return false;

      return true;
    }).toList();

    if (remainingTalents.isEmpty) {
      AppMessenger.showSnackBar(
        context,
        SnackBar(
          content: Text(candidateTalents.isEmpty
              ? 'No talents available to invite right now'
              : 'All available talents have already been invited to this event'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final String eventName =
        (eventData['user_event_name'] ?? 'Event').toString();
    final int categoryId = eventData['event_categories_id'] is int
        ? eventData['event_categories_id']
        : int.tryParse(eventData['event_categories_id']?.toString() ?? '1') ?? 1;
    final String categoryName =
        (eventData['event_categories_name'] ?? 'Music').toString();
    final String eventDate = (eventData['event_date'] ?? '').toString();

    // Launch TalentSelectionScreen with remaining talents only
    final dynamic result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TalentSelectionScreen(
          talents: remainingTalents,
          eventName: eventName,
          eventCategoryId: categoryId,
          eventCategoryName: categoryName,
          eventDate: eventDate,
          eventDetails: eventData,
          initialSelectedTalentIds: const <int>{},
          lockedTalentIds: invitedTalentIds,
          isInviteMode: true,
        ),
      ),
    );

    if (result is List<Map<String, dynamic>> && result.isNotEmpty) {
      await _submitNewTalentInvites(result, allCurrentTalents, eventName);
    }
  }

  Future<void> _submitNewTalentInvites(
    List<Map<String, dynamic>> newTalents,
    List<Map<String, dynamic>> existingTalents,
    String eventName,
  ) async {
    try {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Sending talent invite(s)...'),
          duration: Duration(seconds: 2),
        ),
      );

      // Build updated list combining existing and newly invited talents
      final List<Map<String, dynamic>> combinedTalents =
          List<Map<String, dynamic>>.from(existingTalents);

      for (final talent in newTalents) {
        final dynamic rawId = talent['id'] ?? talent['product_id'];
        final int? talentId =
            rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
        if (talentId == null) continue;

        combinedTalents.add({
          "id": talentId,
          "name": talent['name'] ?? talent['talent_name'] ?? '',
          "email": talent['email'] ?? '',
          "phone_number": talent['phone_number'] ?? '',
          if (talent['profile_image'] != null)
            "profile_image": talent['profile_image'],
          if (talent['price'] != null) "price": talent['price'],
          "status": "Requested",
          "system_label": "Requested",
          "status_id": 1,
        });
      }

      final res = await EventServices.inviteTalentsToExistingEvent(
        eventId: widget.eventId,
        updatedTalentsList: combinedTalents,
      );

      final parsed = jsonDecode(res.body);
      if (parsed['success'] == 1 ||
          res.statusCode == 200 ||
          res.statusCode == 201) {
        // Send notifications to each newly invited talent
        for (final talent in newTalents) {
          final dynamic rawId = talent['id'] ?? talent['product_id'];
          final int? talentId =
              rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
          if (talentId != null) {
            EventNotificationService.sendEventCreatedNotificationToTalent(
              talentId: talentId,
              eventId: widget.eventId,
              eventName: eventName,
              title: 'New Event Request',
              body: 'You have received a new event request for $eventName',
            );
          }
        }

        if (!mounted) return;
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Talent invite(s) sent successfully!'),
            backgroundColor: Colors.green,
          ),
        );

        // Auto-refresh the event detail state so they show up under "Pending" tab
        final userIdFromHive = HiveStorageService.getUserId();
        final id = widget.userIdFromTalent ?? userIdFromHive;
        if (id != null) {
          await ref
              .read(eventDetailProvider.notifier)
              .loadForEvent(id, widget.eventId);
        }

        // Switch to "Pending" tab so user immediately sees their invited talent
        _tabController.animateTo(1);
      } else {
        if (!mounted) return;
        AppMessenger.showSnackBar(
          context,
          SnackBar(
            content: Text(parsed['message'] ?? 'Failed to send invites'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showSnackBar(
        context,
        SnackBar(
          content: Text('Error inviting talents: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildTalentList(List<Map<String, dynamic>> talents,
      double screenWidth, double screenHeight,
      {bool isTablet = false}) {
    if (talents.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(isTablet ? 32.0 : 24.w),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: isTablet ? 76.0 : 64.r,
                height: isTablet ? 76.0 : 64.r,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E26),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFE5C158).withOpacity(0.25),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  Icons.people_outline_rounded,
                  size: isTablet ? 36 : 30.r,
                  color: const Color(0xFFE5C158).withOpacity(0.75),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No talents in this category yet',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isTablet ? 16.0 : 15.sp,
                  fontWeight: FontWeight.w600,
                ),
                textScaler: const TextScaler.linear(1.0),
              ),
              const SizedBox(height: 6),
              Text(
                'Invited talents will show up here once updated',
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: isTablet ? 13.0 : 12.sp,
                ),
                textScaler: const TextScaler.linear(1.0),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.symmetric(
        horizontal: isTablet ? 20.0 : screenWidth * 0.04,
        vertical: 8,
      ),
      itemCount: talents.length,
      itemBuilder: (context, index) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: isTablet ? 14.0 : screenHeight * 0.015,
          ),
          child: _buildTalentCard(talents[index], screenWidth, screenHeight,
              isTablet: isTablet),
        );
      },
    );
  }

  bool _isEventCustomer() {
    final detail = ref.read(eventDetailProvider);
    final eventCustomerId = detail?.eventData?['customer_id'];
    final currentUserId = HiveStorageService.getUserId();
    return eventCustomerId != null && eventCustomerId == currentUserId;
  }

  bool _canCustomerPayNow(Map<String, dynamic> talent) {
    if (!_isEventCustomer()) return false;
    final key = EventDetailState.orderStatusKey(talent);
    return key == 'payment requested' && talent['payment_initiated'] == true;
  }

  bool _isEventEnded() {
    final eventData = ref.read(eventDetailProvider)?.eventData;
    return EventDateUtils.hasEventEnded(eventData);
  }

  bool _canReviewTalent(Map<String, dynamic> talent) {
    if (!_isEventCustomer() || !_isEventEnded()) return false;
    return EventDetailState.isInterestedTalent(talent);
  }

  Map<String, dynamic>? _parseRescheduledEvent(Map<String, dynamic> talent) {
    final value = talent['rescheduled_event'];
    if (value == null) return null;
    if (value is Map) {
      if (value.isEmpty) return null;
      return Map<String, dynamic>.from(value);
    }
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty || trimmed == '{}' || trimmed == 'null') {
        return null;
      }
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map && decoded.isNotEmpty) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }
    return null;
  }

  bool _isReschedulePending(Map<String, dynamic> talent) {
    final event = _parseRescheduledEvent(talent);
    if (event == null) return false;
    final status = (event['status'] ?? '').toString().toLowerCase().trim();
    return status == 'pending';
  }

  String _formatEventDate(dynamic value) {
    final raw = (value ?? '').toString().trim();
    if (raw.isEmpty) return '—';
    final date = DateTime.tryParse(raw);
    if (date == null) return raw;
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _orderEventDate(Map<String, dynamic> talent) {
    final fromTalent = (talent['event_date'] ?? '').toString().trim();
    if (fromTalent.isNotEmpty) return fromTalent;
    return (ref.read(eventDetailProvider)?.eventData?['event_date'] ?? '')
        .toString()
        .trim();
  }

  int? _talentOrderId(Map<String, dynamic> talent) {
    final id = talent['id'];
    if (id is int) return id;
    return int.tryParse(id?.toString() ?? '');
  }

  void _showRescheduleRequestSheet(Map<String, dynamic> talent) {
    final rescheduled = _parseRescheduledEvent(talent);
    if (rescheduled == null) return;

    final fromDate = _formatEventDate(_orderEventDate(talent));
    final toDateRaw = (rescheduled['rescheduled_date'] ?? '').toString();
    final toDate = _formatEventDate(toDateRaw);
    final eventName = (rescheduled['event_name'] ??
            talent['user_event_name'] ??
            ref.read(eventDetailProvider)?.eventData?['user_event_name'] ??
            'Event')
        .toString();
    final talentName =
        (talent['talent_name'] ?? talent['name'] ?? 'Talent').toString();
    final size = MediaQuery.sizeOf(context);
    final w = size.width;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        var isSubmitting = false;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> submit(bool accepted) async {
              if (isSubmitting) return;
              final orderId = _talentOrderId(talent);
              if (orderId == null) {
                AppMessenger.showSnackBar(
                  this.context,
                  const SnackBar(content: Text('Order ID not found')),
                );
                return;
              }

              setSheetState(() => isSubmitting = true);
              final pendingEvent = {
                'status': 'pending',
                'event_name': eventName,
                'rescheduled_date': toDateRaw,
              };
              final isConfirmed =
                  EventDetailState.orderStatusKey(talent) == 'confirmed';
              // Interested (and other non-confirmed) orders go back to
              // Requested so they land in Pending. Confirmed stays Confirmed.
              final newValue = <String, dynamic>{
                'rescheduled_event': {
                  'status': accepted ? 'Accept' : 'Decline',
                  'event_name': eventName,
                  'rescheduled_date': toDateRaw,
                },
              };
              if (!isConfirmed) {
                newValue['status'] = 'Requested';
                newValue['system_label'] = 'Requested';
              }
              if (accepted) {
                newValue['event_date'] = toDateRaw;
              }

              try {
                final response = await OrderServices.respondToReschedule(
                  orderID: orderId,
                  newValue: newValue,
                  oldValue: {
                    'rescheduled_event': pendingEvent,
                  },
                );
                if (!mounted) return;
                final parsed = jsonDecode(response.body);
                final success = parsed is Map && parsed['success'] == 1;
                if (!success) {
                  setSheetState(() => isSubmitting = false);
                  AppMessenger.showSnackBar(
                    this.context,
                    const SnackBar(
                      content: Text(
                        'Failed to update reschedule. Please try again.',
                      ),
                    ),
                  );
                  return;
                }

                if (sheetContext.mounted) Navigator.pop(sheetContext);
                await ref.read(eventsProvider.notifier).fetchEvents();
                _reloadEventDetail();
                if (!mounted) return;
                AppMessenger.showSnackBar(
                  this.context,
                  SnackBar(
                    content: Text(
                      accepted ? 'Reschedule accepted' : 'Reschedule declined',
                    ),
                    backgroundColor: Colors.green,
                  ),
                );
              } catch (_) {
                if (!mounted) return;
                setSheetState(() => isSubmitting = false);
                AppMessenger.showSnackBar(
                  this.context,
                  const SnackBar(
                    content: Text(
                      'Failed to update reschedule. Please try again.',
                    ),
                  ),
                );
              }
            }

            final isTablet = w > 600;
            return Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1C1C1C),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
              ),
              padding: EdgeInsets.fromLTRB(
                isTablet ? 32.0 : 20.w,
                14.h,
                isTablet ? 32.0 : 20.w,
                24.h,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40.w,
                        height: 4.h,
                        decoration: BoxDecoration(
                          color: Colors.grey[600],
                          borderRadius: BorderRadius.circular(2.r),
                        ),
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      'Reschedule request from $talentName',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isTablet ? 20.0 : 17.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      eventName,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: isTablet ? 15.0 : 13.5.sp,
                      ),
                    ),
                    SizedBox(height: 18.h),
                    _rescheduleDateRow('From', fromDate, isTablet),
                    SizedBox(height: 10.h),
                    _rescheduleDateRow('To', toDate, isTablet),
                    SizedBox(height: 24.h),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: isTablet ? 52.0 : 46.h,
                            child: Material(
                              color: const Color(0xFF2A2A2A),
                              borderRadius: BorderRadius.circular(28.r),
                              child: InkWell(
                                onTap: isSubmitting ? null : () => submit(false),
                                borderRadius: BorderRadius.circular(28.r),
                                child: Center(
                                  child: Text(
                                    isSubmitting ? 'Please wait...' : 'Decline',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: isTablet ? 16.0 : 14.sp,
                                      fontWeight: FontWeight.bold,
                                      height: 1.2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: GradientButton(
                            height: isTablet ? 52.0 : 46.h,
                            borderRadius: 28.r,
                            padding: EdgeInsets.zero,
                            onPressed: isSubmitting ? null : () => submit(true),
                            child: Text(
                              'Accept',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isTablet ? 16.0 : 14.sp,
                                fontWeight: FontWeight.bold,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _rescheduleDateRow(String label, String value, bool isTablet) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: isTablet ? 80.0 : 60.w,
          child: Text(
            label,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: isTablet ? 15.0 : 13.5.sp,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: Colors.white,
              fontSize: isTablet ? 15.0 : 13.5.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  void _openReviewTalent(Map<String, dynamic> talent) {
    final detail = ref.read(eventDetailProvider);
    final eventName =
        detail?.eventData?['user_event_name']?.toString() ?? 'Event';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReviewTalentScreen(
          talent: talent,
          eventName: eventName,
        ),
      ),
    );
  }

  void _reloadEventDetail() {
    final userId = HiveStorageService.getUserId();
    if (userId != null) {
      ref
          .read(eventDetailProvider.notifier)
          .loadForEvent(userId, widget.eventId);
    }
  }

  void _openTalentChat(Map<String, dynamic> talent) {
    final orderId = _talentOrderId(talent);
    if (orderId == null) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(content: Text('Order ID not found')),
      );
      return;
    }

    final profileImage = (talent['profile_image'] as String?)?.trim();
    final isCustomer = _isEventCustomer();
    final prId = talent['publicrelation_id'];

    if (!isCustomer) {
      if (prId != null && prId != 0) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => GroupChatOptionsScreen(
              orderData: talent,
              userType: 'talent',
            ),
          ),
        );
        return;
      }
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChatScreen(
            orderId: orderId,
            contactName: talent['customer_name'] ?? 'Customer',
            contactImage: talent['customer_profile_image'] as String?,
            senderType: 'talent',
            orderData: talent,
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          orderId: orderId,
          contactName: talent['talent_name'] ?? talent['name'] ?? 'Talent',
          contactImage: (profileImage != null && profileImage.isNotEmpty)
              ? profileImage
              : null,
          senderType: 'customer',
          orderData: talent,
        ),
      ),
    ).then((_) => _reloadEventDetail());
  }

  void _openPayNow(Map<String, dynamic> talent) {
    final orderId = _talentOrderId(talent);
    if (orderId == null) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(content: Text('Order ID not found')),
      );
      return;
    }

    final profileImage = (talent['profile_image'] as String?)?.trim();
    final contactName =
        (talent['talent_name'] ?? talent['name'] ?? 'Talent').toString();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          orderId: orderId,
          contactName: contactName,
          contactImage: (profileImage != null && profileImage.isNotEmpty)
              ? profileImage
              : null,
          senderType: 'customer',
          orderData: talent,
          openPaymentOnLaunch: true,
        ),
      ),
    ).then((_) => _reloadEventDetail());
  }

  Widget _eventActionAssetIcon(String assetPath) {
    return Image.asset(
      assetPath,
      scale: 4,
      errorBuilder: (context, error, stackTrace) => Icon(
        Icons.broken_image_outlined,
        color: Colors.white54,
        size: 28.r,
      ),
    );
  }

  Widget _buildCardActionButton({
    required Widget icon,
    required String label,
    required VoidCallback onTap,
    required double screenWidth,
    required double screenHeight,
    bool isTablet = false,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: isTablet ? 12.0 : screenHeight * 0.014,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              SizedBox(width: isTablet ? 8.0 : screenWidth * 0.015),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isTablet ? 14.0 : screenWidth * 0.034,
                  fontWeight: FontWeight.w500,
                ),
                textScaler: const TextScaler.linear(1.0),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTalentCard(
    Map<String, dynamic> talent,
    double screenWidth,
    double screenHeight, {
    bool isTablet = false,
  }) {
    final talentName = talent['talent_name'] ?? talent['name'] ?? 'Unknown';
    final statusKey = EventDetailState.orderStatusKey(talent);
    final statusColor = _getStatusColor(statusKey);
    final statusText = _getStatusText(statusKey);
    final profileImage = (talent['profile_image'] as String?)?.trim();
    final isPending = EventDetailState.isPendingTalent(talent);
    final isRejected = EventDetailState.isRejectedTalent(talent);
    final rejectReason = (talent['rejection_reason'] ??
            talent['decline_reason'] ??
            talent['reject_reason'] ??
            '')
        .toString()
        .trim();
    final canPayNow = _canCustomerPayNow(talent) && !_isEventEnded();
    final canReview = _canReviewTalent(talent);
    final isReschedulePending = _isReschedulePending(talent);

    if (isPending) {
      return _buildPendingTalentCard(
        talent,
        talentName,
        profileImage,
        screenWidth,
        screenHeight,
        isTablet: isTablet,
      );
    }

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF22222A),
            Color(0xFF16161C),
          ],
        ),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: const Color(0xFF2C2C36),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () {
              final talentId = talent['talent_id'] ?? talent['product_id'];
              if (talentId == null) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => TalentDetailScreen(
                    talentId: talentId is int
                        ? talentId
                        : int.tryParse(talentId.toString()) ?? 0,
                    hideBookNow: true,
                  ),
                ),
              );
            },
            borderRadius: BorderRadius.vertical(top: Radius.circular(18.r)),
            child: Padding(
              padding: EdgeInsets.all(isTablet ? 16.0 : screenWidth * 0.04),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          statusColor.withOpacity(0.9),
                          statusColor.withOpacity(0.3),
                        ],
                      ),
                    ),
                    child: ProfileImageWidget(
                      imageUrl:
                          (profileImage != null && profileImage.isNotEmpty)
                              ? profileImage
                              : null,
                      size: isTablet ? 60.0 : screenWidth * 0.135,
                      backgroundColor: const Color(0xFF1F1F26),
                      placeholderIcon: Icons.person,
                      placeholderIconColor: Colors.grey[500],
                      borderColor: const Color(0xFF16161B),
                      borderWidth: 2,
                    ),
                  ),
                  SizedBox(width: isTablet ? 14.0 : screenWidth * 0.035),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                talentName,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize:
                                      isTablet ? 17.0 : screenWidth * 0.042,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: statusColor.withOpacity(0.4),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 5.5,
                                    height: 5.5,
                                    decoration: BoxDecoration(
                                      color: statusColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4.5),
                                  Text(
                                    statusText,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontSize: isTablet ? 11.5 : 11.sp,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: isTablet ? 4.0 : screenHeight * 0.004),
                        Text(
                          _getTalentCategoryText(talent),
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: isTablet ? 13.0 : screenWidth * 0.032,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: const TextScaler.linear(1.0),
                        ),
                        if (_showPRTeamAssist(statusKey))
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE5C158).withOpacity(0.10),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color:
                                    const Color(0xFFE5C158).withOpacity(0.25),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.shield_outlined,
                                  color: Color(0xFFE5C158),
                                  size: 13,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'PR team will assist you',
                                  style: TextStyle(
                                    color: const Color(0xFFE5C158),
                                    fontSize: isTablet ? 12.0 : 11.sp,
                                    fontWeight: FontWeight.w600,
                                  ),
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
          if (isRejected && rejectReason.isNotEmpty) ...[
            Container(
              margin: EdgeInsets.all(isTablet ? 14.0 : screenWidth * 0.035),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withOpacity(0.08),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(
                  color: const Color(0xFFEF4444).withOpacity(0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.info_outline,
                        color: Color(0xFFEF4444),
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Reason for rejection',
                        style: TextStyle(
                          color: const Color(0xFFEF4444),
                          fontSize: isTablet ? 13.0 : 12.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    rejectReason,
                    style: TextStyle(
                      color: Colors.grey[300],
                      fontSize: isTablet ? 13.0 : 12.5.sp,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!isRejected) ...[
            const Divider(height: 1, color: Color(0xFF282834)),
            if (canReview || canPayNow)
              Row(
                children: [
                  _buildCardActionButton(
                    icon: _eventActionAssetIcon(_openChatIconAsset),
                    label: 'Open chat',
                    onTap: () => _openTalentChat(talent),
                    screenWidth: screenWidth,
                    screenHeight: screenHeight,
                    isTablet: isTablet,
                  ),
                  Container(
                    width: 1,
                    height: 24,
                    color: const Color(0xFF2C2C36),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: canReview
                          ? () => _openReviewTalent(talent)
                          : () => _openPayNow(talent),
                      borderRadius: BorderRadius.only(
                        bottomRight: Radius.circular(18.r),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: isTablet ? 12.0 : screenHeight * 0.014,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (canReview) ...[
                              Icon(
                                Icons.star_rounded,
                                color: const Color(0xFFE5C158),
                                size: isTablet ? 20.0 : 18.r,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Review',
                                style: TextStyle(
                                  color: const Color(0xFFE5C158),
                                  fontSize:
                                      isTablet ? 14.0 : screenWidth * 0.034,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ] else ...[
                              _eventActionAssetIcon(_payNowIconAsset),
                              const SizedBox(width: 6),
                              Text(
                                'Pay Now',
                                style: TextStyle(
                                  color: const Color(0xFFE5C158),
                                  fontSize:
                                      isTablet ? 14.0 : screenWidth * 0.034,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else if (isReschedulePending)
              Row(
                children: [
                  _buildCardActionButton(
                    icon: _eventActionAssetIcon(_openChatIconAsset),
                    label: 'Open chat',
                    onTap: () => _openTalentChat(talent),
                    screenWidth: screenWidth,
                    screenHeight: screenHeight,
                    isTablet: isTablet,
                  ),
                  Container(
                    width: 1,
                    height: 24,
                    color: const Color(0xFF2C2C36),
                  ),
                  _buildCardActionButton(
                    icon: Icon(
                      Icons.calendar_today_rounded,
                      color: const Color(0xFFE5C158),
                      size: isTablet ? 18.0 : screenWidth * 0.045,
                    ),
                    label: 'Reschedule',
                    onTap: () => _showRescheduleRequestSheet(talent),
                    screenWidth: screenWidth,
                    screenHeight: screenHeight,
                    isTablet: isTablet,
                  ),
                ],
              )
            else
              InkWell(
                onTap: () => _openTalentChat(talent),
                borderRadius:
                    BorderRadius.vertical(bottom: Radius.circular(18.r)),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: isTablet ? 12.0 : screenHeight * 0.015,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _eventActionAssetIcon(_openChatIconAsset),
                      SizedBox(width: isTablet ? 10.0 : screenWidth * 0.02),
                      Text(
                        'Start chat for booking',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isTablet ? 14.0 : screenWidth * 0.035,
                          fontWeight: FontWeight.w600,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildPendingTalentCard(
    Map<String, dynamic> talent,
    String talentName,
    String? profileImage,
    double screenWidth,
    double screenHeight, {
    bool isTablet = false,
  }) {
    final notes = talent['notes']?.toString().trim() ?? '';
    final noteSent = notes.isNotEmpty;
    final orderId = _talentOrderId(talent);

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF22222A),
            Color(0xFF16161C),
          ],
        ),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: const Color(0xFF2C2C36),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            final talentId = talent['talent_id'] ?? talent['product_id'];
            if (talentId == null) return;
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => TalentDetailScreen(
                  talentId: talentId is int
                      ? talentId
                      : int.tryParse(talentId.toString()) ?? 0,
                  hideBookNow: true,
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(18.r),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isTablet ? 16.0 : screenWidth * 0.04,
              vertical: isTablet ? 14.0 : screenHeight * 0.016,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF60A5FA).withOpacity(0.9),
                        const Color(0xFF60A5FA).withOpacity(0.3),
                      ],
                    ),
                  ),
                  child: ProfileImageWidget(
                    imageUrl: (profileImage != null && profileImage.isNotEmpty)
                        ? profileImage
                        : null,
                    size: isTablet ? 60.0 : screenWidth * 0.135,
                    backgroundColor: const Color(0xFF1F1F26),
                    placeholderIcon: Icons.person,
                    placeholderIconColor: Colors.grey[500],
                    borderColor: const Color(0xFF16161B),
                    borderWidth: 2,
                  ),
                ),
                SizedBox(width: isTablet ? 14.0 : screenWidth * 0.035),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        talentName,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isTablet ? 17.0 : screenWidth * 0.042,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      SizedBox(height: isTablet ? 4.0 : screenHeight * 0.003),
                      Text(
                        _getTalentCategoryText(talent),
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: isTablet ? 13.0 : screenWidth * 0.032,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      SizedBox(height: isTablet ? 6.0 : screenHeight * 0.005),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF60A5FA).withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFF60A5FA).withOpacity(0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              color: Color(0xFF60A5FA),
                              size: 11,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Request pending',
                              style: TextStyle(
                                color: const Color(0xFF60A5FA),
                                fontSize: isTablet ? 11.5 : 11.sp,
                                fontWeight: FontWeight.w700,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: isTablet ? 12.0 : screenWidth * 0.025),
                if (noteSent)
                  GestureDetector(
                    onTap: orderId == null
                        ? null
                        : () {
                            _showSendNoteSheet(
                              screenWidth,
                              screenHeight,
                              orderId,
                              notes,
                            );
                          },
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF24242E),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF383848)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.notes_rounded,
                            color: Colors.white70,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'View Notes',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: isTablet ? 13.0 : 11.5.sp,
                              fontWeight: FontWeight.w600,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  GestureDetector(
                    onTap: orderId == null
                        ? null
                        : () {
                            _showSendNoteSheet(
                              screenWidth,
                              screenHeight,
                              orderId,
                              '',
                            );
                          },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFE5C158), Color(0xFFC7A03C)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFE5C158).withOpacity(0.25),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.edit_note_rounded,
                            color: Colors.black,
                            size: 15,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Send Note',
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: isTablet ? 12.0 : 11.sp,
                              fontWeight: FontWeight.w800,
                            ),
                            textAlign: TextAlign.center,
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _getEventAddress() {
    final detailState = ref.read(eventDetailProvider);
    final eventData = detailState?.eventData;
    if (eventData == null) return 'Location not specified';
    final forms = eventData['forms'];
    if (forms != null && forms is List && forms.isNotEmpty) {
      final firstForm = forms[0];
      if (firstForm is Map && firstForm.containsKey('address')) {
        return firstForm['address'] as String? ?? 'Location not specified';
      }
    }
    return 'Location not specified';
  }

  String _getTalentCategoryText(Map<String, dynamic> talent) {
    final categories = talent['categories'] ?? talent['categorynames'];
    if (categories is List && categories.isNotEmpty) {
      final parts = categories
          .map((e) {
            if (e is Map) {
              return (e['categories'] ?? e['name'] ?? '').toString().trim();
            }
            return e.toString().trim();
          })
          .where((s) => s.isNotEmpty)
          .toList();
      if (parts.isNotEmpty) return parts.join(' | ');
    }

    final detailState = ref.read(eventDetailProvider);
    final eventData = detailState?.eventData;
    final forms = eventData?['forms'];
    if (forms is List && forms.isNotEmpty && forms.first is Map) {
      final raw = (forms.first as Map)['talent_category'];
      if (raw is String && raw.trim().isNotEmpty) return raw.trim();
      if (raw is List) {
        final parts = raw
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList();
        if (parts.isNotEmpty) return parts.join(' | ');
      }
    }
    return 'Actor | Host';
  }

  Color _getStatusColor(String statusKey) {
    if (statusKey == 'confirmed' ||
        statusKey == 'approved' ||
        statusKey == 'interested') {
      return const Color(0xFF22C55E);
    }
    if (statusKey == 'not interested' ||
        statusKey == 'declined' ||
        statusKey == 'rejected') {
      return const Color(0xFFEF4444);
    }
    if (statusKey == 'requested' || statusKey == 'request pending') {
      return const Color(0xFF60A5FA);
    }
    if (statusKey == 'payment requested') {
      return const Color(0xFF22C55E);
    }
    return Colors.grey[400]!;
  }

  String _getStatusText(String statusKey) {
    if (statusKey == 'interested' ||
        statusKey == 'approved' ||
        statusKey == 'payment requested' ||
        statusKey == 'confirmed') {
      return 'Interested';
    }
    if (statusKey == 'requested' || statusKey == 'request pending') {
      return 'Request pending';
    }
    if (statusKey == 'not interested' ||
        statusKey == 'declined' ||
        statusKey == 'rejected') {
      return 'Rejected';
    }
    if (statusKey.isEmpty) return 'Pending';
    return statusKey[0].toUpperCase() + statusKey.substring(1);
  }

  bool _showPRTeamAssist(String statusKey) {
    return statusKey == 'approved' ||
        statusKey == 'interested' ||
        statusKey == 'payment requested';
    // ||
    // lowerStatus == 'request pending' ||
    // lowerStatus == 'requested';
  }

  void _showSendNoteSheet(double screenWidth, double screenHeight, int talentId,
      String talentNote) {
    final isTablet = screenWidth > 600;
    TextEditingController noteController = TextEditingController();
    if (talentNote.isNotEmpty) {
      noteController.text = talentNote;
    }
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.7),
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(
            horizontal: isTablet ? 24.0 : screenWidth * 0.05,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isTablet ? 540.0 : double.infinity,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5DC), // Light beige background
                  borderRadius: BorderRadius.circular(
                      isTablet ? 24.0 : screenWidth * 0.06),
                ),
                padding: EdgeInsets.all(isTablet ? 24.0 : screenWidth * 0.05),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        children: [
                          Center(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => Navigator.pop(context),
                              child: Container(
                                padding: EdgeInsets.all(
                                    isTablet ? 10.0 : screenWidth * 0.02),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1B1B1D),
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: Icon(
                                  Icons.chevron_left,
                                  color: const Color(0xFFE8E8E8),
                                  size: isTablet ? 24.0 : 27.r,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'Send note',
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: isTablet ? 22.0 : screenWidth * 0.055,
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                              textScaler: const TextScaler.linear(1.0),
                            ),
                          ),
                          SizedBox(
                              width: isTablet
                                  ? 36.0
                                  : screenWidth *
                                      0.06), // Balance for centering
                        ],
                      ),

                      SizedBox(height: isTablet ? 16.0 : screenHeight * 0.03),

                      // Instructions
                      Text(
                        'You can send this note only once. After sending, you won\'t be able to edit or resend it.',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: isTablet ? 15.0 : screenWidth * 0.038,
                          height: 1.4,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),

                      SizedBox(height: isTablet ? 8.0 : screenHeight * 0.01),

                      Text(
                        'Please make sure your message is correct before submitting.',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: isTablet ? 15.0 : screenWidth * 0.038,
                          height: 1.4,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),

                      SizedBox(height: isTablet ? 16.0 : screenHeight * 0.03),

                      // Text Input Field
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: screenHeight *
                              0.3, // Maximum height before scrolling
                          minHeight: screenHeight *
                              0.12, // Minimum height (about 6 lines)
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Colors.grey[300]!,
                              width: 1,
                            ),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: TextField(
                            readOnly: talentNote.isNotEmpty,
                            controller: noteController,
                            minLines: 6,
                            maxLines: null, // Allows unlimited lines
                            expands: false,
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.newline,
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: isTablet ? 15.0 : screenWidth * 0.04,
                            ),
                            decoration: InputDecoration(
                              hintText: '',
                              hintStyle: TextStyle(
                                color: Colors.grey[400],
                                fontSize: isTablet ? 15.0 : screenWidth * 0.04,
                              ),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.all(
                                  isTablet ? 16.0 : screenWidth * 0.04),
                            ),
                            scrollController: ScrollController(),
                            scrollPadding: EdgeInsets.all(
                                isTablet ? 16.0 : screenWidth * 0.04),
                          ),
                        ),
                      ),

                      SizedBox(height: isTablet ? 20.0 : screenHeight * 0.03),

                      // Send Note Button
                      if (talentNote.isEmpty)
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: GradientButton(
                            onPressed: () async {
                              final res = await OrderServices.updateOrder(
                                  talentId, noteController.text);
                              final parsed = jsonDecode(res.body);
                              if (parsed['success'] == 1) {
                                // Show success feedback
                                AppMessenger.showSnackBar(
                                  context,
                                  SnackBar(
                                    content: Text('Notes Sent Successfully!'),
                                    backgroundColor: Colors.green,
                                  ),
                                );

                                // ✅ Refresh local Riverpod detail state so UI updates
                                final currentDetail =
                                    ref.read(eventDetailProvider);
                                if (currentDetail != null &&
                                    currentDetail.eventData != null) {
                                  final updatedTalents =
                                      currentDetail.allTalents.map((t) {
                                    if (t['id'] == talentId) {
                                      final updated =
                                          Map<String, dynamic>.from(t as Map);
                                      updated['notes'] = noteController.text;
                                      return updated;
                                    }
                                    return t;
                                  }).toList();

                                  ref
                                      .read(eventDetailProvider.notifier)
                                      .refreshFrom(currentDetail.eventData!,
                                          updatedTalents);
                                }

                                Navigator.pop(context);
                              } else {
                                AppMessenger.showSnackBar(
                                  context,
                                  SnackBar(
                                    content: Text(
                                        'Something went wrong. Try again.'),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            },
                            borderRadius: 22,
                            child: const Text(
                              'Send Note',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                              textScaler: TextScaler.linear(1.0),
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
      },
    );
  }

  Widget _buildHeaderShimmer(double w, double h) {
    return Padding(
      padding: EdgeInsets.all(w * 0.04),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: w * 0.12,
                height: w * 0.12,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.06),
                  shape: BoxShape.circle,
                ),
              ),
              const Spacer(),
              Container(
                width: w * 0.1,
                height: w * 0.1,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(10.r),
                ),
              )
            ],
          ),
          SizedBox(height: h * 0.02),
          Container(
            width: w * 0.5,
            height: h * 0.025,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(6.r),
            ),
          ),
          SizedBox(height: h * 0.015),
          Container(
            width: w * 0.35,
            height: h * 0.02,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(6.r),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanCardShimmer(double w, double h) {
    return Center(
      child: Shimmer(
        gradient: LinearGradient(colors: []),
        child: Container(
          width: w * 0.75,
          height: h * 0.22,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.06),
            borderRadius: BorderRadius.circular(20.r),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarStackShimmer(double w) {
    return SizedBox(
      width: w * 0.3,
      height: w * 0.12,
      child: Stack(
        children: [
          for (int i = 0; i < 5; i++)
            Positioned(
              left: i * w * 0.055,
              child: Container(
                width: w * 0.12,
                height: w * 0.12,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.06),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          Positioned(
            left: 5.w * w * 0.055,
            child: Container(
              width: w * 0.12,
              height: w * 0.12,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                shape: BoxShape.circle,
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildSubscriptionDetailShimmer(double w, double h) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: w * 0.06),
      padding: EdgeInsets.all(w * 0.04),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.white24, width: 0.8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: w * 0.08,
            height: w * 0.08,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: w * 0.03),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: w * 0.4,
                  height: h * 0.02,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                ),
                SizedBox(height: h * 0.02),
                Container(
                  width: w * 0.3,
                  height: h * 0.015,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                ),
                SizedBox(height: h * 0.005),
                Container(
                  width: w * 0.45,
                  height: h * 0.02,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                ),
                SizedBox(height: h * 0.02),
                Container(
                  width: w * 0.3,
                  height: h * 0.015,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                ),
                SizedBox(height: h * 0.005),
                Container(
                  width: w * 0.45,
                  height: h * 0.02,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}
