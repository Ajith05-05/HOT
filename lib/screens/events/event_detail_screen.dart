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
    final horizontalPad = screenWidth * 0.04;

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Padding(
                padding: EdgeInsets.all(horizontalPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Center(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              padding: EdgeInsets.all(screenWidth * 0.03),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1B1B1D),
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: Icon(
                                Icons.chevron_left,
                                color: Color(0xFFE8E8E8),
                                size: 27.r,
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        // Container(
                        //   padding: EdgeInsets.all(screenWidth * 0.025),
                        //   decoration: BoxDecoration(
                        //     color: const Color(0xFF2A2A2A),
                        //     borderRadius: BorderRadius.circular(10),
                        //   ),
                        //   child: Icon(
                        //     Icons.more_vert,
                        //     color: Colors.white,
                        //     size: screenWidth * 0.06,
                        //   ),
                        // ),
                      ],
                    ),
                    SizedBox(height: screenHeight * 0.02),
                    Text(
                      eventName,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.06,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    Text(
                      '$eventDate | $eventLocation',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: screenWidth * 0.035,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                child: const Divider(
                  color: Color(0xFF484848),
                  thickness: 1,
                ),
              ),
              SizedBox(height: screenHeight * 0.01),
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
                        (index) => Padding(
                          padding: EdgeInsets.only(
                            right: index < tabs.length - 1.w
                                ? screenWidth * 0.03
                                : 0,
                          ),
                          child: _buildCustomTab(
                            tabs[index],
                            index,
                            screenWidth,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              SizedBox(height: screenHeight * 0.02),

              // Talent List
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildTalentList(detailState.interestedTalents, screenWidth,
                        screenHeight),
                    _buildTalentList(
                        detailState.pendingTalents, screenWidth, screenHeight),
                    _buildTalentList(
                        detailState.rejectedTalents, screenWidth, screenHeight),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCustomTab(String label, int index, double screenWidth) {
    return AnimatedBuilder(
      animation: _tabController.animation!,
      builder: (context, _) {
        final progress = (1.0 - (_tabController.animation!.value - index).abs())
            .clamp(0.0, 1.0);
        return SelectableChip(
          label: label,
          isSelected: progress > 0.5,
          selectionProgress: progress,
          padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 9.h),
          onTap: () => _tabController.animateTo(index),
        );
      },
    );
  }

  Widget _buildTalentList(List<Map<String, dynamic>> talents,
      double screenWidth, double screenHeight) {
    if (talents.isEmpty) {
      return Center(
        child: Text(
          'No talents found',
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: screenWidth * 0.04,
          ),
          textScaler: const TextScaler.linear(1.0),
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
      itemCount: talents.length,
      itemBuilder: (context, index) {
        return Padding(
          padding: EdgeInsets.only(bottom: screenHeight * 0.015),
          child: _buildTalentCard(talents[index], screenWidth, screenHeight),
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
    final h = size.height;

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

            return Container(
              decoration: BoxDecoration(
                color: Color(0xFF1C1C1C),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
              ),
              padding: EdgeInsets.fromLTRB(w * 0.05, 12.h, w * 0.05, h * 0.02),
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
                    SizedBox(height: h * 0.02),
                    Text(
                      'Reschedule request from $talentName',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: w * 0.05.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: h * 0.008),
                    Text(
                      eventName,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: w * 0.035.sp,
                      ),
                    ),
                    SizedBox(height: h * 0.025),
                    _rescheduleDateRow(w, 'From', fromDate),
                    SizedBox(height: h * 0.012),
                    _rescheduleDateRow(w, 'To', toDate),
                    SizedBox(height: h * 0.03),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: isSubmitting ? null : () => submit(false),
                            child: Container(
                              padding:
                                  EdgeInsets.symmetric(vertical: h * 0.018),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2A2A2A),
                                borderRadius: BorderRadius.circular(28.r),
                              ),
                              child: Center(
                                child: Text(
                                  isSubmitting ? 'Please wait...' : 'Decline',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: w * 0.04.sp,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: w * 0.03),
                        Expanded(
                          child: GradientButton(
                            onPressed: isSubmitting ? null : () => submit(true),
                            borderRadius: 28,
                            padding: EdgeInsets.symmetric(vertical: h * 0.018),
                            child: Text(
                              'Accept',
                              style: TextStyle(
                                fontSize: w * 0.04.sp,
                                fontWeight: FontWeight.bold,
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

  Widget _rescheduleDateRow(double w, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: w * 0.16,
          child: Text(
            label,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: w * 0.038.sp,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: Colors.white,
              fontSize: w * 0.038.sp,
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
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: screenHeight * 0.014),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              SizedBox(width: screenWidth * 0.015),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: screenWidth * 0.034,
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
    double screenHeight,
  ) {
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
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1C),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFF333333)),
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
            borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
            child: Padding(
              padding: EdgeInsets.all(screenWidth * 0.04),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProfileImageWidget(
                    imageUrl: (profileImage != null && profileImage.isNotEmpty)
                        ? profileImage
                        : null,
                    size: screenWidth * 0.14,
                    backgroundColor: Colors.grey[800],
                    placeholderIcon: Icons.person,
                    placeholderIconColor: Colors.grey[600],
                    borderColor: Colors.white,
                    borderWidth: 1,
                  ),
                  SizedBox(width: screenWidth * 0.03),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          talentName,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.042,
                            fontWeight: FontWeight.w700,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                        SizedBox(height: screenHeight * 0.004),
                        Text(
                          _getTalentCategoryText(talent),
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: screenWidth * 0.033,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                        SizedBox(height: screenHeight * 0.004),
                        Text(
                          statusText,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: screenWidth * 0.033,
                            fontWeight: FontWeight.w600,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                        if (_showPRTeamAssist(statusKey))
                          Padding(
                            padding: EdgeInsets.only(top: screenHeight * 0.004),
                            child: Text(
                              'PR team will assist you',
                              style: TextStyle(
                                color: const Color(0xFFD6D383),
                                fontSize: screenWidth * 0.03,
                              ),
                              textScaler: const TextScaler.linear(1.0),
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
            Divider(height: 1, color: Colors.grey[800]),
            Padding(
              padding: EdgeInsets.all(screenWidth * 0.04),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reason:',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: screenWidth * 0.038,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: screenHeight * 0.006),
                  Text(
                    rejectReason,
                    style: TextStyle(
                      color: Colors.grey[400],
                      fontSize: screenWidth * 0.034,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!isRejected) ...[
            Divider(height: 1, color: Colors.grey[800]),
            if (canReview || canPayNow)
              Row(
                children: [
                  _buildCardActionButton(
                    icon: _eventActionAssetIcon(_openChatIconAsset),
                    label: 'Open chat',
                    onTap: () => _openTalentChat(talent),
                    screenWidth: screenWidth,
                    screenHeight: screenHeight,
                  ),
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: Colors.grey[800],
                  ),
                  _buildCardActionButton(
                    icon: canReview
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.star,
                                color: AppColors.notice,
                                size: screenWidth * 0.065,
                              ),
                            ],
                          )
                        : _eventActionAssetIcon(_payNowIconAsset),
                    label: canReview ? 'Review' : 'Pay Now',
                    onTap: canReview
                        ? () => _openReviewTalent(talent)
                        : () => _openPayNow(talent),
                    screenWidth: screenWidth,
                    screenHeight: screenHeight,
                  ),
                ],
              )
            else if (isReschedulePending)
              IntrinsicHeight(
                child: Row(
                  children: [
                    _buildCardActionButton(
                      icon: _eventActionAssetIcon(_openChatIconAsset),
                      label: 'Open chat',
                      onTap: () => _openTalentChat(talent),
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                    ),
                    VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: Colors.grey[800],
                    ),
                    _buildCardActionButton(
                      icon: Icon(
                        Icons.calendar_today,
                        color: Colors.white,
                        size: screenWidth * 0.05,
                      ),
                      label: 'Reschedule',
                      onTap: () => _showRescheduleRequestSheet(talent),
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                    ),
                  ],
                ),
              )
            else
              InkWell(
                onTap: () => _openTalentChat(talent),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: screenHeight * 0.016),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _eventActionAssetIcon(_openChatIconAsset),
                      SizedBox(width: screenWidth * 0.025),
                      Text(
                        'Start chat for booking',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.035,
                          fontWeight: FontWeight.w500,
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
    double screenHeight,
  ) {
    final notes = talent['notes']?.toString().trim() ?? '';
    final noteSent = notes.isNotEmpty;
    final orderId = _talentOrderId(talent);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1C),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFF333333)),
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
          borderRadius: BorderRadius.circular(16.r),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: screenWidth * 0.04,
              vertical: screenHeight * 0.018,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ProfileImageWidget(
                  imageUrl: (profileImage != null && profileImage.isNotEmpty)
                      ? profileImage
                      : null,
                  size: screenWidth * 0.14,
                  backgroundColor: Colors.grey[800],
                  placeholderIcon: Icons.person,
                  placeholderIconColor: Colors.grey[600],
                  borderColor: Colors.white,
                  borderWidth: 1,
                ),
                SizedBox(width: screenWidth * 0.03),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        talentName,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.042,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      SizedBox(height: screenHeight * 0.003),
                      Text(
                        _getTalentCategoryText(talent),
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: screenWidth * 0.033,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      SizedBox(height: screenHeight * 0.003),
                      Text(
                        'Request pending',
                        style: TextStyle(
                          color: const Color(0xFF60A5FA),
                          fontSize: screenWidth * 0.033,
                          fontWeight: FontWeight.w600,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: screenWidth * 0.025),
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
                    child: Text(
                      'View Notes',
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: screenWidth * 0.032,
                        fontWeight: FontWeight.w500,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  )
                else
                  Material(
                    color: const Color(0xFF2A2A2A),
                    borderRadius: BorderRadius.circular(10.r),
                    child: InkWell(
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
                      borderRadius: BorderRadius.circular(10.r),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.028,
                          vertical: screenHeight * 0.012,
                        ),
                        child: Text(
                          'Send Note for Approval',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.028,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                          textScaler: const TextScaler.linear(1.0),
                        ),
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
          insetPadding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF5F5DC), // Light beige background
              borderRadius: BorderRadius.circular(screenWidth * 0.06),
            ),
            padding: EdgeInsets.all(screenWidth * 0.05),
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
                            padding: EdgeInsets.all(screenWidth * 0.02),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B1B1D),
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            child: Icon(
                              Icons.chevron_left,
                              color: Color(0xFFE8E8E8),
                              size: 27.r,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Send note',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: screenWidth * 0.055,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ),
                      SizedBox(
                          width: screenWidth * 0.06), // Balance for centering
                    ],
                  ),

                  SizedBox(height: screenHeight * 0.03),

                  // Instructions
                  Text(
                    'You can send this note only once. After sending, you won\'t be able to edit or resend it.',
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: screenWidth * 0.038,
                      height: 1.4,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),

                  SizedBox(height: screenHeight * 0.01),

                  Text(
                    'Please make sure your message is correct before submitting.',
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: screenWidth * 0.038,
                      height: 1.4,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),

                  SizedBox(height: screenHeight * 0.03),

                  // Text Input Field
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight:
                          screenHeight * 0.3, // Maximum height before scrolling
                      minHeight:
                          screenHeight * 0.12, // Minimum height (about 6 lines)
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
                          fontSize: screenWidth * 0.04,
                        ),
                        decoration: InputDecoration(
                          hintText: '',
                          hintStyle: TextStyle(
                            color: Colors.grey[400],
                            fontSize: screenWidth * 0.04,
                          ),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(screenWidth * 0.04),
                        ),
                        scrollController: ScrollController(),
                        scrollPadding: EdgeInsets.all(screenWidth * 0.04),
                      ),
                    ),
                  ),

                  SizedBox(height: screenHeight * 0.03),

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
                            final currentDetail = ref.read(eventDetailProvider);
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
                                  .refreshFrom(
                                      currentDetail.eventData!, updatedTalents);
                            }

                            Navigator.pop(context);
                          } else {
                            AppMessenger.showSnackBar(
                              context,
                              SnackBar(
                                content:
                                    Text('Something went wrong. Try again.'),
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
