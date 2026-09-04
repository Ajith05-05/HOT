import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';
import 'package:house_of_talent/services/event_services.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/utils/category_utils.dart';

class HomeTalentsState {
  final bool isLoading;
  final bool hasError;
  final List<TalentModel> talents;
  final List<dynamic> categories;

  const HomeTalentsState({
    required this.isLoading,
    required this.hasError,
    required this.talents,
    required this.categories,
  });

  factory HomeTalentsState.initial() {
    return const HomeTalentsState(
      isLoading: false,
      hasError: false,
      talents: [],
      categories: [],
    );
  }

  HomeTalentsState copyWith({
    bool? isLoading,
    bool? hasError,
    List<TalentModel>? talents,
    List<dynamic>? categories,
  }) {
    return HomeTalentsState(
      isLoading: isLoading ?? this.isLoading,
      hasError: hasError ?? this.hasError,
      talents: talents ?? this.talents,
      categories: categories ?? this.categories,
    );
  }
}

class HomeTalentsNotifier extends StateNotifier<HomeTalentsState> {
  HomeTalentsNotifier({this.isEvent = false}) : super(HomeTalentsState.initial());

  /// When true, product getall is called with `is_event: true` (concert/event flow).
  final bool isEvent;

  Future<void> fetchTalentsAndCategories() async {
    state = state.copyWith(isLoading: true, hasError: false);

    try {
      // Fetch talents + category filters from the same filter-products call.
      final talentsResponse =
          await FilterService.getFilterProducts(isEvent: isEvent);
      final talentsData = jsonDecode(talentsResponse.body);

      List<TalentModel> talents = state.talents;
      List<dynamic> categories = state.categories;

      if (talentsData['success'] == 1 && talentsData['result'] != null) {
        final rawTalents = talentsData['result']['data'] as List? ?? const [];
        talents = rawTalents
            .whereType<Map<String, dynamic>>()
            .where((talent) =>
                (talent['status'] as String?)?.toLowerCase() == 'approved')
            .map((talent) {
          final customerId =
              int.tryParse('${talent['customer_id'] ?? ''}') ?? 0;
          return TalentModel.fromJson(talent, customerId);
        }).toList();

        final names = CategoryUtils.namesFromFilterProductsBody(talentsData);
        final fallback = names.isEmpty
            ? CategoryUtils.namesFromProductRows(talentsData)
            : names;
        categories = [
          for (final name in fallback) {'name': name},
        ];
      }

      state = state.copyWith(
        talents: talents,
        categories: categories,
        isLoading: false,
        hasError: false,
      );
    } catch (e) {
      debugPrint('❌ Error fetching home talents/categories: $e');
      state = state.copyWith(isLoading: false, hasError: true);
    }
  }

  Future<void> refresh() => fetchTalentsAndCategories();
}

final homeTalentsProvider =
    StateNotifierProvider<HomeTalentsNotifier, HomeTalentsState>((ref) {
  return HomeTalentsNotifier();
});

/// Event/concert talent picker — same getall as feed/audition, with `is_event: true`.
final eventTalentsProvider =
    StateNotifierProvider<HomeTalentsNotifier, HomeTalentsState>((ref) {
  return HomeTalentsNotifier(isEvent: true);
});

class UpcomingEventsState {
  final bool isLoading;
  final bool hasError;
  final List<Map<String, dynamic>> events;

  const UpcomingEventsState({
    required this.isLoading,
    required this.hasError,
    required this.events,
  });

  factory UpcomingEventsState.initial() {
    return const UpcomingEventsState(
      isLoading: false,
      hasError: false,
      events: [],
    );
  }

  UpcomingEventsState copyWith({
    bool? isLoading,
    bool? hasError,
    List<Map<String, dynamic>>? events,
  }) {
    return UpcomingEventsState(
      isLoading: isLoading ?? this.isLoading,
      hasError: hasError ?? this.hasError,
      events: events ?? this.events,
    );
  }
}

class UpcomingEventsNotifier extends StateNotifier<UpcomingEventsState> {
  UpcomingEventsNotifier() : super(UpcomingEventsState.initial());

