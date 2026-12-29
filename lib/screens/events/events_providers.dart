import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/event_services.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/models/event_category_model.dart';
import 'package:house_of_talent/services/http_logger.dart';

/// Holds the list of events returned from the API along with loading/error flags.
class EventsState {
  final bool isLoading;
  final bool hasError;
  final List<Map<String, dynamic>> events; // each item: {event_data, talents}

  const EventsState({
    required this.isLoading,
    required this.hasError,
    required this.events,
  });

  factory EventsState.initial() {
    return const EventsState(
      isLoading: false,
      hasError: false,
      events: [],
    );
  }

  EventsState copyWith({
    bool? isLoading,
    bool? hasError,
    List<Map<String, dynamic>>? events,
  }) {
    return EventsState(
      isLoading: isLoading ?? this.isLoading,
      hasError: hasError ?? this.hasError,
      events: events ?? this.events,
    );
  }
}

class EventsNotifier extends StateNotifier<EventsState> {
  EventsNotifier() : super(EventsState.initial());

  /// Fetches events from the backend and stores the parsed list in state.
  Future<void> fetchEvents() async {
    state = state.copyWith(
      isLoading: true,
      hasError: false,
      events: [],
    );

    try {
      final userId = HiveStorageService.getUserId();
      HttpLogger.logEvent(
        'EventsNotifier.fetchEvents',
        'Initiating fetch events for userId: $userId',
      );
      if (userId == null) {
        throw Exception('User ID not found');
      }

      final response = await EventServices.getAllCustomerOrders(userId);
      final data = jsonDecode(response.body);

      if (data['success'] == 1 && data['status_code'] == 200) {
        final dynamic result = data['result'];
        final List<Map<String, dynamic>> parsedEvents = [];

        if (result is Map<String, dynamic>) {
          // NEW API: grouped events
          if (result['events'] is List) {
            final List events = result['events'];
            HttpLogger.logEvent(
              'EventsNotifier.fetchEvents',
              'Parsing grouped events from response (count: ${events.length})',
            );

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

              parsedEvents.add({
                'event_data': eventData,
                'talents': talents,
              });
            }
          }

          // LEGACY API: flat list
          else if (result['data'] is List) {
            final List orders = result['data'];
            HttpLogger.logEvent(
              'EventsNotifier.fetchEvents',
              'Parsing flat orders list from response (count: ${orders.length})',
            );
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

              final String eventName =
                  (eventData['user_event_name'] ?? '').toString().trim();
              if (eventName.isEmpty) continue;

              parsedEvents.add(eventEntry);
            }
          }
        }

        final sortedEvents = _sortEventsByNewest(parsedEvents);
        HttpLogger.logEvent(
          'EventsNotifier.fetchEvents',
          'Successfully parsed and sorted ${sortedEvents.length} events',
          {
            'events_count': sortedEvents.length,
            'event_names': sortedEvents
                .map((e) => e['event_data']?['user_event_name'])
                .toList(),
          },
        );
        state = state.copyWith(
          events: sortedEvents,
          isLoading: false,
          hasError: false,
        );
      } else {
        HttpLogger.logEvent(
          'EventsNotifier.fetchEvents',
          'Fetch events returned non-success response',
          {
            'success': data['success'],
            'status_code': data['status_code'],
            'message': data['message'],
          },
        );
        state = state.copyWith(
          events: [],
          isLoading: false,
          hasError: false,
        );
      }
    } catch (e, st) {
      HttpLogger.logEvent(
        'EventsNotifier.fetchEvents',
        'Error fetching events: $e\n$st',
      );
      debugPrint('❌ Error fetching events (provider): $e');
      state = state.copyWith(
        isLoading: false,
        hasError: true,
      );
    }
  }

  /// Simple alias so callers can explicitly "refresh" from anywhere.
  Future<void> refresh() => fetchEvents();

  List<Map<String, dynamic>> _sortEventsByNewest(List<dynamic> events) {
    final List<Map<String, dynamic>> list = events
        .whereType<Map<String, dynamic>>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    DateTime? tryParseDate(Map<String, dynamic> event) {
      final data = event['event_data'];
      if (data is Map && data['event_date'] is String) {
        return DateTime.tryParse(data['event_date'] as String);
      }
      return null;
    }

    int eventId(Map<String, dynamic> event) {
      final data = event['event_data'];
      final dynamic id = (data is Map) ? data['event_id'] : null;
      if (id is int) return id;
      if (id is String) return int.tryParse(id) ?? 0;
      return 0;
    }

    list.sort((a, b) {
      final dateA = tryParseDate(a);
      final dateB = tryParseDate(b);

      if (dateA != null && dateB != null) {
        return dateB.compareTo(dateA); // newest first
      } else if (dateA != null) {
        return -1;
      } else if (dateB != null) {
        return 1;
      }

      final idA = eventId(a);
      final idB = eventId(b);
      return idB.compareTo(idA); // fallback newest by id
    });

    return list;
  }
}

