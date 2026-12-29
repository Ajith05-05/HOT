import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/event_category_model.dart';
import 'package:house_of_talent/models/order_model.dart';
import 'package:house_of_talent/providers/pre_selected_talent_provider.dart';
import 'package:house_of_talent/screens/events/create_event_step1_screen.dart';
import 'package:house_of_talent/screens/events/events_providers.dart';
import 'package:house_of_talent/screens/events/event_history_screen.dart';
import 'package:house_of_talent/screens/talent/talent_assigned_events_tab.dart';
import 'package:house_of_talent/screens/talent/talent_find_new_pr_screen.dart';
import 'package:house_of_talent/screens/talent/work_request_detail_screen.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/notifications/notification_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:intl/intl.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class TalentWorkScreen extends ConsumerStatefulWidget {
  const TalentWorkScreen({super.key});

  @override
  ConsumerState<TalentWorkScreen> createState() => _TalentWorkScreenState();
}

class _TalentWorkScreenState extends ConsumerState<TalentWorkScreen>
    with TickerProviderStateMixin {
  /// Org-created events the talent was assigned to; it loads its own data.
  static const int _assignedTabIndex = 3;

  late TabController _tabController;
  late TabController _interestedSubTabController;
  List<dynamic> _requestedOrders = [];
  List<dynamic> _interestedOrders = [];
  List<dynamic> _declinedOrders = [];
  List<dynamic> _confirmedOrders = [];
  bool _isLoadingOrders = true;
  bool _hasOrdersError = false;
  int _previousTabIndex = 0;
  int _interestedSubTabIndex = 0; // 0 = Interested, 1 = Declined
  int? _selectedCategoryId;
  StreamSubscription<int>? _orderRefreshSub;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _interestedSubTabController = TabController(length: 2, vsync: this);

    // Listen to main tab changes
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging &&
          _tabController.index != _previousTabIndex) {
        _previousTabIndex = _tabController.index;
        if (_tabController.index == _assignedTabIndex) return;
        setState(() {
          _isLoadingOrders = true;
          _requestedOrders = [];
          _interestedOrders = [];
          _declinedOrders = [];
          _confirmedOrders = [];
          _hasOrdersError = false;
        });
        _fetchTalentOrders();
      }
    });

    // Listen to sub-tab changes in Interested tab
    _interestedSubTabController.addListener(() {
      if (!_interestedSubTabController.indexIsChanging) {
        setState(() {
          _interestedSubTabIndex = _interestedSubTabController.index;
        });
      }
    });

    _fetchTalentOrders();
    _orderRefreshSub =
        PushNotificationService.orderRefreshStream.listen((_) {
      if (!mounted) return;
      _fetchTalentOrders();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(eventCategoriesStateProvider.notifier).fetchEventCategories();
    });
  }

  @override
  void dispose() {
    _orderRefreshSub?.cancel();
    _tabController.dispose();
    _interestedSubTabController.dispose();
    super.dispose();
  }

  void _showRejectReasonSheet(Map<String, dynamic> order) {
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
            _updateOrderStatus(order, false, skipConfirmation: true);
          },
        );
      },
    );
  }

  Future<void> _updateOrderStatus(
    Map<String, dynamic> order,
    bool isAccept, {
    bool skipConfirmation = false,
  }) async {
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

    try {
      // Get current status
      final currentStatus = order['status'] ?? 'Requested';
      final currentSystemLabel = order['system_label'] ?? 'Requested';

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

      // Call update API
      final response = await OrderServices.updateOrderStatus(
        order['id'],
        currentStatus,
        currentSystemLabel,
        newStatus,
        newSystemLabel,
        newStatusId,
      );

      final parsedResponse = jsonDecode(response.body);

      if (!mounted) return;

      if (parsedResponse['success'] == 1) {
        final dynamic customerIdRaw = order['customer_id'];
        final dynamic orderIdRaw = order['id'];
        final String eventNameForNotification =
            (order['user_event_name'] ?? 'Event').toString();
        final int? customerId = customerIdRaw is int
            ? customerIdRaw
            : int.tryParse(customerIdRaw?.toString() ?? '');
        final int? orderId = orderIdRaw is int
            ? orderIdRaw
            : int.tryParse(orderIdRaw?.toString() ?? '');
        final dynamic eventIdRaw = order['event_id'];
        final int? eventId = eventIdRaw is int
            ? eventIdRaw
            : int.tryParse(eventIdRaw?.toString() ?? '');
        final String senderName = ((order['talent_name'] ??
                    order['name'] ??
                    HiveStorageService.getName() ??
                    'Talent')
                .toString())
            .trim();
        final String senderImage =
            (order['talent_profile_image']?.toString() ?? '').trim();

        if (customerId != null && orderId != null) {
          await EventNotificationService.sendOrderStatusNotificationToCustomer(
            customerId: customerId,
            orderId: orderId,
            eventId: eventId,
            eventName: eventNameForNotification,
            isAccepted: isAccept,
            senderName: senderName,
            senderImage: senderImage,
          );
        } else {
          print(
              "⚠️ Unable to send customer status notification from TalentWorkScreen: customer_id/order_id missing.");
        }

        // Notify assigned PR so PRWorkDetailScreen updates live and unlocks Talent chat
        if (orderId != null) {
          final prDetailsVal = order['pr_details'];
          final List<dynamic> prList = prDetailsVal is List
              ? prDetailsVal
              : prDetailsVal is Map
                  ? [prDetailsVal]
                  : const [];
          final Set<int> prIdsToNotify = {};
          for (final entry in prList) {
            if (entry is! Map) continue;
            final status =
                (entry['status'] ?? '').toString().toLowerCase().trim();
            final id = int.tryParse(entry['id']?.toString() ?? '');
            if (id != null &&
                id > 0 &&
                (status == 'accept' ||
                    status == 'accepted' ||
                    status == 'requested' ||
                    status == 'pending')) {
              prIdsToNotify.add(id);
            }
          }
          final legacyPr =
              int.tryParse(order['publicrelation_id']?.toString() ?? '');
          if (legacyPr != null && legacyPr > 0) {
            prIdsToNotify.add(legacyPr);
          }
          for (final prId in prIdsToNotify) {
            await EventNotificationService.sendOrderStatusNotificationToPR(
              prId: prId,
              orderId: orderId,
              eventId: eventId,
              eventName: eventNameForNotification,
              isAccepted: isAccept,
              senderName: senderName,
              senderImage: senderImage,
            );
          }
        }

        // Show success message
        AppMessenger.showSnackBar(
          context,
          SnackBar(
            content: Text(
              isAccept
                  ? 'Request accepted successfully!'
                  : 'Request rejected successfully!',
            ),
            backgroundColor: isAccept ? Colors.green : Colors.red,
          ),
        );

        // Refresh orders list
        _fetchTalentOrders();

        // If declined, navigate to Interested tab and switch to Rejected sub-tab
        if (!isAccept) {
          // Wait a bit for the data to refresh, then navigate
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) {
              // Switch to Interested tab (index 1)
              _tabController.animateTo(1);
              // Wait a bit more, then switch to Rejected sub-tab (index 1)
              Future.delayed(const Duration(milliseconds: 200), () {
                if (mounted) {
                  _interestedSubTabController.animateTo(1);
                }
              });
            }
          });
        }
      } else {
        AppMessenger.showSnackBar(
          context,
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

      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text(
            'Could not update work request. Please try again.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Prefer `system_label`, then `status` (same rule as event detail).
  String _orderStatusKey(dynamic order) {
    if (order is! Map) return '';
    final system =
        (order['system_label'] ?? '').toString().toLowerCase().trim();
    if (system.isNotEmpty) return system;
    return (order['status'] ?? '').toString().toLowerCase().trim();
  }

  bool _isRequestedStatus(String key) =>
      key == 'requested' || key == 'request pending';

  bool _isInterestedStatus(String key) =>
      key == 'interested' || key == 'payment requested' || key == 'approved';

  bool _isRejectedStatus(String key) =>
      key == 'not interested' || key == 'declined';

  bool _isConfirmedStatus(String key) =>
      key == 'confirmed' || key == 'event day';

  Future<void> _fetchTalentOrders() async {
    if (!mounted) return;
    setState(() {
      _isLoadingOrders = true;
      _hasOrdersError = false;
    });

    try {
      final productId = HiveStorageService.getProductId();
      if (productId == null) {
        throw Exception('Product ID not found');
      }

      final response = await OrderServices.getAllTalentOrders(productId, '');
      final data = jsonDecode(response.body);

      if (!mounted) return;

      if (data['success'] == 1 && data['result']?['data'] != null) {
        final List<dynamic> orders = data['result']['data'];

        setState(() {
          _requestedOrders = orders
              .where((order) => _isRequestedStatus(_orderStatusKey(order)))
              .toList();
          _interestedOrders = orders
              .where((order) => _isInterestedStatus(_orderStatusKey(order)))
              .toList();
          _declinedOrders = orders
              .where((order) => _isRejectedStatus(_orderStatusKey(order)))
              .toList();
          _confirmedOrders = orders
              .where((order) => _isConfirmedStatus(_orderStatusKey(order)))
              .toList();
          _isLoadingOrders = false;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _requestedOrders = [];
          _interestedOrders = [];
          _declinedOrders = [];
          _confirmedOrders = [];
          _isLoadingOrders = false;
        });
      }
    } catch (e) {
      print('Error fetching talent orders: $e');
      if (!mounted) return;
      setState(() {
        _hasOrdersError = true;
        _isLoadingOrders = false;
      });
    }
  }

  List<dynamic> _filterOrdersByCategory(List<dynamic> orders) {
    if (_selectedCategoryId == null) return orders;

    return orders.where((order) {
      final rawId = order['event_categories_id'];
      int? categoryId;
      if (rawId is int) {
        categoryId = rawId;
      } else if (rawId is String) {
        categoryId = int.tryParse(rawId);
      }
      return categoryId == _selectedCategoryId;
    }).toList();
  }

  Widget _buildCategoryDropdown(
    double screenWidth,
    EventCategoriesState categoriesState,
  ) {
    final categories = List<EventCategory>.from(categoriesState.categories)
      ..sort((a, b) => a.name.compareTo(b.name));

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.025,
        vertical: screenWidth * 0.008,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: Colors.grey[700]!),
      ),
      child: categoriesState.isLoading
          ? SizedBox(
              width: screenWidth * 0.24,
              height: 30.h,
              child: Center(
                child: SizedBox(
                  width: 14.w,
                  height: 14.h,
                  child: GradientCircularProgressIndicator(
                    strokeWidth: 2,
                    size: 14.r,
                  ),
                ),
              ),
            )
          : DropdownButtonHideUnderline(
              child: DropdownButton<int?>(
                value: _selectedCategoryId,
                isExpanded: true,
                isDense: true,
                dropdownColor: const Color(0xFF3A3A3A),
                icon: Icon(
                  Icons.keyboard_arrow_down,
                  color: Colors.white,
                  size: screenWidth * 0.045,
                ),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: screenWidth * 0.028,
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(
                      'All',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: screenWidth * 0.028),
                    ),
                  ),
                  ...categories.map(
                    (category) => DropdownMenuItem<int?>(
                      value: category.id,
                      child: Text(
                        category.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: screenWidth * 0.028),
                      ),
                    ),
                  ),
                ],
                onChanged: (value) {
                  setState(() => _selectedCategoryId = value);
                },
              ),
            ),
    );
  }

  List<Color> listColors = [
    Color(0xff4567D4),
    Color(0xffAC8E3F),
    Color(0xffAC3F3F),
    Color(0xff557CB2),
    Color(0xffB25577),
  ];
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;
    const contentMaxWidth = 720.0;
    final categoriesState = ref.watch(eventCategoriesStateProvider);

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.screenScaffoldGradient,
      ),
      child: SafeArea(
        top: false,
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isTablet ? contentMaxWidth : double.infinity,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Subtitle with category filter
                Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: isTablet ? 20.0 : screenWidth * 0.04),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Manage all event-related requests',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: isTablet ? 15.0 : screenWidth * 0.04,
                          ),
                          textScaleFactor: 1.0,
                        ),
                      ),
                      SizedBox(width: isTablet ? 12.0 : screenWidth * 0.02),
                      SizedBox(
                        width: isTablet ? 180.0 : screenWidth * 0.30,
                        child: _buildCategoryDropdown(
                          screenWidth,
                          categoriesState,
                        ),
                      ),
                      SizedBox(width: isTablet ? 12.0 : screenWidth * 0.02),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const TalentEventHistoryScreen(),
                            ),
                          );
                        },
                        child: Container(
                          padding: EdgeInsets.all(
                              isTablet ? 10.0 : screenWidth * 0.025),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2A2A2A),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Icon(
                            Icons.history,
                            color: Colors.white,
                            size: isTablet ? 22.0 : screenWidth * 0.055,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: isTablet ? 14.0 : screenHeight * 0.02),

                // Tabs
                Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: isTablet ? 20.0 : screenWidth * 0.04),
                  child: Container(
                    height: isTablet ? 46.0 : screenHeight * 0.05,
                    child: AnimatedBuilder(
                      animation: _tabController,
                      builder: (context, _) {
                        return TabBar(
                          controller: _tabController,
                          indicator: const BoxDecoration(),
                          indicatorColor: Colors.transparent,
                          indicatorWeight: 0,
                          labelPadding: EdgeInsets.symmetric(
                            horizontal: isTablet ? 12.0 : screenWidth * 0.01,
                          ),
                          labelColor: Colors.white,
                          unselectedLabelColor: Colors.grey[400],
                          dividerColor: Colors.transparent,
                          tabs: [
                            _buildWorkTab(
                              index: 0,
                              icon: Icons.person,
                              label: 'Request',
                              screenWidth: screenWidth,
                              isTablet: isTablet,
                            ),
                            _buildWorkTab(
                              index: 1,
                              icon: Icons.check_circle,
                              label: 'Interested',
                              screenWidth: screenWidth,
                              isTablet: isTablet,
                            ),
                            _buildWorkTab(
                              index: 2,
                              icon: Icons.calendar_month_sharp,
                              label: 'Confirm',
                              screenWidth: screenWidth,
                              isTablet: isTablet,
                            ),
                            _buildWorkTab(
                              index: _assignedTabIndex,
                              icon: Icons.event_available,
                              label: 'Assigned',
                              screenWidth: screenWidth,
                              isTablet: isTablet,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),

                Padding(
                  padding: EdgeInsets.all(8.w),
                  child: const Divider(
                    thickness: .5,
                    color: Colors.grey,
                  ),
                ),

                // Content
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildOrdersList(
                        _filterOrdersByCategory(_requestedOrders),
                        screenWidth,
                        screenHeight,
                        false,
                        true, // isRequested = true
                        isTablet: isTablet,
                      ),
                      _buildInterestedTab(screenWidth, screenHeight,
                          isTablet: isTablet),
                      _buildOrdersList(
                        _filterOrdersByCategory(_confirmedOrders),
                        screenWidth,
                        screenHeight,
                        false,
                        false,
                        isTablet: isTablet,
                      ),
                      const TalentAssignedEventsTab(),
                    ],
                  ),
                ),
              ],
          ),
        ),
      ),
      Positioned(
        right: isTablet ? 24 : 16,
        bottom: isTablet ? 24 : 16,
        child: GradientButton(
          borderRadius: 999,
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 12,
          ),
          onPressed: () {
            final talentId = HiveStorageService.getProductId();
            ref.read(preSelectedTalentIdProvider.notifier).state = talentId;
            ref.read(preSelectedTalentCategoryProvider.notifier).state = null;
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const CreateEventStep1Screen(),
              ),
            );
          },
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add, color: Colors.white, size: 20),
              SizedBox(width: 6),
              Text(
                'Create Event',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  ),
),
);
  }

  Widget _buildInterestedTab(double screenWidth, double screenHeight,
      {bool isTablet = false}) {
    // Get the filtered orders based on sub-tab selection
    final List<dynamic> filteredOrders = _filterOrdersByCategory(
      _interestedSubTabIndex == 0 ? _interestedOrders : _declinedOrders,
    );

    return Column(
      children: [
        // Sub-tab badges
        Padding(
          padding: EdgeInsets.fromLTRB(isTablet ? 20.0 : 16.w, 0, 0, 8.h),
          child: Row(
            children: List.generate(
              2,
              (index) {
                final text = index == 0 ? "Interested" : "Rejected";
                final isSelected = _interestedSubTabIndex == index;
                return Padding(
                  padding: EdgeInsets.only(right: 8.w),
                  child: SelectableChip(
                    label: text,
                    isSelected: isSelected,
                    padding: EdgeInsets.symmetric(
                      horizontal: isTablet ? 14.0 : 10.w,
                      vertical: isTablet ? 8.0 : 8.h,
                    ),
                    onTap: () {
                      _interestedSubTabController.animateTo(index);
                    },
                  ),
                );
              },
            ),
          ),
        ),
        SizedBox(height: isTablet ? 8.0 : screenHeight * 0.005),
        // Orders list
        Expanded(
          child: _buildOrdersList(
            filteredOrders,
            screenWidth,
            screenHeight,
            _interestedSubTabIndex == 0,
            false,
            isTablet: isTablet,
          ),
        ),
      ],
    );
  }

  // Widget _buildWorkTab({
  //   required int index,
  //   required IconData icon,
  //   required String label,
  //   required double screenWidth,
  //   bool isTablet = false,
  // }) {
  //   final selected =
  //       (_tabController.animation?.value.round() ?? _tabController.index) ==
  //           index;
  //   final content = Row(
  //     mainAxisSize: MainAxisSize.min,
  //     children: [
  //       Icon(icon, size: isTablet ? 20.0 : screenWidth * 0.045),
  //       SizedBox(width: isTablet ? 6.0 : screenWidth * 0.01),
  //       Flexible(
  //         child: Text(
  //           label,
  //           style: TextStyle(
  //             fontSize: isTablet ? 14.0 : screenWidth * 0.035,
  //             fontWeight: FontWeight.bold,
  //           ),
  //           textScaler: const TextScaler.linear(1.0),
  //           overflow: TextOverflow.ellipsis,
  //         ),
  //       ),
  //     ],
  //   );
  //   return Tab(
  //     child: selected ? GradientColorize(child: content) : content,
  //   );
  // }
