import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/order_model.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/screens/chat/chat_screen.dart';
import 'package:house_of_talent/screens/chat/group_chat_options_screen.dart';
import 'package:house_of_talent/screens/talent/talent_find_new_pr_screen.dart';
import 'package:house_of_talent/screens/events/review_customer_screen.dart';
import 'package:house_of_talent/utils/event_date_utils.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class WorkRequestDetailScreen extends StatefulWidget {
  final int orderId;
  final bool chatNeed;

  const WorkRequestDetailScreen({
    super.key,
    required this.orderId,
    this.chatNeed = true,
  });

  @override
  State<WorkRequestDetailScreen> createState() =>
      _WorkRequestDetailScreenState();
}

class _WorkRequestDetailScreenState extends State<WorkRequestDetailScreen> {
  Map<String, dynamic>? _orderData;
  bool _isLoading = true;
  bool _hasError = false;
  bool _isUpdatingStatus = false;
  bool _isRescheduling = false;

  @override
  void initState() {
    super.initState();
    _fetchOrderDetails();
  }

  Future<void> _fetchOrderDetails({bool showLoader = true}) async {
    if (!mounted) return;
    if (showLoader) {
      setState(() {
        _isLoading = true;
        _hasError = false;
      });
    }

    try {
      final response = await OrderServices.getOrderById(widget.orderId);
      final data = jsonDecode(response.body);

      if (!mounted) return;

      if (data['success'] == 1 && data['result']?['data'] != null) {
        final List<dynamic> orders = data['result']['data'];
        if (orders.isNotEmpty) {
          setState(() {
            _orderData = Map<String, dynamic>.from(orders[0]);
            _isLoading = false;
            _hasError = false;
          });
        } else {
          setState(() {
            _orderData = null;
            _isLoading = false;
            _hasError = true;
          });
        }
      } else {
        setState(() {
          _orderData = null;
          _isLoading = false;
          _hasError = true;
        });
      }
    } catch (e) {
      print('Error fetching order details: $e');
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  Future<void> refresh() => _fetchOrderDetails();

  bool _shouldShowChat() {
    if (_orderData == null) return false;
    final systemLabel = _orderData!['system_label'] as String? ?? 'Requested';
    // Show chat only if status is "Interested" or higher
    return systemLabel.toLowerCase() == 'interested' ||
        systemLabel.toLowerCase() == 'payment requested' ||
        systemLabel.toLowerCase() == 'confirmed' ||
        systemLabel.toLowerCase() == 'event day' ||
        systemLabel.toLowerCase() == 'event completed';
  }

  bool _canReviewCustomer() {
    if (_orderData == null) return false;
    if (!EventDateUtils.hasOrderEventEnded(_orderData!)) return false;
    final label =
        (_orderData!['system_label'] as String? ?? '').toLowerCase().trim();
    return label == 'interested' ||
        label == 'payment requested' ||
        label == 'confirmed' ||
        label == 'event completed' ||
        label == 'event day';
  }

  /// Talent already submitted a customer review (`review_customer_talet`).
  bool _hasTalentReviewedEvent() {
    if (_orderData == null) return false;
    final value = _orderData!['review_customer_talet'];
    if (value == null) return false;
    if (value is Map) return value.isNotEmpty;
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty || trimmed == '{}' || trimmed == 'null') {
        return false;
      }
      try {
        final decoded = jsonDecode(trimmed);
        return decoded is Map && decoded.isNotEmpty;
      } catch (_) {}
    }
    return false;
  }

