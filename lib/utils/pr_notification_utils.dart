/// Helpers for resolving PR recipients, event detail summaries, and order
/// status keys when notifying a talent's PR about event requests and responses.

class PrNotificationTarget {
  final int? publicRelationId;
  final int? customerId;

  const PrNotificationTarget({
    this.publicRelationId,
    this.customerId,
  });

  /// Primary ID to pass to APIs that accept a single PR identifier.
  int? get primaryId {
    if (publicRelationId != null && publicRelationId! > 0) {
      return publicRelationId;
    }
    if (customerId != null && customerId! > 0) {
      return customerId;
    }
    return null;
  }
}

class PrEventNotificationDetails {
  final String eventDate;
  final String eventTime;
  final String eventCity;
  final String eventAddress;
  final String customerName;

  const PrEventNotificationDetails({
    this.eventDate = '',
    this.eventTime = '',
    this.eventCity = '',
    this.eventAddress = '',
    this.customerName = '',
  });
}

int? _parsePositiveInt(dynamic value) {
  final int? parsed = value is int
      ? value
      : value is double
          ? value.toInt()
          : int.tryParse(value?.toString().trim() ?? '');
  if (parsed == null || parsed <= 0) return null;
  return parsed;
}

/// Prefers `system_label`, falling back to `status` (lowercased and trimmed).
String resolveOrderStatusKey(dynamic order) {
  if (order is! Map) return '';
  final system = (order['system_label'] ?? '').toString().toLowerCase().trim();
  if (system.isNotEmpty) return system;
  return (order['status'] ?? '').toString().toLowerCase().trim();
}

/// Extracts `pr_details` as a normalized list of maps.
List<Map<String, dynamic>> extractOrderPrDetailsList(Map order) {
  final value = order['pr_details'];
  if (value is List) {
    return value.whereType<Map>().map(Map<String, dynamic>.from).toList();
  }
  if (value is Map) {
    return [Map<String, dynamic>.from(value)];
  }
  return const [];
}

/// Returns true when the given order is assigned to [prId] (or [prUserId]) via
/// `publicrelation_id` or a non-denied/non-rejected `pr_details` entry.
bool isOrderAssignedToPr(
  Map order, {
  int? prId,
  int? prUserId,
}) {
  final candidateIds = <int>{
    if (prId != null && prId > 0) prId,
    if (prUserId != null && prUserId > 0) prUserId,
  };
  if (candidateIds.isEmpty) return false;

  final legacyPrId = _parsePositiveInt(order['publicrelation_id']);
  if (legacyPrId != null && candidateIds.contains(legacyPrId)) {
    return true;
  }

  for (final entry in extractOrderPrDetailsList(order)) {
    final entryId = _parsePositiveInt(entry['id']);
    if (entryId == null || !candidateIds.contains(entryId)) continue;
    final status = (entry['status'] ?? '').toString().toLowerCase().trim();
    if (status != 'denied' && status != 'rejected') {
      return true;
    }
  }
  return false;
}

/// Returns true if [prUser]'s `my_talents` list contains [talentProductId].
///
/// Supports `int`, numeric `String`, and `Map` entries with `talent_id`,
/// `product_id`, or `id`.
bool isTalentLinkedToPr(Map prUser, int talentProductId) {
  if (talentProductId <= 0) return false;
  final myTalents = prUser['my_talents'];
  if (myTalents is! List) return false;

  return myTalents.any((entry) {
    if (entry is Map) {
      final tid = _parsePositiveInt(
        entry['talent_id'] ?? entry['product_id'] ?? entry['id'],
      );
      return tid == talentProductId;
    }
    return _parsePositiveInt(entry) == talentProductId;
  });
}