final eventsProvider =
    StateNotifierProvider<EventsNotifier, EventsState>((ref) {
  return EventsNotifier();
});

class EventCategoriesState {
  final bool isLoading;
  final bool hasError;
  final List<EventCategory> categories;

  const EventCategoriesState({
    required this.isLoading,
    required this.hasError,
    required this.categories,
  });

  factory EventCategoriesState.initial() {
    return const EventCategoriesState(
      isLoading: false,
      hasError: false,
      categories: <EventCategory>[],
    );
  }

  EventCategoriesState copyWith({
    bool? isLoading,
    bool? hasError,
    List<EventCategory>? categories,
  }) {
    return EventCategoriesState(
      isLoading: isLoading ?? this.isLoading,
      hasError: hasError ?? this.hasError,
      categories: categories ?? this.categories,
    );
  }
}

class EventCategoriesNotifier extends StateNotifier<EventCategoriesState> {
  EventCategoriesNotifier() : super(EventCategoriesState.initial());

  Future<void> fetchEventCategories() async {
    state = state.copyWith(
      isLoading: true,
      hasError: false,
      categories: <EventCategory>[],
    );

    try {
      final response = await EventServices.getEventCategories();
      final data = jsonDecode(response.body);

      if (data['success'] == 1 &&
          data['result'] != null &&
          data['result']['data'] is List) {
        final List<dynamic> raw = data['result']['data'] as List<dynamic>;
        final categories = raw
            .whereType<Map<String, dynamic>>()
            .map((e) => EventCategory.fromJson(e))
            .where((e) => e.id > 0 && e.name.isNotEmpty)
            .toList();

        state = state.copyWith(
          isLoading: false,
          hasError: false,
          categories: categories,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          hasError: false,
          categories: <EventCategory>[],
        );
      }
    } catch (e) {
      debugPrint('❌ Error fetching event categories (provider): $e');
      state = state.copyWith(
        isLoading: false,
        hasError: true,
        categories: <EventCategory>[],
      );
    }
  }

  Future<void> refresh() => fetchEventCategories();
}

final eventCategoriesStateProvider =
    StateNotifierProvider<EventCategoriesNotifier, EventCategoriesState>((ref) {
  return EventCategoriesNotifier();
});

class EventDetailState {
  final Map<String, dynamic>? eventData;
  final List<Map<String, dynamic>> allTalents;
  final List<Map<String, dynamic>> interestedTalents;
  final List<Map<String, dynamic>> pendingTalents;
  final List<Map<String, dynamic>> rejectedTalents;
  final bool isLoading;

  const EventDetailState({
    this.eventData,
    required this.allTalents,
    required this.interestedTalents,
    required this.pendingTalents,
    required this.rejectedTalents,
    this.isLoading = false,
  });

  factory EventDetailState.loading() {
    return const EventDetailState(
      eventData: null,
      allTalents: [],
      interestedTalents: [],
      pendingTalents: [],
      rejectedTalents: [],
      isLoading: true,
    );
  }

  static String orderStatusKey(Map<String, dynamic> talent) {
    final system =
        (talent['system_label'] ?? '').toString().toLowerCase().trim();
    if (system.isNotEmpty) return system;
    return (talent['status'] ?? '').toString().toLowerCase().trim();
  }

  static bool isInterestedTalent(Map<String, dynamic> talent) {
    final key = orderStatusKey(talent);
    return key == 'interested' ||
        key == 'approved' ||
        key == 'payment requested' ||
        key == 'confirmed';
  }

