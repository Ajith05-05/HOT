import 'package:house_of_talent/models/org_event_model.dart';

/// Seat ticket lifecycle: `open` → `blocked` (hold) → `booked`.
abstract final class TicketSeatStatus {
  static const open = 'open';
  static const blocked = 'blocked';
  static const booked = 'booked';
}

bool isTicketStatusBooked(Ticket ticket) =>
    (ticket.status ?? TicketSeatStatus.open) == TicketSeatStatus.booked;

bool isTicketStatusBlocked(Ticket ticket) =>
    (ticket.status ?? TicketSeatStatus.open) == TicketSeatStatus.blocked;

bool isTicketStatusOpen(Ticket ticket) =>
    (ticket.status ?? TicketSeatStatus.open) == TicketSeatStatus.open;

/// Payload `status` for create / update.
String seatTicketStatusForPayload({
  required bool block,
  required Ticket seatMeta,
}) {
  if (isTicketStatusBooked(seatMeta)) return TicketSeatStatus.booked;
  if (block) return TicketSeatStatus.blocked;
  return TicketSeatStatus.open;
}
