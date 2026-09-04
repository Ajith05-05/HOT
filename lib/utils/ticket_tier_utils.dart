import 'package:house_of_talent/models/org_event_model.dart';

/// Resolves tier index used on seats (`ticket_tier_index`).
int resolveTicketTierIndex(TicketCategory tier, int listIndex) {
  return tier.tierIndex ?? listIndex;
}

/// Sale window state for a ticket tier (`sale_start` / `sale_end`).
enum TierBookingWindowStatus {
  open,
  notYetOpen,
  closed,
  noSchedule,
}

TierBookingWindowStatus tierBookingWindowStatus(
  TicketCategory? tier, {
  DateTime? now,
}) {
  if (tier == null) return TierBookingWindowStatus.noSchedule;
  final start = tier.saleStart;
  final end = tier.saleEnd;
  if (start == null || end == null) return TierBookingWindowStatus.noSchedule;

  final t = (now ?? DateTime.now()).toLocal();
  final startLocal = start.toLocal();
  final endLocal = end.toLocal();

  if (t.isBefore(startLocal)) return TierBookingWindowStatus.notYetOpen;
  if (t.isAfter(endLocal)) return TierBookingWindowStatus.closed;
  return TierBookingWindowStatus.open;
}

/// `true` when now is within `sale_start` … `sale_end` for this tier.
bool isBookingsOpenForTier(
  OrgEventModel event,
  int tierIndex, {
  DateTime? now,
}) {
  final tier = tierCategoryForIndex(event, tierIndex);
  if (tier == null || isTierBlockedForBooking(tier)) return false;
  return tierBookingWindowStatus(tier, now: now) ==
      TierBookingWindowStatus.open;
}

/// Any public tier currently inside its sale window.
bool isAnyPublicTierBookingOpen(
  OrgEventModel event, {
  DateTime? now,
}) {
  final tiers = event.ticketCategories ?? const <TicketCategory>[];
  for (var i = 0; i < tiers.length; i++) {
    if (!isTierPublicForBooking(tiers[i])) continue;
    final idx = resolveTicketTierIndex(tiers[i], i);
    if (isBookingsOpenForTier(event, idx, now: now)) return true;
  }
  return false;
}

/// Overlay copy on the seat map when booking is not allowed.
String tierBookingWindowOverlayMessage(TierBookingWindowStatus status) {
  switch (status) {
    case TierBookingWindowStatus.notYetOpen:
      return 'Booking not open yet';
    case TierBookingWindowStatus.closed:
      return 'Booking closed';
    case TierBookingWindowStatus.noSchedule:
      return 'Booking not available';
    case TierBookingWindowStatus.open:
      return '';
  }
}

/// Locked tier window, or all public tiers when no tier is locked yet.
TierBookingWindowStatus bookingWindowStatusForBookingScreen(
  OrgEventModel event, {
  int? lockedTierIndex,
  DateTime? now,
}) {
  if (lockedTierIndex != null) {
    final tier = tierCategoryForIndex(event, lockedTierIndex);
    if (tier == null || isTierBlockedForBooking(tier)) {
      return TierBookingWindowStatus.noSchedule;
    }
    return tierBookingWindowStatus(tier, now: now);
  }

  final tiers = event.ticketCategories ?? const <TicketCategory>[];
  var sawPublic = false;
  var sawNotYet = false;
  var sawClosed = false;

  for (var i = 0; i < tiers.length; i++) {
    final tier = tiers[i];
    if (!isTierPublicForBooking(tier)) continue;
    sawPublic = true;
    switch (tierBookingWindowStatus(tier, now: now)) {
      case TierBookingWindowStatus.open:
        return TierBookingWindowStatus.open;
      case TierBookingWindowStatus.notYetOpen:
        sawNotYet = true;
      case TierBookingWindowStatus.closed:
        sawClosed = true;
      case TierBookingWindowStatus.noSchedule:
        break;
    }
  }

  if (!sawPublic) return TierBookingWindowStatus.noSchedule;
  if (sawNotYet && !sawClosed) return TierBookingWindowStatus.notYetOpen;
  if (sawClosed && !sawNotYet) return TierBookingWindowStatus.closed;
  if (sawNotYet && sawClosed) return TierBookingWindowStatus.closed;
  return TierBookingWindowStatus.noSchedule;
}

/// Only `public` tiers are bookable for customers right now.
bool isTierPublicForBooking(TicketCategory tier) {
  final visibility = (tier.visibility ?? 'public').trim().toLowerCase();
  return visibility == 'public';
}

/// `invite-only`, `private`, etc. are not selectable.
bool isTierBlockedForBooking(TicketCategory tier) =>
    !isTierPublicForBooking(tier);

TicketCategory? tierCategoryForIndex(
  OrgEventModel event,
  int tierIndex,
) {
  final tiers = event.ticketCategories ?? const <TicketCategory>[];
  for (var i = 0; i < tiers.length; i++) {
    if (resolveTicketTierIndex(tiers[i], i) == tierIndex) {
      return tiers[i];
    }
  }
  return null;
}

/// `ticket_categories[].category_name` for a seat's `ticket_tier_index`.
String tierCategoryNameForIndex(OrgEventModel event, int tierIndex) {
  final tiers = event.ticketCategories ?? const <TicketCategory>[];
  if (tiers.isEmpty) return '';

  final matched = tierCategoryForIndex(event, tierIndex);
  final fromMatch = (matched?.categoryName ?? '').trim();
  if (fromMatch.isNotEmpty) return fromMatch;

  if (tierIndex >= 0 && tierIndex < tiers.length) {
    final fromList = (tiers[tierIndex].categoryName ?? '').trim();
    if (fromList.isNotEmpty) return fromList;
  }

  return '';
}

