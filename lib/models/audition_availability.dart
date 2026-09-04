import 'package:flutter/material.dart';

/// One selectable audition time range (optionally tied to a date).
class AuditionTimeSlot {
  final String date;
  final String fromTime;
  final String? toTime;

  const AuditionTimeSlot({
    required this.date,
    required this.fromTime,
    this.toTime,
  });

  static String formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  static TimeOfDay? parseTime(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  static String displayTime(String raw) {
    final time = parseTime(raw);
    if (time == null) return raw;
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  String displayRange() {
    final from = displayTime(fromTime);
    if (toTime == null || toTime!.trim().isEmpty) return from;
    return '$from – ${displayTime(toTime!)}';
  }

  String slotKey() => '$date|$fromTime|${toTime ?? ''}';

  bool matchesSlot(AuditionTimeSlot other) => slotKey() == other.slotKey();

  Map<String, dynamic> toJson() {
    return {
      'from_time': fromTime,
      if (toTime != null && toTime!.trim().isNotEmpty) 'to_time': toTime,
    };
  }

  Map<String, dynamic> toSlotJson() {
    return {
      'date': date,
      'from_time': fromTime,
      if (toTime != null && toTime!.trim().isNotEmpty) 'to_time': toTime,
    };
  }

  factory AuditionTimeSlot.fromJson(String dateKey, Map<String, dynamic> json) {
    final from = (json['from_time'] ?? '').toString().trim();
    final toRaw = (json['to_time'] ?? '').toString().trim();
    return AuditionTimeSlot(
      date: dateKey,
      fromTime: from,
      toTime: toRaw.isEmpty ? null : toRaw,
    );
  }

  factory AuditionTimeSlot.fromSlotJson(Map<String, dynamic> json) {
    final dateRaw = (json['date'] ?? '').toString().trim();
    return AuditionTimeSlot.fromJson(dateRaw, json);
  }
}

/// All time slots for a single audition date (`availabilities` on audition).
///
/// JSON (new):
/// ```json
/// "2026-09-15": {
///   "slots": [
///     { "from_time": "10:00", "to_time": "11:00" },
///     { "from_time": "11:00", "to_time": "12:00" }
///   ]
/// }
/// ```
///
/// Legacy single-slot JSON is still accepted:
/// ```json
/// "2026-09-15": { "from_time": "10:00", "to_time": "17:00" }
/// ```
class AuditionDateAvailability {
  final String date;
  final List<AuditionTimeSlot> slots;

  const AuditionDateAvailability({
    required this.date,
    this.slots = const [],
  });

  bool get hasSlots => slots.any((s) => s.fromTime.trim().isNotEmpty);

  List<AuditionTimeSlot> get validSlots => slots
      .where((s) => s.fromTime.trim().isNotEmpty)
      .toList(growable: false);

  String displaySummary() {
    final valid = validSlots;
    if (valid.isEmpty) return '';
    if (valid.length == 1) return valid.first.displayRange();
    return '${valid.length} slots';
  }

  AuditionDateAvailability copyWith({
    String? date,
    List<AuditionTimeSlot>? slots,
  }) {
    return AuditionDateAvailability(
      date: date ?? this.date,
      slots: slots ?? this.slots,
    );
  }

  static String dateKey(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  /// @deprecated Prefer [AuditionTimeSlot.formatTime].
  static String formatTime(TimeOfDay time) => AuditionTimeSlot.formatTime(time);

  /// @deprecated Prefer [AuditionTimeSlot.parseTime].
  static TimeOfDay? parseTime(String raw) => AuditionTimeSlot.parseTime(raw);

  /// @deprecated Prefer [AuditionTimeSlot.displayTime].
  static String displayTime(String raw) => AuditionTimeSlot.displayTime(raw);

  factory AuditionDateAvailability.fromJson(
    String dateKey,
    Map<String, dynamic> json,
  ) {
    final slotsRaw = json['slots'];
    if (slotsRaw is List) {
      final slots = <AuditionTimeSlot>[];
      for (final item in slotsRaw) {
        if (item is! Map) continue;
        final slot = AuditionTimeSlot.fromJson(
          dateKey,
          Map<String, dynamic>.from(item),
        );
        if (slot.fromTime.trim().isNotEmpty) slots.add(slot);
      }
      return AuditionDateAvailability(date: dateKey, slots: slots);
    }

    // Legacy: single from_time / to_time on the date object.
    final from = (json['from_time'] ?? '').toString().trim();
    if (from.isEmpty) {
      return AuditionDateAvailability(date: dateKey, slots: const []);
    }
    final toRaw = (json['to_time'] ?? '').toString().trim();
    return AuditionDateAvailability(
      date: dateKey,
      slots: [
        AuditionTimeSlot(
          date: dateKey,
          fromTime: from,
          toTime: toRaw.isEmpty ? null : toRaw,
        ),
      ],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'slots': validSlots.map((s) => s.toJson()).toList(),
    };
  }

  static Map<String, AuditionDateAvailability> mapFromJson(dynamic raw) {
    if (raw is! Map) return {};
    final out = <String, AuditionDateAvailability>{};
    for (final entry in raw.entries) {
      final key = entry.key.toString().trim();
      if (key.isEmpty) continue;
      final value = entry.value;
      if (value is! Map) continue;
      final day = AuditionDateAvailability.fromJson(
        key,
        Map<String, dynamic>.from(value),
      );
      if (day.hasSlots) {
        out[key] = day;
      }
    }
    return out;
  }

  static Map<String, dynamic> mapToJson(
    Map<String, AuditionDateAvailability> map,
  ) {
    return map.map((key, value) => MapEntry(key, value.toJson()));
  }

  /// Flatten all date → slot entries for org/talent pickers.
  static List<AuditionTimeSlot> flattenSlots(
    Map<String, AuditionDateAvailability> map,
  ) {
    final out = <AuditionTimeSlot>[];
    final keys = map.keys.toList()
      ..sort((a, b) {
        final ad = DateTime.tryParse(a) ?? DateTime(2100);
        final bd = DateTime.tryParse(b) ?? DateTime(2100);
        return ad.compareTo(bd);
      });
    for (final key in keys) {
      final day = map[key];
      if (day == null) continue;
      final daySlots = List<AuditionTimeSlot>.from(day.validSlots)
        ..sort((a, b) => a.fromTime.compareTo(b.fromTime));
      out.addAll(daySlots);
    }
    return out;
  }
}

/// Alias kept for call sites that still refer to a single selectable slot.
typedef AuditionDateAvailabilitySlot = AuditionTimeSlot;