/// Resolves all PR recipients that should be notified when a talent responds to
/// an order:
/// 1. Active PR entries on the order (`pr_details` / `publicrelation_id`).
/// 2. PRs linked to the talent via `my_talents` in [allPrUsers], even when the
///    order itself does not yet have `pr_details` or `publicrelation_id`.
///
/// Deduplicates recipients matching the same `publicrelation_id` or PR user `id`.
List<PrNotificationTarget> resolvePrTargetsForOrder(
  Map order, {
  List<dynamic> allPrUsers = const [],
  int? talentProductId,
}) {
  final effectiveTalentId = talentProductId ??
      _parsePositiveInt(order['talent_id'] ?? order['product_id']);

  final orderPrIds = <int>{};
  for (final entry in extractOrderPrDetailsList(order)) {
    final status = (entry['status'] ?? '').toString().toLowerCase().trim();
    final id = _parsePositiveInt(entry['id']);
    if (id != null &&
        (status.isEmpty ||
            status == 'accept' ||
            status == 'accepted' ||
            status == 'requested' ||
            status == 'pending')) {
      orderPrIds.add(id);
    }
  }
  final legacyPrId = _parsePositiveInt(order['publicrelation_id']);
  if (legacyPrId != null) {
    orderPrIds.add(legacyPrId);
  }

  final targets = <PrNotificationTarget>[];
  final matchedOrderIds = <int>{};

  bool alreadyAdded(int? publicRelationId, int? customerId) {
    return targets.any((t) {
      if (publicRelationId != null &&
          t.publicRelationId == publicRelationId) {
        return true;
      }
      if (customerId != null && t.customerId == customerId) {
        return true;
      }
      // Handle cross-match when a previous entry only had a single ID.
      if (publicRelationId != null && t.customerId == publicRelationId) {
        return true;
      }
      if (customerId != null && t.publicRelationId == customerId) {
        return true;
      }
      return false;
    });
  }

  for (final rawPr in allPrUsers) {
    if (rawPr is! Map) continue;
    final prCustomerId = _parsePositiveInt(rawPr['id']);
    final prPublicId = _parsePositiveInt(rawPr['publicrelation_id']);

    final matchesOrder = (prPublicId != null && orderPrIds.contains(prPublicId)) ||
        (prCustomerId != null && orderPrIds.contains(prCustomerId));
    final matchesTalent =
        effectiveTalentId != null && isTalentLinkedToPr(rawPr, effectiveTalentId);

    if (!matchesOrder && !matchesTalent) continue;

    if (prPublicId != null && orderPrIds.contains(prPublicId)) {
      matchedOrderIds.add(prPublicId);
    }
    if (prCustomerId != null && orderPrIds.contains(prCustomerId)) {
      matchedOrderIds.add(prCustomerId);
    }

    if (!alreadyAdded(prPublicId, prCustomerId)) {
      targets.add(
        PrNotificationTarget(
          publicRelationId: prPublicId,
          customerId: prCustomerId,
        ),
      );
    }
  }

  // Keep any order-level PR IDs that weren't found in allPrUsers.
  for (final id in orderPrIds) {
    if (matchedOrderIds.contains(id)) continue;
    if (!alreadyAdded(id, null)) {
      targets.add(PrNotificationTarget(publicRelationId: id));
    }
  }

  return targets;
}

/// Extracts concise event details from an order map for PR notifications.
PrEventNotificationDetails extractEventNotificationDetails(Map order) {
  final eventDate = (order['event_date'] ?? '').toString().trim();
  final customerName = (order['customer_name'] ?? '').toString().trim();
  String eventTime = '';
  String eventCity = '';
  String eventAddress = '';

  final forms = order['forms'];
  if (forms is List && forms.isNotEmpty && forms.first is Map) {
    final form = forms.first as Map;
    eventTime = (form['event_time'] ?? '').toString().trim();
    eventAddress = (form['address'] ?? '').toString().trim();
    final location = form['event_location'];
    if (location is Map) {
      eventCity = (location['city'] ?? '').toString().trim();
      if (eventAddress.isEmpty) {
        eventAddress = [
          location['address'] ?? '',
          location['city'] ?? '',
          location['state'] ?? '',
        ]
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .join(', ');
      }
    }
  }

  if (eventCity.isEmpty && order['event_location'] is Map) {
    final loc = order['event_location'] as Map;
    eventCity = (loc['city'] ?? '').toString().trim();
    if (eventAddress.isEmpty) {
      eventAddress = [
        loc['address'] ?? '',
        loc['city'] ?? '',
        loc['state'] ?? '',
      ]
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .join(', ');
    }
  }

  return PrEventNotificationDetails(
    eventDate: eventDate,
    eventTime: eventTime,
    eventCity: eventCity,
    eventAddress: eventAddress,
    customerName: customerName,
  );
}

/// Builds a detail-rich notification body for a PR when a talent accepts or
/// declines an event request.
String buildPrOrderStatusNotificationBody({
  required String actor,
  required String eventName,
  required bool isAccepted,
  String? eventDate,
  String? eventTime,
  String? eventCity,
  String? customerName,
}) {
  final details = <String>[
    if ((eventDate ?? '').trim().isNotEmpty) eventDate!.trim(),
    if ((eventTime ?? '').trim().isNotEmpty) eventTime!.trim(),
    if ((eventCity ?? '').trim().isNotEmpty) eventCity!.trim(),
    if ((customerName ?? '').trim().isNotEmpty) 'Client: ${customerName!.trim()}',
  ];
  final detailsSuffix = details.isEmpty ? '' : ' (${details.join(' • ')})';

  if (isAccepted) {
    return '$actor is interested in $eventName$detailsSuffix. Tap to view event details.';
  }
  return '$actor declined $eventName$detailsSuffix.';
}
