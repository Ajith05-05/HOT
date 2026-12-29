import 'dart:async';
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
import 'package:house_of_talent/services/notifications/notification_service.dart';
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
  StreamSubscription<void>? _prTalentsSub;

  @override
  void initState() {
    super.initState();
    _fetchPROrders();
    getTalentsFromId();
    _prTalentsSub =
        PushNotificationService.prTalentsRefreshStream.listen((_) {
      if (!mounted) return;
      getTalentsFromId();
      _fetchPROrders();
    });
  }

  @override
  void dispose() {
    _prTalentsSub?.cancel();
    super.dispose();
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
      debugPrint("Error fetching PR orders: $e");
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
    final Map<int, int> freshMap = {};
    try {
      if (HiveStorageService.getBusinessType() == 'pr') {
        final phoneNumber = HiveStorageService.getPhoneNumber();
        if (phoneNumber != null && phoneNumber.isNotEmpty) {
          final response =
              await UserServices.getUserDetailsByPhoneNumber(phoneNumber);

          final responseData = jsonDecode(response.body);

          if (responseData['success'] == 1 &&
              responseData['status_code'] == 200 &&
              responseData['result'] != null) {
            final result = responseData['result'];
            final data = result['data'];

            if (data is List && data.isNotEmpty) {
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
                if ((map['business_type'] ?? '')
                        .toString()
                        .toLowerCase()
                        .trim() ==
                    'pr') {
                  prDoc ??= map;
                }
              }
              prDoc ??= data.first is Map
                  ? Map<String, dynamic>.from(data.first as Map)
                  : null;

              if (prDoc != null) {
                final rawTalents = prDoc['my_talents'];

                if (rawTalents is List) {
                  for (var item in rawTalents) {
                    if (item is Map) {
                      final talentId = int.tryParse('${item['talent_id']}');
                      final customerId =
                          int.tryParse('${item['customer_id']}') ?? 0;

                      if (talentId != null && talentId > 0) {
                        freshMap[talentId] = customerId;
                      }
                    } else if (item is int && item > 0) {
                      freshMap[item] = 0;
                    }
                  }
                }
              }
            }
          }
        }
      }

      talentCustomerMap = freshMap;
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

  @override
  Widget build(BuildContext context) {
    AppSize.init(context);
    final size = MediaQuery.sizeOf(context);
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;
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
            color: AppColors.rainbowAccent,
            child: SafeArea(
              top: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isTablet ? 720.0 : double.infinity,
                  ),
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      // Subtitle
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isTablet ? 24.0 : screenWidth * 0.04,
                          ),
                          child: Text(
                            'Manage all your event requests from customers',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.65),
                              fontSize: isTablet ? 15 : 13.5,
                              fontWeight: FontWeight.w400,
                              letterSpacing: 0.1,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ),
                      ),

                      SliverToBoxAdapter(
                        child: SizedBox(height: isTablet ? 18 : 14),
                      ),

                      // Stats Cards
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isTablet ? 24.0 : screenWidth * 0.04,
                          ),
                          child: Row(
                            children: [
                              // Active Booking Card
                              Expanded(
                                child: _buildStatCard(
                                  number: '$_activeBookingCount',
                                  label: 'Active\nBooking',
                                  useGradientBorder: true,
                                  icon: Icons.event_available_rounded,
                                  isTablet: isTablet,
                                ),
                              ),
                              SizedBox(width: isTablet ? 14 : 10),
                              // Past Booking Card
                              Expanded(
                                child: _buildStatCard(
                                  number: '$_pastBookingCount',
                                  label: 'Past\nBooking',
                                  icon: Icons.history_rounded,
                                  isTablet: isTablet,
                                ),
                              ),
                              SizedBox(width: isTablet ? 14 : 10),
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
                                    ).then((_) {
                                      if (!mounted) return;
                                      getTalentsFromId();
                                    });
                                  },
                                  number: _myTalentsCount.toString(),
                                  label: 'My\nTalents',
                                  icon: Icons.stars_rounded,
                                  isTablet: isTablet,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Events Section Header
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            isTablet ? 24.0 : screenWidth * 0.04,
                            isTablet ? 24.0 : 20.0,
                            isTablet ? 24.0 : screenWidth * 0.04,
                            10.0,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 3.5,
                                    height: 16,
                                    decoration: BoxDecoration(
                                      gradient: AppColors.rainbowGradient,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Events',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: isTablet ? 22 : 18,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.2,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${filteredEvents.length}',
                                      style: TextStyle(
                                        color: Colors.grey[300],
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Filter Tabs & Sort
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isTablet ? 24.0 : screenWidth * 0.04,
                          ),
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
                                  horizontal: isTablet ? 20 : 16,
                                  vertical: isTablet ? 10 : 8,
                                ),
                              ),
                              SizedBox(width: isTablet ? 12 : 8),
                              SelectableChip(
                                label: 'Active',
                                isSelected: _selectedFilter == 'Active',
                                onTap: () {
                                  setState(() {
                                    _selectedFilter = 'Active';
                                  });
                                },
                                padding: EdgeInsets.symmetric(
                                  horizontal: isTablet ? 20 : 16,
                                  vertical: isTablet ? 10 : 8,
                                ),
                              ),
                              SizedBox(width: isTablet ? 12 : 8),
                              SelectableChip(
                                label: 'Past Events',
                                isSelected: _selectedFilter == 'Past Events',
                                onTap: () {
                                  setState(() {
                                    _selectedFilter = 'Past Events';
                                  });
                                },
                                padding: EdgeInsets.symmetric(
                                  horizontal: isTablet ? 20 : 16,
                                  vertical: isTablet ? 10 : 8,
                                ),
                              ),
                              const Spacer(),
                              // Sort Button
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () {
                                    setState(() {
                                      if (!_sortByOrderIdAsc &&
                                          !_sortByOrderIdDesc) {
                                        _sortByOrderIdAsc = true;
                                      } else if (_sortByOrderIdAsc) {
                                        _sortByOrderIdAsc = false;
                                        _sortByOrderIdDesc = true;
                                      } else {
                                        _sortByOrderIdDesc = false;
                                      }
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    width: isTablet ? 42 : 36,
                                    height: isTablet ? 42 : 36,
                                    decoration: BoxDecoration(
                                      color: (_sortByOrderIdAsc ||
                                              _sortByOrderIdDesc)
                                          ? AppColors.rainbowAccent
                                              .withValues(alpha: 0.15)
                                          : const Color(0xFF22222E),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: (_sortByOrderIdAsc ||
                                                _sortByOrderIdDesc)
                                            ? AppColors.rainbowAccent
                                                .withValues(alpha: 0.4)
                                            : Colors.white
                                                .withValues(alpha: 0.08),
                                      ),
                                    ),
                                    child: Icon(
                                      _sortByOrderIdAsc
                                          ? Icons.arrow_upward_rounded
                                          : (_sortByOrderIdDesc
                                              ? Icons.arrow_downward_rounded
                                              : Icons.swap_vert_rounded),
                                      color: (_sortByOrderIdAsc ||
                                              _sortByOrderIdDesc)
                                          ? AppColors.rainbowAccent
                                          : Colors.white70,
                                      size: isTablet ? 20 : 18,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      SliverToBoxAdapter(
                        child: SizedBox(height: isTablet ? 16 : 12),
                      ),

                      // Event Cards List
                      _isLoadingOrders
                          ? SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  return Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal:
                                          isTablet ? 24.0 : screenWidth * 0.04,
                                    ),
                                    child: EventCardShimmer(
                                      screenWidth: screenWidth,
                                      screenHeight: screenHeight,
                                    ),
                                  );
                                },
                                childCount: 3,
                              ),
                            )
                          : _hasOrdersError
                              ? SliverFillRemaining(
                                  hasScrollBody: false,
                                  child: Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.cloud_off_rounded,
                                          size: 48,
                                          color: Colors.redAccent
                                              .withValues(alpha: 0.7),
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          'Error loading orders',
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.8),
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                        const SizedBox(height: 14),
                                        GradientButton(
                                          onPressed: _fetchPROrders,
                                          borderRadius: 20,
                                          height: 40,
                                          child: const Text('Retry'),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : filteredEvents.isEmpty
                                  ? SliverFillRemaining(
                                      hasScrollBody: false,
                                      child: Center(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.event_busy_rounded,
                                              size: 52,
                                              color: Colors.white
                                                  .withValues(alpha: 0.25),
                                            ),
                                            const SizedBox(height: 12),
                                            Text(
                                              'No ${_selectedFilter.toLowerCase()} events found',
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withValues(alpha: 0.6),
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              textScaler:
                                                  const TextScaler.linear(1.0),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  : SliverList(
                                      delegate: SliverChildBuilderDelegate(
                                        (context, index) {
                                          final order = filteredEvents[index];

                                          // Format date
                                          String formattedDate =
                                              order.eventDate;
                                          try {
                                            final date =
                                                DateTime.parse(order.eventDate);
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
                                            formattedDate =
                                                '${months[date.month - 1]} ${date.day}, ${date.year}';
                                          } catch (_) {}

                                          return Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: isTablet
                                                  ? 24.0
                                                  : screenWidth * 0.04,
                                            ),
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
                                              isTablet: isTablet,
                                            ),
                                          );
                                        },
                                        childCount: filteredEvents.length,
                                      ),
                                    ),

                      // Bottom spacing for floating button
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: isTablet ? 90 : 80,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Floating Action Button
          if (_upcomingEvents.isNotEmpty)
            Positioned(
              bottom: isTablet ? 24.0 : screenHeight * 0.03,
              left: 0,
              right: 0,
              child: Center(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PREventsListScreen(),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(30),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.notice,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      padding: EdgeInsets.symmetric(
                        vertical: isTablet ? 14 : 12,
                        horizontal: isTablet ? 28 : 22,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.list_alt_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'View All Events',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isTablet ? 15 : 13.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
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
    void Function()? onTap,
    bool useGradientBorder = false,
    IconData? icon,
    bool isTablet = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth;
        final outerRadius = BorderRadius.circular(isTablet ? 20 : 16);
        final innerRadius = BorderRadius.circular(isTablet ? 18 : 14.2);

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: outerRadius,
            splashColor: AppColors.rainbowAccent.withValues(alpha: 0.12),
            highlightColor: Colors.white.withValues(alpha: 0.03),
            child: Container(
              decoration: BoxDecoration(
                gradient: useGradientBorder ? AppColors.rainbowGradient : null,
                borderRadius: outerRadius,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: EdgeInsets.all(useGradientBorder ? 1.8 : 0),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isTablet ? 16 : 12,
                  vertical: isTablet ? 16 : 12,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF22222E), Color(0xFF151520)],
                  ),
                  borderRadius: useGradientBorder ? innerRadius : outerRadius,
                  border: useGradientBorder
                      ? null
                      : Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 1,
                        ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            number,
                            style: TextStyle(
                              color: useGradientBorder
                                  ? AppColors.rainbowAccent
                                  : Colors.white,
                              fontSize: isTablet
                                  ? 28
                                  : (cardWidth * 0.24).clamp(18.0, 26.0),
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (icon != null)
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: (useGradientBorder
                                      ? AppColors.rainbowAccent
                                      : Colors.white)
                                  .withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              icon,
                              size: isTablet ? 15 : 12,
                              color: useGradientBorder
                                  ? AppColors.rainbowAccent
                                  : Colors.grey[400],
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: isTablet ? 8 : 6),
                    Text(
                      label,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: isTablet
                            ? 13
                            : (cardWidth * 0.12).clamp(10.0, 12.0),
                        fontWeight: FontWeight.w500,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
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
    required bool isTablet,
  }) {
    final isCompleted = _isEventCompleted(order);

    return Container(
      margin: EdgeInsets.only(bottom: isTablet ? 14 : 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF22222E), Color(0xFF161622)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            final orderData = order.toMap();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PRWorkDetailScreen(
                  orderData: orderData,
                ),
              ),
            ).then((_) {
              if (!mounted) return;
              _fetchPROrders();
              getTalentsFromId();
            });
          },
          borderRadius: BorderRadius.circular(18),
          splashColor: AppColors.rainbowAccent.withValues(alpha: 0.1),
          highlightColor: Colors.white.withValues(alpha: 0.03),
          child: Padding(
            padding: EdgeInsets.all(isTablet ? 18 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Category Tag / Chip + Status Badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        gradient: AppColors.rainbowGradient,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        order.category.isNotEmpty && order.category != 'Unknown'
                            ? order.category.toUpperCase()
                            : 'EVENT',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    // Container(
                    //   padding: const EdgeInsets.symmetric(
                    //     horizontal: 8,
                    //     vertical: 3,
                    //   ),
                    //   decoration: BoxDecoration(
                    //     color: isCompleted
                    //         ? Colors.grey[800]!.withValues(alpha: 0.4)
                    //         : const Color(0xFF10B981).withValues(alpha: 0.15),
                    //     borderRadius: BorderRadius.circular(8),
                    //     border: Border.all(
                    //       color: isCompleted
                    //           ? Colors.grey[600]!.withValues(alpha: 0.3)
                    //           : const Color(0xFF10B981).withValues(alpha: 0.35),
                    //     ),
                    //   ),
                    //   child: Text(
                    //     order.statusSystemLabel.isNotEmpty
                    //         ? order.statusSystemLabel
                    //         : order.status,
                    //     style: TextStyle(
                    //       color: isCompleted
                    //           ? Colors.grey[300]
                    //           : const Color(0xFF10B981),
                    //       fontSize: 10,
                    //       fontWeight: FontWeight.w700,
                    //     ),
                    //   ),
                    // ),
                  ],
                ),
                const SizedBox(height: 12),

                // Main Info Row: Customer / Event & Price
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(1.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.15),
                        ),
                      ),
                      child: ProfileImageWidget(
                        imageUrl: customerImage,
                        size: isTablet ? 46 : 40,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            customerName,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.65),
                              fontSize: isTablet ? 13 : 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            eventTitle,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isTablet ? 17 : 15,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_rounded,
                                size: 11,
                                color: AppColors.rainbowAccent,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                eventDate,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: isTablet ? 12.5 : 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      price,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isTablet ? 18 : 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.07),
                ),
                const SizedBox(height: 10),

                // Bottom Section: Assigned Talent row
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(1.2),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.rainbowGradient,
                      ),
                      child: ProfileImageWidget(
                        imageUrl: talentImage,
                        size: isTablet ? 34 : 30,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            talentName,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isTablet ? 14 : 13,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            talentLabel,
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: isTablet ? 11.5 : 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.rainbowAccent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color:
                              AppColors.rainbowAccent.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Text(
                          //   'Details',
                          //   style: TextStyle(
                          //     color: AppColors.rainbowAccent,
                          //     fontSize: isTablet ? 12 : 11,
                          //     fontWeight: FontWeight.w700,
                          //   ),
                          // ),
                          const SizedBox(width: 3),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 9,
                            color: AppColors.rainbowAccent,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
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
        if (phoneNumber != null && phoneNumber.isNotEmpty) {
          final response =
              await UserServices.getUserDetailsByPhoneNumber(phoneNumber);

          final responseData = jsonDecode(response.body);

          if (responseData['success'] == 1 &&
              responseData['status_code'] == 200 &&
              responseData['result'] != null) {
            final result = responseData['result'];
            final data = result['data'];

            if (data is List && data.isNotEmpty) {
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
                if ((map['business_type'] ?? '')
                        .toString()
                        .toLowerCase()
                        .trim() ==
                    'pr') {
                  prDoc ??= map;
                }
              }
              prDoc ??= data.first is Map
                  ? Map<String, dynamic>.from(data.first as Map)
                  : null;

              if (prDoc != null) {
                final rawTalents = prDoc['my_talents'];

                if (rawTalents is List) {
                  for (var item in rawTalents) {
                    if (item is Map) {
                      final talentId = int.tryParse('${item['talent_id']}');
                      final customerId =
                          int.tryParse('${item['customer_id']}') ?? 0;

                      if (talentId != null && talentId > 0) {
                        talentCustomerMap[talentId] = customerId;
                      }
                    } else if (item is int && item > 0) {
                      talentCustomerMap[item] = 0;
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
    final size = MediaQuery.sizeOf(context);
    final screenWidth = size.width;
    final isTablet = screenWidth > 600;
    final talentState = ref.watch(getTalentsProvider);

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
                maxWidth: isTablet ? 720.0 : double.infinity,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isTablet ? 24.0 : screenWidth * 0.04,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AppBarCircularBackLeading(
                          onTap: () => Navigator.pop(context),
                          leftInset: 0,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "My Talents",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isTablet ? 22 : 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "Talents managed under your representation",
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: isTablet ? 13 : 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(
                      thickness: 1,
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                    const SizedBox(height: 12),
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
                                            Icons.person_search_rounded,
                                            size: 56,
                                            color: Colors.white
                                                .withValues(alpha: 0.3),
                                          ),
                                          const SizedBox(height: 12),
                                          const Text(
                                            "No Talent Added Yet",
                                            style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                                color: Colors.white),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            "Start adding Talent by searching their name.",
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.5),
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : ListView.separated(
                                      physics: const BouncingScrollPhysics(),
                                      itemCount: talentState.talents.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(height: 10),
                                      itemBuilder: (context, index) {
                                        final talent =
                                            talentState.talents[index];

                                        return Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            onTap: () {
                                              if (!mounted) return;
                                              if (!talent.allowPr) {
                                                AppMessenger.showSnackBar(
                                                  context,
                                                  SnackBar(
                                                    backgroundColor:
                                                        const Color(0xFF1E1E28),
                                                    duration: const Duration(
                                                        seconds: 2),
                                                    content: Text(
                                                      'You need permission to handle ${talent.name} events.',
                                                      style: const TextStyle(
                                                          color: Colors.white),
                                                    ),
                                                  ),
                                                );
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
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            child: Container(
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                gradient: const LinearGradient(
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                  colors: [
                                                    Color(0xFF22222E),
                                                    Color(0xFF161622)
                                                  ],
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.06),
                                                ),
                                              ),
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.center,
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.all(
                                                            1.8),
                                                    decoration:
                                                        const BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      gradient: AppColors
                                                          .rainbowGradient,
                                                    ),
                                                    child: CircleAvatar(
                                                      radius:
                                                          isTablet ? 28 : 24,
                                                      backgroundImage: talent
                                                              .image.isNotEmpty
                                                          ? NetworkImage(
                                                              talent.image)
                                                          : null,
                                                      backgroundColor:
                                                          const Color(
                                                              0xFF1A1A24),
                                                      child:
                                                          talent.image.isEmpty
                                                              ? const Icon(
                                                                  Icons.person,
                                                                  color: Colors
                                                                      .white54)
                                                              : null,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          talent.name,
                                                          style: TextStyle(
                                                            color: Colors.white,
                                                            fontSize: isTablet
                                                                ? 16.5
                                                                : 15,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                            height: 3),
                                                        Text(
                                                          talent.categoryNames
                                                                  .isNotEmpty
                                                              ? talent
                                                                  .categoryNames
                                                                  .join(' • ')
                                                              : 'Talent',
                                                          style: TextStyle(
                                                            color: Colors
                                                                .grey[400],
                                                            fontSize: isTablet
                                                                ? 13
                                                                : 12,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  Icon(
                                                    Icons.chevron_right_rounded,
                                                    color: Colors.white
                                                        .withValues(
                                                            alpha: 0.35),
                                                    size: 20,
                                                  ),
                                                ],
                                              ),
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
          ),
        ),
      ),
    );
  }
}
