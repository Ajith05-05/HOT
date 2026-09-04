import 'package:house_of_talent/models/org_event_model.dart';

String userOrgEventBannerUrl(OrgEventModel event) {
  final images = event.eventBasics?.resolvedBannerImages ?? const <String>[];
  if (images.isNotEmpty) return images.first;
  return '';
}

String userOrgEventLocationLine(OrgEventModel event) {
  final line = ticketVenueDetailsLine(event);
  if (line.isNotEmpty) return line;
  return 'Location not set';
}

/// One-line venue for ticket API: name, address, city (comma-separated).
String ticketVenueDetailsLine(OrgEventModel event) {
  final venue = event.venueDetails;
  if (venue == null) return '';
  final parts = <String>[
    if ((venue.venueName ?? '').trim().isNotEmpty) venue.venueName!.trim(),
    if ((venue.venueAddress ?? '').trim().isNotEmpty)
      venue.venueAddress!.trim(),
    if ((venue.city ?? '').trim().isNotEmpty) venue.city!.trim(),
  ];
  return parts.join(', ');
}

String userOrgEventDateLine(OrgEventModel event) {
  final dates = event.venueDetails?.eventDates ?? const <String>[];
  if (dates.isEmpty) return 'Date not set';

  final parsed = dates
      .map(DateTime.tryParse)
      .whereType<DateTime>()
      .map((d) => DateTime(d.year, d.month, d.day))
      .toList();
  if (parsed.isEmpty) return dates.join(', ');

  parsed.sort();
  String fmt(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    return '$day/$month/${d.year}';
  }

  if (parsed.length == 1) return fmt(parsed.first);
  return '${fmt(parsed.first)} – ${fmt(parsed.last)}';
}

/// Normalized `yyyy-MM-dd` for comparing ticket / booking dates.
String normalizeEventDateKey(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final parsed = DateTime.tryParse(trimmed);
  if (parsed == null) return trimmed;
  final d = DateTime(parsed.year, parsed.month, parsed.day);
  return '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

String formatEventDateChipLabel(String raw, {int? dayNumber}) {
  final parsed = DateTime.tryParse(raw.trim());
  if (parsed == null) return raw.trim();
  final d = DateTime(parsed.year, parsed.month, parsed.day);
  final label =
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  if (dayNumber != null && dayNumber > 0) {
    return '$label';
  }
  return label;
}

/// ISO8601 `booked_time` from ticket API → display under ticket pass.
String formatTicketBookedTimeLabel(String? raw) {
  final trimmed = (raw ?? '').trim();
  if (trimmed.isEmpty) return '—';
  final parsed = DateTime.tryParse(trimmed);
  if (parsed == null) return trimmed;
  final local = parsed.toLocal();
  final date =
      '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  final hour =
      local.hour > 12 ? local.hour - 12 : (local.hour == 0 ? 12 : local.hour);
  final minute = local.minute.toString().padLeft(2, '0');
  final amPm = local.hour >= 12 ? 'PM' : 'AM';
  return 'Booked at $date · $hour:$minute $amPm';
}

/// All show dates from `event_dates` or multi-day `days[].date`.
List<String> bookableEventDates(OrgEventModel event) {
  final venue = event.venueDetails;
  if (venue == null) return const <String>[];

  final fromEventDates = venue.eventDates ?? const <String>[];
  if (fromEventDates.isNotEmpty) {
    final copy = List<String>.from(fromEventDates);
    copy.sort((a, b) {
      final da = DateTime.tryParse(a.trim());
      final db = DateTime.tryParse(b.trim());
      if (da == null && db == null) return a.compareTo(b);
      if (da == null) return 1;
      if (db == null) return -1;
      return da.compareTo(db);
    });
    return copy;
  }

  final days = venue.days ?? const <EventDay>[];
  final fromDays = days
      .map((d) => (d.date ?? '').trim())
      .where((s) => s.isNotEmpty)
      .toList();
  fromDays.sort((a, b) {
    final da = DateTime.tryParse(a);
    final db = DateTime.tryParse(b);
    if (da == null && db == null) return a.compareTo(b);
    if (da == null) return 1;
    if (db == null) return -1;
    return da.compareTo(db);
  });
  return fromDays;
}

bool eventRequiresDateSelection(OrgEventModel event) {
  return bookableEventDates(event).length > 1;
}

/// First upcoming date, else earliest listed date.
String? defaultBookingEventDate(OrgEventModel event) {
  final dates = bookableEventDates(event);
  if (dates.isEmpty) return null;

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  for (final raw in dates) {
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) continue;
    final day = DateTime(parsed.year, parsed.month, parsed.day);
    if (!day.isBefore(today)) return raw;
  }
  return dates.first;
}
