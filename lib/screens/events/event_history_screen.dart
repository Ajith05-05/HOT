import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/events/event_detail_screen.dart';
import 'package:house_of_talent/screens/events/events_providers.dart';
import 'package:house_of_talent/screens/talent/work_request_detail_screen.dart';
import 'package:house_of_talent/services/event_services.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:intl/intl.dart';

/// Helper to check if a status string or system label represents a completed event.
bool isEventCompletedStatus(dynamic status, dynamic systemLabel) {
  final s1 = (status ?? '').toString().toLowerCase().trim();
  final s2 = (systemLabel ?? '').toString().toLowerCase().trim();
  return s1 == 'event completed' ||
      s1 == 'evenet completed' ||
      s2 == 'event completed' ||
      s2 == 'evenet completed';
}

/// Screen displaying completed work history for Talent users.
class TalentEventHistoryScreen extends ConsumerStatefulWidget {
  const TalentEventHistoryScreen({super.key});

  @override
  ConsumerState<TalentEventHistoryScreen> createState() =>
      _TalentEventHistoryScreenState();
}

class _TalentEventHistoryScreenState
    extends ConsumerState<TalentEventHistoryScreen> {
  List<dynamic> _completedOrders = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _fetchCompletedOrders();
  }

  Future<void> _fetchCompletedOrders() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _hasError = false;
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
        final completed = orders.where((order) {
          if (order is! Map) return false;
          return isEventCompletedStatus(
            order['status'],
            order['system_label'],
          );
        }).toList();

        // Sort newest first by id
        completed.sort((a, b) {
          final idA = int.tryParse(a['id'].toString()) ?? 0;
          final idB = int.tryParse(b['id'].toString()) ?? 0;
          return idB.compareTo(idA);
        });

        setState(() {
          _completedOrders = completed;
          _isLoading = false;
        });
      } else {
        setState(() {
          _completedOrders = [];
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error fetching talent completed history: $e');
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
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
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.2,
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
                color: const Color(0xFFE8E8E8),
                size: 27.r,
              ),
            ),
          ),
        ),
        title: Text(
          'Completed Event History',
          style: TextStyle(
            color: Colors.white,
            fontSize: screenWidth * 0.048,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: _isLoading
              ? const Center(child: GradientCircularProgressIndicator())
              : _hasError
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Error loading history',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: screenWidth * 0.04,
                            ),
                          ),
                          SizedBox(height: screenHeight * 0.02),
                          GradientButton(
                            onPressed: _fetchCompletedOrders,
                            borderRadius: 20,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  : _completedOrders.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.history_toggle_off_rounded,
                                size: screenWidth * 0.16,
                                color: Colors.grey[600],
                              ),
                              SizedBox(height: screenHeight * 0.02),
                              Text(
                                'No completed event history found',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: screenWidth * 0.04,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _fetchCompletedOrders,
                          color: Colors.white,
                          child: ListView.builder(
                            padding: EdgeInsets.all(screenWidth * 0.04),
                            itemCount: _completedOrders.length,
                            itemBuilder: (context, index) {
                              final order = _completedOrders[index];
                              return _buildCompletedOrderCard(
                                order,
                                screenWidth,
                                screenHeight,
                              );
                            },
                          ),
                        ),
        ),
      ),
    );
  }

  Widget _buildCompletedOrderCard(
    Map<String, dynamic> order,
    double screenWidth,
    double screenHeight,
  ) {
    final eventName = order['user_event_name'] ?? 'Event';
    final eventType = order['event_categories_name'] ?? 'Event';
    final eventDate = order['event_date'] ?? '';

    String eventTime = '';
    String eventCity = '';

    if (order['forms'] is List && (order['forms'] as List).isNotEmpty) {
      final form = order['forms'][0];
      if (form is Map<String, dynamic>) {
        eventTime = form['event_time'] ?? '';
        final location = form['event_location'];
        if (location is Map<String, dynamic>) {
          eventCity = location['city'] ?? '';
        }
      }
    }

    String formattedDate = eventDate;
    try {
      final date = DateTime.parse(eventDate);
      formattedDate = DateFormat('MMM d, yyyy').format(date);
    } catch (_) {}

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
        ).then((_) => _fetchCompletedOrders());
      },
      child: Container(
        margin: EdgeInsets.only(bottom: screenHeight * 0.015),
        padding: EdgeInsets.all(screenWidth * 0.04),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(20.r),
          border: Border(
            left: BorderSide(
              color: const Color(0xFF16A34A),
              width: 4.w,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8.r),
                    gradient: AppColors.rainbowGradient,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.rainbowAccent.withValues(alpha: 0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 8.w,
                      vertical: 4.h,
                    ),
                    child: Text(
                      eventType,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.03,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 8.w,
                    vertical: 4.h,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16A34A).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: const Color(0xFF16A34A),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle,
                        color: const Color(0xFF16A34A),
                        size: screenWidth * 0.035,
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        'Completed',
                        style: TextStyle(
                          color: const Color(0xFF16A34A),
                          fontSize: screenWidth * 0.03,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: screenHeight * 0.01),
            Text(
              '$formattedDate ${eventTime.isNotEmpty ? '| $eventTime' : ''}',
              style: TextStyle(
                color: Colors.white,
                fontSize: screenWidth * 0.04,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: screenHeight * 0.005),
            Text(
              eventName,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: screenWidth * 0.035,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (eventCity.isNotEmpty) ...[
              SizedBox(height: screenHeight * 0.01),
              Row(
                children: [
                  Icon(
                    Icons.location_on_sharp,
                    color: Colors.grey[400],
                    size: screenWidth * 0.04,
                  ),
                  SizedBox(width: 4.w),
                  Text(
                    eventCity,
                    style: TextStyle(
                      color: Colors.grey[300],
                      fontSize: screenWidth * 0.03,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Screen displaying completed event history for Customer users.
class CustomerEventHistoryScreen extends ConsumerStatefulWidget {
  const CustomerEventHistoryScreen({super.key});

  @override
  ConsumerState<CustomerEventHistoryScreen> createState() =>
      _CustomerEventHistoryScreenState();
}

class _CustomerEventHistoryScreenState
    extends ConsumerState<CustomerEventHistoryScreen> {
  List<Map<String, dynamic>> _completedEvents = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _fetchCompletedEvents();
  }

  Future<void> _fetchCompletedEvents() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final userId = HiveStorageService.getUserId();
      if (userId == null) {
        throw Exception('User ID not found');
      }

      final response = await EventServices.getAllCustomerOrders(userId);
      final data = jsonDecode(response.body);

      if (!mounted) return;

      if (data['success'] == 1 && data['status_code'] == 200) {
        final dynamic result = data['result'];
        final List<Map<String, dynamic>> parsedEvents = [];

        if (result is Map<String, dynamic>) {
          if (result['events'] is List) {
            final List events = result['events'];
            for (final eventGroup in events) {
              if (eventGroup is! Map) continue;
              final eventId = eventGroup['event_id'];
              if (eventId == null) continue;

              final List<dynamic> groupedEvents =
                  (eventGroup['events'] as List?) ?? [];
              if (groupedEvents.isEmpty) continue;

              final List<Map<String, dynamic>> talents = [];
              for (final item in groupedEvents) {
                if (item is Map) {
                  talents.add(Map<String, dynamic>.from(item));
                }
              }

              if (talents.isEmpty) continue;
              final Map<String, dynamic> eventData =
                  Map<String, dynamic>.from(talents.first);
              eventData['event_id'] ??= eventId;

              final String eventName =
                  (eventData['user_event_name'] ?? '').toString().trim();
              if (eventName.isEmpty) continue;

              // Check if event or any of its talents is completed
              final bool isCompleted = isEventCompletedStatus(
                    eventData['status'],
                    eventData['system_label'],
                  ) ||
                  talents.any((t) => isEventCompletedStatus(
                        t['status'],
                        t['system_label'],
                      ));

              if (isCompleted) {
                parsedEvents.add({
                  'event_data': eventData,
                  'talents': talents,
                });
              }
            }
          } else if (result['data'] is List) {
            final List orders = result['data'];
            final Map<int, Map<String, dynamic>> eventsMap = {};

            for (final order in orders) {
              if (order is! Map) continue;
              final Map<String, dynamic> orderMap =
                  Map<String, dynamic>.from(order);
              final int? eventId = orderMap['event_id'];
              if (eventId == null) continue;

              eventsMap.putIfAbsent(eventId, () {
                return {
                  'event_data': Map<String, dynamic>.from(orderMap),
                  'talents': <Map<String, dynamic>>[],
                };
              });

              (eventsMap[eventId]!['talents'] as List<Map<String, dynamic>>)
                  .add(orderMap);
            }

            for (final eventEntry in eventsMap.values) {
              final Map<String, dynamic> eventData = eventEntry['event_data'];
              final List<Map<String, dynamic>> talents =
                  List<Map<String, dynamic>>.from(eventEntry['talents']);

              final String eventName =
                  (eventData['user_event_name'] ?? '').toString().trim();
              if (eventName.isEmpty) continue;

              final bool isCompleted = isEventCompletedStatus(
                    eventData['status'],
                    eventData['system_label'],
                  ) ||
                  talents.any((t) => isEventCompletedStatus(
                        t['status'],
                        t['system_label'],
                      ));

              if (isCompleted) {
                parsedEvents.add(eventEntry);
              }
            }
          }
        }

        setState(() {
          _completedEvents = _sortEventsByNewest(parsedEvents);
          _isLoading = false;
        });
      } else {
        setState(() {
          _completedEvents = [];
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error fetching customer completed event history: $e');
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> _sortEventsByNewest(List<dynamic> events) {
    final List<Map<String, dynamic>> list = events
        .whereType<Map<String, dynamic>>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    list.sort((a, b) {
      final dataA = a['event_data'] as Map?;
      final dataB = b['event_data'] as Map?;
      final dateA = dataA?['event_date']?.toString();
      final dateB = dataB?['event_date']?.toString();
      final dtA = dateA != null ? DateTime.tryParse(dateA) : null;
      final dtB = dateB != null ? DateTime.tryParse(dateB) : null;

      if (dtA != null && dtB != null) return dtB.compareTo(dtA);
      return 0;
    });

    return list;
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
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.2,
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
                color: const Color(0xFFE8E8E8),
                size: 27.r,
              ),
            ),
          ),
        ),
        title: Text(
          'Completed Event History',
          style: TextStyle(
            color: Colors.white,
            fontSize: screenWidth * 0.048,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: _isLoading
              ? const Center(child: GradientCircularProgressIndicator())
              : _hasError
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Error loading history',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: screenWidth * 0.04,
                            ),
                          ),
                          SizedBox(height: screenHeight * 0.02),
                          GradientButton(
                            onPressed: _fetchCompletedEvents,
                            borderRadius: 20,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  : _completedEvents.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.history_toggle_off_rounded,
                                size: screenWidth * 0.16,
                                color: Colors.grey[600],
                              ),
                              SizedBox(height: screenHeight * 0.02),
                              Text(
                                'No completed event history found',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: screenWidth * 0.04,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _fetchCompletedEvents,
                          color: Colors.white,
                          child: ListView.builder(
                            padding: EdgeInsets.all(screenWidth * 0.04),
                            itemCount: _completedEvents.length,
                            itemBuilder: (context, index) {
                              final event = _completedEvents[index];
                              final eventData = event['event_data'];
                              final talents = (event['talents'] as List)
                                  .whereType<Map<String, dynamic>>()
                                  .toList();
                              return _buildCompletedEventCard(
                                eventData,
                                talents,
                                screenWidth,
                                screenHeight,
                              );
                            },
                          ),
                        ),
        ),
      ),
    );
  }

  Widget _buildCompletedEventCard(
    Map<String, dynamic> eventData,
    List<Map<String, dynamic>> talents,
    double screenWidth,
    double screenHeight,
  ) {
    final eventName = eventData['user_event_name'] ?? 'Event';
    final eventDate = eventData['event_date'] ?? '';

    String formattedDate = eventDate;
    try {
      final date = DateTime.parse(eventDate);
      formattedDate =
          '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';
    } catch (_) {}

    String eventTime = '';
    if (eventData['forms'] != null &&
        eventData['forms'] is List &&
        (eventData['forms'] as List).isNotEmpty) {
      final forms = eventData['forms'][0];
      if (forms is Map && forms.containsKey('event_time')) {
        eventTime = ' | ${forms['event_time']}';
      }
    }

    return GestureDetector(
      onTap: () {
        final dynamic idDynamic = eventData['event_id'];
        int? eventId;
        if (idDynamic is int) {
          eventId = idDynamic;
        } else if (idDynamic is String) {
          eventId = int.tryParse(idDynamic);
        }
        if (eventId == null) return;

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => EventDetailScreen(
              eventId: eventId!,
            ),
          ),
        ).then((_) => _fetchCompletedEvents());
      },
      child: Container(
        margin: EdgeInsets.only(bottom: screenHeight * 0.015),
        padding: EdgeInsets.all(screenWidth * 0.04),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(15.r),
          border: Border(
            left: BorderSide(
              color: const Color(0xFF16A34A),
              width: 4.w,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox(
                  width: screenWidth * 0.3,
                  height: screenWidth * 0.1,
                  child: Stack(
                    children: [
                      for (int i = 0; i < talents.length && i < 4; i++)
                        Positioned(
                          left: i * screenWidth * 0.05,
                          child: ProfileImageWidget(
                            imageUrl: talents[i]['profile_image'] as String?,
                            size: screenWidth * 0.1,
                            borderColor: Colors.black,
                            borderWidth: 2,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 8.w,
                    vertical: 4.h,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16A34A).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: const Color(0xFF16A34A),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle,
                        color: const Color(0xFF16A34A),
                        size: screenWidth * 0.035,
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        'Completed',
                        style: TextStyle(
                          color: const Color(0xFF16A34A),
                          fontSize: screenWidth * 0.03,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: screenHeight * 0.015),
            Row(
              children: [
                Text(
                  eventName,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: screenWidth * 0.048,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.chevron_right,
                  color: Colors.white,
                  size: screenWidth * 0.06,
                ),
              ],
            ),
            SizedBox(height: screenHeight * 0.005),
            Text(
              '$formattedDate$eventTime',
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: screenWidth * 0.035,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
