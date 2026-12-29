import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/chat/chat_screen.dart';
import 'package:house_of_talent/services/chat_services.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class GroupChatOptionsScreen extends StatefulWidget {
  final Map<String, dynamic> orderData;
  final String userType; // 'talent', 'customer', 'pr'

  const GroupChatOptionsScreen({
    super.key,
    required this.orderData,
    required this.userType,
  });

  @override
  State<GroupChatOptionsScreen> createState() => _GroupChatOptionsScreenState();
}

class _GroupChatOptionsScreenState extends State<GroupChatOptionsScreen> {
  late bool _allowPrToChat;
  bool _hasExistingAllowPrChat = false;
  bool _isUpdatingAllowPrChat = false;

  @override
  void initState() {
    super.initState();
    final raw = widget.orderData['allow_pr_chat'];
    if (raw != null) {
      _hasExistingAllowPrChat = true;
      _allowPrToChat = raw == true;
    } else {
      _allowPrToChat = false;
    }
  }

  Future<void> _toggleAllowPrChat(bool value) async {
    final orderId = widget.orderData['id'];
    if (orderId == null || orderId == 0) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Unable to update chat permission'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final previousValue = _allowPrToChat;
    final bool? previousForApi = _hasExistingAllowPrChat ? previousValue : null;

    setState(() {
      _allowPrToChat = value;
      _isUpdatingAllowPrChat = true;
    });

    try {
      final response = await OrderServices.updatePROrderforChat(
        orderId is int ? orderId : int.parse(orderId.toString()),
        value,
        previousAllowPrChat: previousForApi,
      );

      if (!mounted) return;

      final ok = response.statusCode == 200 || response.statusCode == 201;
      if (!ok) {
        setState(() {
          _allowPrToChat = previousValue;
          _isUpdatingAllowPrChat = false;
        });
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Failed to update chat permission'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final parsed = jsonDecode(response.body);
      if (parsed is Map && parsed['success'] == 0) {
        setState(() {
          _allowPrToChat = previousValue;
          _isUpdatingAllowPrChat = false;
        });
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Failed to update chat permission'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      widget.orderData['allow_pr_chat'] = value;
      _hasExistingAllowPrChat = true;
      setState(() => _isUpdatingAllowPrChat = false);

      // Post system label message to Customer chat thread & push live updates
      final int parsedOrderId =
          orderId is int ? orderId : int.parse(orderId.toString());
      await _notifyPrChatPermissionChange(
        orderId: parsedOrderId,
        isEnabled: value,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _allowPrToChat = previousValue;
        _isUpdatingAllowPrChat = false;
      });
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Failed to update chat permission'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  int? _resolveAssignedPrId() {
    final prDetailsVal = widget.orderData['pr_details'];
    final List<Map<String, dynamic>> prDetails = prDetailsVal is List
        ? prDetailsVal.whereType<Map>().map(Map<String, dynamic>.from).toList()
        : prDetailsVal is Map
            ? [Map<String, dynamic>.from(prDetailsVal)]
            : const [];

    int? pendingPrId;
    for (final entry in prDetails) {
      final id = int.tryParse(entry['id']?.toString() ?? '');
      if (id == null || id <= 0) continue;
      final status = (entry['status'] ?? '').toString().toLowerCase().trim();
      if (status == 'accept' || status == 'accepted') return id;
      if (status == 'requested' || status == 'pending') pendingPrId ??= id;
    }
    if (pendingPrId != null) return pendingPrId;

    final legacyId = int.tryParse(
      (widget.orderData['publicrelation_id'] ?? widget.orderData['pr_id'])
              ?.toString() ??
          '',
    );
    return (legacyId != null && legacyId > 0) ? legacyId : null;
  }

  String _resolveAssignedPrName() {
    final orderData = widget.orderData;
    final prDetailsVal = orderData['pr_details'];
    final List<Map<String, dynamic>> prDetails = prDetailsVal is List
        ? prDetailsVal.whereType<Map>().map(Map<String, dynamic>.from).toList()
        : prDetailsVal is Map
            ? [Map<String, dynamic>.from(prDetailsVal)]
            : const [];

    String fallbackName = '';
    for (final entry in prDetails) {
      final candidate = (entry['name'] ??
              entry['pr_name'] ??
              entry['publicrelation_name'] ??
              entry['username'] ??
              '')
          .toString()
          .trim();
      if (candidate.isEmpty) continue;
      final status = (entry['status'] ?? '').toString().toLowerCase().trim();
      if (status == 'accept' || status == 'accepted') return candidate;
      if (fallbackName.isEmpty) fallbackName = candidate;
    }
    if (fallbackName.isNotEmpty) return fallbackName;

    return (orderData['pr_name'] ??
            orderData['publicrelation_name'] ??
            orderData['pr_user_name'] ??
            '')
        .toString()
        .trim();
  }

  Future<void> _notifyPrChatPermissionChange({
    required int orderId,
    required bool isEnabled,
  }) async {
    try {
      final orderData = widget.orderData;
      final rawProductId = orderData['product_id'];
      final productIdFromOrder = rawProductId is Map
          ? int.tryParse(rawProductId['id']?.toString() ?? '')
          : int.tryParse(rawProductId?.toString() ?? '');
      final talentId = HiveStorageService.getProductId() ??
          productIdFromOrder ??
          int.tryParse((orderData['talent_id'])?.toString() ?? '');
      final talentName = ((orderData['talent_name'] ??
                  HiveStorageService.getName() ??
                  'Talent')
              .toString())
          .trim();
      final talentImage = (orderData['talent_profile_image'] ??
              HiveStorageService.getProfileImage() ??
              '')
          .toString()
          .trim();
      final rawPrName = _resolveAssignedPrName();
      final hasRealPrName = rawPrName.isNotEmpty &&
          rawPrName.toLowerCase() != 'talent manager' &&
          rawPrName.toLowerCase() != 'pr';
      final prLabel = hasRealPrName ? '$rawPrName (PR)' : 'PR';
      final displayLabel = isEnabled
          ? '$talentName assigned $prLabel to this chat'
          : '$talentName removed $prLabel from this chat';
      final storedMessage = isEnabled
          ? '[SYSTEM_PR_ADDED] $displayLabel'
          : '[SYSTEM_PR_REMOVED] $displayLabel';
      final eventName =
          (orderData['user_event_name'] ?? orderData['name'] ?? 'Event')
              .toString();
      final eventId = int.tryParse(orderData['event_id']?.toString() ?? '');
      final customerId = int.tryParse(
        (orderData['customer_id'] ?? orderData['user_id'])?.toString() ?? '',
      );
      final prId = _resolveAssignedPrId();

      // 1) Save system label message in customer_talent chat history
      if (talentId != null && talentId > 0) {
        await ChatServices().sendTalentChatMessage(
          orderId: orderId,
          message: storedMessage,
          talentId: talentId,
          talentName: talentName.isNotEmpty ? talentName : 'Talent',
          chatType: 'customer_talent',
          isPrivateChat: false,
          senderImage: talentImage,
        );
      }

      // 2) Push live notification to Customer so ChatScreen updates immediately
      if (customerId != null && customerId > 0) {
        await TalentChatNotificationService.sendNotificationToCustomer(
          customerId: customerId,
          message: displayLabel,
          timestamp: DateTime.now().toIso8601String(),
          orderId: orderId,
          eventName: eventName,
          senderName: talentName.isNotEmpty ? talentName : 'Talent',
          senderImage: talentImage,
        );
      }

      // 3) Push live notification to PR so PRWorkDetailScreen shows/hides Customer chat immediately
      if (prId != null && prId > 0) {
        await EventNotificationService.sendPRChatPermissionNotificationToPR(
          prId: prId,
          orderId: orderId,
          eventId: eventId,
          eventName: eventName,
          isEnabled: isEnabled,
          senderName: talentName.isNotEmpty ? talentName : 'Talent',
          senderImage: talentImage,
        );
      }
    } catch (e) {
      debugPrint('Error broadcasting PR chat permission update: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    AppSize.init(context);
    final size = MediaQuery.sizeOf(context);
    final screenWidth = size.width;
    final isTablet = screenWidth > 600;

    // Extract data
    final orderData = widget.orderData;
    final userType = widget.userType;
    final customerName = (orderData['customer_name'] ?? 'Customer').toString();
    final customerImage = orderData['customer_profile_image'] as String?;
    final talentName = (orderData['talent_name'] ?? 'Talent').toString();
    final talentImage = orderData['talent_profile_image'] as String?;
    final prImage = orderData['pr_profile_image'] as String?;
    final eventName = (orderData['user_event_name'] ?? 'Event').toString();
    final prName = (orderData['pr_name'] ??
            orderData['publicrelation_name'] ??
            orderData['pr_user_name'] ??
            'Talent Manager')
        .toString();
    final eventDate = (orderData['event_date'] ?? '').toString();
    final orderId = (orderData['id'] ?? 0) is int
        ? orderData['id'] as int
        : int.tryParse(orderData['id']?.toString() ?? '0') ?? 0;
    final prDetails = orderData['pr_details'];
    final prId = orderData['publicrelation_id'] ??
        (prDetails is List && prDetails.isNotEmpty
            ? prDetails.last['id']
            : prDetails is Map
                ? prDetails['id']
                : null);
    final customerId = orderData['customer_id'] ?? orderData['user_id'];

    final forms = orderData['forms'];
    final formMap = (forms is List && forms.isNotEmpty && forms.first is Map)
        ? Map<String, dynamic>.from(forms.first as Map)
        : (forms is Map ? Map<String, dynamic>.from(forms) : null);
    final bool isTwoWayPrOrder = (customerId != null &&
            prId != null &&
            customerId.toString() == prId.toString()) ||
        formMap?['created_by_pr'] == true ||
        formMap?['is_two_way_communication'] == true;

    // Format date
    String formattedDate = eventDate;
    try {
      final date = DateTime.parse(eventDate);
      const months = [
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
      formattedDate = '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (_) {
      // Keep original if parsing fails
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.screenScaffoldGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              // Header with back button
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isTablet ? 24.0 : 16.w,
                  4.h,
                  isTablet ? 24.0 : 16.w,
                  6.h,
                ),
                child: Row(
                  children: [
                    AppBarCircularBackLeading(
                      onTap: () => Navigator.pop(context),
                      leftInset: 0,
                    ),
                    SizedBox(width: 14.w),
                    Expanded(
                      child: Text(
                        'Chats',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isTablet ? 22.0 : 20.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (orderId > 0)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.w,
                          vertical: 4.h,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Text(
                          '#$orderId',
                          style: TextStyle(
                            color: Colors.grey[300],
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Content
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isTablet ? 600.0 : double.infinity,
                    ),
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        isTablet ? 24.0 : 16.w,
                        4.h,
                        isTablet ? 24.0 : 16.w,
                        20.h,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. Event Card (Previous UI Layout Elevated)
                          Container(
                            padding: EdgeInsets.all(isTablet ? 18.0 : 14.w),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF242432), Color(0xFF181822)],
                              ),
                              borderRadius: BorderRadius.circular(18.r),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.08),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  blurRadius: 14,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                // Left avatar with rainbow ring
                                Container(
                                  padding: const EdgeInsets.all(2.2),
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: AppColors.rainbowGradient,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(1.5),
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xFF181822),
                                    ),
                                    child: ProfileImageWidget(
                                      imageUrl: userType == 'talent'
                                          ? customerImage
                                          : talentImage,
                                      size: isTablet ? 56.0 : 50.r,
                                    ),
                                  ),
                                ),
                                SizedBox(width: 14.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        userType == 'talent'
                                            ? customerName
                                            : talentName,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: isTablet ? 15.5 : 14.5.sp,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      SizedBox(height: 3.h),
                                      Text(
                                        eventName,
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.85),
                                          fontSize: isTablet ? 14.0 : 13.sp,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      SizedBox(height: 5.h),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.calendar_today_rounded,
                                            size: 11.r,
                                            color: AppColors.rainbowAccent,
                                          ),
                                          SizedBox(width: 5.w),
                                          ShaderMask(
                                            shaderCallback: (bounds) =>
                                                AppColors.rainbowGradient
                                                    .createShader(bounds),
                                            child: Text(
                                              formattedDate,
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize:
                                                    isTablet ? 12.5 : 11.5.sp,
                                                fontWeight: FontWeight.w600,
                                              ),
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

                          SizedBox(height: 18.h),

                          // 2. Chat Options Section (Previous UI Layout Elevated)
                          Container(
                            padding: EdgeInsets.all(isTablet ? 20.0 : 16.w),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF242432), Color(0xFF181822)],
                              ),
                              borderRadius: BorderRadius.circular(18.r),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.08),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  blurRadius: 14,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Title with rainbow indicator and gradient text
                                Row(
                                  children: [
                                    Container(
                                      width: 3.5.w,
                                      height: 16.h,
                                      decoration: BoxDecoration(
                                        gradient: AppColors.rainbowGradient,
                                        borderRadius:
                                            BorderRadius.circular(2.r),
                                      ),
                                    ),
                                    SizedBox(width: 8.w),
                                    ShaderMask(
                                      shaderCallback: (bounds) => AppColors
                                          .rainbowGradient
                                          .createShader(bounds),
                                      child: Text(
                                        'Chat',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: isTablet ? 19.0 : 17.sp,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 20.h),

                                // Avatars Row side-by-side (Previous layout)
                                Row(
                                  mainAxisAlignment: isTwoWayPrOrder
                                      ? MainAxisAlignment.center
                                      : MainAxisAlignment.spaceAround,
                                  children: [
                                    // Option 1
                                    if (!isTwoWayPrOrder || userType != 'pr')
                                      _buildChatOption(
                                        context,
                                        image: userType == 'talent'
                                            ? (prImage ?? customerImage)
                                            : (userType == 'customer'
                                                ? talentImage
                                                : customerImage),
                                        name: userType == 'talent'
                                            ? (prName.isNotEmpty
                                                ? prName
                                                : customerName)
                                            : (userType == 'customer'
                                                ? talentName
                                                : customerName),
                                        label: userType == 'talent'
                                            ? (isTwoWayPrOrder
                                                ? 'Talent Manager / PR'
                                                : 'Talent Manager')
                                            : (userType == 'customer'
                                                ? 'Talent'
                                                : 'Customer'),
                                        isTablet: isTablet,
                                        onTap: () {
                                          if (userType == 'talent') {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => ChatScreen(
                                                  orderId: orderId,
                                                  contactName: prName.isNotEmpty
                                                      ? prName
                                                      : customerName,
                                                  contactImage:
                                                      prImage ?? customerImage,
                                                  orderData: orderData,
                                                  senderType: 'talent',
                                                  chatType: isTwoWayPrOrder
                                                      ? 'customer_talent'
                                                      : 'talent_pr',
                                                  isPrivateChat:
                                                      !isTwoWayPrOrder,
                                                ),
                                              ),
                                            );
                                          } else if (userType == 'customer') {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => ChatScreen(
                                                  orderId: orderId,
                                                  contactName: talentName,
                                                  contactImage: talentImage,
                                                  orderData: orderData,
                                                  senderType: 'customer',
                                                  chatType: 'customer_talent',
                                                ),
                                              ),
                                            );
                                          } else if (userType == 'pr') {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => ChatScreen(
                                                  orderId: orderId,
                                                  contactName: customerName,
                                                  contactImage: customerImage,
                                                  orderData: orderData,
                                                  senderType: 'pr',
                                                  chatType: 'customer_pr',
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                      ),

                                    // Option 2
                                    if (!isTwoWayPrOrder || userType == 'pr')
                                      _buildChatOption(
                                        context,
                                        image: userType == 'talent'
                                            ? customerImage
                                            : (userType == 'customer'
                                                ? prImage
                                                : talentImage),
                                        name: userType == 'talent'
                                            ? customerName
                                            : (userType == 'customer'
                                                ? prName
                                                : talentName),
                                        label: userType == 'talent'
                                            ? 'Customer'
                                            : (userType == 'customer'
                                                ? 'PR'
                                                : 'Talent'),
                                        isTablet: isTablet,
                                        onTap: () {
                                          if (userType == 'talent') {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => ChatScreen(
                                                  orderId: orderId,
                                                  contactName: customerName,
                                                  contactImage: customerImage,
                                                  orderData: orderData,
                                                  senderType: 'talent',
                                                  chatType: 'customer_talent',
                                                ),
                                              ),
                                            );
                                          } else if (userType == 'customer' &&
                                              prId != null) {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => ChatScreen(
                                                  orderId: orderId,
                                                  contactName: prName,
                                                  contactImage: prImage,
                                                  orderData: orderData,
                                                  senderType: 'customer',
                                                  chatType: 'customer_pr',
                                                ),
                                              ),
                                            );
                                          } else if (userType == 'pr') {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => ChatScreen(
                                                  orderId: orderId,
                                                  contactName: talentName,
                                                  contactImage: talentImage,
                                                  orderData: orderData,
                                                  senderType: 'pr',
                                                  chatType: 'talent_pr',
                                                  isPrivateChat: true,
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                      ),
                                  ],
                                ),

                                // Allow PR to chat row (Inside the same card as previous layout)
                                if (userType == 'talent' && !isTwoWayPrOrder) ...[
                                  Divider(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    height: 32.h,
                                  ),
                                  Row(
                                    children: [
                                      Container(
                                        width: 34.r,
                                        height: 34.r,
                                        decoration: BoxDecoration(
                                          color: AppColors.rainbowAccent
                                              .withValues(alpha: 0.12),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: AppColors.rainbowAccent
                                                .withValues(alpha: 0.28),
                                            width: 1.0,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.admin_panel_settings_rounded,
                                          color: AppColors.rainbowAccent,
                                          size: 18.r,
                                        ),
                                      ),
                                      SizedBox(width: 10.w),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Allow PR to chat',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: isTablet
                                                    ? 15.0
                                                    : 13.5.sp,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            SizedBox(height: 2.h),
                                            Text(
                                              'Allow talent manager to message client',
                                              style: TextStyle(
                                                color: Colors.grey[400],
                                                fontSize:
                                                    isTablet ? 11.5 : 10.5.sp,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      SizedBox(width: 8.w),
                                      if (_isUpdatingAllowPrChat)
                                        SizedBox(
                                          width: 20.r,
                                          height: 20.r,
                                          child:
                                              const CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation(
                                                AppColors.rainbowAccent),
                                          ),
                                        )
                                      else
                                        Switch(
                                          value: _allowPrToChat,
                                          activeThumbColor:
                                              AppColors.rainbowAccent,
                                          activeTrackColor: AppColors
                                              .rainbowAccent
                                              .withValues(alpha: 0.4),
                                          inactiveThumbColor: Colors.grey[400],
                                          inactiveTrackColor: Colors.grey[800],
                                          onChanged: _toggleAllowPrChat,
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
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatOption(
    BuildContext context, {
    required String? image,
    required String? name,
    required String label,
    required bool isTablet,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16.r),
        splashColor: AppColors.rainbowAccent.withValues(alpha: 0.15),
        highlightColor: Colors.white.withValues(alpha: 0.04),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Avatar with rainbow ring & chat bubble badge
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.rainbowGradient,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(2.0),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF181822),
                      ),
                      child: ProfileImageWidget(
                        imageUrl: image,
                        size: isTablet ? 72.0 : 64.r,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: EdgeInsets.all(4.5.r),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.rainbowGradient,
                      ),
                      child: Icon(
                        Icons.chat_bubble_rounded,
                        color: Colors.white,
                        size: 11.r,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10.h),
              if (name != null && name.isNotEmpty) ...[
                ConstrainedBox(
                  constraints:
                      BoxConstraints(maxWidth: isTablet ? 140.0 : 115.w),
                  child: Text(
                    name,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isTablet ? 14.5 : 13.5.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
                SizedBox(height: 4.h),
              ],
              Container(
                padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: Colors.grey[300],
                    fontSize: isTablet ? 12.0 : 11.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
