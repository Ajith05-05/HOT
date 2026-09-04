import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/order_model.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';
import 'package:house_of_talent/screens/pr/my_talent_works.dart';
import 'package:house_of_talent/screens/pr/pr_work_detail_screen.dart';
import 'package:house_of_talent/screens/pr/pr_events_list_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/local_storage_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/widgets/shimmer_widgets.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class PRWorkScreen extends ConsumerStatefulWidget {
  const PRWorkScreen({super.key});

  @override
  ConsumerState<PRWorkScreen> createState() => _PRWorkScreenState();
}

class _PRWorkScreenState extends ConsumerState<PRWorkScreen> {
  String _selectedFilter = 'All';
  List<OrderModel> _upcomingEvents = [];
  bool _isLoadingOrders = true;
  bool _hasOrdersError = false;
  int _activeBookingCount = 0;
  int _pastBookingCount = 0;
  int _myTalentsCount = 0;

  @override
  void initState() {
    super.initState();
    _fetchPROrders();
    getTalentsFromId();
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

      // Fetch all orders that are assigned to this PR via publicrelation_id.
      final response = await OrderServices.getAllPROrdersByPrId(prID);

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        final dataList = decoded['result']['data'] as List<dynamic>? ?? [];

        if (dataList.isEmpty) {
          setState(() {
            _upcomingEvents = [];
            _activeBookingCount = 0;
            _pastBookingCount = 0;
            _isLoadingOrders = false;
          });
          return;
        }

        final allOrders = dataList
            .whereType<Map<String, dynamic>>()
            .map((e) => OrderModel.fromJson(e))
            .toList();

        // Calculate stats from orders
        int activeBooking = 0;
        int pastBooking = 0;
        Set<int> uniqueTalents = {};

        for (var order in allOrders) {
          if (_isEventCompleted(order)) {
            pastBooking++;
          } else {
            activeBooking++;
          }

          if (order.talentId > 0) {
            uniqueTalents.add(order.talentId);
          }
        }

        setState(() {
          _upcomingEvents = allOrders;
          _activeBookingCount = activeBooking;
          _pastBookingCount = pastBooking;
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
        _activeBookingCount = 0;
        _pastBookingCount = 0;
        _isLoadingOrders = false;
      });
    }
  }

  bool _sortByOrderIdAsc = false;
  bool _sortByOrderIdDesc = false;
  bool loading = true;
  List<int> myTalentList = [];

  Map<int, int> talentCustomerMap = {};
  Future<void> getTalentsFromId() async {
    try {
      if (HiveStorageService.getBusinessType() == 'pr') {
        final phoneNumber = HiveStorageService.getPhoneNumber();

        final response =
            await UserServices.getUserDetailsByPhoneNumber(phoneNumber!);

        final responseData = jsonDecode(response.body);

        if (responseData['success'] == 1 &&
            responseData['status_code'] == 200 &&
            responseData['result'] != null) {
          final result = responseData['result'];
          final data = result['data'];

          if (data is List && data.isNotEmpty) {
            final firstItem = data.first;

            if (firstItem is Map<String, dynamic>) {
              final rawTalents = firstItem['my_talents'];

              if (rawTalents is List) {
                for (var item in rawTalents) {
                  if (item is Map<String, dynamic>) {
                    final talentId = int.tryParse('${item['talent_id']}');
                    final customerId = int.tryParse('${item['customer_id']}');

                    if (talentId != null && customerId != null) {
                      talentCustomerMap[talentId] = customerId;
                    }
                  }
                }
              }
            }
          }
        }
      }

      if (talentCustomerMap.isNotEmpty) {
        await ref.read(getTalentsProvider.notifier).getTalents(
              talentCustomerMap: talentCustomerMap,
            );
      } else {
        ref.read(getTalentsProvider.notifier).clearTalents();
      }
    } catch (e) {
      debugPrint("Error in getTalentsFromId: $e");
    }

    if (mounted) {
      setState(() {
        loading = false;
        _myTalentsCount = talentCustomerMap.length;
      });
    }
  }

  Widget _gradientText(
    String text, {
    required TextStyle style,
    TextScaler textScaler = const TextScaler.linear(1.0),
  }) {
    return Text(
      text,
      style: style.copyWith(color: Colors.white),
      textScaler: textScaler,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final filteredEvents = _getFilteredEvents();

    return Scaffold(
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          // Scrollable content
          RefreshIndicator(
            onRefresh: _fetchPROrders,
            color: Colors.white,
            child: SafeArea(
              top: false,
              child: CustomScrollView(
                slivers: [
                  // Subtitle
                  SliverToBoxAdapter(
                    child: Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                      child: Text(
                        'Manage all your event requests from customers',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: screenWidth * 0.04,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                  ),

                  SliverToBoxAdapter(
                    child: SizedBox(height: screenHeight * 0.025),
                  ),

                  // Stats Cards
                  SliverToBoxAdapter(
                    child: Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                      child: Row(
                        children: [
                          // Active Booking Card
                          Expanded(
                            child: _buildStatCard(
                              number: '$_activeBookingCount',
                              label: 'Active\nbooking',
                              backgroundColor: const Color(0xFF131313),
                              useGradientBorder: true,
                            ),
                          ),
                          SizedBox(width: screenWidth * 0.02),
                          // Pending Request Card
                          Expanded(
                            child: _buildStatCard(
                              number: '$_pastBookingCount',
                              label: 'Past\nbooking',
                              backgroundColor: Colors.white.withOpacity(0.15),
                            ),
                          ),
                          SizedBox(width: screenWidth * 0.02),
                          // My Talents Card
                          Expanded(
                            child: _buildStatCard(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const MyTalentsScreen(),
                                  ),
                                );
                              },
                              number: _myTalentsCount.toString(),
                              label: 'My\nTalents',
                              backgroundColor: Colors.white.withOpacity(0.15),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Upcoming Events Section Header
                  SliverToBoxAdapter(
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(0),
                          topRight: Radius.circular(0),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(screenWidth * 0.04),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Events',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenWidth * 0.06,
                                fontWeight: FontWeight.w600,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Filter Tabs
                  SliverToBoxAdapter(
                    child: Container(
                      color: Colors.transparent,
                      padding:
                          EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                      child: Row(
                        children: [
                          SelectableChip(
                            label: 'All',
                            isSelected: _selectedFilter == 'All',
                            onTap: () {
                              setState(() {
                                _selectedFilter = 'All';
                              });
                            },
                            padding: EdgeInsets.symmetric(
                              horizontal: screenWidth * 0.05,
                              vertical: screenWidth * 0.025,
                            ),
                          ),
                          SizedBox(width: screenWidth * 0.03),
                          SelectableChip(
                            label: 'Active',
                            isSelected: _selectedFilter == 'Active',
                            onTap: () {
                              setState(() {
                                _selectedFilter = 'Active';
                              });
                            },
                            padding: EdgeInsets.symmetric(
                              horizontal: screenWidth * 0.05,
                              vertical: screenWidth * 0.025,
                            ),
                          ),
                          SizedBox(width: screenWidth * 0.03),
                          SelectableChip(
                            label: 'Past Events',
                            isSelected: _selectedFilter == 'Past Events',
                            onTap: () {
                              setState(() {
                                _selectedFilter = 'Past Events';
                              });
                            },
                            padding: EdgeInsets.symmetric(
                              horizontal: screenWidth * 0.05,
                              vertical: screenWidth * 0.025,
                            ),
                          ),
                          const Spacer(),
                          // Sort Icon
                          InkWell(
                            onTap: () {
                              setState(() {
                                if (!_sortByOrderIdAsc && !_sortByOrderIdDesc) {
                                  _sortByOrderIdAsc = true;
                                } else if (_sortByOrderIdAsc) {
                                  _sortByOrderIdAsc = false;
                                  _sortByOrderIdDesc = true;
                                } else {
                                  _sortByOrderIdDesc = false;
                                }
                              });
                            },
                            child: Container(
                              width: screenWidth * 0.11,
                              height: screenWidth * 0.11,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.1),
                                borderRadius:
                                    BorderRadius.circular(screenWidth * 0.02),
                              ),
                              child: Icon(
                                _sortByOrderIdAsc
                                    ? Icons.arrow_upward
                                    : (_sortByOrderIdDesc
                                        ? Icons.arrow_downward
                                        : Icons.swap_vert),
                                color: Colors.white,
                                size: screenWidth * 0.06,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Dark background transition - starts covering gradient
                  SliverToBoxAdapter(
                    child: Container(
                      height: screenHeight * 0.02,
                      color: Colors.transparent,
                    ),
                  ), // Event Cards List
                  _isLoadingOrders
                      ? SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              return Container(
                                color: Colors.transparent,
                                padding: EdgeInsets.symmetric(
                                    horizontal: screenWidth * 0.04),
                                child: EventCardShimmer(
                                  screenWidth: screenWidth,
                                  screenHeight: screenHeight,
                                ),
                              );
                            },
                            childCount: 3, // Show 3 shimmer cards
                          ),
                        )
                      : _hasOrdersError
                          ? SliverFillRemaining(
                              hasScrollBody: false,
                              child: Container(
                                color: Colors.transparent,
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Error loading orders',
                                        style: TextStyle(
                                          color: const Color(0xFFF74626).withOpacity(0.7),
                                          fontSize: screenWidth * 0.04,
                                        ),
                                        textScaler:
                                            const TextScaler.linear(1.0),
                                      ),
                                      SizedBox(height: screenHeight * 0.02),
                                      GradientButton(
                                        onPressed: _fetchPROrders,
                                        borderRadius: 20,
                                        child: const Text('Retry'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          : filteredEvents.isEmpty
                              ? SliverFillRemaining(
                                  hasScrollBody: false,
                                  child: Container(
                                    color: Colors.transparent,
                                    child: Center(
                                      child: Text(
                                        'No ${_selectedFilter.toLowerCase()} events found',
                                        style: TextStyle(
                                          color: const Color(0xFFF74626).withOpacity(0.7),
                                          fontSize: screenWidth * 0.04,
                                        ),
                                        textScaler:
                                            const TextScaler.linear(1.0),
                                      ),
                                    ),
                                  ),
                                )
                              : SliverList(
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final order = filteredEvents[index];

                                      // Format date
                                      String formattedDate = order.eventDate;
                                      try {
                                        final date =
                                            DateTime.parse(order.eventDate);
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

                                      return Container(
                                        color: Colors.transparent,
                                        padding: EdgeInsets.symmetric(
                                            horizontal: screenWidth * 0.04),
                                        child: _buildEventCard(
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
                                        ),
                                      );
                                    },
                                    childCount: filteredEvents.length,
                                  ),
                                ),
                  // Bottom padding for floating button
                  SliverToBoxAdapter(
                    child: Container(
                      color: Colors.transparent,
                      height: screenHeight * 0.05,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Floating Action Button
          if (_upcomingEvents.isNotEmpty)
            Positioned(
              bottom: screenHeight * 0.03,
              left: 0,
              right: 0,
              child: Center(
                child: GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const PREventsListScreen(),
                      ),
                    );
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.rainbowAccent,
                      borderRadius: BorderRadius.circular(screenWidth * 0.08),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.25),
                          blurRadius: 12.r,
                          offset: Offset(0, 4.h),
                        ),
                      ],
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(screenWidth * 0.08),
                      ),
                      padding: EdgeInsets.symmetric(
                        vertical: screenWidth * 0.04,
                        horizontal: screenWidth * 0.06,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.list_alt,
                            color: Colors.white,
                            size: screenWidth * 0.05,
                          ),
                          SizedBox(width: screenWidth * 0.02),
                          Text(
                            'View All Events',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.04,
                              fontWeight: FontWeight.w600,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  bool _isEventCompleted(OrderModel order) {
    return order.statusSystemLabel.toLowerCase().trim() == 'event completed';
  }

  List<OrderModel> _getFilteredEvents() {
    final List<OrderModel> baseList;
    if (_selectedFilter == 'Past Events') {
      baseList = _upcomingEvents.where(_isEventCompleted).toList();
    } else if (_selectedFilter == 'Active') {
      baseList = _upcomingEvents.where((o) => !_isEventCompleted(o)).toList();
    } else {
      baseList = List<OrderModel>.from(_upcomingEvents);
    }

    if (_sortByOrderIdAsc) {
      baseList.sort((a, b) => a.orderId.compareTo(b.orderId));
    } else if (_sortByOrderIdDesc) {
      baseList.sort((a, b) => b.orderId.compareTo(a.orderId));
    }

    return baseList;
  }

  Widget _buildStatCard({
    required String number,
    required String label,
    required Color backgroundColor,
    void Function()? onTap,
    bool useGradientBorder = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth;
        final borderWidth = cardWidth * 0.02;
        final outerRadius = BorderRadius.circular(cardWidth * 0.15);
        final innerRadius =
            BorderRadius.circular((cardWidth * 0.15) - borderWidth);

        final card = Container(
          padding: EdgeInsets.only(left: cardWidth * 0.12),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: useGradientBorder ? innerRadius : outerRadius,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  number,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: cardWidth * 0.28.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              SizedBox(height: cardWidth * 0.05),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: cardWidth * 0.14.sp,
                  ),
                ),
              ),
            ],
          ),
        );

        return AspectRatio(
          aspectRatio: 1,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: outerRadius,
              child: useGradientBorder
                  ? Container(
                      padding: EdgeInsets.all(borderWidth),
                      decoration: BoxDecoration(
                        gradient: AppColors.rainbowGradient,
                        borderRadius: outerRadius,
                      ),
                      child: card,
                    )
                  : card,
            ),
          ),
        );
      },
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
                      _gradientText(
                        eventDate,
                        style: TextStyle(
                          fontSize: screenWidth * 0.04,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                // Price
                _gradientText(
                  price,
                  style: TextStyle(
                    fontSize: screenWidth * 0.05,
                    fontWeight: FontWeight.bold,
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

            // Bottom Section: Assigned Talent
            GestureDetector(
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
              child: Row(
                children: [
                  // Talent Profile Image
                  ProfileImageWidget(
                    imageUrl: talentImage,
                    size: screenWidth * 0.1,
                  ),
                  SizedBox(width: screenWidth * 0.03),
                  // Talent Name and Label
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          talentName,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.04,
                            fontWeight: FontWeight.w500,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                        Text(
                          talentLabel,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.5),
                            fontSize: screenWidth * 0.035,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ],
                    ),
                  ),
                  // Arrow Icon
                  Icon(
                    Icons.arrow_forward_ios,
                    color: Colors.white.withOpacity(0.5),
                    size: screenWidth * 0.05,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MyTalentsScreen extends ConsumerStatefulWidget {
  const MyTalentsScreen({super.key});

  @override
  ConsumerState<MyTalentsScreen> createState() => _MyTalentsScreenState();
}

class _MyTalentsScreenState extends ConsumerState<MyTalentsScreen> {
  bool loading = true;
  List<int> myTalentList = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(() => getTalentsFromId());
  }

  Future<void> getTalentsFromId() async {
    try {
      Map<int, int> talentCustomerMap = {};

      if (HiveStorageService.getBusinessType() == 'pr') {
        final phoneNumber = HiveStorageService.getPhoneNumber();

        final response =
            await UserServices.getUserDetailsByPhoneNumber(phoneNumber!);

        final responseData = jsonDecode(response.body);

        if (responseData['success'] == 1 &&
            responseData['status_code'] == 200 &&
            responseData['result'] != null) {
          final result = responseData['result'];
          final data = result['data'];

          if (data is List && data.isNotEmpty) {
            final firstItem = data.first;

            if (firstItem is Map<String, dynamic>) {
              final rawTalents = firstItem['my_talents'];

              if (rawTalents is List) {
                for (var item in rawTalents) {
                  if (item is Map<String, dynamic>) {
                    final talentId = int.tryParse('${item['talent_id']}');
                    final customerId = int.tryParse('${item['customer_id']}');

                    if (talentId != null && customerId != null) {
                      talentCustomerMap[talentId] = customerId;
                    }
                  }
                }
              }
            }
          }
        }
      }

      if (talentCustomerMap.isNotEmpty) {
        await ref.read(getTalentsProvider.notifier).getTalents(
              talentCustomerMap: talentCustomerMap,
            );
      } else {
        ref.read(getTalentsProvider.notifier).clearTalents();
      }
    } catch (e) {
      debugPrint("Error in getTalentsFromId: $e");
    }

    if (mounted) {
      setState(() {
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;

    final talentState = ref.watch(getTalentsProvider);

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
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.rainbowAccent,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                ),
                padding: EdgeInsets.all(screenWidth * 0.03),
                child: Icon(
                  Icons.arrow_back_ios_new,
                  color: Colors.white,
                  size: screenWidth * 0.05,
                ),
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.all(screenWidth * 0.04),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "My Talents",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: screenWidth * 0.06,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Divider(
                    thickness: .5,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 16.h),
                  Expanded(
                    child: loading
                        ? const Center(
                            child: GradientCircularProgressIndicator(),
                          )
                        : talentState.error != null
                            ? Center(
                                child: Text(
                                  talentState.error!,
                                  style: const TextStyle(color: Colors.white),
                                ),
                              )
                            : talentState.talents.isEmpty
                                ? Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.person_2_rounded,
                                          size: 60.r,
                                          color: Color(0xffA9A9A9),
                                        ),
                                        SizedBox(height: 10.h),
                                        Text(
                                          "No Talent Added Yet",
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white),
                                        ),
                                        Text(
                                          "Start adding Talent by searching their name.",
                                          style: TextStyle(color: Colors.white),
                                        ),
                                      ],
                                    ),
                                  )
                                : ListView.builder(
                                    itemCount: talentState.talents.length,
                                    itemBuilder: (context, index) {
                                      final talent = talentState.talents[index];

                                      return InkWell(
                                        onTap: () {
                                          if (!mounted) return;
                                          if (!talent.allowPr) {
                                            final messenger =
                                                ScaffoldMessenger.of(context);
                                            AppMessenger.showSnackBar(context, SnackBar(
                                                backgroundColor: Colors.black,
                                                duration: Duration(seconds: 1),
                                                content: Text(
                                                  'You Need Permission to handle ${talent.name} events.',
                                                  style: TextStyle(
                                                      color: Colors.white),
                                                )));
                                            return;
                                          }
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  MyTalentWorkScreen(
                                                talent: talent,
                                              ),
                                            ),
                                          );
                                        },
                                        child: Padding(
                                          padding:
                                              EdgeInsets.only(bottom: 16.h),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              CircleAvatar(
                                                radius: screenWidth * 0.07,
                                                backgroundColor: Colors.white,
                                                child: CircleAvatar(
                                                  radius: screenWidth * 0.065,
                                                  backgroundImage: NetworkImage(
                                                      talent.image),
                                                  backgroundColor:
                                                      Colors.grey.shade300,
                                                ),
                                              ),
                                              SizedBox(
                                                  width: screenWidth * 0.04),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      talent.name,
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 18.sp,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                    SizedBox(height: 4.h),
                                                    Text(
                                                      talent.categoryNames
                                                          .map((cat) => cat)
                                                          .join(' | '),
                                                      style: TextStyle(
                                                        color: Colors.grey[300],
                                                        // fontSize: 14,
                                                      ),
                                                    ),
                                                    SizedBox(height: 4.h),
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