  Future<void> fetchUpcomingEvents() async {
    state = state.copyWith(isLoading: true, hasError: false);

    try {
      final userId = HiveStorageService.getUserId();
      if (userId == null) {
        throw Exception('User ID not found');
      }

      // Use the same API call as My Events page
      final response = await EventServices.getAllCustomerOrders(userId);
      final data = jsonDecode(response.body);

      if (data['success'] == 1 && data['status_code'] == 200) {
        final dynamic result = data['result'];
        final List<Map<String, dynamic>> parsedEvents = [];
        final DateTime now = DateTime.now();
        final DateTime fifteenDaysLater = now.add(const Duration(days: 15));

        if (result is Map<String, dynamic>) {
          // NEW API: grouped events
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

              // Filter by 15-day time period
              final String? eventDateStr = eventData['event_date'];
              if (eventDateStr != null) {
                try {
                  final DateTime eventDate = DateTime.parse(eventDateStr);
                  // Only include events within the next 15 days
                  if (eventDate.isAfter(now) &&
                      eventDate.isBefore(fifteenDaysLater)) {
                    parsedEvents.add({
                      'event_data': eventData,
                      'talents': talents,
                    });
                  }
                } catch (e) {
                  debugPrint('Error parsing date: $e');
                }
              }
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

              // Filter by 15-day time period
              final String? eventDateStr = eventData['event_date'];
              if (eventDateStr != null) {
                try {
                  final DateTime eventDate = DateTime.parse(eventDateStr);
                  // Only include events within the next 15 days
                  if (eventDate.isAfter(now) &&
                      eventDate.isBefore(fifteenDaysLater)) {
                    parsedEvents.add(eventEntry);
                  }
                } catch (e) {
                  debugPrint('Error parsing date: $e');
                }
              }
            }
          }
        }

        // Sort by event_date ascending (nearest/soonest event first)
        parsedEvents.sort((a, b) {
          final dateA = DateTime.tryParse(
              (a['event_data'] as Map<String, dynamic>)['event_date'] ?? '');
          final dateB = DateTime.tryParse(
              (b['event_data'] as Map<String, dynamic>)['event_date'] ?? '');
          if (dateA == null && dateB == null) return 0;
          if (dateA == null) return 1;
          if (dateB == null) return -1;
          return dateA.compareTo(dateB);
        });

        state = state.copyWith(
          events: parsedEvents,
          isLoading: false,
          hasError: false,
        );
      } else {
        state = state.copyWith(
          events: [],
          isLoading: false,
          hasError: false,
        );
      }
    } catch (e) {
      debugPrint('❌ Error fetching upcoming events (home): $e');
      state = state.copyWith(isLoading: false, hasError: true);
    }
  }

  Future<void> refresh() => fetchUpcomingEvents();
}

final upcomingEventsProvider =
    StateNotifierProvider<UpcomingEventsNotifier, UpcomingEventsState>((ref) {
  return UpcomingEventsNotifier();
});

/// Explore filters on home: event types (order `event_categories_name`) and
/// talent category chips (same names as popular categories).
class HomeExploreFilterState {
  final Set<String> eventTypeNames;
  final Set<String> talentCategoryNames;

  const HomeExploreFilterState({
    required this.eventTypeNames,
    required this.talentCategoryNames,
  });

  factory HomeExploreFilterState.initial() => const HomeExploreFilterState(
        eventTypeNames: <String>{},
        talentCategoryNames: <String>{},
      );

  HomeExploreFilterState copyWith({
    Set<String>? eventTypeNames,
    Set<String>? talentCategoryNames,
  }) {
    return HomeExploreFilterState(
      eventTypeNames: eventTypeNames ?? this.eventTypeNames,
      talentCategoryNames: talentCategoryNames ?? this.talentCategoryNames,
    );
  }
}

class HomeExploreFilterNotifier extends StateNotifier<HomeExploreFilterState> {
  HomeExploreFilterNotifier() : super(HomeExploreFilterState.initial());

  void setFilters({
    required Set<String> eventTypeNames,
    required Set<String> talentCategoryNames,
  }) {
    state = HomeExploreFilterState(
      eventTypeNames: Set<String>.from(eventTypeNames),
      talentCategoryNames: Set<String>.from(talentCategoryNames),
    );
  }

  void toggleTalentCategory(String name) {
    final next = Set<String>.from(state.talentCategoryNames);
    if (next.contains(name)) {
      next.remove(name);
    } else {
      next.add(name);
    }
    state = state.copyWith(talentCategoryNames: next);
  }

  void removeEventTypeName(String name) {
    final next = Set<String>.from(state.eventTypeNames);
    next.remove(name);
    state = state.copyWith(eventTypeNames: next);
  }

  /// Clears category + event-type filters (pull-to-refresh uses this; no navigation).
  void clearAll() {
    state = HomeExploreFilterState.initial();
  }
}

final homeExploreFilterProvider =
    StateNotifierProvider<HomeExploreFilterNotifier, HomeExploreFilterState>(
        (ref) {
  return HomeExploreFilterNotifier();
});
