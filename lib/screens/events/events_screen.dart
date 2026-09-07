import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/providers/pre_selected_talent_provider.dart';
import 'package:house_of_talent/screens/events/create_event_step1_screen.dart';
import 'package:house_of_talent/screens/events/event_detail_screen.dart';
import 'package:house_of_talent/screens/events/event_history_screen.dart';
import 'package:house_of_talent/screens/events/events_providers.dart';
import 'package:house_of_talent/screens/plans/choose_plan_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/widgets/shimmer_widgets.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    // Trigger the initial fetch via Riverpod so the data is stored in global state.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(eventsProvider.notifier).fetchEvents();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // Future<void> _fetchMyEvents() async {
  //   if (!mounted) return;
  //   setState(() {
  //     _isLoadingEvents = true;
  //     _hasEventsError = false;
  //   });

  //   try {
  //     final userId = HiveStorageService.getUserId();
  //     if (userId == null) {
  //       throw Exception('User ID not found');
  //     }

  //     final response = await EventServices.getAllCustomerOrders(userId);
  //     final data = jsonDecode(response.body);

  //     if (data['success'] == 1 && data['status_code'] == 200) {
  //       final dynamic result = data['result'];
  //       final List<Map<String, dynamic>> parsedEvents = [];

  //       if (result is Map<String, dynamic>) {
  //         // New API shape: result.data is a flat list of event objects
  //         if (result['data'] != null && result['data'] is List) {
  //           final List events = result['data'];
  //           for (final event in events) {
  //             if (event is! Map) continue;

  //             final Map<String, dynamic> eventData =
  //                 Map<String, dynamic>.from(event);

  //             // Extract talents list if present
  //             final List<Map<String, dynamic>> talents = [];
  //             if (eventData['talents'] != null &&
  //                 eventData['talents'] is List) {
  //               for (final t in (eventData['talents'] as List)) {
  //                 if (t is Map) {
  //                   talents.add(Map<String, dynamic>.from(t));
  //                 }
  //               }
  //             }

  //             parsedEvents.add({
  //               'event_data': eventData,
  //               'talents': talents,
  //             });
  //           }
  //         }
  //       }

  //       if (!mounted) return;
  //       final sortedEvents = _sortEventsByNewest(parsedEvents);
  //       setState(() {
  //         _myEvents = sortedEvents;
  //         _isLoadingEvents = false;
  //       });
  //     } else {
  //       if (!mounted) return;
  //       setState(() {
  //         _myEvents = [];
  //         _isLoadingEvents = false;
  //       });
  //     }
  //   } catch (e) {
  //     print('Error fetching events: $e');
  //     if (!mounted) return;
  //     setState(() {
  //       _hasEventsError = true;
  //       _isLoadingEvents = false;
  //     });
  //   }
  // }

  // Future<void> _fetchMyEvents() async {
  //   if (!mounted) return;
  //   setState(() {
  //     _isLoadingEvents = true;
  //     _hasEventsError = false;
  //   });

  //   try {
  //     final userId = HiveStorageService.getUserId();
  //     if (userId == null) {
  //       throw Exception('User ID not found');
  //     }

  //     final response = await EventServices.getAllCustomerOrders(userId);
  //     final data = jsonDecode(response.body);

  //     if (data['success'] == 1 && data['status_code'] == 200) {
  //       final dynamic result = data['result'];
  //       final List<Map<String, dynamic>> parsedEvents = [];

  //       if (result is Map<String, dynamic>) {
  //         if (result['events'] != null && result['events'] is List) {
  //           final List events = result['events'];
  //           for (final eventGroup in events) {
  //             if (eventGroup is! Map) continue;

  //             final Map<String, dynamic> groupMap =
  //                 Map<String, dynamic>.from(eventGroup);
  //             final List<dynamic> groupedEvents =
  //                 (groupMap['events'] as List?) ?? [];

  //             final List<Map<String, dynamic>> groupTalents = [];
  //             for (final item in groupedEvents) {
  //               if (item is Map) {
  //                 groupTalents.add(Map<String, dynamic>.from(item));
  //               }
  //             }

  //             if (groupTalents.isEmpty) continue;

  //             final Map<String, dynamic> eventData =
  //                 Map<String, dynamic>.from(groupTalents.first);
  //             if (groupMap['event_id'] != null &&
  //                 eventData['event_id'] == null) {
  //               eventData['event_id'] = groupMap['event_id'];
  //             }

  //             if (!eventData.containsKey('user_event_name')) {
  //               continue;
  //             }

  //             parsedEvents.add({
  //               'event_data': eventData,
  //               'talents': groupTalents,
  //             });
  //           }
  //         } else if (result['data'] != null && result['data'] is List) {
  //           final List orders = result['data'];
  //           final Map<int, Map<String, dynamic>> eventsMap = {};

  //           for (final order in orders) {
  //             if (order is! Map) continue;

  //             final Map<String, dynamic> orderMap =
  //                 Map<String, dynamic>.from(order);
  //             final dynamic eventIdDynamic = orderMap['event_id'];
  //             if (eventIdDynamic is! int) continue;

  //             eventsMap.putIfAbsent(eventIdDynamic, () {
  //               return {
  //                 'event_data': Map<String, dynamic>.from(orderMap),
  //                 'talents': <Map<String, dynamic>>[],
  //               };
  //             });

  //             final List<Map<String, dynamic>> talents =
  //                 (eventsMap[eventIdDynamic]!['talents']
  //                     as List<Map<String, dynamic>>);
  //             talents.add(Map<String, dynamic>.from(orderMap));
  //           }

  //           // Only add events that have a valid user_event_name
  //           for (final eventEntry in eventsMap.values) {
  //             final Map<String, dynamic> eventDataMap =
  //                 eventEntry['event_data'] as Map<String, dynamic>;
  //             if (!eventDataMap.containsKey('user_event_name')) {
  //               continue;
  //             }
  //             parsedEvents.add(eventEntry);
  //           }
  //         }
  //       }

  //       if (!mounted) return;
  //       final sortedEvents = _sortEventsByNewest(parsedEvents);
  //       setState(() {
  //         _myEvents = sortedEvents;
  //         _isLoadingEvents = false;
  //       });
  //     } else {
  //       if (!mounted) return;
  //       setState(() {
  //         _myEvents = [];
  //         _isLoadingEvents = false;
  //       });
  //     }
  //   } catch (e) {
  //     print('Error fetching events: $e');
  //     if (!mounted) return;
  //     setState(() {
  //       _hasEventsError = true;
  //       _isLoadingEvents = false;
  //     });
  //   }
  // }
  @override
  Widget build(BuildContext context) {
    final eventsState = ref.watch(eventsProvider);
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    // Full-page shimmer while loading events
    if (eventsState.isLoading) {
      return _buildEventsScreenShimmer(screenWidth, screenHeight);
    }

    // Empty state: simple layout with title and create button, no tabs
    if (eventsState.events.isEmpty) {
      return Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: Column(
          children: [
            Expanded(
              child: _buildCreateEventTab(screenWidth, screenHeight),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.screenScaffoldGradient,
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Subtitle
              Padding(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                child: Text(
                  'Manage and track your created events.',
                  maxLines: 2,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: screenWidth * 0.04,
                  ),
                  textScaleFactor: 1.0,
                ),
              ),
              Padding(
                padding: EdgeInsets.all(screenHeight * 0.015),
                child: Container(
                  height: 1.5,
                  decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                    Colors.grey[700]!,
                    Colors.grey[800]!,
                    Colors.transparent
                  ])),
                ),
              ),

              Padding(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Event List',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: screenWidth * 0.05,
                        fontWeight: FontWeight.bold,
                        height: 1.5,
                      ),
                      textScaleFactor: 1.0,
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                const CustomerEventHistoryScreen(),
                          ),
                        );
                      },
                      child: Container(
                        padding: EdgeInsets.all(screenWidth * 0.025),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2A2A2A),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.history,
                          color: Colors.white,
                          size: screenWidth * 0.055,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: screenHeight * 0.01),

              // Content
              Expanded(
                child: _buildMyEventsTab(screenWidth, screenHeight),
              ),
            ],
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: GradientButton(
              borderRadius: 999,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              onPressed: () => _onCreateEventPressed(screenWidth, screenHeight),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add, color: Colors.white, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'New Event',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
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

  Future<void> _onCreateEventPressed(
    double screenWidth,
    double screenHeight,
  ) async {
    await ref.read(subscriptionProvider.notifier).refreshSubscriptionPlan();
    final subscriptionState = ref.read(subscriptionProvider);
    final hasActivePlan = subscriptionState.hasActivePlan;

    if (!mounted) return;

    if (hasActivePlan) {
      ref.read(preSelectedTalentIdProvider.notifier).state = null;
      ref.read(preSelectedTalentCategoryProvider.notifier).state = null;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const CreateEventStep1Screen(),
        ),
      );
      return;
    }

    AppMessenger.clear(context);
    AppMessenger.show(
      context,
      message: 'No active subscription found. Please subscribe.',
      backgroundColor: Colors.red,
      duration: const Duration(milliseconds: 1500),
    );
    Future<void>.delayed(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      _showSubscriptionDialog(context, screenWidth, screenHeight);
    });
  }

  Widget _buildMyEventsTab(double screenWidth, double screenHeight) {
    final eventsState = ref.watch(eventsProvider);

    if (eventsState.hasError) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Error loading events',
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: screenWidth * 0.04,
              ),
              textScaler: const TextScaler.linear(1.0),
            ),
            SizedBox(height: screenHeight * 0.02),
            GradientButton(
              onPressed: () {
                ref.read(eventsProvider.notifier).refresh();
              },
              borderRadius: 22,
              child: const Text(
                'Retry',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (eventsState.events.isEmpty) {
      // Check if user has an active, non-expired subscription plan
      final subscriptionState = ref.read(subscriptionProvider);
      final bool hasActivePlan = subscriptionState.hasActivePlan;

      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'No events created yet',
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: screenWidth * 0.04,
              ),
              textScaler: const TextScaler.linear(1.0),
            ),
            SizedBox(height: screenHeight * 0.02),
            SizedBox(
              width: screenWidth * 0.55,
              height: 44,
              child: GradientButton(
                onPressed: () {
                  if (hasActivePlan) {
                    ref.read(preSelectedTalentIdProvider.notifier).state = null;
                    ref.read(preSelectedTalentCategoryProvider.notifier).state =
                        null;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const CreateEventStep1Screen(),
                      ),
                    );
                  } else {
                    // Subscription missing or expired
                    final messenger = ScaffoldMessenger.of(context);
                    messenger.clearSnackBars();
                    AppMessenger.showSnackBar(context, 
                      const SnackBar(
                        content: Text(
                          'No active subscription found. Please subscribe.',
                          style: TextStyle(color: Colors.white),
                        ),
                        backgroundColor: Colors.red,
                      ),
                    );
                    _showSubscriptionDialog(context, screenWidth, screenHeight);
                  }
                },
                borderRadius: 22,
                child: const Text(
                  'Create Event',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(eventsProvider.notifier).refresh(),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: ListView.builder(
          padding: const EdgeInsets.only(bottom: 88),
          itemCount: eventsState.events.length,
          itemBuilder: (context, index) {
            final event = eventsState.events[index];
            final eventData = event['event_data'];
            final talents = (event['talents'] as List)
                .whereType<Map<String, dynamic>>()
                .toList();
            return _buildEventCard(
                eventData, talents, screenWidth, screenHeight);
          },
        ),
      ),
    );
  }

  Widget _buildEventCard(
      Map<String, dynamic> eventData,
      List<Map<String, dynamic>> talents,
      double screenWidth,
      double screenHeight) {
    final eventName = eventData['user_event_name'] ?? 'Event';
    final eventDate = eventData['event_date'] ?? '';
    final eventLocation = _getEventLocation(eventData);

    // Format date
    String formattedDate = eventDate;
    try {
      final date = DateTime.parse(eventDate);
      formattedDate =
          '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';
    } catch (e) {
      // Keep original format if parsing fails
    }

    // Get time from forms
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
        // Safely extract event_id and navigate with just the ID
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
        );
      },
      child: Container(
        margin: EdgeInsets.only(bottom: screenHeight * 0.015),
        padding: EdgeInsets.all(screenWidth * 0.04),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Talent Profile Images
            SizedBox(
              width: screenWidth * 0.3,
              height: screenWidth * 0.12,
              child: Stack(
                children: [
                  for (int i = 0; i < talents.length && i < 5; i++)
                    Positioned(
                      left: i * screenWidth * 0.055,
                      child: ProfileImageWidget(
                        imageUrl: talents[i]['profile_image'] as String?,
                        size: screenWidth * 0.12,
                        borderColor: Colors.black,
                        borderWidth: 2,
                      ),
                    ),
                  if (talents.length > 5)
                    Positioned(
                      left: 5 * screenWidth * 0.055,
                      child: Container(
                        width: screenWidth * 0.12,
                        height: screenWidth * 0.12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.black,
                            width: 2,
                          ),
                          gradient: AppColors.rainbowGradient,
                        ),
                        child: Center(
                          child: Text(
                            '+${talents.length - 5}',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.03,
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

            SizedBox(height: screenHeight * 0.02),

            // Event Name
            Row(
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
                const Spacer(),
                Icon(
                  Icons.chevron_right,
                  color: Colors.white,
                  size: screenWidth * 0.07,
                ),
              ],
            ),

            SizedBox(height: screenHeight * 0.01),

            // Event Date and Time
            Text(
              '$formattedDate$eventTime',
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: screenWidth * 0.035,
              ),
              textScaler: const TextScaler.linear(1.0),
            ),

            SizedBox(height: screenHeight * 0.005),

            // Event Location
            Text(
              eventLocation,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: screenWidth * 0.035,
              ),
              textScaler: const TextScaler.linear(1.0),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  String _getEventLocation(Map<String, dynamic> eventData) {
    if (eventData['forms'] != null &&
        eventData['forms'] is List &&
        (eventData['forms'] as List).isNotEmpty) {
      final forms = eventData['forms'][0];
      if (forms is Map && forms.containsKey('address')) {
        final address = forms['address'] as String?;
        if (address != null && address.isNotEmpty) {
          final List<String> parts = address
              .split(',')
              .map((part) => part.trim())
              .where((part) => part.isNotEmpty)
              .toList();

          if (parts.length >= 3) {
            return '${parts[1]}, ${parts[2]}';
          } else if (parts.length >= 2) {
            return parts.sublist(1).join(', ');
          } else if (parts.isNotEmpty) {
            return parts.first;
          }
        }
      }
    }
    return 'Location not specified';
  }

  Widget _buildCreateEventTab(double screenWidth, double screenHeight) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Start by creating\nyour event and bring\npeople together.',
            style: TextStyle(
              fontSize: screenWidth * 0.085,
              fontWeight: FontWeight.bold,
              height: 1.2,
              color: Colors.white,
            ),
            textScaleFactor: 1.0,
          ),

          SizedBox(height: screenHeight * 0.02),

          // Subtitle
          Text(
            'Plan, manage, and track everything in one place',
            style: TextStyle(
              color: Colors.white,
              fontSize: screenWidth * 0.035,
              height: 1.5,
            ),
            textScaleFactor: 1.0,
          ),

          SizedBox(height: screenHeight * 0.03),

          // Create Event Button
          SizedBox(
            width: double.infinity,
            height: 44,
            child: GradientButton(
              onPressed: () async {
                print(
                    'objectobjectobjectobjectobject'); // Check if user has an active subscription plan
                await ref
                    .read(subscriptionProvider.notifier)
                    .refreshSubscriptionPlan();
                final subscriptionState = ref.read(subscriptionProvider);
                final hasActivePlan = subscriptionState.hasActivePlan;

                if (hasActivePlan) {
                  ref.read(preSelectedTalentIdProvider.notifier).state = null;
                  ref.read(preSelectedTalentCategoryProvider.notifier).state =
                      null;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const CreateEventStep1Screen(),
                    ),
                  );
                } else {
                  _showSubscriptionDialog(context, screenWidth, screenHeight);
                }
              },
              borderRadius: 22,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_awesome,
                    color: Colors.white,
                    size: 16,
                  ),
                  SizedBox(width: screenWidth * 0.02),
                  const Text(
                    'Create an event',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                    textScaler: TextScaler.linear(1.0),
                  ),
                ],
              ),
            ),
          ),

          SizedBox(height: screenHeight * 0.1),
        ],
      ),
    );
  }

  void _showSubscriptionDialog(
      BuildContext context, double screenWidth, double screenHeight) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      builder: (context) => ClipRRect(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(30),
          topRight: Radius.circular(30),
        ),
        child: Container(
          decoration: const BoxDecoration(
            gradient: AppColors.screenScaffoldGradient,
          ),
          child: Stack(
            children: [
              Positioned(
                top: -34,
                left: -103,
                child: Container(
                  width: 308,
                  height: 308,
                  decoration: BoxDecoration(
                    color: const Color(0x1AD9D9D9),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0x14FFFFFF),
                      width: 1,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 340,
                left: 162,
                child: Container(
                  width: 308,
                  height: 308,
                  decoration: BoxDecoration(
                    color: const Color(0x1AD9D9D9),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0x14FFFFFF),
                      width: 1,
                    ),
                  ),
                ),
              ),
              // Content
              Padding(
                padding: EdgeInsets.all(screenWidth * 0.06),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Close button
                    Align(
                      alignment: Alignment.topRight,
                      child: GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: screenWidth * 0.1,
                          height: screenWidth * 0.1,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A3A5C),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.close,
                            color: Colors.white,
                            size: screenWidth * 0.06,
                          ),
                        ),
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.02),

                    // Lock icon
                    Image.asset(
                      'assets/images/lock.png',
                      width: screenWidth * 0.3,
                      height: screenWidth * 0.3,
                      fit: BoxFit.contain,
                    ),

                    SizedBox(height: screenHeight * 0.03),

                    // Title
                    Text(
                      'You need a subscription to create an event',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.06,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),

                    SizedBox(height: screenHeight * 0.02),

                    // Description
                    Text(
                      'Creating an event is a premium feature. Subscribe to unlock event creation and start connecting with top talents.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: screenWidth * 0.04,
                        height: 1.5,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),

                    SizedBox(height: screenHeight * 0.04),

                    // View Subscription Plans button
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: GradientButton(
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ChoosePlanScreen(),
                            ),
                          );
                          // Navigator.push(
                          //   context,
                          //   MaterialPageRoute(
                          //     builder: (context) =>
                          //         const CreateEventStep1Screen(),
                          //   ),
                          // );
                        },
                        borderRadius: 22,
                        child: const Text(
                          'View Subscription Plans',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          textScaler: TextScaler.linear(1.0),
                        ),
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.02),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEventsScreenShimmer(double screenWidth, double screenHeight) {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.screenScaffoldGradient,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: screenHeight * 0.02),
                    ShimmerWidget.rectangular(
                      width: screenWidth * 0.4,
                      height: screenHeight * 0.035,
                    ),
                    SizedBox(height: screenHeight * 0.02),
                    ShimmerWidget.rectangular(
                      width: screenWidth * 0.6,
                      height: screenHeight * 0.025,
                    ),
                    SizedBox(height: screenHeight * 0.03),
                    Expanded(
                      child: ListView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        itemCount: 4,
                        itemBuilder: (context, index) => EventCardShimmer(
                          screenWidth: screenWidth,
                          screenHeight: screenHeight,
                        ),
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
}
