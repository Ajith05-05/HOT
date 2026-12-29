import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/chat/chat_screen.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/notifications/notification_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';

class PRWorkDetailScreen extends StatefulWidget {
  final Map<String, dynamic>? orderData;

  const PRWorkDetailScreen({
    super.key,
    this.orderData,
  });

  @override
  State<PRWorkDetailScreen> createState() => _PRWorkDetailScreenState();
}

class _PRWorkDetailScreenState extends State<PRWorkDetailScreen>
    with WidgetsBindingObserver {
  late Map<String, dynamic> _orderData;
  bool _isExpanded = false;
  bool _allowPrChat = false;
  bool _isLoadingAllowPrChat = true;
  bool _isUpdatingPrStatus = false;
  StreamSubscription<int>? _orderRefreshSub;

  List<Map<String, dynamic>> get _prDetails {
    final value = _orderData['pr_details'];
    if (value is List) {
      return value.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    if (value is Map) return [Map<String, dynamic>.from(value)];
    return [];
  }

  Map<String, dynamic>? get _currentPrDetails {
    final currentPrId =
        (HiveStorageService.getPRId() ?? _orderData['publicrelation_id'])
            ?.toString();
    for (final entry in _prDetails) {
      if (entry['id'].toString() == currentPrId) return entry;
    }
    return _prDetails.isNotEmpty ? _prDetails.first : null;
  }

  String get _prRequestStatus =>
      (_currentPrDetails?['status'] ?? '').toString().toLowerCase().trim();

  bool get _isPrAccepted =>
      _prRequestStatus == 'accept' || _prRequestStatus == 'accepted';

  bool get _isTalentInterested {
    final status =
        (_orderData['system_label'] ?? _orderData['status'] ?? '')
            .toString()
            .toLowerCase()
            .trim();
    return status == 'interested' ||
        status == 'payment requested' ||
        status == 'confirmed' ||
        status == 'event day' ||
        status == 'event completed';
  }

  bool get _showPrActions =>
      _prRequestStatus == 'requested' || _prRequestStatus == 'pending';

  bool get _hasFinalPrStatus =>
      _prRequestStatus == 'accept' ||
      _prRequestStatus == 'accepted' ||
      _prRequestStatus == 'denied';

  String get _finalPrStatusLabel =>
      _prRequestStatus == 'denied' ? 'Denied' : 'Accepted';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _orderData = Map<String, dynamic>.from(widget.orderData ?? {});
    _allowPrChat = _isAllowPrChatEnabled(_orderData);
    _fetchAllowPrChatStatus();
    _orderRefreshSub =
        PushNotificationService.orderRefreshStream.listen((affectedId) {
      if (!mounted) return;
      final currentOrderId = _currentOrderId();
      final currentEventId =
          int.tryParse(_orderData['event_id']?.toString() ?? '');
      if ((currentOrderId != null && affectedId == currentOrderId) ||
          (currentEventId != null && affectedId == currentEventId)) {
        _fetchAllowPrChatStatus();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _fetchAllowPrChatStatus();
    }
  }

  @override
  void dispose() {
    _orderRefreshSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _updatePrStatus(String status) async {
    if (_isUpdatingPrStatus) return;
    final orderId = _currentOrderId();
    final prDetails = _currentPrDetails;
    final prId = prDetails != null
        ? int.tryParse(prDetails['id']?.toString() ?? '')
        : int.tryParse(_orderData['publicrelation_id']?.toString() ?? '');
    if (orderId == null || prId == null) return;

    setState(() => _isUpdatingPrStatus = true);
    try {
      final response = await OrderServices.updatePROrderStatus(
        orderId,
        prId,
        status,
        existingPrDetails: _prDetails,
      );
      if (!mounted) return;
      if (response.statusCode == 200 || response.statusCode == 201) {
        setState(() {
          final updatedDetails = _prDetails
              .where((entry) => entry['id'].toString() != prId.toString())
              .toList();
          updatedDetails.add({'id': prId, 'status': status});
          _orderData['pr_details'] = updatedDetails;
          _isUpdatingPrStatus = false;
        });
        final bool isAccepted = status == 'accept' || status == 'accepted';
        final int? talentId = int.tryParse(
          (_orderData['product_id'] ?? _orderData['talent_id'])?.toString() ??
              '',
        );
        final int? eventId = int.tryParse(
          _orderData['event_id']?.toString() ?? '',
        );
        final String eventName =
            (_orderData['user_event_name'] ?? _orderData['name'] ?? 'Event')
                .toString();
        final String prName =
            (HiveStorageService.getName() ?? 'PR Manager').toString().trim();
        final String prImage =
            (HiveStorageService.getProfileImage() ?? '').toString().trim();

        if (talentId != null && talentId > 0) {
          if (isAccepted) {
            await _addTalentToPrMyTalents(talentId);
          }
          await EventNotificationService.sendPRStatusResponseNotificationToTalent(
            talentId: talentId,
            orderId: orderId,
            eventId: eventId,
            eventName: eventName,
            isAccepted: isAccepted,
            prName: prName,
            senderImage: prImage,
          );
        }

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAccepted
                  ? 'PR request accepted successfully'
                  : 'PR request denied successfully',
            ),
          ),
        );
      } else {
        setState(() => _isUpdatingPrStatus = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isUpdatingPrStatus = false);
    }
  }

  /// Adds the accepted talent to the logged-in PR's `my_talents` list if not
  /// already present, and notifies `PRWorkScreen` to refresh its My Talents
  /// count and roster.
  Future<void> _addTalentToPrMyTalents(int talentProductId) async {
    try {
      final phoneNumber = HiveStorageService.getPhoneNumber();
      if (phoneNumber == null || phoneNumber.isEmpty) return;

      final response =
          await UserServices.getUserDetailsByPhoneNumber(phoneNumber);
      final decoded = jsonDecode(response.body);
      final data = decoded['result']?['data'];
      if (decoded['success'] != 1 || data is! List || data.isEmpty) return;

      final currentUserId = HiveStorageService.getUserId();
      Map<String, dynamic>? prDoc;
      for (final item in data) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        if (currentUserId != null &&
            map['id']?.toString() == currentUserId.toString()) {
          prDoc = map;
          break;
        }
        if ((map['business_type'] ?? '').toString().toLowerCase().trim() ==
            'pr') {
          prDoc ??= map;
        }
      }
      prDoc ??= data.first is Map
          ? Map<String, dynamic>.from(data.first as Map)
          : null;
      if (prDoc == null) return;

      final int? prUserDocId =
          int.tryParse(prDoc['id']?.toString() ?? '') ?? currentUserId;
      if (prUserDocId == null || prUserDocId <= 0) return;

      final rawTalents = prDoc['my_talents'];
      final List<Map<String, dynamic>> currentMyTalents = [];
      if (rawTalents is List) {
        for (final item in rawTalents) {
          if (item is Map) {
            currentMyTalents.add(Map<String, dynamic>.from(item));
          } else if (item is int) {
            currentMyTalents.add({'talent_id': item, 'customer_id': 0});
          }
        }
      }

      final bool alreadyPresent = currentMyTalents.any(
        (entry) =>
            entry['talent_id']?.toString() == talentProductId.toString(),
      );
      if (alreadyPresent) {
        PushNotificationService.notifyPrTalentsUpdated();
        return;
      }

      final int? talentCustomerId =
          await EventNotificationService.resolveCustomerIdByTalentProductId(
        talentProductId,
      );

      currentMyTalents.add({
        'talent_id': talentProductId,
        'customer_id': talentCustomerId ?? 0,
      });

      final updateResponse = await UserServices.updateUserDetails(
        payload: {'my_talents': currentMyTalents},
        userId: prUserDocId,
      );
      final updateData = jsonDecode(updateResponse.body);
      if (updateData['success'] == 1) {
        PushNotificationService.notifyPrTalentsUpdated();
      }
    } catch (e) {
      debugPrint('Error adding talent to PR my_talents: $e');
    }
  }

  int? _currentOrderId() {
    final raw = widget.orderData?['id'] ?? widget.orderData?['order_id'];
    if (raw is int) return raw;
    if (raw is String) return int.tryParse(raw);
    return null;
  }

  bool _isAllowPrChatEnabled(Map<String, dynamic>? order) {
    if (order == null) return false;
    return order['allow_pr_chat'] == true;
  }

  Future<void> _fetchAllowPrChatStatus() async {
    final orderId = _currentOrderId();
    if (orderId == null) {
      if (mounted) {
        setState(() {
          _allowPrChat = _isAllowPrChatEnabled(_orderData);
          _isLoadingAllowPrChat = false;
        });
      }
      return;
    }

    try {
      final response = await OrderServices.getOrderById(orderId);
      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        final dataList = decoded['result']?['data'] as List<dynamic>? ?? [];
        if (dataList.isNotEmpty && dataList.first is Map) {
          final freshOrder = Map<String, dynamic>.from(dataList.first as Map);
          setState(() {
            _orderData = {
              ..._orderData,
              ...freshOrder,
            };
            _allowPrChat = _isAllowPrChatEnabled(_orderData);
            _isLoadingAllowPrChat = false;
          });
          return;
        }
      }
    } catch (e) {
      print('Error fetching allow_pr_chat status: $e');
    }

    if (mounted) {
      setState(() {
        _allowPrChat = _isAllowPrChatEnabled(_orderData);
        _isLoadingAllowPrChat = false;
      });
    }
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return 'N/A';
    try {
      final date = DateTime.parse(dateStr);
      final months = [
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
        'December'
      ];
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      return dateStr;
    }
  }

  String _formatShortDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return 'N/A';
    try {
      final date = DateTime.parse(dateStr);
      final months = [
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
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      return dateStr;
    }
  }

  String _getEventTime() {
    if (widget.orderData == null) return 'N/A';
    final forms = widget.orderData!['forms'];
    if (forms != null && forms is List && forms.isNotEmpty) {
      final eventTime = forms[0]['event_time'];
      return eventTime ?? 'N/A';
    }
    return 'N/A';
  }

  String _getEventLocation() {
    if (widget.orderData == null) return 'N/A';
    final forms = widget.orderData!['forms'];
    if (forms != null && forms is List && forms.isNotEmpty) {
      final address = forms[0]['address'];
      return address ?? 'N/A';
    }
    return 'N/A';
  }

  String _getAboutEvent() {
    if (widget.orderData == null) return 'No description available';
    final forms = widget.orderData!['forms'];
    if (forms != null && forms is List && forms.isNotEmpty) {
      final about = forms[0]['about_event'];
      return about ?? 'No description available';
    }
    return 'No description available';
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: EdgeInsets.all(screenWidth * 0.04),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Back Button
                    Center(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: EdgeInsets.all(screenWidth * 0.03),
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
                    ),
                    // Menu Icon
                    Icon(
                      Icons.more_vert,
                      color: Colors.white,
                      size: screenWidth * 0.07,
                    ),
                  ],
                ),
              ),

              // Content - Direct scrollable view
              Expanded(
                child: _buildRequestTab(screenWidth, screenHeight),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRequestTab(double screenWidth, double screenHeight) {
    return SingleChildScrollView(
      child: Column(
        children: [
          // Customer Info Card
          Container(
            margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            padding: EdgeInsets.all(screenWidth * 0.04),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(screenWidth * 0.04),
            ),
            child: Row(
              children: [
                ProfileImageWidget(
                  imageUrl: widget.orderData?['customer_profile_image'],
                  size: screenWidth * 0.15,
                ),
                SizedBox(width: screenWidth * 0.03),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.orderData?['customer_name'] ?? 'Customer Name',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.05,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      SizedBox(height: screenHeight * 0.005),
                      Text(
                        widget.orderData?['user_event_name'] ?? 'Event Name',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: screenWidth * 0.04,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      SizedBox(height: screenHeight * 0.005),
                      Text(
                        _formatShortDate(widget.orderData?['event_date']),
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.6),
                          fontSize: screenWidth * 0.035,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: screenHeight * 0.02),

          // Event Details Card
          Container(
            margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            padding: EdgeInsets.all(screenWidth * 0.04),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(screenWidth * 0.04),
            ),
            child: Column(
              children: [
                _buildDetailRow(
                  label: 'Event type',
                  value: widget.orderData?['event_categories_name'] ?? 'N/A',
                  screenWidth: screenWidth,
                  screenHeight: screenHeight,
                ),
                SizedBox(height: screenHeight * 0.02),
                _buildDetailRow(
                  label: 'Date',
                  value: _formatDate(widget.orderData?['event_date']),
                  screenWidth: screenWidth,
                  screenHeight: screenHeight,
                ),
                SizedBox(height: screenHeight * 0.02),
                _buildDetailRow(
                  label: 'Time',
                  value: _getEventTime(),
                  screenWidth: screenWidth,
                  screenHeight: screenHeight,
                ),
                SizedBox(height: screenHeight * 0.02),
                _buildDetailRow(
                  label: 'Location',
                  value: _getEventLocation(),
                  screenWidth: screenWidth,
                  screenHeight: screenHeight,
                ),
                SizedBox(height: screenHeight * 0.02),
                _buildDetailRow(
                  label: 'Payment',
                  value: '₹${widget.orderData?['talent_price'] ?? 0}',
                  screenWidth: screenWidth,
                  screenHeight: screenHeight,
                ),
              ],
            ),
          ),

          SizedBox(height: screenHeight * 0.02),

          // Description Card
          Container(
            width: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            padding: EdgeInsets.all(screenWidth * 0.04),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(screenWidth * 0.04),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isExpanded
                      ? _getAboutEvent()
                      : (_getAboutEvent().length > 150
                          ? '${_getAboutEvent().substring(0, 150)}...'
                          : _getAboutEvent()),
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: screenWidth * 0.035,
                    height: 1.5,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _isExpanded = !_isExpanded;
                    });
                  },
                  child: Text(
                    _isExpanded ? ' Less' : ' More',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: screenWidth * 0.035,
                      fontWeight: FontWeight.bold,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: screenHeight * 0.02),

          // Chat Section:
          // - Hidden until PR accepts the request.
          // - Once PR accepts, stays locked until Talent clicks Interested.
          // - Once Talent is Interested: Talent chat unlocks; Customer chat
          //   shows ONLY when Talent also enables allow_pr_chat.
          if (_isPrAccepted)
            Container(
              margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
              padding: EdgeInsets.all(screenWidth * 0.04),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(screenWidth * 0.04),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GradientColorize(
                    child: Text(
                      'Chat',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.05,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ),
                  SizedBox(height: screenHeight * 0.02),
                  _isLoadingAllowPrChat
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: GradientCircularProgressIndicator(),
                          ),
                        )
                      : !_isTalentInterested
                          ? Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.lock_outline_rounded,
                                    color: Color(0xFFFE931E),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Chat will unlock once the talent marks this event as Interested.',
                                      style: TextStyle(
                                        color: Colors.white
                                            .withValues(alpha: 0.78),
                                        fontSize: 13,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Builder(
                              builder: (context) {
                                final customerId = _orderData['customer_id'];
                                final prId = _orderData['publicrelation_id'];
                                final forms = _orderData['forms'];
                                final formMap = (forms is List &&
                                        forms.isNotEmpty &&
                                        forms.first is Map)
                                    ? Map<String, dynamic>.from(
                                        forms.first as Map)
                                    : (forms is Map
                                        ? Map<String, dynamic>.from(forms)
                                        : null);
                                final bool isTwoWayPrOrder =
                                    (customerId != null &&
                                            prId != null &&
                                            customerId.toString() ==
                                                prId.toString()) ||
                                        formMap?['created_by_pr'] == true ||
                                        formMap?['is_two_way_communication'] ==
                                            true;

                                return Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    if (_allowPrChat && !isTwoWayPrOrder)
                                      _buildChatOption(
                                        context: context,
                                        screenWidth: screenWidth,
                                        screenHeight: screenHeight,
                                        image: _orderData[
                                            'customer_profile_image'],
                                        label: 'Customer',
                                        onTap: () {
                                          final orderId = _currentOrderId() ?? 0;
                                          if (orderId <= 0) return;
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => ChatScreen(
                                                orderId: orderId,
                                                contactName: _orderData[
                                                        'customer_name'] ??
                                                    'Customer',
                                                contactImage: _orderData[
                                                    'customer_profile_image'],
                                                orderData: _orderData,
                                                senderType: 'pr',
                                                chatType: 'customer_pr',
                                              ),
                                            ),
                                          ).then((_) {
                                            if (mounted) {
                                              _fetchAllowPrChatStatus();
                                            }
                                          });
                                        },
                                      ),
                                    // Talent Chat (Private PR-Talent chat)
                                    _buildChatOption(
                                      context: context,
                                      screenWidth: screenWidth,
                                      screenHeight: screenHeight,
                                      image:
                                          _orderData['talent_profile_image'],
                                      label: 'Talent',
                                      onTap: () {
                                        final orderId = _currentOrderId() ?? 0;
                                        if (orderId <= 0) return;
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => ChatScreen(
                                              orderId: orderId,
                                              contactName:
                                                  _orderData['talent_name'] ??
                                                      'Talent',
                                              contactImage: _orderData[
                                                  'talent_profile_image'],
                                              orderData: _orderData,
                                              senderType: 'pr',
                                              isPrivateChat:
                                                  true, // Private chat between PR and Talent
                                              chatType: 'talent_pr',
                                            ),
                                          ),
                                        ).then((_) {
                                          if (mounted) {
                                            _fetchAllowPrChatStatus();
                                          }
                                        });
                                      },
                                    ),
                                  ],
                                );
                              },
                            ),
                ],
              ),
            ),

          if (_showPrActions || _hasFinalPrStatus)
            Padding(
              padding: EdgeInsets.all(screenWidth * 0.04),
              child: Row(
                children: [
                  if (_hasFinalPrStatus)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: null,
                        child: Text(_finalPrStatusLabel),
                      ),
                    ),
                  if (_showPrActions) ...[
                    //       // Reject Button
                    //       Expanded(
                    //         child: GestureDetector(
                    //           onTap: () {
                    //             // Handle reject action
                    //           },
                    //           child: Container(
                    //             padding:
                    //                 EdgeInsets.symmetric(vertical: screenWidth * 0.04),
                    //             decoration: BoxDecoration(
                    //               color: Colors.transparent,
                    //               border: Border.all(color: Colors.white, width: 2),
                    //               borderRadius: BorderRadius.circular(screenWidth * 0.08),
                    //             ),
                    //             child: Center(
                    //               child: Text(
                    //                 'Reject',
                    //                 style: TextStyle(
                    //                   color: Colors.white,
                    //                   fontSize: screenWidth * 0.045,
                    //                   fontWeight: FontWeight.w600,
                    //                 ),
                    //                 textScaler: const TextScaler.linear(1.0),
                    //               ),
                    //             ),
                    //           ),
                    //         ),
                    //       ),
                    //       SizedBox(width: screenWidth * 0.04),
                    //       // Accept Button
                    //       Expanded(
                    //         child: GestureDetector(
                    //           onTap: () {
                    //             // Handle accept action
                    //           },
                    //           child: Container(
                    //             padding:
                    //                 EdgeInsets.symmetric(vertical: screenWidth * 0.04),
                    //             decoration: BoxDecoration(
                    //               color: const Color(0xFF00C853),
                    //               borderRadius: BorderRadius.circular(screenWidth * 0.08),
                    //             ),
                    //             child: Center(
                    //               child: Text(
                    //                 'Accept',
                    //                 style: TextStyle(
                    //                   color: Colors.white,
                    //                   fontSize: screenWidth * 0.045,
                    //                   fontWeight: FontWeight.w600,
                    //                 ),
                    //                 textScaler: const TextScaler.linear(1.0),
                    //               ),
                    //             ),
                    //           ),
                    //         ),
                    //       ),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isUpdatingPrStatus
                            ? null
                            : () => _updatePrStatus('denied'),
                        child: const Text('Denied'),
                      ),
                    ),
                    SizedBox(width: screenWidth * 0.04),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isUpdatingPrStatus
                            ? null
                            : () => _updatePrStatus('accept'),
                        child: const Text('Accept'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDetailRow({
    required String label,
    required String value,
    required double screenWidth,
    required double screenHeight,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: screenWidth * 0.25,
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: screenWidth * 0.035,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ),
        Expanded(
          child: GradientColorize(
            child: Text(
              value,
              style: TextStyle(
                color: Colors.white,
                fontSize: screenWidth * 0.04,
                fontWeight: FontWeight.w600,
              ),
              textScaler: const TextScaler.linear(1.0),
              textAlign: TextAlign.right,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChatOption({
    required BuildContext context,
    required double screenWidth,
    required double screenHeight,
    String? image,
    required String label,
    bool isGroup = false,
    List<String?>? groupImages,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          // Profile image or group images
          if (isGroup && groupImages != null)
            SizedBox(
              width: screenWidth * 0.15,
              height: screenWidth * 0.15,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: screenWidth * 0.02,
                    child: ProfileImageWidget(
                      imageUrl: groupImages[0],
                      size: screenWidth * 0.1,
                      borderColor: const Color(0xFF1A1A1A),
                      borderWidth: 2,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: ProfileImageWidget(
                      imageUrl: groupImages.length > 1 ? groupImages[1] : null,
                      size: screenWidth * 0.1,
                      borderColor: const Color(0xFF1A1A1A),
                      borderWidth: 2,
                    ),
                  ),
                ],
              ),
            )
          else
            ProfileImageWidget(
              imageUrl: image,
              size: screenWidth * 0.12,
            ),
          SizedBox(height: screenHeight * 0.008),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withOpacity(0.9),
              fontSize: screenWidth * 0.032,
              fontWeight: FontWeight.w500,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ],
      ),
    );
  }
}
