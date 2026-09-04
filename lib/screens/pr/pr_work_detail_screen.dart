import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/chat/chat_screen.dart';
import 'package:house_of_talent/services/local_storage_service.dart';
import 'package:house_of_talent/services/order_services.dart';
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

class _PRWorkDetailScreenState extends State<PRWorkDetailScreen> {
  bool _isExpanded = false;
  bool _allowPrChat = false;
  bool _isLoadingAllowPrChat = true;

  @override
  void initState() {
    super.initState();
    _fetchAllowPrChatStatus();
  }

  int? _currentOrderId() {
    final raw = widget.orderData?['id'] ?? widget.orderData?['order_id'];
    if (raw is int) return raw;
    if (raw is String) return int.tryParse(raw);
    return null;
  }

  bool _isAllowPrChatEnabled(Map<String, dynamic>? order) {
    if (order == null || !order.containsKey('allow_pr_chat')) {
      return true;
    }
    return order['allow_pr_chat'] == true;
  }

  Future<void> _fetchAllowPrChatStatus() async {
    final orderId = _currentOrderId();
    if (orderId == null) {
      if (mounted) {
        setState(() {
          _allowPrChat = _isAllowPrChatEnabled(widget.orderData);
          _isLoadingAllowPrChat = false;
        });
      }
      return;
    }

    try {
      final prId = await LocalStorageService.getCurrentPRID();
      if (prId == null) {
        if (mounted) setState(() => _isLoadingAllowPrChat = false);
        return;
      }

      final response = await OrderServices.getAllPROrdersByPrId(prId);
      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        final dataList = decoded['result']?['data'] as List<dynamic>? ?? [];

        Map<String, dynamic>? matchedOrder;
        for (final item in dataList) {
          if (item is! Map) continue;
          final order = Map<String, dynamic>.from(item);
          final dynamic idRaw = order['id'] ?? order['order_id'];
          final int? id = idRaw is int
              ? idRaw
              : int.tryParse(idRaw?.toString() ?? '');
          if (id == orderId) {
            matchedOrder = order;
            break;
          }
        }

        setState(() {
          _allowPrChat = _isAllowPrChatEnabled(
            matchedOrder ?? widget.orderData,
          );
          _isLoadingAllowPrChat = false;
        });
        return;
      }
    } catch (e) {
      print('Error fetching allow_pr_chat status: $e');
    }

    if (mounted) {
      setState(() {
        _allowPrChat = _isAllowPrChatEnabled(widget.orderData);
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

          // Chat Section
          Container(
            margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            padding: EdgeInsets.all(screenWidth * 0.04),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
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
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          if (_allowPrChat)
                            _buildChatOption(
                              context: context,
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                              image: widget.orderData?['customer_profile_image'],
                              label: 'Customer',
                              onTap: () {
                                if (widget.orderData != null) {
                                  final orderId = widget.orderData!['id'] ??
                                      widget.orderData!['order_id'] ??
                                      0;
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => ChatScreen(
                                        orderId: orderId,
                                        contactName:
                                            widget.orderData!['customer_name'] ??
                                                'Customer',
                                        contactImage: widget
                                            .orderData?['customer_profile_image'],
                                        orderData: widget.orderData,
                                        senderType: 'pr',
                                        chatType: 'customer_pr',
                                      ),
                                    ),
                                  );
                                }
                              },
                            ),
                          // Talent Chat (Private PR-Talent chat)
                          _buildChatOption(
                            context: context,
                            screenWidth: screenWidth,
                            screenHeight: screenHeight,
                            image: widget.orderData?['talent_profile_image'],
                            label: 'Talent',
                            onTap: () {
                              if (widget.orderData != null) {
                                final orderId = widget.orderData!['id'] ??
                                    widget.orderData!['order_id'] ??
                                    0;
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => ChatScreen(
                                      orderId: orderId,
                                      contactName:
                                          widget.orderData!['talent_name'] ??
                                              'Talent',
                                      contactImage:
                                          widget.orderData?['talent_profile_image'],
                                      orderData: widget.orderData,
                                      senderType: 'pr',
                                      isPrivateChat:
                                          true, // Private chat between PR and Talent
                                      chatType: 'talent_pr',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
              ],
            ),
          ),

          // SizedBox(height: screenHeight * 0.02),

          // // Action Buttons
          // Padding(
          //   padding: EdgeInsets.all(screenWidth * 0.04),
          //   child: Row(
          //     children: [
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
          //     ],
          //   ),
          // ),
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
