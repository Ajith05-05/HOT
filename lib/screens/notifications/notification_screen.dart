import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:house_of_talent/app_globals.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/chat/chat_screen.dart';
import 'package:house_of_talent/screens/events/event_detail_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/notifications/notification_payload_model.dart';
import 'package:house_of_talent/services/notifications/notification_router.dart';
import 'package:house_of_talent/services/notifications/notification_storage_service.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  @override
  void initState() {
    super.initState();
    NotificationStorageService.initialize();
  }

  void _onNotificationTap(Map<String, dynamic> item) {
    final id = item['id']?.toString() ?? '';
    if (id.isNotEmpty) {
      NotificationStorageService.markAsRead(id);
    }

    final data = item['data'];
    if (data is Map) {
      final mapData = Map<String, dynamic>.from(data);
      final payload = NotificationPayload.fromMap(mapData);

      // 1. If valid chat payload with orderId, navigate to Chat
      if (payload.isChat && payload.orderId != null && payload.orderId! > 0) {
        final currentUserType =
            (HiveStorageService.getBusinessType() ?? 'customer').toLowerCase();
        NotificationRouter.routeToChat(
          payload,
          navigatorKey,
          currentUserType,
        );
        return;
      }

      // 2. If event detail notification
      final eventId = payload.eventId;
      if (eventId != null && eventId > 0) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => EventDetailScreen(eventId: eventId),
          ),
        );
        return;
      }

      // 3. If payload has generic order_id
      if (payload.orderId != null && payload.orderId! > 0) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              orderId: payload.orderId!,
              contactName: payload.senderName.isNotEmpty
                  ? payload.senderName
                  : 'Customer Support',
            ),
          ),
        );
        return;
      }
    }
  }

  void _confirmClearAll(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1B20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18.r),
          side: BorderSide(color: Colors.white.withOpacity(0.08)),
        ),
        title: Text(
          'Clear Notifications?',
          style: TextStyle(
            color: Colors.white,
            fontSize: 17.sp,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'This will remove all notification history from your device.',
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 13.5.sp,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: TextStyle(color: Colors.grey[400], fontSize: 14.sp),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              NotificationStorageService.clearAll();
            },
            child: Text(
              'Clear All',
              style: TextStyle(
                color: Colors.redAccent,
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isTablet = screenWidth > 600;

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                // Header Bar
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isTablet ? 24.0 : 16.w,
                    vertical: isTablet ? 14.0 : 10.h,
                  ),
                  child: Row(
                    children: [
                      AppBarCircularBackLeading(
                        leftInset: 0,
                        onTap: () => Navigator.pop(context),
                      ),
                      SizedBox(width: isTablet ? 16.0 : 12.w),
                      Text(
                        'Notifications',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isTablet ? 20.0 : 18.sp,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      const Spacer(),
                      ValueListenableBuilder<List<Map<String, dynamic>>>(
                        valueListenable:
                            NotificationStorageService.notificationsNotifier,
                        builder: (context, notifications, _) {
                          if (notifications.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Mark all as read',
                                icon: Icon(
                                  Icons.done_all_rounded,
                                  color: Colors.white70,
                                  size: isTablet ? 24.0 : 21.sp,
                                ),
                                onPressed: () {
                                  HapticFeedback.lightImpact();
                                  NotificationStorageService.markAllAsRead();
                                },
                              ),
                              IconButton(
                                tooltip: 'Clear all',
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: Colors.white70,
                                  size: isTablet ? 24.0 : 21.sp,
                                ),
                                onPressed: () => _confirmClearAll(context),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),

                // Notifications List or Empty State
                Expanded(
                  child: ValueListenableBuilder<List<Map<String, dynamic>>>(
                    valueListenable:
                        NotificationStorageService.notificationsNotifier,
                    builder: (context, notifications, _) {
                      if (notifications.isEmpty) {
                        return _buildEmptyNotificationsView(
                          context,
                          isTablet,
                          screenWidth,
                          screenHeight,
                        );
                      }

                      return ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.symmetric(
                          horizontal: isTablet ? 24.0 : 16.w,
                          vertical: isTablet ? 12.0 : 8.h,
                        ),
                        itemCount: notifications.length,
                        separatorBuilder: (_, __) => SizedBox(height: 10.h),
                        itemBuilder: (context, index) {
                          final item = notifications[index];
                          final id = item['id']?.toString() ?? '$index';
                          return Dismissible(
                            key: ValueKey(id),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: EdgeInsets.only(right: 20.w),
                              decoration: BoxDecoration(
                                color: Colors.redAccent.withOpacity(0.85),
                                borderRadius: BorderRadius.circular(18.r),
                              ),
                              child: Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.white,
                                size: 24.sp,
                              ),
                            ),
                            onDismissed: (_) {
                              NotificationStorageService.deleteNotification(id);
                            },
                            child: _buildNotificationCard(
                              item,
                              isTablet,
                              screenWidth,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Empty State View ("is empty is show not found view")
  Widget _buildEmptyNotificationsView(
    BuildContext context,
    bool isTablet,
    double screenWidth,
    double screenHeight,
  ) {
    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: isTablet ? 40.0 : 28.w,
          vertical: 24.h,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Glowing circular notification container
            Container(
              width: isTablet ? 100.0 : 88.w,
              height: isTablet ? 100.0 : 88.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1B1B20),
                border: Border.all(
                  color: AppColors.notice.withOpacity(0.35),
                  width: 1.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.notice.withOpacity(0.12),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  Icons.notifications_off_outlined,
                  color: AppColors.notice,
                  size: isTablet ? 48.0 : 42.sp,
                ),
              ),
            ),
            SizedBox(height: isTablet ? 26.0 : 20.h),

            // Main headline
            Text(
              'No Notifications Found',
              style: TextStyle(
                color: Colors.white,
                fontSize: isTablet ? 21.0 : 18.5.sp,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
              textScaler: const TextScaler.linear(1.0),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: isTablet ? 10.0 : 8.h),

            // Friendly description
            Text(
              'You\'re all caught up! Updates regarding events, chats, and bookings will appear here.',
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: isTablet ? 14.5 : 13.5.sp,
                height: 1.48,
              ),
              textScaler: const TextScaler.linear(1.0),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: isTablet ? 32.0 : 24.h),

            // Action button
            GradientButton(
              onPressed: () => Navigator.pop(context),
              borderRadius: 22,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isTablet ? 32.0 : 26.w,
                  vertical: isTablet ? 14.0 : 11.h,
                ),
                child: Text(
                  'Explore Events',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isTablet ? 15.0 : 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Individual Notification Card
  Widget _buildNotificationCard(
    Map<String, dynamic> item,
    bool isTablet,
    double screenWidth,
  ) {
    final bool isRead = item['isRead'] == true;
    final Map<String, dynamic> data = item['data'] is Map
        ? Map<String, dynamic>.from(item['data'] as Map)
        : <String, dynamic>{};

    // 1. Resolve Event Name
    final String? itemEvent = item['eventName']?.toString().trim();
    final String? dataEvent =
        (data['user_event_name'] ?? data['order_number'] ?? data['event_name'])
            ?.toString()
            .trim();
    final String? eventName = (itemEvent != null && itemEvent.isNotEmpty)
        ? itemEvent
        : (dataEvent != null && dataEvent.isNotEmpty ? dataEvent : null);

    // 2. Resolve Customer Name
    final String rawTitle = item['title']?.toString().trim() ?? '';
    final String? itemCustomer = item['customerName']?.toString().trim();
    final String? dataCustomer =
        (data['customer_name'] ?? data['sender_name'] ?? data['name'])
            ?.toString()
            .trim();

    String customerName;
    if (itemCustomer != null &&
        itemCustomer.isNotEmpty &&
        itemCustomer != 'Customer') {
      customerName = itemCustomer;
    } else if (dataCustomer != null && dataCustomer.isNotEmpty) {
      customerName = dataCustomer;
    } else if (rawTitle.isNotEmpty &&
        !rawTitle.toLowerCase().contains('house of talent')) {
      customerName = rawTitle;
    } else {
      customerName = 'Customer';
    }

    // 3. Resolve Message Count
    final int messageCount = (item['messageCount'] as int?) ?? 1;

    // 4. Resolve Latest ("least") Message
    final String latestMessage =
        (item['body']?.toString().trim().isNotEmpty == true)
            ? item['body'].toString().trim()
            : (data['body'] ?? data['message'] ?? '').toString().trim();

    final String time = item['timestamp']?.toString() ?? 'Just now';
    final String type = (item['type']?.toString() ??
            data['type']?.toString() ??
            'system')
        .toLowerCase();

    // 5. Image & Category Styling
    final String? imageUrl =
        item['imageUrl']?.toString() ?? data['sender_image']?.toString();
    final bool hasValidImage = imageUrl != null &&
        imageUrl.trim().isNotEmpty &&
        imageUrl.startsWith('http');

    IconData iconData = Icons.notifications_active_outlined;
    Color iconColor = AppColors.notice;

    if (type.contains('chat')) {
      iconData = Icons.chat_bubble_outline_rounded;
      iconColor = const Color(0xFF3897F0);
    } else if (type.contains('event')) {
      iconData = Icons.event_note_rounded;
      iconColor = const Color(0xFFAC8E3F);
    } else if (type.contains('audition')) {
      iconData = Icons.theater_comedy_rounded;
      iconColor = const Color(0xFF9D65C9);
    } else if (type.contains('booking') || type.contains('success')) {
      iconData = Icons.check_circle_outline_rounded;
      iconColor = const Color(0xFF48BB78);
    }

    return InkWell(
      onTap: () => _onNotificationTap(item),
      borderRadius: BorderRadius.circular(18.r),
      child: Container(
        padding: EdgeInsets.all(isTablet ? 16.0 : 13.w),
        decoration: BoxDecoration(
          color: isRead ? const Color(0xFF17171B) : const Color(0xFF1F1F26),
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(
            color: isRead
                ? Colors.white.withOpacity(0.06)
                : AppColors.notice.withOpacity(0.32),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isRead ? 0.20 : 0.35),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left Leading: Avatar or Category Icon
            if (hasValidImage)
              ProfileImageWidget(
                imageUrl: imageUrl,
                size: isTablet ? 46.0 : 40.w,
                borderColor: isRead
                    ? Colors.white.withOpacity(0.12)
                    : AppColors.notice.withOpacity(0.55),
                borderWidth: 1.5,
              )
            else
              Container(
                width: isTablet ? 46.0 : 40.w,
                height: isTablet ? 46.0 : 40.w,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.15),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: iconColor.withOpacity(0.35),
                    width: 1.0,
                  ),
                ),
                child: Center(
                  child: Icon(
                    iconData,
                    color: iconColor,
                    size: isTablet ? 22.0 : 19.sp,
                  ),
                ),
              ),
            SizedBox(width: isTablet ? 14.0 : 12.w),

            // Notification Content Body
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row 1: Event Name & Timestamp (if event name is present)
                  if (eventName != null && eventName.isNotEmpty) ...[
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 7.w,
                            vertical: 2.h,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFAC8E3F).withOpacity(0.16),
                            borderRadius: BorderRadius.circular(6.r),
                            border: Border.all(
                              color: const Color(0xFFAC8E3F).withOpacity(0.4),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.event_note_rounded,
                                size: isTablet ? 12.0 : 11.sp,
                                color: const Color(0xFFD4AF37),
                              ),
                              SizedBox(width: 4.w),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth:
                                      screenWidth * (isTablet ? 0.40 : 0.44),
                                ),
                                child: Text(
                                  eventName,
                                  style: TextStyle(
                                    color: const Color(0xFFE5C158),
                                    fontSize: isTablet ? 11.5 : 10.5.sp,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Text(
                          time,
                          style: TextStyle(
                            color: isRead ? Colors.grey[500] : AppColors.notice,
                            fontSize: isTablet ? 11.5 : 10.5.sp,
                            fontWeight:
                                isRead ? FontWeight.w400 : FontWeight.w600,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ],
                    ),
                    SizedBox(height: 5.h),
                  ],

                  // Row 2: Customer Name, Message Count Badge, and Timestamp (if no event name)
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                customerName,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isTablet ? 15.0 : 14.sp,
                                  fontWeight: isRead
                                      ? FontWeight.w600
                                      : FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ),
                            if (messageCount > 1) ...[
                              SizedBox(width: 6.w),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6.5.w,
                                  vertical: 1.5.h,
                                ),
                                decoration: BoxDecoration(
                                  color: isRead
                                      ? Colors.white.withOpacity(0.12)
                                      : AppColors.notice,
                                  borderRadius: BorderRadius.circular(10.r),
                                ),
                                child: Text(
                                  '$messageCount',
                                  style: TextStyle(
                                    color:
                                        isRead ? Colors.white70 : Colors.black,
                                    fontSize: isTablet ? 11.0 : 10.sp,
                                    fontWeight: FontWeight.w800,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (eventName == null || eventName.isEmpty) ...[
                        SizedBox(width: 6.w),
                        Text(
                          time,
                          style: TextStyle(
                            color: isRead ? Colors.grey[500] : AppColors.notice,
                            fontSize: isTablet ? 11.5 : 10.5.sp,
                            fontWeight:
                                isRead ? FontWeight.w400 : FontWeight.w600,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ],
                    ],
                  ),

                  // Row 3: Latest ("least") Message
                  if (latestMessage.isNotEmpty) ...[
                    SizedBox(height: 4.h),
                    Text(
                      latestMessage,
                      style: TextStyle(
                        color: isRead
                            ? Colors.grey[400]
                            : Colors.white.withOpacity(0.92),
                        fontSize: isTablet ? 13.0 : 12.sp,
                        height: 1.35,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ],
                ],
              ),
            ),

            // Right unread indicator dot
            if (!isRead) ...[
              SizedBox(width: 8.w),
              Container(
                margin: EdgeInsets.only(top: 6.h),
                width: 8.w,
                height: 8.w,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.notice,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.notice,
                      blurRadius: 4,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

