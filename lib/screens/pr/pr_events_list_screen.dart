import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/order_model.dart';
import 'package:house_of_talent/screens/pr/pr_work_detail_screen.dart';
import 'package:house_of_talent/services/local_storage_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/widgets/shimmer_widgets.dart';
import 'package:house_of_talent/screens/chat/chat_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';

class PREventsListScreen extends StatefulWidget {
  const PREventsListScreen({super.key});

  @override
  State<PREventsListScreen> createState() => _PREventsListScreenState();
}

class _PREventsListScreenState extends State<PREventsListScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<OrderModel> _events = [];
  bool _isLoadingOrders = true;
  bool _hasOrdersError = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchPROrders();
  }

  /// Function to get all orders from API
  Future<void> _fetchPROrders() async {
    if (!mounted) return;

    setState(() {
      _isLoadingOrders = true;
      _hasOrdersError = false;
    });

    try {
      final prID = await LocalStorageService.getCurrentPRID();

      if (prID == null) {
        throw Exception('PR ID not found');
      }

      // Fetch all orders assigned to this PR via publicrelation_id.
      final response = await OrderServices.getAllPROrdersByPrId(prID);

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        final dataList = decoded['result']['data'] as List<dynamic>? ?? [];

        if (dataList.isEmpty) {
          setState(() {
            _events = [];
            _isLoadingOrders = false;
          });
          return;
        }

        final allOrders = dataList
            .whereType<Map<String, dynamic>>()
            .map((e) => OrderModel.fromJson(e))
            .toList();

        // Split into "Request" and "Not Interested" tabs based on status/system_label
        final List<OrderModel> requestEvents = [];
        final List<OrderModel> notInterestedEvents = [];

        for (final order in allOrders) {
          final status = order.statusSystemLabel.toLowerCase();
          if (status == 'not interested' || status == 'declined') {
            notInterestedEvents.add(order);
          } else {
            requestEvents.add(order);
          }
        }

        if (!mounted) return;
        setState(() {
          _events = requestEvents;
          _isLoadingOrders = false;
        });
      } else {
        throw Exception("Failed to load orders");
      }
    } catch (e) {
      print("Error fetching PR orders: $e");
      if (!mounted) return;
      setState(() {
        _hasOrdersError = true;
        _isLoadingOrders = false;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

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
      ),
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: _buildEventsList(_events, screenWidth, screenHeight),
        ),
      ),
    );
  }

  Widget _buildEventsList(
      List<OrderModel> events, double screenWidth, double screenHeight) {
    if (_isLoadingOrders) {
      return ListView.builder(
        padding: EdgeInsets.all(screenWidth * 0.04),
        itemCount: 3, // Show 3 shimmer cards
        itemBuilder: (context, index) {
          return EventCardShimmer(
            screenWidth: screenWidth,
            screenHeight: screenHeight,
          );
        },
      );
    }

    if (_hasOrdersError) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Error loading orders',
              style: TextStyle(
                color: Colors.white.withOpacity(0.6),
                fontSize: screenWidth * 0.04,
              ),
              textScaler: const TextScaler.linear(1.0),
            ),
            SizedBox(height: screenHeight * 0.02),
            GradientButton(
              onPressed: _fetchPROrders,
              borderRadius: 20,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (events.isEmpty) {
      return Center(
        child: Text(
          'No events found',
          style: TextStyle(
            color: Colors.white.withOpacity(0.6),
            fontSize: screenWidth * 0.04,
          ),
          textScaler: const TextScaler.linear(1.0),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchPROrders,
      color: Colors.white,
      child: ListView.builder(
        padding: EdgeInsets.all(screenWidth * 0.04),
        itemCount: events.length,
        itemBuilder: (context, index) {
          final order = events[index];

          // Format date
          String formattedDate = order.eventDate;
          try {
            final date = DateTime.parse(order.eventDate);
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
            formattedDate =
                '${months[date.month - 1]} ${date.day}, ${date.year}';
          } catch (e) {
            // Keep original format if parsing fails
          }

          return _buildEventCard(
            context: context,
            order: order,
            customerName: order.customerName,
            customerImage: '',
            eventTitle: order.name,
            eventDate: formattedDate,
            price: '₹${order.price}',
            talentName: order.talentName,
            talentImage: '',
            talentLabel: 'Talent',
            screenWidth: screenWidth,
            screenHeight: screenHeight,
          );
        },
      ),
    );
  }

  Widget _buildEventCard({
    required BuildContext context,
    required OrderModel order,
    required String customerName,
    required String customerImage,
    required String eventTitle,
    required String eventDate,
    required String price,
    required String talentName,
    required String talentImage,
    required String talentLabel,
    required double screenWidth,
    required double screenHeight,
  }) {
    return GestureDetector(
      onTap: () {
        // Convert OrderModel to Map for navigation
        final orderData = order.toMap();

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PRWorkDetailScreen(
              orderData: orderData,
            ),
          ),
        );
      },
      child: Container(
        margin: EdgeInsets.only(bottom: screenHeight * 0.02),
        padding: EdgeInsets.all(screenWidth * 0.04),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(screenWidth * 0.04),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Section: Customer Info and Price
            Row(
              children: [
                // Customer Profile Image
                ProfileImageWidget(
                  imageUrl: customerImage,
                  size: screenWidth * 0.12,
                ),
                SizedBox(width: screenWidth * 0.03),
                // Customer Name and Event Title
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        customerName,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: screenWidth * 0.035,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      SizedBox(height: screenHeight * 0.005),
                      Text(
                        eventTitle,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.045,
                          fontWeight: FontWeight.w600,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: screenHeight * 0.005),
                      GradientColorize(
                        child: Text(
                          eventDate,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.04,
                            fontWeight: FontWeight.w500,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ),
                    ],
                  ),
                ),
                GradientColorize(
                  child: Text(
                    price,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: screenWidth * 0.05,
                      fontWeight: FontWeight.bold,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                ),
              ],
            ),

            SizedBox(height: screenHeight * 0.015),

            // Divider
            Container(
              height: 1,
              color: Colors.white.withOpacity(0.1),
            ),

            SizedBox(height: screenHeight * 0.015),

            // Chat Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                // Customer Chat
                _buildChatOption(
                  context: context,
                  screenWidth: screenWidth,
                  screenHeight: screenHeight,
                  image: customerImage,
                  label: 'Customer',
                  onTap: () {
                    final orderData = order.toMap();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatScreen(
                          orderId: order.orderId,
                          contactName: customerName,
                          contactImage: customerImage,
                          orderData: orderData,
                          senderType: 'pr',
                        ),
                      ),
                    );
                  },
                ),
                // Talent Chat (Private PR-Talent chat)
                _buildChatOption(
                  context: context,
                  screenWidth: screenWidth,
                  screenHeight: screenHeight,
                  image: talentImage,
                  label: 'Talent',
                  onTap: () {
                    final orderData = order.toMap();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatScreen(
                          orderId: order.orderId,
                          contactName: talentName,
                          contactImage: talentImage,
                          orderData: orderData,
                          senderType: 'pr',
                          isPrivateChat:
                              true, // Private chat between PR and Talent
                          chatType: 'talent_pr',
                        ),
                      ),
                    );
                  },
                ),
                // // Group Chat
                // _buildChatOption(
                //   context: context,
                //   screenWidth: screenWidth,
                //   screenHeight: screenHeight,
                //   image: null,
                //   label: 'Group',
                //   isGroup: true,
                //   groupImages: [customerImage, talentImage],
                //   onTap: () {
                //     final orderData = order.toMap();
                //     Navigator.push(
                //       context,
                //       MaterialPageRoute(
                //         builder: (context) => PRGroupChatScreen(
                //           orderData: orderData,
                //         ),
                //       ),
                //     );
                //   },
                // ),
              ],
            ),
          ],
        ),
      ),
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