//

  Widget _buildWorkTab({
    required int index,
    required IconData icon,
    required String label,
    required double screenWidth,
    bool isTablet = false,
  }) {
    return AnimatedBuilder(
      animation: _tabController.animation!,
      builder: (context, child) {
        final selected = _tabController.index == index;

        final color = selected ? AppColors.rainbowAccent : Colors.white70;

        return Tab(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: isTablet ? 20.0 : screenWidth * 0.045,
                color: color,
              ),
              SizedBox(
                width: isTablet ? 6.0 : screenWidth * 0.01,
              ),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: isTablet ? 14.0 : screenWidth * 0.035,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOrdersList(
    List<dynamic> orders,
    double screenWidth,
    double screenHeight,
    bool showFindPRButton,
    bool isRequested, {
    bool isTablet = false,
  }) {
    if (_isLoadingOrders) {
      return const Center(
        child: GradientCircularProgressIndicator(),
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
                color: Colors.grey[400],
                fontSize: isTablet ? 16.0 : screenWidth * 0.04,
              ),
              textScaler: const TextScaler.linear(1.0),
            ),
            SizedBox(height: isTablet ? 16.0 : screenHeight * 0.02),
            GradientButton(
              onPressed: _fetchTalentOrders,
              borderRadius: 20,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (orders.isEmpty) {
      return Center(
        child: Text(
          'No requests found',
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: isTablet ? 16.0 : screenWidth * 0.04,
          ),
          textScaler: const TextScaler.linear(1.0),
        ),
      );
    }
    orders.sort((a, b) {
      final idA = int.tryParse(a['id'].toString()) ?? 0;
      final idB = int.tryParse(b['id'].toString()) ?? 0;
      return idB.compareTo(idA);
    });

    return Column(
      children: [
        if (isRequested) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(isTablet ? 20.0 : 16.w, 0, 0, 8.h),
            child: Align(
              alignment: AlignmentGeometry.centerLeft,
              child: Text(
                'New',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isTablet ? 18.0 : screenWidth * 0.045,
                  fontWeight: FontWeight.bold,
                ),
                textScaler: const TextScaler.linear(1.0),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          SizedBox(height: isTablet ? 6.0 : screenHeight * 0.005),
        ],
        Expanded(
          child: RefreshIndicator(
            onRefresh: _fetchTalentOrders,
            color: Colors.white,
            child: ListView.builder(
              padding: EdgeInsets.symmetric(
                horizontal: isTablet ? 20.0 : screenWidth * 0.04,
              ),
              itemCount: orders.length,
              itemBuilder: (context, index) {
                final order = orders[index];

                final cardColor = getCycledColor(index, listColors);

                return _buildOrderCard(order, screenWidth, screenHeight,
                    showFindPRButton, cardColor, isRequested,
                    isTablet: isTablet);
              },
            ),
          ),
        ),
      ],
    );
  }

  Color getCycledColor(int index, List<Color> colors) {
    if (colors.isEmpty) return Colors.white;
    return colors[index % colors.length];
  }

  String eventTime = '';
  String eventCity = '';
  Widget _buildOrderCard(Map<String, dynamic> order, double screenWidth,
      double screenHeight, bool showFindPRButton, Color color, bool isRequested,
      {bool isTablet = false}) {
    final customerName = order['customer_name'] ?? 'Unknown';
    final customerProfileImage =
        (order['customer_profile_image'] as String?)?.trim();

    final eventName = order['user_event_name'] ?? 'Event';
    final eventType = order['event_categories_name'] ?? 'Event';
    final eventNotesForTalent = order['notes'] ?? '';
    final eventDate = order['event_date'] ?? '';

    String eventTime = '';
    String aboutEvent = '';
    String eventCity = '';

    if (order['forms'] is List && (order['forms'] as List).isNotEmpty) {
      final form = order['forms'][0];

      if (form is Map<String, dynamic>) {
        eventTime = form['event_time'] ?? '';
        aboutEvent = form['about_event'] ?? '';

        final location = form['event_location'];
        if (location is Map<String, dynamic>) {
          eventCity = location['city'] ?? '';
        }
      }
    }

    // Truncate aboutEvent to show preview
    String eventPreview = aboutEvent.isNotEmpty
        ? (aboutEvent.length > 60
            ? '${aboutEvent.substring(0, 60)}...'
            : aboutEvent)
        : "No description available";

    // Format date
    String formattedDate = eventDate;
    try {
      final date = DateTime.parse(eventDate);
      formattedDate = DateFormat('MMM d, yyyy').format(date);
    } catch (e) {
      // Keep original format if parsing fails
    }

    // Get payment/price if available
    // String payment = '₹20,000';
    // if (order['talent_price'] != null) {
    //   payment = '₹${order['talent_price']}';
    // }

    return GestureDetector(
      onTap: () {
        final dynamic idDynamic = order['id'];
        int? orderId;
        if (idDynamic is int) {
          orderId = idDynamic;
        } else if (idDynamic is String) {
          orderId = int.tryParse(idDynamic);
        }
        if (orderId == null) return;

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => WorkRequestDetailScreen(
              orderId: orderId!,
            ),
          ),
        ).then((result) {
          _fetchTalentOrders();
          // If returning from detail screen and we're on Request tab,
          // navigate to Interested/Rejected tab (detail screen auto-navigates back on decline)
          // if (mounted && _tabController.index == 0) {
          //   Future.delayed(const Duration(milliseconds: 500), () {
          //     if (mounted) {
          //       _tabController.animateTo(1);
          //       Future.delayed(const Duration(milliseconds: 200), () {
          //         if (mounted) {
          //           _interestedSubTabController.animateTo(1);
          //         }
          //       });
          //     }
          //   });
          // }
        });
      },
      child: Container(
        margin: EdgeInsets.only(bottom: isTablet ? 12.0 : screenHeight * 0.01),
        padding: EdgeInsets.all(isTablet ? 16.0 : screenWidth * 0.04),
        decoration: BoxDecoration(
            color: const Color(0xFF2A2A2A),
            borderRadius: BorderRadius.circular(20.r),
            border: Border(
              left: BorderSide(
                color: showFindPRButton ? color : Colors.transparent,
                width: 4.w,
              ),
            )),
        child: Row(
          children: [
            // Order Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Customer Name
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8.r),
                          gradient: AppColors.rainbowGradient,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.rainbowAccent
                                  .withValues(alpha: 0.3),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10.w,
                            vertical: 5.h,
                          ),
                          child: Text(
                            eventType,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isTablet ? 12.0 : screenWidth * 0.03,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ),
                      ),
                      if (isRequested && eventNotesForTalent.isNotEmpty) ...[
                        Text(
                          'Notes(1)',
                          style: TextStyle(
                            color: const Color(0xffFF8D28),
                            fontSize: isTablet ? 13.0 : screenWidth * 0.03,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ]
                    ],
                  ),

                  SizedBox(height: isTablet ? 6.0 : screenHeight * 0.005),

                  // Event Name
                  Text(
                    '$formattedDate | $eventTime',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isTablet ? 16.0 : screenWidth * 0.04,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                  SizedBox(height: isTablet ? 6.0 : screenHeight * 0.005),

                  // Event Date
                  Text(
                    eventName,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: isTablet ? 14.0 : screenWidth * 0.035,
                      fontWeight: FontWeight.w600,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),

                  SizedBox(height: isTablet ? 10.0 : screenHeight * 0.01),

                  // Event Preview
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        flex: 1,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.location_on_sharp,
                              color: Colors.grey,
                            ),
                            SizedBox(width: 4.w),
                            Expanded(
                              child: Text(
                                eventCity,
                                style: TextStyle(
                                  color: Colors.grey[200],
                                  fontSize:
                                      isTablet ? 13.0 : screenWidth * 0.03,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isRequested) ...[
                        Expanded(
                          flex: 2,
                          child: Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: ElevatedButton(
                                  onPressed: () {
                                    _showRejectReasonSheet(order);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.grey,
                                    foregroundColor: Colors.white,
                                    padding: EdgeInsets.symmetric(
                                      vertical: isTablet
                                          ? 10.0
                                          : screenHeight * 0.012,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10.r),
                                    ),
                                  ),
                                  child: Text(
                                    'Decline',
                                    style: TextStyle(
                                      fontSize:
                                          isTablet ? 13.0 : screenWidth * 0.035,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                ),
                              ),
                              SizedBox(
                                  width: isTablet ? 12.0 : screenWidth * 0.03),
                              Expanded(
                                flex: 3,
                                child: ElevatedButton(
                                  onPressed: () {
                                    final dynamic idDynamic = order['id'];
                                    int? orderId;
                                    if (idDynamic is int) {
                                      orderId = idDynamic;
                                    } else if (idDynamic is String) {
                                      orderId = int.tryParse(idDynamic);
                                    }
                                    if (orderId == null) return;

                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            WorkRequestDetailScreen(
                                          orderId: orderId!,
                                        ),
                                      ),
                                    ).then((result) {
                                      _fetchTalentOrders();
                                      // If returning from detail screen and we're on Request tab,
                                      // navigate to Interested/Rejected tab (detail screen auto-navigates back on decline)
                                      if (mounted &&
                                          _tabController.index == 0) {
                                        Future.delayed(
                                            const Duration(milliseconds: 500),
                                            () {
                                          if (mounted) {
                                            _tabController.animateTo(1);
                                            Future.delayed(
                                                const Duration(
                                                    milliseconds: 200), () {
                                              if (mounted) {
                                                _interestedSubTabController
                                                    .animateTo(1);
                                              }
                                            });
                                          }
                                        });
                                      }
                                    });
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF16A34A),
                                    foregroundColor: Colors.white,
                                    padding: EdgeInsets.symmetric(
                                      vertical: isTablet
                                          ? 10.0
                                          : screenHeight * 0.012,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10.r),
                                    ),
                                  ),
                                  child: Text(
                                    'View Details',
                                    style: TextStyle(
                                      fontSize:
                                          isTablet ? 13.0 : screenWidth * 0.035,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Find New PR Button (only for interested orders)
                  // if (showFindPRButton) ...[
                  //   SizedBox(height: screenHeight * 0.015),
                  //   SizedBox(
                  //     width: double.infinity,
                  //     child: ElevatedButton.icon(
                  //       onPressed: () {
                  //         final orderModel = OrderModel.fromJson(order);

                  //         Navigator.push(
                  //           context,
                  //           MaterialPageRoute(
                  //             builder: (context) => TalentFindNewPrScreen(
                  //               orderModel: orderModel,
                  //             ),
                  //           ),
                  //         ).then((_) => _fetchTalentOrders());
                  //       },
                  //       style: ElevatedButton.styleFrom(
                  //         backgroundColor: AppColors.rainbowAccent,
                  //         foregroundColor: Colors.white,
                  //         padding: EdgeInsets.symmetric(
                  //           vertical: screenHeight * 0.012,
                  //         ),
                  //         shape: RoundedRectangleBorder(
                  //           borderRadius: BorderRadius.circular(10),
                  //         ),
                  //       ),
                  //       icon: Icon(
                  //         Icons.person_search,
                  //         size: screenWidth * 0.04,
                  //       ),
                  //       label: Text(
                  //         'Find a New PR',
                  //         style: TextStyle(
                  //           fontSize: screenWidth * 0.035,
                  //           fontWeight: FontWeight.w600,
                  //         ),
                  //         textScaler: const TextScaler.linear(1.0),
                  //       ),
                  //     ),
                  //   ),
                  // ],
                ],
              ),
            ),
          ],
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