/// `null` means no per-booking cap configured.
int? maxTicketsPerBookingForTier(TicketCategory? tier) {
  if (tier == null) return null;
  final max = tier.maxTicketsPerBooking;
  if (max == null || max <= 0) return null;
  return max;
}

List<TicketCategory> publicBookableTiers(OrgEventModel event) {
  final tiers = event.ticketCategories ?? const <TicketCategory>[];
  return tiers.where(isTierPublicForBooking).toList(growable: false);
}

int? firstPublicTierIndex(OrgEventModel event) {
  final tiers = event.ticketCategories ?? const <TicketCategory>[];
  for (var i = 0; i < tiers.length; i++) {
    if (isTierPublicForBooking(tiers[i])) {
      return resolveTicketTierIndex(tiers[i], i);
    }
  }
  return null;
}

/// Whole rupees when possible; otherwise two decimals.
String formatInrAmount(num? amount) {
  if (amount == null) return '0';
  final value = amount.toDouble();
  if (value == value.roundToDouble()) {
    return value.round().toString();
  }
  return value.toStringAsFixed(2);
}

num bookingUnitPrice(TicketCategory? tier) => tier?.basePriceInr ?? 0;

/// GST rate when enabled; otherwise 0.
int bookingGstRatePercent(TicketCategory? tier) {
  if (tier?.gstEnabled != true) return 0;
  final rate = tier?.gstRatePercent ?? 18;
  return rate > 0 ? rate : 0;
}

num bookingUnitTax(TicketCategory? tier) {
  final rate = bookingGstRatePercent(tier);
  if (rate <= 0) return 0;
  return bookingUnitPrice(tier) * rate / 100;
}

num bookingUnitTotalWithTax(TicketCategory? tier) =>
    bookingUnitPrice(tier) + bookingUnitTax(tier);

/// Per-seat ticket document: `price`, `tax`, `platform_fee`, `total_amount`.
Map<String, num> seatTicketPriceFields(TicketCategory? tier) {
  const platformFee = 0;
  final price = bookingUnitPrice(tier);
  final tax = bookingUnitTax(tier);
  final total = price + tax + platformFee;
  return {
    'price': price,
    'tax': tax,
    'platform_fee': platformFee,
    'total_amount': total,
  };
}

double roundToDouble(dynamic value, {int fractionDigits = 2}) {
  if (value is num) {
    return double.parse(value.toStringAsFixed(fractionDigits));
  }
  return 0.0;
}

num bookingSubtotal(int count, TicketCategory? tier) =>
    count * bookingUnitPrice(tier);

num bookingTaxTotal(int count, TicketCategory? tier) =>
    count * bookingUnitTax(tier);

/// Payable total including GST when configured on the tier.
num bookingGrandTotal(int count, TicketCategory? tier) =>
    bookingSubtotal(count, tier) + bookingTaxTotal(count, tier);

/// @deprecated Prefer [bookingGrandTotal].
num bookingLineTotal(int count, TicketCategory? tier) =>
    bookingGrandTotal(count, tier);

class BookingPriceBreakdown {
  final int count;
  final TicketCategory? tier;
  final num unitBase;
  final num subtotal;
  final num taxAmount;
  final int gstRatePercent;
  final num total;

  const BookingPriceBreakdown({
    required this.count,
    required this.tier,
    required this.unitBase,
    required this.subtotal,
    required this.taxAmount,
    required this.gstRatePercent,
    required this.total,
  });

  bool get hasTax => taxAmount > 0 && gstRatePercent > 0;
}

BookingPriceBreakdown bookingPriceBreakdown({
  required int count,
  required TicketCategory? tier,
}) {
  final subtotal = bookingSubtotal(count, tier);
  final tax = bookingTaxTotal(count, tier);
  return BookingPriceBreakdown(
    count: count,
    tier: tier,
    unitBase: bookingUnitPrice(tier),
    subtotal: subtotal,
    taxAmount: tax,
    gstRatePercent: bookingGstRatePercent(tier),
    total: subtotal + tax,
  );
}

/// Per-ticket price parts for UI (base, GST, total on separate lines).
class TierUnitPriceParts {
  final num base;
  final int gstRatePercent;
  final num gstAmount;
  final num total;

  const TierUnitPriceParts({
    required this.base,
    required this.gstRatePercent,
    required this.gstAmount,
    required this.total,
  });

  bool get hasTax => gstRatePercent > 0 && gstAmount > 0;
}

TierUnitPriceParts? tierUnitPriceParts(TicketCategory tier) {
  final base = bookingUnitPrice(tier);
  if (base <= 0) return null;
  final rate = bookingGstRatePercent(tier);
  final tax = bookingUnitTax(tier);
  return TierUnitPriceParts(
    base: base,
    gstRatePercent: rate,
    gstAmount: tax,
    total: base + tax,
  );
}

String bookingTotalLine({
  required int count,
  required TicketCategory? tier,
}) {
  if (count <= 0) return '';
  final unit = bookingUnitPrice(tier);
  final breakdown = bookingPriceBreakdown(count: count, tier: tier);
  if (breakdown.hasTax) {
    return '$count × ₹${formatInrAmount(unit)}'
        ' + GST ${breakdown.gstRatePercent}%';
  }
  return '$count × ₹${formatInrAmount(unit)}';
}
