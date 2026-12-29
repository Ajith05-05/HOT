/// Helpers for normalizing and deduplicating event/order/talent records across
/// event creation, customer event listings, and talent "My Events" listings.

/// Parses an integer ID from an `int`, `double`, or numeric `String`.
int? parseEventIntId(dynamic value) {
  if (value is int) return value;
  if (value is double) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

/// Deduplicates a list of talent maps by normalized `id` (or `product_id`),
/// preserving the first occurrence and original order.
List<Map<String, dynamic>> dedupeTalentsById(
  Iterable<Map<String, dynamic>> talents,
) {
  final seenIds = <int>{};
  final result = <Map<String, dynamic>>[];

  for (final talent in talents) {
    final talentId = parseEventIntId(talent['id'] ?? talent['product_id']);
    if (talentId != null) {
      if (!seenIds.add(talentId)) continue;
    }
    result.add(talent);
  }

  return result;
}

/// Deduplicates a list of talent-side order maps (as returned by
/// `9475/order/getall` or inside a grouped customer event).
///
/// Deduplication key priority:
/// 1. `(event_id, talent_id)` (using [defaultTalentId] when the row omits
///    `talent_id` in a single-talent listing)
/// 2. order `id`
///
/// When duplicates exist for the same key, the row with the higher numeric
/// order `id` is kept (falling back to the later entry if IDs are equal or
/// absent).
List<Map<String, dynamic>> dedupeOrderRows(
  Iterable<dynamic> orders, {
  int? defaultTalentId,
}) {
  final keyToIndex = <String, int>{};
  final result = <Map<String, dynamic>>[];

  for (final raw in orders) {
    if (raw is! Map) continue;
    final orderMap = Map<String, dynamic>.from(raw);
    final int? orderId = parseEventIntId(orderMap['id']);
    final int? eventId = parseEventIntId(orderMap['event_id']);
    final int? talentId =
        parseEventIntId(orderMap['talent_id']) ?? defaultTalentId;

    String? dedupeKey;
    if (eventId != null && talentId != null) {
      dedupeKey = 'event:$eventId|talent:$talentId';
    } else if (orderId != null) {
      dedupeKey = 'order:$orderId';
    }

    if (dedupeKey == null) {
      result.add(orderMap);
      continue;
    }

    final existingIndex = keyToIndex[dedupeKey];
    if (existingIndex == null) {
      keyToIndex[dedupeKey] = result.length;
      result.add(orderMap);
      continue;
    }

    final existingOrderId = parseEventIntId(result[existingIndex]['id']);
    final shouldReplace = orderId != null &&
        (existingOrderId == null || orderId >= existingOrderId);
    if (shouldReplace) {
      result[existingIndex] = orderMap;
    }
  }

  return result;
}

/// Parses and deduplicates customer events from `9475/order/hotgetall`.
///
/// Supports both:
/// - Grouped shape: `result['events']` (`[{event_id, events: [...]}]`)
/// - Legacy flat shape: `result['data']` (`[{event_id, ...}]`)
///
/// Guarantees at most one entry per normalized `event_id`, merging any
/// duplicate groups and deduplicating order/talent rows within each event.
List<Map<String, dynamic>> parseAndDedupeCustomerEvents(
  dynamic result, {
  bool requireEventName = true,
}) {
  if (result is! Map) return <Map<String, dynamic>>[];

  final eventsByKey = <String, Map<String, dynamic>>{};

  void mergeGroup(dynamic rawEventId, List<dynamic> rawItems) {
    final int? parsedEventId = parseEventIntId(rawEventId);
    final String? normalizedKey = parsedEventId != null
        ? parsedEventId.toString()
        : rawEventId?.toString().trim();
    if (normalizedKey == null || normalizedKey.isEmpty) return;

    final incomingOrders = <Map<String, dynamic>>[];
    for (final item in rawItems) {
      if (item is Map) {
        final orderMap = Map<String, dynamic>.from(item);
        orderMap['event_id'] ??= parsedEventId ?? rawEventId;
        incomingOrders.add(orderMap);
      }
    }
    if (incomingOrders.isEmpty) return;

    final existing = eventsByKey[normalizedKey];
    if (existing == null) {
      final dedupedTalents = dedupeOrderRows(incomingOrders);
      final eventData = Map<String, dynamic>.from(dedupedTalents.first);
      eventData['event_id'] ??= parsedEventId ?? rawEventId;
      eventsByKey[normalizedKey] = {
        'event_data': eventData,
        'talents': dedupedTalents,
      };
    } else {
      final existingTalents =
          (existing['talents'] as List).cast<Map<String, dynamic>>();
      final mergedTalents = dedupeOrderRows([
        ...existingTalents,
        ...incomingOrders,
      ]);
      existing['talents'] = mergedTalents;

      final existingData = existing['event_data'] as Map<String, dynamic>;
      final existingName =
          (existingData['user_event_name'] ?? '').toString().trim();
      if (existingName.isEmpty && mergedTalents.isNotEmpty) {
        final replacement = Map<String, dynamic>.from(mergedTalents.first);
        replacement['event_id'] ??= parsedEventId ?? rawEventId;
        existing['event_data'] = replacement;
      }
    }
  }

  // NEW API: grouped events
  if (result['events'] is List) {
    final List events = result['events'];
    for (final eventGroup in events) {
      if (eventGroup is! Map) continue;
      final dynamic eventId = eventGroup['event_id'];
      if (eventId == null) continue;
      final List<dynamic> groupedEvents = (eventGroup['events'] as List?) ?? [];
      if (groupedEvents.isEmpty) continue;
      mergeGroup(eventId, groupedEvents);
    }
  }
  // LEGACY API: flat list
  else if (result['data'] is List) {
    final List orders = result['data'];
    for (final order in orders) {
      if (order is! Map) continue;
      final dynamic eventId = order['event_id'];
      if (eventId == null) continue;
      mergeGroup(eventId, [order]);
    }
  }

  final parsedEvents = <Map<String, dynamic>>[];
  for (final entry in eventsByKey.values) {
    final eventData = entry['event_data'] as Map<String, dynamic>;
    if (requireEventName) {
      final eventName = (eventData['user_event_name'] ?? '').toString().trim();
      if (eventName.isEmpty) continue;
    }
    parsedEvents.add(entry);
  }

  return parsedEvents;
}