  Future<void> _openReviewCustomer({bool scrollToPhoto = false}) async {
    if (_orderData == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReviewCustomerScreen(
          orderData: _orderData!,
          scrollToPhoto: scrollToPhoto,
        ),
      ),
    );
    if (!mounted) return;
    await _fetchOrderDetails(showLoader: false);
  }

  bool _shouldShowFindPR() {
    if (_orderData == null) return false;

    if (HiveStorageService.getBusinessType() != 'talent') return false;

    final systemLabel = _orderData!['system_label'] as String? ?? 'Requested';
    final prAssigned = _orderData?['publicrelation_id'];

    final lower = systemLabel.toLowerCase();

    if (lower == 'not interested' ||
        lower == 'event completed' ||
        (prAssigned != null && prAssigned.toString().isNotEmpty)) {
      return false;
    }

    return true;
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  String _formatApiDate(DateTime date) {
    final d = _dateOnly(date);
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }

  DateTime? _tryParseDate(dynamic value) {
    if (value == null) return null;
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  String _previousEventDateString() {
    return (_orderData?['event_date'] ?? '').toString();
  }

  Map<String, dynamic>? _parseRescheduledEvent() {
    final value =
        _orderData?['rescheduled_event'] ?? _orderData?['reschedule_event'];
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

  bool _canShowRescheduleButton() {
    if (_orderData == null) return false;
    if (EventDateUtils.hasOrderEventEnded(_orderData!)) return false;

    if (!_orderData!.containsKey('rescheduled_event') &&
        !_orderData!.containsKey('reschedule_event')) {
      return true;
    }

    final event = _parseRescheduledEvent();
    if (event == null) return true;
    final status = (event['status'] ?? '').toString().toLowerCase().trim();
    return status == 'pending';
  }

  Future<void> _openReschedulePicker() async {
    if (_orderData == null || _isRescheduling) return;

    final today = _dateOnly(DateTime.now());
    final previousRaw = _previousEventDateString();
    final parsedPrevious = _tryParseDate(previousRaw);
    var initial = parsedPrevious != null ? _dateOnly(parsedPrevious) : today;
    if (initial.isBefore(today)) initial = today;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(today.year + 3),
      cancelText: 'Cancel',
      confirmText: 'Reschedule',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppColors.rainbowAccent,
            onPrimary: Colors.white,
            surface: Color(0xFF202020),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    await _submitReschedule(_dateOnly(picked));
  }

  Future<void> _submitReschedule(DateTime newDate) async {
    if (_orderData == null) return;
    final orderId = _orderData!['id'];
    if (orderId is! int) return;

    final eventName = (_orderData!['user_event_name'] ?? 'Event').toString();
    final previousDate = _previousEventDateString();

    setState(() => _isRescheduling = true);
    try {
      final response = await OrderServices.updateOrderReschedule(
        orderID: orderId,
        rescheduledEvent: {
          'status': 'pending',
          'event_name': eventName,
          'rescheduled_date': _formatApiDate(newDate),
        },
        oldValue: {
          'status': 'pending',
          'event_name': eventName,
          'event_date': previousDate,
        },
      );
      if (!mounted) return;

      final parsed = jsonDecode(response.body);
      final success = parsed is Map && parsed['success'] == 1;
      if (!success) {
        setState(() => _isRescheduling = false);
        AppMessenger.showSnackBar(context, 
          const SnackBar(
            content: Text('Failed to reschedule. Please try again.'),
          ),
        );
        return;
      }

      await _fetchOrderDetails();
      if (!mounted) return;
      setState(() => _isRescheduling = false);
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Event rescheduled successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isRescheduling = false);
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Failed to reschedule. Please try again.'),
        ),
      );
    }
  }

  bool _shouldShowAcceptRejectButtons() {
    if (_orderData == null) return false;
    final systemLabel = _orderData!['system_label'] as String? ?? 'Requested';
    // Show Accept/Reject buttons only if status is "Requested"
    return systemLabel.toLowerCase() == 'requested';
  }

  Future<void> _updateOrderStatus(bool isAccept,
      {bool skipConfirmation = false}) async {
    bool confirmed = true;

    if (!skipConfirmation) {
      confirmed = await showDialog<bool>(
            context: context,
            builder: (BuildContext context) {
              final size = MediaQuery.of(context).size;
              final screenWidth = size.width;

              return AlertDialog(
                backgroundColor: const Color(0xFF2A2A2A),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20.r),
                ),
                title: Text(
                  isAccept ? 'Accept Request?' : 'Reject Request?',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                content: Text(
                  isAccept
                      ? 'Are you sure you want to accept this event request?'
                      : 'Are you sure you want to reject this event request?',
                  style: TextStyle(
                    color: Colors.grey[400],
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: screenWidth * 0.04,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isAccept ? const Color(0xFF16A34A) : Colors.red,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                    ),
                    child: Text(
                      'Yes',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.04,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ),
                ],
              );
            },
          ) ??
          false;
    }

    if (!confirmed || !mounted) return;

    setState(() {
      _isUpdatingStatus = true;
    });

    try {
      if (_orderData == null) return;

      // Get current status
      final currentStatus = _orderData!['status'] ?? 'Requested';
      final currentSystemLabel = _orderData!['system_label'] ?? 'Requested';

      // Determine new status based on accept/reject
      final String newStatus;
      final String newSystemLabel;
      final int newStatusId;

      if (isAccept) {
        newStatus = 'Interested';
        newSystemLabel = 'Interested';
        newStatusId = 2;
      } else {
        newStatus = 'Not Interested';
        newSystemLabel = 'Not Interested';
        newStatusId = 7;
      }
      if (_orderData == null) return;

      // print('Order Data: $_orderData');
      print('Current Status: $currentStatus');
      print('Current System Label: $currentSystemLabel');
      print('New Status: $newStatus');
      print('New System Label: $newSystemLabel');
      print('New Status ID: $newStatusId');

      // Call update API
      final response = await OrderServices.updateOrderStatus(
        _orderData!['id'],
        currentStatus,
        currentSystemLabel,
        newStatus,
        newSystemLabel,
        newStatusId,
      );
      print("Json Response: ${jsonEncode(response.body)}");
      print('Status Update Response: $response');

      final parsedResponse = jsonDecode(response.body);
      print('Status Update Response: $parsedResponse');

      if (!mounted) return;

      setState(() {
        _isUpdatingStatus = false;
      });

      if (parsedResponse['success'] == 1) {
        final customerId = _orderData!['customer_id'];
        final orderId = _orderData!['id'];
        final eventNameForNotification =
            (_orderData!['user_event_name'] ?? 'Event').toString();
        final int? parsedCustomerId = customerId is int
            ? customerId
            : int.tryParse(customerId?.toString() ?? '');
        final int? parsedOrderId =
            orderId is int ? orderId : int.tryParse(orderId?.toString() ?? '');
        final dynamic eventId = _orderData!['event_id'];
        final int? parsedEventId =
            eventId is int ? eventId : int.tryParse(eventId?.toString() ?? '');

        if (parsedCustomerId != null && parsedOrderId != null) {
          final senderName = ((_orderData!['talent_name'] ??
                      _orderData!['name'] ??
                      HiveStorageService.getName() ??
                      'Talent')
                  .toString())
              .trim();
          final senderImage =
              (_orderData!['talent_profile_image']?.toString() ?? '').trim();
          await EventNotificationService.sendOrderStatusNotificationToCustomer(
            customerId: parsedCustomerId,
            orderId: parsedOrderId,
            eventId: parsedEventId,
            eventName: eventNameForNotification,
            isAccepted: isAccept,
            senderName: senderName,
            senderImage: senderImage,
          );
        } else {
          print(
              "⚠️ Unable to send customer status notification: customer_id/order_id missing.");
        }

        // Refresh order data from API
        await _fetchOrderDetails();

        // Show success message
        AppMessenger.showSnackBar(context, 
          SnackBar(
            content: Text(
              isAccept
                  ? 'Request accepted successfully!'
                  : 'Request rejected successfully!',
            ),
            backgroundColor: isAccept ? Colors.green : Colors.red,
          ),
        );

        // Refresh state to show/hide chat based on new status
        if (mounted) {
          setState(() {
            // State will refresh and chat will show if status is Interested
          });
        }

        // Only go back if rejecting, stay on screen if accepting to show chat
        if (!isAccept) {
          Navigator.of(context).pop();
        }
      } else {
        AppMessenger.showSnackBar(context, 
          SnackBar(
            content: Text(
              parsedResponse['message'] ?? 'Failed to update status',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Error updating status: $e');
      if (!mounted) return;

      setState(() {
        _isUpdatingStatus = false;
      });

      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text(
            'Could not update request status. Please try again.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    // Show loading indicator
    if (_isLoading) {
      return Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: AppColors.screenScaffoldGradient,
          ),
          child: const Center(
            child: GradientCircularProgressIndicator(),
          ),
        ),
      );
    }

    // Show error state
    if (_hasError || _orderData == null) {
      return Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: AppColors.screenScaffoldGradient,
          ),
          child: SafeArea(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Error loading order details',
                    style: TextStyle(
                      color: Colors.grey[400],
                      fontSize: screenWidth * 0.04,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                  SizedBox(height: screenHeight * 0.02),
                  GradientButton(
                    onPressed: _fetchOrderDetails,
                    borderRadius: 20,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Extract data from order
    final customerName = _orderData!['customer_name'] ?? 'Unknown';
    final customerNumber = _orderData!['customer_number'] ?? '';
    final eventName = _orderData!['user_event_name'] ?? 'Event';
    final eventCategoryName =
        _orderData!['event_categories_name'] ?? 'Event Type';
    final eventNotesForTalent = _orderData!['notes'] ?? '';
    final eventDate = _orderData!['event_date'] ?? '';
    final customerProfileImage =
        (_orderData!['customer_profile_image'] as String?)?.trim();

    // Get details from forms
    String eventTime = '';
    String eventLocation = '';
    String aboutEvent = '';

    if (_orderData!['forms'] != null &&
        _orderData!['forms'] is List &&
        (_orderData!['forms'] as List).isNotEmpty) {
      final forms = _orderData!['forms'][0];
      if (forms is Map) {
        eventTime = forms['event_time'] ?? '';
        aboutEvent = forms['about_event'] ?? '';

        // Get address
        if (forms.containsKey('address')) {
          eventLocation = forms['address'] ?? '';
        }
      }
    }

    // Format date
    String formattedDate = eventDate;
    try {
      final date = DateTime.parse(eventDate);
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
      formattedDate = '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      // Keep original format if parsing fails
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        toolbarHeight:
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
        elevation: 0,
        backgroundColor: Colors.transparent,
        leadingWidth: screenWidth * 0.18,
        leading: Center(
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
        actions: [
          // Padding(
          //   padding: const EdgeInsets.only(right: 16.0),
          //   child: Container(
          //     padding: EdgeInsets.all(screenWidth * 0.025),
          //     decoration: BoxDecoration(
          //       color: Colors.grey[800],
          //       borderRadius: BorderRadius.circular(10),
          //     ),
          //     child: Icon(
          //       Icons.more_vert,
          //       color: Colors.white,
          //       size: screenWidth * 0.06,
          //     ),
          //   ),
          // ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.only(
                      left: screenWidth * 0.04,
                      right: screenWidth * 0.04,
                      top: screenHeight * 0.01,
                      bottom: screenHeight * 0.04),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Customer Info Card
                      Container(
                        padding: EdgeInsets.all(screenWidth * 0.04),
                        decoration: BoxDecoration(
                          color: const Color(0xFF242424),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Row(
                          children: [
                            ProfileImageWidget(
                              imageUrl: (customerProfileImage != null &&
                                      customerProfileImage.isNotEmpty)
                                  ? customerProfileImage
                                  : null,
                              size: screenWidth * 0.15,
                              backgroundColor: Colors.grey[800],
                              placeholderIcon: Icons.person,
                              placeholderIconColor: Colors.grey[600],
                            ),
                            SizedBox(width: screenWidth * 0.03),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    eventName,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: screenWidth * 0.05,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                  SizedBox(height: screenHeight * 0.005),
                                  Text(
                                    eventCategoryName,
                                    style: TextStyle(
                                      color: Colors.grey[400],
                                      fontSize: screenWidth * 0.03,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                  // SizedBox(height: screenHeight * 0.005),
                                  // Text(
                                  //   formattedDate,
                                  //   style: TextStyle(
                                  //     color: Colors.grey[400],
                                  //     fontSize: screenWidth * 0.035,
                                  //   ),
                                  //   textScaler: const TextScaler.linear(1.0),
                                  // ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      SizedBox(height: screenHeight * 0.01),

                      // Event Details Card
                      Container(
                        padding: EdgeInsets.all(screenWidth * 0.04),
                        decoration: BoxDecoration(
                          color: const Color(0xFF242424),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Column(
                          children: [
                            // _buildDetailRow('Event Type', eventCategoryName,
                            //     screenWidth, true),
                            // _buildDivider(),
                            _buildDetailRow('Date', formattedDate, screenWidth),
                            // _buildDivider(),
                            _buildDetailRow(
                                'Time',
                                eventTime.isNotEmpty
                                    ? eventTime
                                    : 'No specific time slot',
                                screenWidth),
                            // _buildDivider(),
                            _buildDetailRow(
                                'Location',
                                eventLocation.isNotEmpty
                                    ? eventLocation
                                    : 'No location available',
                                screenWidth),
                            SizedBox(height: screenHeight * 0.01),
                            _buildDivider(),
                            SizedBox(height: screenHeight * 0.015),
                            // About Event
                            Align(
                              alignment: AlignmentGeometry.centerLeft,
                              child: Text(
                                'About the event',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: screenWidth * 0.038,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ),
                            SizedBox(height: screenHeight * 0.01),
                            Align(
                              alignment: AlignmentGeometry.centerLeft,
                              child: Text(
                                aboutEvent.isNotEmpty
                                    ? aboutEvent
                                    : "No description available",
                                style: TextStyle(
                                  color: Colors.grey[500],
                                  fontSize: screenWidth * 0.038,
                                  height: 1.5,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ),
                            //   _buildDetailRow('Payment', payment, screenWidth),
                          ],
                        ),
                      ),

                      SizedBox(height: screenHeight * 0.01),
                      if (eventNotesForTalent.isNotEmpty) ...[
                        Container(
                          padding: EdgeInsets.all(screenWidth * 0.04),
                          decoration: BoxDecoration(
                            color: const Color(0xFF242424),
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                          child: Column(
                            children: [
                              Align(
                                alignment: AlignmentGeometry.centerLeft,
                                child: Text(
                                  'Note from the customer',
                                  style: TextStyle(
                                    color: Color(0xffFFCC00),
                                    fontWeight: FontWeight.bold,
                                    fontSize: screenWidth * 0.038,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ),
                              SizedBox(height: screenHeight * 0.01),
                              Align(
                                alignment: AlignmentGeometry.centerLeft,
                                child: Text(
                                  eventNotesForTalent,
                                  style: TextStyle(
                                    color: Colors.grey[500],
                                    fontSize: screenWidth * 0.038,
                                    height: 1.5,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.01),
                      ],

                      if (_canShowRescheduleButton()) ...[
                        SizedBox(
                          width: double.infinity,
                          height: screenHeight * 0.065,
                          child: Material(
                            color: const Color(0xFF2A2A2A),
                            borderRadius: BorderRadius.circular(30.r),
                            child: InkWell(
                              onTap: _isRescheduling
                                  ? null
                                  : _openReschedulePicker,
                              borderRadius: BorderRadius.circular(30.r),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_isRescheduling)
                                    SizedBox(
                                      width: 20.w,
                                      height: 20.h,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  else
                                    const Icon(Icons.calendar_today,
                                        color: Colors.white),
                                  SizedBox(width: 8.w),
                                  Text(
                                    'Reschedule',
                                    style: TextStyle(
                                      fontSize: screenWidth * 0.042,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.012),
                      ],

                      if (_canReviewCustomer()) ...[
                        SizedBox(
                          height: screenHeight * 0.065,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: GradientButton(
                                  height: screenHeight * 0.065,
                                  onPressed: () => _openReviewCustomer(),
                                  borderRadius: 22,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.star,
                                          color: Colors.white),
                                      SizedBox(width: 8.w),
                                      Flexible(
                                        child: Text(
                                          'Review Customer',
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: screenWidth * 0.034,
                                            fontWeight: FontWeight.bold,
                                            color: const Color(0xFF131313),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (!_hasTalentReviewedEvent()) ...[
                                SizedBox(width: screenWidth * 0.025),
                                Expanded(
                                  child: Material(
                                    color: const Color(0xFF2A2A2A),
                                    borderRadius: BorderRadius.circular(30.r),
                                    child: InkWell(
                                      onTap: () => _openReviewCustomer(
                                        scrollToPhoto: true,
                                      ),
                                      borderRadius: BorderRadius.circular(30.r),
                                      child: Center(
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons
                                                  .add_photo_alternate_outlined,
                                              color: Colors.white,
                                            ),
                                            SizedBox(width: 8.w),
                                            Flexible(
                                              child: Text(
                                                'Upload image',
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: screenWidth * 0.034,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.02),
                      ],

                      // Chat Section - Only show if status is Interested or higher
                      if (_shouldShowChat()) ...[
                        Container(
                          padding: EdgeInsets.all(screenWidth * 0.04),
                          decoration: BoxDecoration(
                            color: const Color(0xFF242424),
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GradientColorize(
                                child: Text(
                                  widget.chatNeed ? 'Chat' : 'Customer Name',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: screenWidth * 0.045,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ),
                              SizedBox(height: screenHeight * 0.015),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          customerName,
                                          style: TextStyle(
                                            color: Colors.grey[400],
                                            fontSize: screenWidth * 0.04,
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                        // if (customerNumber.isNotEmpty)
                                        //   Text(
                                        //     customerNumber,
                                        //     style: TextStyle(
                                        //       color: Colors.grey[500],
                                        //       fontSize: screenWidth * 0.035,
                                        //     ),
                                        //     textScaler:
                                        //         const TextScaler.linear(1.0),
                                        //   ),
                                      ],
                                    ),
                                  ),
                                  widget.chatNeed
                                      ? GradientButton(
                                          onPressed: () {
                                            if (_orderData == null) return;

                                            // Check if PR is assigned
                                            final prId = _orderData![
                                                'publicrelation_id'];

                                            if (prId != null && prId != 0) {
                                              // PR is assigned, show group chat options
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (context) =>
                                                      GroupChatOptionsScreen(
                                                    orderData: _orderData!,
                                                    userType: 'talent',
                                                  ),
                                                ),
                                              ).then(
                                                  (_) => _fetchOrderDetails());
                                            } else {
                                              // No PR, go directly to individual chat
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (context) =>
                                                      ChatScreen(
                                                    orderId: _orderData!['id']
                                                        as int,
                                                    contactName: customerName,
                                                    isPrivateChat: false,
                                                    contactImage: null,
                                                    orderData: _orderData ?? {},
                                                    senderType: 'talent',
                                                  ),
                                                ),
                                              ).then(
                                                  (_) => _fetchOrderDetails());
                                            }
                                          },
                                          borderRadius: 25,
                                          padding: EdgeInsets.symmetric(
                                            horizontal: screenWidth * 0.05,
                                            vertical: screenHeight * 0.015,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.chat_bubble_outline,
                                                color: Colors.white,
                                              ),
                                              SizedBox(width: 8.w),
                                              Text(
                                                'Chat',
                                                style: TextStyle(
                                                  color: Color(0xFF131313),
                                                  fontSize: screenWidth * 0.04,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                textScaler:
                                                    const TextScaler.linear(
                                                        1.0),
                                              ),
                                            ],
                                          ),
                                        )
                                      : SizedBox.shrink()
                                ],
                              ),
                            ],
                          ),
                        ),

                        SizedBox(height: screenHeight * 0.01),

                        // Find New PR Section - Only show if status is Interested
                        if (_shouldShowFindPR()) ...[
                          Container(
                            padding: EdgeInsets.all(screenWidth * 0.04),
                            decoration: BoxDecoration(
                              color: const Color(0xFF242424),
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                GradientColorize(
                                  child: Text(
                                    'Public Relations',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: screenWidth * 0.045,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                ),
                                SizedBox(height: screenHeight * 0.015),
                                Text(
                                  'Find a PR to manage this event for you',
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: screenWidth * 0.035,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                                SizedBox(height: screenHeight * 0.015),
                                SizedBox(
                                  width: double.infinity,
                                  child: GradientButton(
                                    onPressed: () {
                                      if (_orderData == null) return;

                                      // Convert orderData to OrderModel
                                      final orderModel =
                                          OrderModel.fromJson(_orderData!);

                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              TalentFindNewPrScreen(
                                            orderModel: orderModel,
                                          ),
                                        ),
                                      ).then((_) {
                                        // Refresh the order data when returning
                                        _fetchOrderDetails();
                                      });
                                    },
                                    borderRadius: 25,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: screenWidth * 0.05,
                                      vertical: screenHeight * 0.015,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.person_search,
                                          color: Colors.white,
                                        ),
                                        SizedBox(width: 8.w),
                                        Text(
                                          'Find a New PR',
                                          style: TextStyle(
                                            color: Color(0xFF131313),
                                            fontSize: screenWidth * 0.04,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],

                      SizedBox(height: screenHeight * 0.1),
                    ],
                  ),
                ),
              ),

              // Accept/Reject Buttons - Only show when status is "Requested"
              if (_shouldShowAcceptRejectButtons())
                Container(
                  padding: EdgeInsets.all(screenWidth * 0.04),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(20.r),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: screenHeight * 0.065,
                          child: OutlinedButton(
                            onPressed: _isUpdatingStatus
                                ? null
                                : _showRejectReasonSheet,
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: Colors.white,
                                width: 1,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30.r),
                              ),
                            ),
                            child: _isUpdatingStatus
                                ? SizedBox(
                                    width: 20.w,
                                    height: 20.h,
                                    child: GradientCircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : Text(
                                    'Decline',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: screenWidth * 0.045,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                          ),
                        ),
                      ),
                      SizedBox(width: screenWidth * 0.04),
                      Expanded(
                        child: SizedBox(
                          height: screenHeight * 0.065,
                          child: ElevatedButton(
                            onPressed: _isUpdatingStatus
                                ? null
                                : () => _updateOrderStatus(true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30.r),
                              ),
                            ),
                            child: _isUpdatingStatus
                                ? SizedBox(
                                    width: 20.w,
                                    height: 20.h,
                                    child: GradientCircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : Text(
                                    'Interested',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: screenWidth * 0.045,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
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

  void _showRejectReasonSheet() {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    final reasons = [
      {
        'label': 'Event date is not suitable',
        'value': 'date_not_suitable',
      },
      {
        'label': 'Event location is too far',
        'value': 'location_far',
      },
      {
        'label': 'Other reason (please specify)',
        'value': 'other',
      },
    ];

    String selectedReason = reasons.last['value']!;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      builder: (sheetContext) {
        return _RejectEventModal(
          screenWidth: screenWidth,
          screenHeight: screenHeight,
          reasons: reasons,
          selectedReason: selectedReason,
          onReject: () {
            Navigator.of(sheetContext).pop();
            _updateOrderStatus(false, skipConfirmation: true);
          },
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value, double screenWidth,
      [bool isOrange = false]) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: screenWidth * 0.03),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: screenWidth * 0.04,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: AppColors.notice,
                fontSize: screenWidth * 0.04,
                fontWeight: isOrange ? FontWeight.bold : FontWeight.normal,
              ),
              textScaler: const TextScaler.linear(1.0),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;

    return Padding(
      padding:
          EdgeInsets.only(left: screenWidth * 0.01, right: screenWidth * 0.2),
      child: Container(
        height: 1.5, // The thickness of the divider
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Color(0xFF383838).withOpacity(0.5),
              const Color(0xFF383838), // Solid color for the left side
            ],
            stops: const [0.0, 0.2],
          ),
        ),
      ),
    );
  }
}

class _RejectEventModal extends StatefulWidget {
  final double screenWidth;
  final double screenHeight;
  final List<Map<String, String>> reasons;
  final String selectedReason;
  final VoidCallback onReject;

  const _RejectEventModal({
    required this.screenWidth,
    required this.screenHeight,
    required this.reasons,
    required this.selectedReason,
    required this.onReject,
  });

  @override
  State<_RejectEventModal> createState() => _RejectEventModalState();
}

class _RejectEventModalState extends State<_RejectEventModal> {
  late TextEditingController _remarksController;
  late String _selectedReason;

  @override
  void initState() {
    super.initState();
    _remarksController = TextEditingController();
    _selectedReason = widget.selectedReason;
  }

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: widget.screenWidth * 0.04,
        right: widget.screenWidth * 0.04,
        bottom: MediaQuery.of(context).viewInsets.bottom +
            widget.screenHeight * 0.02,
        top: widget.screenHeight * 0.08,
      ),
      child: Container(
        padding: EdgeInsets.all(widget.screenWidth * 0.05),
        decoration: BoxDecoration(
          color: const Color(0xFF3E3E3E),
          borderRadius: BorderRadius.circular(28.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Center(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      padding: EdgeInsets.all(widget.screenWidth * 0.02),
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
                    'Reject Event',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: widget.screenWidth * 0.06,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                SizedBox(width: 48.w),
              ],
            ),
            SizedBox(height: widget.screenHeight * 0.01),
            Center(
              child: Text(
                "Please tell us why you're cancelling this event",
                style: TextStyle(
                  color: Colors.grey[300],
                  fontSize: widget.screenWidth * 0.04,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            SizedBox(height: widget.screenHeight * 0.03),
            ...widget.reasons.map(
              (reason) {
                final isSelected = _selectedReason == reason['value'];
                return Padding(
                  padding: EdgeInsets.only(bottom: widget.screenHeight * 0.015),
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedReason = reason['value']!;
                      });
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 26.w,
                          height: 26.h,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 2,
                            ),
                          ),
                          child: Center(
                            child: Container(
                              width: 14.w,
                              height: 14.h,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? Colors.white
                                    : Colors.transparent,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: widget.screenWidth * 0.03),
                        Expanded(
                          child: Text(
                            reason['label']!,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: widget.screenWidth * 0.04,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            if (_selectedReason == 'other') ...[
              SizedBox(height: widget.screenHeight * 0.02),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.screenWidth * 0.03,
                ),
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(
                    color: Colors.grey[600]!,
                  ),
                ),
                child: TextField(
                  controller: _remarksController,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Type your reason here...',
                    hintStyle: TextStyle(color: Colors.grey),
                  ),
                ),
              ),
            ],
            SizedBox(height: widget.screenHeight * 0.03),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white, width: 2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30.r),
                      ),
                    ),
                    child: Text(
                      'Back',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: widget.screenWidth * 0.045,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: widget.screenWidth * 0.04),
                Expanded(
                  child: GradientButton(
                    onPressed: widget.onReject,
                    borderRadius: 22,
                    padding: EdgeInsets.symmetric(
                      vertical: widget.screenHeight * 0.015,
                    ),
                    child: Text(
                      'Submit',
                      style: TextStyle(
                        color: Color(0xFF131313),
                        fontSize: widget.screenWidth * 0.045,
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
  }
}
