import 'package:flutter/material.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/models/seat_structure_config.dart';
import 'package:house_of_talent/utils/ticket_status_utils.dart';
import 'package:house_of_talent/utils/ticket_tier_utils.dart';
import 'package:house_of_talent/services/ticket_service.dart';
import 'package:house_of_talent/utils/user_org_event_display.dart';

/// Same palette as create-event seat / tier editor (no green — green is selection only).
const List<Color> kOrgEventTicketTierColors = [
  Color(0xFFFF7A1A),
  Color(0xFF3B82F6),
  Color(0xFFEC4899),
  Color(0xFFEF4444),
  Color(0xFFA855F7),
  Color(0xFFF59E0B),
];

/// User's selected / held seats on the booking map.
const Color kOrgEventSelectedSeatFill = Color(0xFF22C55E);
const Color kOrgEventSelectedSeatBorder = Color(0xFF4ADE80);

/// Unavailable on booking map: booked, held by others, wrong tier (same look).
const Color kOrgEventUnavailableSeatFill = Color(0xFF2A2A2A);
const Color kOrgEventUnavailableSeatBorder = Color(0xFF4A4A4A);

/// Org detail: booked = dark gray; blocked = lighter gray.
const Color kOrgEventBookedSeatFill = kOrgEventUnavailableSeatFill;
const Color kOrgEventBookedSeatBorder = kOrgEventUnavailableSeatBorder;
const Color kOrgEventBlockedSeatFill = Color(0xFF454545);
const Color kOrgEventBlockedSeatBorder = Color(0xFF6A6A6A);

Color tierColorForIndex(int index) {
  return kOrgEventTicketTierColors[index % kOrgEventTicketTierColors.length];
}

int? parseOrgEventId(dynamic raw) {
  if (raw is int) return raw;
  if (raw is String) return int.tryParse(raw.trim());
  return null;
}

/// All seat rows used for layout + booking status (prefer live `tickets` list).
List<Ticket> allSeatTicketsFromOrgEvent(OrgEventModel event) {
  final fromTop = event.tickets ?? const <Ticket>[];
  if (fromTop.isNotEmpty) return fromTop;

  return event.ticketSelection?.seatStructure?.seats ?? const <Ticket>[];
}

/// Active temporary hold (`status: blocked` + `blocked_time` within 5 minutes).
bool isSeatBlockActive(Ticket ticket) {
  if (!isTicketStatusBlocked(ticket)) return false;
  final raw = (ticket.blockedTime ?? '').trim();
  // Released rows may have `status: blocked` without a timestamp — not a live hold.
  if (raw.isEmpty) return false;
  final blockedAt = DateTime.tryParse(raw);
  if (blockedAt == null) return false;
  return DateTime.now().isBefore(blockedAt.add(kSeatBlockHoldDuration));
}

Ticket? ticketForSeatKey(
  SeatStructureConfig config,
  List<Ticket> tickets,
  int row,
  int col,
) {
  final key = config.keyFor(row, col);
  for (final ticket in tickets) {
    final r = ticket.row;
    final c = ticket.col;
    if (r != null && c != null && config.keyFor(r, c) == key) {
      return ticket;
    }
  }
  final seatNum = config.seatNumberFor(row, col);
  if (seatNum != null) {
    for (final ticket in tickets) {
      if (ticket.seatNumber == seatNum) return ticket;
    }
  }
  return null;
}

/// Active hold owner — `blocked_by` first, then `customer_id` on the ticket row.
int? seatBlockHolderId(Ticket ticket) => ticket.blockedBy ?? ticket.customerId;

/// Seat temporarily held by this customer (active `blocked_time` + matching id).
bool isSeatHeldByCustomer(Ticket ticket, int currentCustomerId) {
  if (!isSeatBlockActive(ticket)) return false;
  final holder = seatBlockHolderId(ticket);
  return holder != null && holder == currentCustomerId;
}