  static bool isPendingTalent(Map<String, dynamic> talent) {
    final key = orderStatusKey(talent);
    return key == 'requested' || key == 'request pending';
  }

  static bool isRejectedTalent(Map<String, dynamic> talent) {
    final key = orderStatusKey(talent);
    return key == 'declined' ||
        key == 'not interested' ||
        key == 'rejected';
  }

  factory EventDetailState.from(
    Map<String, dynamic> eventData,
    List<Map<String, dynamic>> talents,
  ) {
    final all = List<Map<String, dynamic>>.from(talents);
    final interested =
        all.where((t) => isInterestedTalent(t)).toList(growable: false);
    final pending =
        all.where((t) => isPendingTalent(t)).toList(growable: false);
    final rejected =
        all.where((t) => isRejectedTalent(t)).toList(growable: false);

    return EventDetailState(
      eventData: Map<String, dynamic>.from(eventData),
      allTalents: all,
      interestedTalents: interested,
      pendingTalents: pending,
      rejectedTalents: rejected,
      isLoading: false,
    );
  }
}

class EventDetailNotifier extends StateNotifier<EventDetailState?> {
  EventDetailNotifier() : super(null);

  /// Load a single event and its talents from the API by eventId.
  Future<void> loadForEvent(
    int? userId,
    int? eventId,
  ) async {
    if (userId == null || eventId == null) {
      HttpLogger.logEvent(
        'EventDetailNotifier.loadForEvent',
        'Aborting loadForEvent: userId ($userId) or eventId ($eventId) is null',
      );
      state = null;
      return;
    }

    // Set loading state
    state = EventDetailState.loading();

    try {
      HttpLogger.logEvent(
        'EventDetailNotifier.loadForEvent',
        'Loading event detail for userId: $userId, eventId: $eventId',
      );
      // Fetch only this customer's specific event instead of all orders
      final response = await EventServices.getCustomerOrder(userId, eventId);
      final data = jsonDecode(response.body);

      if (data['success'] == 1 && data['status_code'] == 200) {
        final dynamic result = data['result'];
        final List<Map<String, dynamic>> parsedEvents = [];

        if (result is Map<String, dynamic>) {
          // NEW API: grouped events
          if (result['events'] is List) {
            final List events = result['events'];

            for (final eventGroup in events) {
              if (eventGroup is! Map) continue;

              final groupEventId = eventGroup['event_id'];
              if (groupEventId == null) continue;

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

              eventData['event_id'] ??= groupEventId;

              parsedEvents.add({
                'event_data': eventData,
                'talents': talents,
              });
            }
          }

          // LEGACY API: flat list
          else if (result['data'] is List) {
            final List orders = result['data'];
            final Map<int, Map<String, dynamic>> eventsMap = {};

            for (final order in orders) {
              if (order is! Map) continue;

              final Map<String, dynamic> orderMap =
                  Map<String, dynamic>.from(order);

              final int? id = orderMap['event_id'];
              if (id == null) continue;

              eventsMap.putIfAbsent(id, () {
                return {
                  'event_data': Map<String, dynamic>.from(orderMap),
                  'talents': <Map<String, dynamic>>[],
                };
              });

              (eventsMap[id]!['talents'] as List<Map<String, dynamic>>)
                  .add(orderMap);
            }

            parsedEvents.addAll(eventsMap.values);
          }
        }

        // Find the specific event by id
        Map<String, dynamic>? matched;
        for (final e in parsedEvents) {
          final dataMap = e['event_data'];
          dynamic id = (dataMap is Map) ? dataMap['event_id'] : null;
          int? intId;
          if (id is int) {
            intId = id;
          } else if (id is String) {
            intId = int.tryParse(id);
          }
          if (intId == eventId) {
            matched = e;
            break;
          }
        }

        if (matched != null) {
          final eventData = matched['event_data'] as Map<String, dynamic>;
          final talents =
              (matched['talents'] as List).whereType<Map<String, dynamic>>().toList();
          HttpLogger.logEvent(
            'EventDetailNotifier.loadForEvent',
            'Event detail loaded successfully for eventId: $eventId',
            {
              'event_id': eventId,
              'event_name': eventData['user_event_name'],
              'talents_count': talents.length,
            },
          );
          state = EventDetailState.from(eventData, talents);
        } else {
          HttpLogger.logEvent(
            'EventDetailNotifier.loadForEvent',
            'Event not found in response for eventId: $eventId',
          );
          // Event not found, set to null (not loading)
          state = null;
        }
      } else {
        HttpLogger.logEvent(
          'EventDetailNotifier.loadForEvent',
          'API returned non-success response for eventId: $eventId',
          {
            'success': data['success'],
            'status_code': data['status_code'],
            'message': data['message'],
          },
        );
        // API call failed, set to null (not loading)
        state = null;
      }
    } catch (e, st) {
      HttpLogger.logEvent(
        'EventDetailNotifier.loadForEvent',
        'Error loading event detail: $e\n$st',
      );
      debugPrint('❌ Error loading event detail (provider): $e');
      // On error, set to null so UI shows empty instead of stale data.
      state = null;
    }
  }

