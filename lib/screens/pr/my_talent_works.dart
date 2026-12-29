import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';
import 'package:house_of_talent/screens/talent/work_request_detail_screen.dart';
import 'package:house_of_talent/services/notifications/notification_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:intl/intl.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/utils/event_dedupe_utils.dart';
import 'package:house_of_talent/utils/pr_notification_utils.dart';

class MyTalentWorkScreen extends StatefulWidget {
  final TalentModel talent;
  const MyTalentWorkScreen({super.key, required this.talent});

  @override
  State<MyTalentWorkScreen> createState() => _MyTalentWorkScreenState();
}
class _MyTalentWorkScreenState extends State<MyTalentWorkScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late TabController _interestedSubTabController;
  List<dynamic> _requestedOrders = [];
  List<dynamic> pastOrders = [];
  List<dynamic> _interestedOrders = [];
  List<dynamic> _declinedOrders = [];
  List<dynamic> _paymentRequestedConfirmedOrders = [];
  List<dynamic> _confirmedOrders = [];
  bool _isLoadingOrders = true;
  bool _hasOrdersError = false;
  int _previousTabIndex = 0;
  int _interestedSubTabIndex = 0; // 0 = Interested, 1 = Declined
  int idFromTalent = 0;
  final Set<int> _movingOrderIds = {};
  StreamSubscription<int>? _orderRefreshSub;

  List<Map<String, dynamic>> _extractPrDetails(Map<String, dynamic> order) {
    final value = order['pr_details'];
    if (value is List) {
      return value.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    if (value is Map) {
      return [Map<String, dynamic>.from(value)];
    }
    return const [];
  }

  bool _isAssignedToPr(Map<String, dynamic> order, int currentPrId) {
    final dynamic prIdRaw = order['publicrelation_id'];
    final int? prId =
        prIdRaw is int ? prIdRaw : int.tryParse(prIdRaw?.toString() ?? '');
    if (prId != null && prId == currentPrId) {
      return true;
    }

    final prDetails = _extractPrDetails(order);
    return prDetails.any((entry) {
      final entryId = int.tryParse(entry['id']?.toString() ?? '');
      if (entryId != currentPrId) return false;
      final status = (entry['status'] ?? '').toString().toLowerCase().trim();
      return status != 'denied' && status != 'rejected';
    });
  }

  void _removeOrderLocally(int orderId) {
    bool isSameOrder(dynamic item) {
      if (item is! Map) return false;
      final raw = item['id'];
      final id = raw is int ? raw : int.tryParse(raw?.toString() ?? '');
      return id == orderId;
    }

    setState(() {
      _requestedOrders.removeWhere(isSameOrder);
      _interestedOrders.removeWhere(isSameOrder);
      _declinedOrders.removeWhere(isSameOrder);
      _confirmedOrders.removeWhere(isSameOrder);
      _paymentRequestedConfirmedOrders.removeWhere(isSameOrder);
      pastOrders.removeWhere(isSameOrder);
    });
  }
  
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _interestedSubTabController = TabController(length: 2, vsync: this);

    // Listen to main tab changes
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging &&
          _tabController.index != _previousTabIndex) {
        _previousTabIndex = _tabController.index;
        setState(() {
          _isLoadingOrders = true;
          _requestedOrders = [];
          pastOrders = [];
          _interestedOrders = [];
          _declinedOrders = [];
          _paymentRequestedConfirmedOrders = [];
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

      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text(
            'Could not update work request. Please try again.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _fetchTalentOrders() async {
    if (!mounted) return;
    setState(() {
      _isLoadingOrders = true;
      _hasOrdersError = false;
    });
    try {
      final response =
          await OrderServices.getAllTalentOrders(widget.talent.id, '');
      final data = jsonDecode(response.body);
      if (!mounted) return;
      if (data['success'] == 1 && data['result']?['data'] != null) {
        final List<dynamic> rawOrders = dedupeOrderRows(
          data['result']['data'],
          defaultTalentId: widget.talent.id,
        );
        // Exclude orders that are already assigned to this PR, so that
        // "My Talents" only shows events where some other PR (or none)
        // is assigned. Those with this PR assigned will appear in
        // PRWorkScreen instead.
        final int? currentPrId = HiveStorageService.getPRId();
        final List<dynamic> orders = rawOrders.where((order) {
          if (currentPrId == null) return true;
          final orderMap = Map<String, dynamic>.from(order);
          // Keep only orders that are NOT already assigned to this PR
          // (checking both publicrelation_id and pr_details).
          return !_isAssignedToPr(orderMap, currentPrId);
        }).toList();
        setState(() {
          _requestedOrders = orders.where((order) {
            final key = resolveOrderStatusKey(order);
            return key == 'requested' || key == 'request pending';
          }).toList();
          _interestedOrders = orders
              .where((order) => resolveOrderStatusKey(order) == 'interested')
              .toList();
          _declinedOrders = orders.where((order) {
            final key = resolveOrderStatusKey(order);
            return key == 'not interested' || key == 'declined';
          }).toList();
          _confirmedOrders = orders.where((order) {
            final key = resolveOrderStatusKey(order);
            return key == 'confirmed' || key == 'event day';
          }).toList();
          _paymentRequestedConfirmedOrders = orders
              .where(
                (order) => resolveOrderStatusKey(order) == 'payment requested',
              )
              .toList();
          pastOrders = _interestedOrders +
              _declinedOrders +
              _confirmedOrders +
              _paymentRequestedConfirmedOrders;
          _isLoadingOrders = false;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _requestedOrders = [];
          pastOrders = [];
          _interestedOrders = [];
          _paymentRequestedConfirmedOrders = [];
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

  List<Color> listColors = [
    Color(0xff4567D4),
    Color(0xffAC8E3F),
    Color(0xffAC3F3F),
    Color(0xff557CB2),
    Color(0xffB25577),
  ];
  @override
  Widget build(BuildContext context) {
    final profileImage = HiveStorageService.getProfileImage();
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
        ),
        body: Stack(
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: AppColors.screenScaffoldGradient,
              ),
            ),
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: screenHeight * 0.02),

                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: screenWidth * 0.09,
                          backgroundColor: Colors.white,
                          child: CircleAvatar(
                            radius: screenWidth * 0.085,
                            backgroundImage: NetworkImage(widget.talent.image),
                            backgroundColor: Colors.grey.shade300,
                          ),
                        ),
                        SizedBox(width: screenWidth * 0.04),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.talent.name,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                '${widget.talent.industryExperience} Yr experiance',
                                style: TextStyle(
                                  color: Colors.grey[300],
                                  fontSize: 12.sp,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Row(
                                children: [
                                  _buildStatBlock(
                                    count: _requestedOrders.length,
                                    label: "Upcoming",
                                    countColor: AppColors.rainbowAccent,
                                    screenWidth: screenWidth,
                                  ),
                                  Container(
                                    height: 40.h,
                                    width: 1.5,
                                    color: Colors.white.withOpacity(0.3),
                                  ),
                                  SizedBox(width: 20.w),
                                  _buildStatBlock(
                                    count: pastOrders.length,
                                    label: "Completed",
                                    countColor: Colors.white,
                                    screenWidth: screenWidth,
                                  ),
                                ],
                              ),
                              SizedBox(height: 4.h),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 0, vertical: 12.h),
                    child: Divider(
                      thickness: .5,
                      color: Colors.grey,
                    ),
                  ),
                  // Content
                  Expanded(
                    child: _buildInterestedTab(screenWidth, screenHeight),
                  ),
                ],
              ),
            ),
          ],
        ));
  }

  Widget _buildStatBlock({
    required int count,
    required String label,
    required Color countColor,
    required double screenWidth,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            count.toString(),
            style: TextStyle(
              color: countColor,
              fontSize: 26.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[300],
              fontSize: 12.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInterestedTab(double screenWidth, double screenHeight) {
    final List<dynamic> filteredOrders =
        _interestedSubTabIndex == 0 ? _requestedOrders : pastOrders;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16.w, 0, 0, 8.h),
          child: Row(
            children: List.generate(
              2,
              (index) {
                final text = index == 0 ? "New" : "Past Orders";
                final isSelected = _interestedSubTabIndex == index;
                return Padding(
                  padding: EdgeInsets.only(right: 8.w),
                  child: SelectableChip(
                    label: text,
                    isSelected: isSelected,
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 6.h,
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
        SizedBox(height: screenHeight * 0.005),
        // Orders list
        Expanded(
          child: _buildOrdersList(
            filteredOrders,
            screenWidth,
            screenHeight,
            _interestedSubTabIndex == 0,
            false,
          ),
        ),
      ],
    );
  }

  Widget _buildOrdersList(
    List<dynamic> orders,
    double screenWidth,
    double screenHeight,
    bool showFindPRButton,
    bool isRequested,
  ) {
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
                fontSize: screenWidth * 0.04,
              ),
              textScaler: const TextScaler.linear(1.0),
            ),
            SizedBox(height: screenHeight * 0.02),
            ElevatedButton(
              onPressed: _fetchTalentOrders,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.rainbowAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20.r),
                ),
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (orders.isEmpty) {
      return Center(
        child: Text(
          'No New requests found',
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: screenWidth * 0.04,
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
        Expanded(
          child: RefreshIndicator(
            onRefresh: _fetchTalentOrders,
            color: Colors.white,
            child: ListView.builder(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
              itemCount: orders.length,
              itemBuilder: (context, index) {
                final order = orders[index];

                final cardColor = getCycledColor(index, listColors);

                return _buildOrderCard(order, screenWidth, screenHeight,
                    showFindPRButton, cardColor, isRequested);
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
  Widget _buildOrderCard(
      Map<String, dynamic> order,
      double screenWidth,
      double screenHeight,
      bool showFindPRButton,
      Color color,
      bool isRequested) {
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
    bool completed = false;

    try {
      final date = DateTime.parse(eventDate);

      formattedDate = DateFormat('MMM d, yyyy').format(date);

      if (date.isBefore(DateTime.now())) {
        completed = true;
      }
    } catch (e) {
      // Keep original format if parsing fails
    }

    // Determine if this order can be moved to My Work for the current PR
    final dynamic prIdRaw = order['publicrelation_id'];
    final int? assignedPrId =
        prIdRaw is int ? prIdRaw : int.tryParse(prIdRaw?.toString() ?? '');
    final int? currentPrId = HiveStorageService.getPRId();
    final prDetailsList = _extractPrDetails(order);
    final bool hasActivePrInDetails = prDetailsList.any((entry) {
      final status = (entry['status'] ?? '').toString().toLowerCase().trim();
      return status == 'requested' ||
          status == 'pending' ||
          status == 'accept' ||
          status == 'accepted';
    });
    // Allow "Move to My Work" only when no PR is already actively assigned
    final bool canMoveToMyWork = currentPrId != null &&
        (assignedPrId == null || assignedPrId == 0) &&
        !hasActivePrInDetails;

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
              chatNeed: false,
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
        margin: EdgeInsets.only(bottom: screenHeight * 0.01),
        padding: EdgeInsets.all(screenWidth * 0.04),
        decoration: BoxDecoration(
            color: const Color(0xFF2A2A2A),
            borderRadius: BorderRadius.circular(20.r),
            border: Border(
              left: BorderSide(
                color: completed
                    ? Colors.green
                    : true
                        ? color
                        : Colors.transparent,
                width: 4.w,
              ),
            )),
        child: Row(
          children: [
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
                          borderRadius: BorderRadius.circular(10.r),
                          gradient:
                              completed ? null : AppColors.rainbowGradient,
                          color: completed ? Colors.green : null,
                          boxShadow: completed
                              ? null
                              : [
                                  BoxShadow(
                                    color: AppColors.rainbowAccent
                                        .withValues(alpha: 0.3),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                        ),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(8.w, 6.h, 8.w, 6.h),
                          child: Text(
                            completed ? 'Completed' : eventType,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.03,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ),
                      ),
                      if (completed) ...[
                        Text(
                          eventType,
                          style: TextStyle(
                            color: color,
                            fontSize: screenWidth * 0.03,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ]
                    ],
                  ),

                  SizedBox(height: screenHeight * 0.005),

                  // Event Name
                  Text(
                    '$formattedDate | $eventTime',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: screenWidth * 0.04,
                      // fontWeight: FontWeight.bold,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                  SizedBox(height: screenHeight * 0.005),

                  // Event Date
                  Text(
                    eventName,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: screenWidth * 0.035,
                      fontWeight: FontWeight.w600,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),

                  SizedBox(height: screenHeight * 0.01),

                  // Event Preview
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        flex: 1,
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on_sharp,
                              color: Colors.grey,
                            ),
                            Text(
                              eventCity,
                              style: TextStyle(
                                color: Colors.grey[200],
                                fontSize: screenWidth * 0.03,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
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
                                      vertical: screenHeight * 0.012,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10.r),
                                    ),
                                  ),
                                  child: Text(
                                    'Decline',
                                    style: TextStyle(
                                      fontSize: screenWidth * 0.035,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                ),
                              ),
                              SizedBox(width: screenWidth * 0.03),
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
                                          chatNeed: false,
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
                                      vertical: screenHeight * 0.012,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10.r),
                                    ),
                                  ),
                                  child: Text(
                                    'View Details',
                                    style: TextStyle(
                                      fontSize: screenWidth * 0.035,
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

                  if (!isRequested && canMoveToMyWork) ...[
                    SizedBox(height: screenHeight * 0.01),
                    Builder(
                      builder: (_) {
                        final dynamic idDynamic = order['id'];
                        final int? orderId = idDynamic is int
                            ? idDynamic
                            : int.tryParse(idDynamic?.toString() ?? '');
                        final bool isMoving =
                            orderId != null && _movingOrderIds.contains(orderId);

                        return SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: isMoving
                                ? null
                                : () async {
                                    if (orderId == null) {
                                      return;
                                    }
                                    setState(
                                        () => _movingOrderIds.add(orderId));

                                    try {
                                      // 1) Assign this PR to the order in pr_details
                                      final prResponse = await OrderServices
                                          .updatePROrderStatus(
                                        orderId,
                                        currentPrId,
                                        'accept',
                                        existingPrDetails: prDetailsList,
                                      );
                                      if (!mounted) return;

                                      if (prResponse.statusCode != 200 &&
                                          prResponse.statusCode != 201) {
                                        setState(() =>
                                            _movingOrderIds.remove(orderId));
                                        AppMessenger.showSnackBar(
                                          context,
                                          const SnackBar(
                                            content: Text(
                                                'Failed to move to My Work.'),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                        return;
                                      }

                                      // 2) Only mark Interested if not already Confirmed / Payment Requested
                                      final currentStatus =
                                          (order['status'] ?? 'Requested')
                                              .toString();
                                      final currentStatusLower =
                                          currentStatus.toLowerCase().trim();
                                      final currentSystemLabel =
                                          (order['system_label'] ?? 'Requested')
                                              .toString();

                                      bool statusOk = true;
                                      if (currentStatusLower != 'confirmed' &&
                                          currentStatusLower !=
                                              'payment requested' &&
                                          currentStatusLower != 'interested') {
                                        final statusResponse =
                                            await OrderServices
                                                .updateOrderStatus(
                                          orderId,
                                          currentStatus,
                                          currentSystemLabel,
                                          'Interested',
                                          'Interested',
                                          2,
                                        );
                                        if (!mounted) return;
                                        final statusParsed =
                                            jsonDecode(statusResponse.body);
                                        statusOk =
                                            statusParsed['success'] == 1;
                                      }

                                      // Immediately remove from Past Orders / local lists
                                      _movingOrderIds.remove(orderId);
                                      _removeOrderLocally(orderId);

                                      AppMessenger.showSnackBar(
                                        context,
                                        SnackBar(
                                          content: Text(
                                            statusOk
                                                ? 'Moved to My Work successfully.'
                                                : 'Moved to My Work, but status update failed.',
                                          ),
                                          backgroundColor: statusOk
                                              ? Colors.green
                                              : Colors.orange,
                                        ),
                                      );
                                      _fetchTalentOrders();
                                    } catch (e) {
                                      print('Error moving to My Work: $e');
                                      if (!mounted) return;
                                      setState(() =>
                                          _movingOrderIds.remove(orderId));
                                      AppMessenger.showSnackBar(
                                        context,
                                        const SnackBar(
                                          content: Text(
                                            'Could not assign work to you. Please try again.',
                                          ),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.rainbowAccent,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(
                                vertical: screenHeight * 0.012,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                            ),
                            child: Text(
                              isMoving ? 'Moving...' : 'Move to My Work',
                              style: TextStyle(
                                fontSize: screenWidth * 0.035,
                                fontWeight: FontWeight.w600,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                          ),
                        );
                      },
                    ),
                  ],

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
                  child: ElevatedButton(
                    onPressed: widget.onReject,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.rainbowAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30.r),
                      ),
                      padding: EdgeInsets.symmetric(
                        vertical: widget.screenHeight * 0.015,
                      ),
                    ),
                    child: Text(
                      'Submit',
                      style: TextStyle(
                        color: Colors.white,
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