/// Active hold by someone else.
bool isSeatBlockedByOtherCustomer(Ticket ticket, int currentCustomerId) {
  if (!isSeatBlockActive(ticket)) return false;
  final holder = seatBlockHolderId(ticket);
  return holder != null && holder != currentCustomerId;
}

bool canSelectSeatForBooking(
  Ticket? ticket, {
  required int currentCustomerId,
}) {
  if (ticket == null) return true;
  if (isTicketStatusBooked(ticket)) return false;
  if (!isSeatBlockActive(ticket)) return true;
  return isSeatHeldByCustomer(ticket, currentCustomerId);
}

/// Pre-pay getall: seats not actively blocked by [customerId] (or already booked).
List<int> seatNumbersNotHeldByCustomer({
  required SeatStructureConfig config,
  required List<Ticket> tickets,
  required Iterable<({int row, int col, int? seatNumber})> holds,
  required int customerId,
}) {
  final invalid = <int>{};
  for (final hold in holds) {
    final ticket = ticketForSeatKey(config, tickets, hold.row, hold.col);
    if (ticket == null ||
        isTicketStatusBooked(ticket) ||
        !isSeatHeldByCustomer(ticket, customerId)) {
      final n = hold.seatNumber ?? config.seatNumberFor(hold.row, hold.col);
      if (n != null) invalid.add(n);
    }
  }
  final list = invalid.toList()..sort();
  return list;
}

/// Grid / tap: unavailable when booked or held by another customer (5 min window).
bool isSeatUnavailableForBooking({
  required Ticket? ticket,
  required OrgEventModel? event,
  required bool isUserSelected,
  int? currentCustomerId,
}) {
  if (isUserSelected) return false;
  if (ticket == null) return false;
  if (event != null) {
    final tierIndex = ticket.ticketTierIndex ?? 0;
    if (!isBookingsOpenForTier(event, tierIndex)) return true;
  }
  if (isTicketStatusBooked(ticket)) return true;
  if (currentCustomerId != null &&
      isSeatHeldByCustomer(ticket, currentCustomerId)) {
    return false;
  }
  if (isSeatBlockActive(ticket)) return true;
  return false;
}

/// Applies `status` (booked / blocked) from API onto grid keys (`row,col`).
void applyBookingStatusToSeatConfig(
  SeatStructureConfig config,
  List<Ticket> tickets,
) {
  config.bookedKeys.clear();
  config.blockedKeys.clear();

  final byRowCol = <String, Ticket>{};
  final bySeatNumber = <int, Ticket>{};
  for (final ticket in tickets) {
    final row = ticket.row;
    final col = ticket.col;
    if (row != null && col != null) {
      byRowCol[config.keyFor(row, col)] = ticket;
    }
    final num = ticket.seatNumber;
    if (num != null) {
      bySeatNumber[num] = ticket;
    }
  }

  final numbers = config.seatNumbersByKey;
  for (final key in config.selectedKeys) {
    Ticket? ticket = byRowCol[key];
    if (ticket == null) {
      final seatNum = numbers[key];
      if (seatNum != null) {
        ticket = bySeatNumber[seatNum];
      }
    }
    if (ticket == null) continue;
    if (isTicketStatusBooked(ticket)) {
      config.bookedKeys.add(key);
    }
    if (isSeatBlockActive(ticket)) {
      config.blockedKeys.add(key);
    }
  }
}

/// Tickets for the seat map on a specific show date (multi-day).
List<Ticket> ticketsForBookingDate(
  OrgEventModel event,
  String? bookingEventDate,
) {
  final all = allSeatTicketsFromOrgEvent(event);
  if (bookingEventDate == null || bookingEventDate.trim().isEmpty) {
    return all;
  }
  final key = normalizeEventDateKey(bookingEventDate);
  return all.where((ticket) {
    final ticketDate = (ticket.eventDate ?? '').trim();
    if (ticketDate.isEmpty) return true;
    return normalizeEventDateKey(ticketDate) == key;
  }).toList();
}

