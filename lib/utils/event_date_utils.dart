import 'dart:convert';

/// Helpers for deciding when post-event actions (reviews) are available.
class EventDateUtils {
  EventDateUtils._();

  static bool hasEventEnded(Map<String, dynamic>? eventData) {
    final end = eventEndDateTime(eventData);
    if (end == null) return false;
    return DateTime.now().isAfter(end);
  }

  /// End of the event day (23:59:59 local). Prefers `rescheduled_event.rescheduled_date`.
  static DateTime? eventEndDateTime(Map<String, dynamic>? eventData) {
    if (eventData == null) return null;
    final raw = _effectiveEventDate(eventData);
    if (raw == null || raw.isEmpty) return null;

    DateTime? date = DateTime.tryParse(raw);
    date ??= _parseDdMmYyyy(raw);

    if (date == null) return null;
    return DateTime(date.year, date.month, date.day, 23, 59, 59);
  }

  static String? _effectiveEventDate(Map<String, dynamic> data) {
    final rescheduled = _asMap(data['rescheduled_event']);
    final rescheduledDate =
        (rescheduled?['rescheduled_date'] ?? '').toString().trim();
    if (rescheduledDate.isNotEmpty) return rescheduledDate;
    final raw = data['event_date']?.toString().trim() ?? '';
    return raw.isEmpty ? null : raw;
  }

  static Map<String, dynamic>? _asMap(dynamic value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty || trimmed == '{}' || trimmed == 'null') return null;
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return null;
  }

  static DateTime? _parseDdMmYyyy(String raw) {
    final parts = raw.split(RegExp(r'[./-]'));
    if (parts.length != 3) return null;
    final a = int.tryParse(parts[0]) ?? 0;
    final b = int.tryParse(parts[1]) ?? 0;
    final c = int.tryParse(parts[2]) ?? 0;
    if (a > 31) {
      return DateTime(a, b, c);
    }
    return DateTime(c, b, a);
  }

  static Map<String, dynamic>? orderEventData(Map<String, dynamic> order) {
    if (order['event_date'] != null ||
        order['user_event_name'] != null ||
        order['rescheduled_event'] != null) {
      return order;
    }
    final forms = order['forms'];
    if (forms is List && forms.isNotEmpty && forms.first is Map) {
      return Map<String, dynamic>.from(forms.first as Map);
    }
    return order;
  }

  static bool hasOrderEventEnded(Map<String, dynamic> order) {
    return hasEventEnded(orderEventData(order));
  }
}