  /// Allow manually refreshing the detail data (for example after updates).
  void refreshFrom(
    Map<String, dynamic> eventData,
    List<Map<String, dynamic>> talents,
  ) {
    state = EventDetailState.from(eventData, talents);
  }
}

final eventDetailProvider =
    StateNotifierProvider<EventDetailNotifier, EventDetailState?>(
  (ref) => EventDetailNotifier(),
);

class MyTalentEventsState {
  final bool isLoading;
  final bool hasError;
  final List<Map<String, dynamic>> events;

  const MyTalentEventsState({
    required this.isLoading,
    required this.hasError,
    required this.events,
  });

  factory MyTalentEventsState.initial() {
    return const MyTalentEventsState(
      isLoading: false,
      hasError: false,
      events: [],
    );
  }

  MyTalentEventsState copyWith({
    bool? isLoading,
    bool? hasError,
    List<Map<String, dynamic>>? events,
  }) {
    return MyTalentEventsState(
      isLoading: isLoading ?? this.isLoading,
      hasError: hasError ?? this.hasError,
      events: events ?? this.events,
    );
  }
}

class MyTalentEventsNotifier extends StateNotifier<MyTalentEventsState> {
  MyTalentEventsNotifier() : super(MyTalentEventsState.initial());

  Future<void> fetchMyTalentEvents(int? id) async {
    if (id == null) {
      state = state.copyWith(
        isLoading: false,
        hasError: false,
        events: [],
      );
      return;
    }

    state = state.copyWith(
      isLoading: true,
      hasError: false,
      events: [],
    );

    try {
      final response = await EventServices.getAllCustomerOrders(id);

      final data = jsonDecode(response.body);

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

              final eventData = Map<String, dynamic>.from(talents.first);

              eventData['event_id'] ??= eventId;

              final eventName =
                  (eventData['user_event_name'] ?? '').toString().trim();

              if (eventName.isEmpty) continue;

              parsedEvents.add({
                'event_data': eventData,
                'talents': talents,
              });
            }
          }
        }

        final sorted = _sortEventsByNewest(parsedEvents);

        state = state.copyWith(
          events: sorted,
          isLoading: false,
          hasError: false,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          hasError: false,
          events: [],
        );
      }
    } catch (e) {
      debugPrint('❌ Error fetching MyTalent events: $e');

      state = state.copyWith(
        isLoading: false,
        hasError: true,
      );
    }
  }

  List<Map<String, dynamic>> _sortEventsByNewest(List<dynamic> events) {
    final list = events
        .whereType<Map<String, dynamic>>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    DateTime? tryParseDate(Map<String, dynamic> event) {
      final data = event['event_data'];
      if (data is Map && data['event_date'] is String) {
        return DateTime.tryParse(data['event_date']);
      }
      return null;
    }

    list.sort((a, b) {
      final dateA = tryParseDate(a);
      final dateB = tryParseDate(b);

      if (dateA != null && dateB != null) {
        return dateB.compareTo(dateA);
      }

      return 0;
    });

    return list;
  }
}

final myTalentEventsProvider =
    StateNotifierProvider<MyTalentEventsNotifier, MyTalentEventsState>((ref) {
  return MyTalentEventsNotifier();
});