/// Grid from `ticket_selection.seat_structure`; booking status from ticket collection API.
SeatStructureConfig? seatConfigFromOrgEvent(
  OrgEventModel event, {
  String? bookingEventDate,
  List<Ticket>? liveTicketsOverride,
}) {
  final structure = event.ticketSelection?.seatStructure;
  if (structure == null) {
    return null;
  }
  final rows = structure.gridRows ?? 0;
  final cols = structure.gridCols ?? 0;
  if (rows <= 0 || cols <= 0) return null;

  final config = SeatStructureConfig()
    ..rows = rows
    ..cols = cols
    ..stageSide = structure.stageSide ?? 'top';

  final layoutSeats = structure.seats ?? const <Ticket>[];
  final liveTickets =
      liveTicketsOverride ?? ticketsForBookingDate(event, bookingEventDate);

  final tierSource = layoutSeats.isNotEmpty ? layoutSeats : liveTickets;
  for (final seat in tierSource) {
    final row = seat.row;
    final col = seat.col;
    if (row == null || col == null) continue;
    final key = config.keyFor(row, col);
    config.selectedKeys.add(key);
    config.tierBySeatKey[key] = seat.ticketTierIndex ?? 0;
  }

  if (config.selectedKeys.isEmpty && liveTickets.isNotEmpty) {
    for (final seat in liveTickets) {
      final row = seat.row;
      final col = seat.col;
      if (row == null || col == null) continue;
      final key = config.keyFor(row, col);
      config.selectedKeys.add(key);
      config.tierBySeatKey[key] = seat.ticketTierIndex ?? 0;
    }
  }

  applyBookingStatusToSeatConfig(config, liveTickets);

  return config;
}

int seatCountForTier(OrgEventModel event, int tierIndex) {
  final seats = allSeatTicketsFromOrgEvent(event);
  return seats.where((s) => (s.ticketTierIndex ?? 0) == tierIndex).length;
}

int bookedSeatCount(OrgEventModel event, {List<Ticket>? tickets}) {
  final source = tickets ?? allSeatTicketsFromOrgEvent(event);
  return source.where(isTicketStatusBooked).length;
}

int bookedSeatsOnConfig(SeatStructureConfig config) => config.bookedKeys.length;

int heldSeatsOnConfig(SeatStructureConfig config) => config.blockedKeys.length;

/// Open seats on the layout (not booked, not in an active hold).
int availableSeatsOnConfig(SeatStructureConfig config) {
  var open = 0;
  for (final key in config.selectedKeys) {
    if (!config.bookedKeys.contains(key) && !config.blockedKeys.contains(key)) {
      open++;
    }
  }
  return open;
}

int availableSeatCount(OrgEventModel event, {List<Ticket>? tickets}) {
  final seats = tickets ?? allSeatTicketsFromOrgEvent(event);
  return seats.where((s) => isTicketStatusOpen(s)).length;
}

bool orgEventUsesSeatMap(OrgEventModel event) {
  return event.ticketSelection?.type == 'seat' &&
      seatConfigFromOrgEvent(event) != null;
}

Ticket buildSeatTicketMeta(
  SeatStructureConfig config,
  int row,
  int col,
  List<Ticket> tickets,
) {
  final existing = ticketForSeatKey(config, tickets, row, col);
  if (existing != null) return existing;

  final seatNum = config.seatNumberFor(row, col);
  return Ticket(
    seatNumber: seatNum,
    seatId: seatNum?.toString(),
    row: row,
    col: col,
    ticketTierIndex: config.seatTierIndex(row, col),
    rowLabel: 'R${row + 1}',
    colLabel: 'C${col + 1}',
    type: 'seat',
    status: TicketSeatStatus.open,
    blockedTime: '',
  );
}

int countHeldSeatsForTier(
  Iterable<Ticket> heldMetas,
  int tierIndex,
) {
  return heldMetas.where((t) => (t.ticketTierIndex ?? 0) == tierIndex).length;
}
