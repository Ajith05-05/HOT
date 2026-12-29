import 'dart:convert';

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';
import 'package:house_of_talent/utils/ticket_status_utils.dart';
import 'package:house_of_talent/utils/ticket_tier_utils.dart';
import 'package:house_of_talent/utils/user_org_event_display.dart';
import 'package:http/http.dart' as http;

/// Temporary seat hold while the user is on the booking screen (5 minutes).
const Duration kSeatBlockHoldDuration = Duration(minutes: 5);

/// Keys allowed in `ticket_creation` / `ticket_update` (seat booking document).
const Set<String> kSeatTicketPayloadKeys = {
  'event_id',
  'event_name',
  'venue_details',
  'event_banner',
  'event_date',
  'customer_id',
  'seat_number',
  'seat_id',
  'row',
  'col',
  'ticket_tier_index',
  'tier_name',
  'row_label',
  'col_label',
  'type',
  'status',
  'blocked_time',
  'booked_time',
  'blocked_by',
  'price',
  'tax',
  'platform_fee',
  'total_amount',
};

/// Never send these on update — id is only in `extras.find`.
const Set<String> kSeatTicketStripKeys = {
  'id',
  '_id',
  'created_on',
  'modified_on',
  'created_by',
  'modified_by',
  'is_deleted',
  'is_active',
  'organization_id',
  'store_id',
  'domain_name',
  'user_id',
};

class TicketService {
  static int _apiUserId() =>
      HiveStorageService.getUserId() ?? PrimaryConfigData.userId;

  static Future<http.Response> getAllTickets({
    required Map<String, dynamic> find,
  }) async {
    final uri = Uri.parse(
      '${PrimaryConfigData.domainName}:${ApiEndPoints.ticketGetall}',
    );
    const headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final body = jsonEncode(<String, dynamic>{
      'domain_name': PrimaryConfigData.domainName,
      'user_id': _apiUserId(),
      'extras': <String, dynamic>{
        'find': find,
      },
    });

    return HttpLogger.logRequest(
      tag: 'TicketService.getAllTickets',
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
      send: () => http.post(uri, body: body, headers: headers),
    );
  }

  static Future<http.Response> createTicketHold({
    required Map<String, dynamic> ticketCreation,
  }) async {
    return http.post(
      Uri.parse(
        '${PrimaryConfigData.domainName}:${ApiEndPoints.ticketCreate}',
      ),
      body: jsonEncode(<String, dynamic>{
        'domain_name': PrimaryConfigData.domainName,
        'user_id': _apiUserId(),
        'payload': <String, dynamic>{
          'ticket_creation': ticketCreation,
        },
      }),
      headers: const <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<http.Response> updateTicketById({
    required int ticketId,
    required Map<String, dynamic> ticketUpdate,
  }) async {
    return http.post(
      Uri.parse(
        '${PrimaryConfigData.domainName}:${ApiEndPoints.ticketUpdate}',
      ),
      body: jsonEncode(<String, dynamic>{
        'domain_name': PrimaryConfigData.domainName,
        'user_id': _apiUserId(),
        'payload': <String, dynamic>{
          'ticket_update': ticketUpdate,
        },
        'extras': <String, dynamic>{
          'find': <String, dynamic>{'id': ticketId},
        },
      }),
      headers: const <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  /// Poll layout — all tickets for an event (optional show date).
  static Map<String, dynamic> buildEventTicketsFind({
    required dynamic eventId,
    String? eventDate,
  }) {
    final find = <String, dynamic>{
      'event_id': _normalizeEventId(eventId),
    };
    final date = (eventDate ?? '').trim();
    if (date.isNotEmpty) {
      find['event_date'] = date;
    }
    return find;
  }

  /// Customer My Bookings list — only confirmed booked tickets.
  static Map<String, dynamic> buildBookedTicketsForCustomerFind({
    required int customerId,
  }) {
    return <String, dynamic>{
      'customer_id': customerId,
      'status': TicketSeatStatus.booked,
    };
  }

  /// Single seat lookup before hold / release.
  static Map<String, dynamic> buildSeatTicketsFind({
    required dynamic eventId,
    String? eventDate,
    required int seatNumber,
    required int row,
    required int col,
  }) {
    final find = buildEventTicketsFind(eventId: eventId, eventDate: eventDate);
    find
      ..['seat_number'] = seatNumber
      ..['seat_id'] = seatNumber.toString()
      ..['row'] = row
      ..['col'] = col;
    return find;
  }

  static Future<List<Ticket>> fetchTickets({
    required Map<String, dynamic> find,
  }) async {
    HttpLogger.logEvent(
      'TicketService.fetchTickets',
      'Fetching tickets for seat analysis',
      find,
    );
    try {
      final res = await getAllTickets(find: find);
      final body = parseResponseBody(res.body);
      if (!isSuccess(body)) {
        HttpLogger.logEvent(
          'TicketService.fetchTickets',
          'Ticket fetch unsuccessful response',
          {'statusCode': res.statusCode},
        );
        return const <Ticket>[];
      }
      final tickets = parseTickets(body);
      HttpLogger.logEvent(
        'TicketService.fetchTickets',
        'Tickets loaded and parsed successfully',
        {
          'count': tickets.length,
          'find': find,
        },
      );
      return tickets;
    } catch (e, st) {
      HttpLogger.logEvent(
        'TicketService.fetchTickets',
        'Ticket fetch failed: $e\n$st',
      );
      return const <Ticket>[];
    }
  }

  static Future<Ticket?> fetchSeatTicket({
    required dynamic eventId,
    String? eventDate,
    required int seatNumber,
    required int row,
    required int col,
  }) async {
    final list = await fetchTickets(
      find: buildSeatTicketsFind(
        eventId: eventId,
        eventDate: eventDate,
        seatNumber: seatNumber,
        row: row,
        col: col,
      ),
    );
    return matchSeatTicket(list, row: row, col: col, seatNumber: seatNumber);
  }

  /// Prefer exact row/col, then seat_number, else first row from getall.
  static Ticket? matchSeatTicket(
    List<Ticket> tickets, {
    required int row,
    required int col,
    required int seatNumber,
  }) {
    for (final ticket in tickets) {
      if (ticket.row == row && ticket.col == col) return ticket;
    }
    for (final ticket in tickets) {
      if (ticket.seatNumber == seatNumber) return ticket;
    }
    return tickets.isNotEmpty ? tickets.first : null;
  }

  /// Booked or actively blocked by another customer.
  static bool isSeatUnavailableForCustomer(
    Ticket? ticket,
    int currentCustomerId,
  ) {
    if (ticket == null) return false;
    if (isTicketStatusBooked(ticket)) return true;
    if (isSeatHeldByCustomer(ticket, currentCustomerId)) return false;
    if (isSeatBlockActive(ticket)) return true;
    return false;
  }

  /// Create hold on new row, or update existing ticket for same seat.
  static Future<({bool ok, int? ticketId})> holdSeat({
    required OrgEventModel event,
    required Ticket seatMeta,
    required int customerId,
    String? eventDate,
  }) async {
    final seatNumber = seatMeta.seatNumber ?? 0;
    final row = seatMeta.row ?? 0;
    final col = seatMeta.col ?? 0;
    final showDate = eventDate ?? seatMeta.eventDate;

    final existing = await fetchSeatTicket(
      eventId: event.id,
      eventDate: showDate,
      seatNumber: seatNumber,
      row: row,
      col: col,
    );

    if (isSeatUnavailableForCustomer(existing, customerId)) {
      return (ok: false, ticketId: null);
    }

    final existingId = existing?.id;
    if (existing != null && existingId != null) {
      final payload = buildSeatTicketUpdateFromExisting(
        event: event,
        seatMeta: seatMeta,
        customerId: customerId,
        block: true,
        eventDate: showDate,
        existingRow: existing.toJson(),
      );
      final res = await updateTicketById(
        ticketId: existingId,
        ticketUpdate: payload,
      );
      final body = parseResponseBody(res.body);
      return (
        ok: isSuccess(body),
        ticketId: existingId,
      );
    }

    final payload = buildSeatHoldPayload(
      event: event,
      seatMeta: seatMeta,
      customerId: customerId,
      block: true,
      eventDate: showDate,
    );
    final res = await createTicketHold(ticketCreation: payload);
    final body = parseResponseBody(res.body);
    return (
      ok: isSuccess(body),
      ticketId: extractTicketId(body),
    );
  }

  /// Full seat ticket document for create / update (ints for numeric fields).
  static Map<String, dynamic> buildSeatTicketFields({
    required OrgEventModel event,
    required Ticket seatMeta,
    required int customerId,
    required bool block,
    String? eventDate,
  }) {
    final row = seatMeta.row ?? 0;
    final col = seatMeta.col ?? 0;
    final seatNumber = seatMeta.seatNumber ?? 0;
    final now = DateTime.now();
    final status = seatTicketStatusForPayload(
      block: block,
      seatMeta: seatMeta,
    );

    final showDate = (eventDate ?? seatMeta.eventDate ?? '').trim();
    final eventName = (event.eventBasics?.title ?? '').trim();
    final venueDetails = ticketVenueDetailsLine(event);
    final eventBanner = userOrgEventBannerUrl(event);
    final tierIndex = seatMeta.ticketTierIndex ?? 0;
    final tier = tierCategoryForIndex(event, tierIndex);
    final tierName = _resolveTierName(event, seatMeta, tierIndex);
    final pricing = seatTicketPriceFields(tier);

    final full = <String, dynamic>{
      'event_id': _normalizeEventId(event.id),
      if (eventName.isNotEmpty) 'event_name': eventName,
      if (venueDetails.isNotEmpty) 'venue_details': venueDetails,
      if (eventBanner.isNotEmpty) 'event_banner': eventBanner,
      'event_date': showDate,
      'customer_id': customerId,
      'seat_number': seatNumber,
      'seat_id': (seatMeta.seatId ?? seatNumber.toString()).toString(),
      'row': row,
      'col': col,
      'ticket_tier_index': tierIndex,
      if (tierName.isNotEmpty) 'tier_name': tierName,
      'row_label': seatMeta.rowLabel ?? 'R${row + 1}',
      'col_label': seatMeta.colLabel ?? 'C${col + 1}',
      'type': seatMeta.type ?? 'seat',
      'status': status,
      if (status == TicketSeatStatus.booked)
        'booked_time': now.toIso8601String(),
      'blocked_time':
          status == TicketSeatStatus.blocked ? now.toIso8601String() : '',
      'blocked_by': status == TicketSeatStatus.blocked ? customerId : null,
      'price': roundToDouble(pricing['price']!),
      'tax': roundToDouble(pricing['tax']!),
      'platform_fee': roundToDouble(pricing['platform_fee']!),
      'total_amount': roundToDouble(pricing['total_amount']!),
    };

    return toTicketPayloadMap(full);
  }

  /// Keeps only booking fields; drops id / audit keys (update uses `extras.find.id`).
  static Map<String, dynamic> toTicketPayloadMap(
    Map<String, dynamic> source,
  ) {
    final out = <String, dynamic>{};
    for (final key in kSeatTicketPayloadKeys) {
      if (!source.containsKey(key)) continue;
      final value = source[key];
      if ((key == 'event_date' || key == 'event_banner') &&
          (value == null || value.toString().trim().isEmpty)) {
        continue;
      }
      if (key == 'blocked_by' && value == null) {
        out[key] = null;
        continue;
      }
      out[key] = value;
    }
    return out;
  }

  static Map<String, dynamic> buildSeatHoldPayload({
    required OrgEventModel event,
    required Ticket seatMeta,
    required int customerId,
    required bool block,
    String? eventDate,
  }) {
    return buildSeatTicketFields(
      event: event,
      seatMeta: seatMeta,
      customerId: customerId,
      block: block,
      eventDate: eventDate,
    );
  }

  /// Unselect / release — full seat map with hold cleared (same shape as create).
  static Map<String, dynamic> buildSeatUnblockUpdate({
    required OrgEventModel event,
    required Ticket seatMeta,
    required int customerId,
    String? eventDate,
  }) {
    return buildSeatTicketFields(
      event: event,
      seatMeta: seatMeta,
      customerId: customerId,
      block: false,
      eventDate: eventDate ?? seatMeta.eventDate,
    );
  }

  /// Clears hold on an existing ticket (`status: open`, `blocked_time: ''`).
  static Future<bool> releaseSeatHold({
    required OrgEventModel event,
    required Ticket seatMeta,
    required int customerId,
    required int ticketId,
    String? eventDate,
  }) async {
    final row = seatMeta.row ?? 0;
    final col = seatMeta.col ?? 0;
    final seatNumber = seatMeta.seatNumber ?? 0;
    final showDate = eventDate ?? seatMeta.eventDate;

    final cleared = Ticket(
      seatNumber: seatNumber,
      seatId: seatMeta.seatId,
      row: row,
      col: col,
      ticketTierIndex: seatMeta.ticketTierIndex,
      tierName: seatMeta.tierName,
      rowLabel: seatMeta.rowLabel,
      colLabel: seatMeta.colLabel,
      type: seatMeta.type ?? 'seat',
      status: isTicketStatusBooked(seatMeta)
          ? TicketSeatStatus.booked
          : TicketSeatStatus.open,
      blockedTime: '',
      blockedBy: null,
      eventDate: showDate,
      eventName: event.displayTitle,
      eventId: event.id?.toString(),
    );

    try {
      final existing = await fetchSeatTicket(
        eventId: event.id,
        eventDate: showDate,
        seatNumber: seatNumber,
        row: row,
        col: col,
      );

      final res = await updateTicketById(
        ticketId: ticketId,
        ticketUpdate: buildSeatTicketUpdateFromExisting(
          event: event,
          seatMeta: cleared,
          customerId: customerId,
          block: false,
          eventDate: showDate,
          existingRow: existing?.toJson(),
        ),
      );
      final body = parseResponseBody(res.body);
      return isSuccess(body);
    } catch (_) {
      return false;
    }
  }

  /// After successful payment — mark seat booked and clear temporary hold.
  static Future<bool> confirmSeatBooking({
    required OrgEventModel event,
    required Ticket seatMeta,
    required int customerId,
    required int ticketId,
    String? eventDate,
  }) async {
    final row = seatMeta.row ?? 0;
    final col = seatMeta.col ?? 0;
    final seatNumber = seatMeta.seatNumber ?? 0;
    final showDate = eventDate ?? seatMeta.eventDate;

    final bookedMeta = Ticket(
      seatNumber: seatNumber,
      seatId: seatMeta.seatId,
      row: row,
      col: col,
      ticketTierIndex: seatMeta.ticketTierIndex,
      tierName: seatMeta.tierName,
      rowLabel: seatMeta.rowLabel,
      colLabel: seatMeta.colLabel,
      type: seatMeta.type ?? 'seat',
      status: TicketSeatStatus.booked,
      blockedTime: '',
      blockedBy: null,
      customerId: customerId,
      eventDate: showDate,
      eventName: event.displayTitle,
      eventId: event.id?.toString(),
    );

    try {
      final existing = await fetchSeatTicket(
        eventId: event.id,
        eventDate: showDate,
        seatNumber: seatNumber,
        row: row,
        col: col,
      );

      final res = await updateTicketById(
        ticketId: ticketId,
        ticketUpdate: buildSeatTicketUpdateFromExisting(
          event: event,
          seatMeta: bookedMeta,
          customerId: customerId,
          block: false,
          eventDate: showDate,
          existingRow: existing?.toJson(),
        ),
      );
      final body = parseResponseBody(res.body);
      return isSuccess(body);
    } catch (_) {
      return false;
    }
  }

  /// Confirm every held seat after payment (`status: booked`).
  static Future<bool> confirmAllHeldSeatsAfterPayment({
    required OrgEventModel event,
    required List<({Ticket metadata, int? ticketRecordId, int row, int col})>
        holds,
    required int customerId,
  }) async {
    if (holds.isEmpty) return false;

    var allOk = true;
    for (final held in holds) {
      final ticketId = held.ticketRecordId ?? held.metadata.id;
      if (ticketId == null) {
        allOk = false;
        continue;
      }
      final ok = await confirmSeatBooking(
        event: event,
        seatMeta: held.metadata,
        customerId: customerId,
        ticketId: ticketId,
        eventDate: held.metadata.eventDate,
      );
      if (!ok) allOk = false;
    }
    return allOk;
  }

  /// Release every held seat (screen dispose / back navigation).
  static Future<void> releaseAllSeatHolds({
    required OrgEventModel event,
    required List<({Ticket metadata, int? ticketRecordId, int row, int col})>
        holds,
    required int customerId,
  }) async {
    for (final held in holds) {
      final ticketId = held.ticketRecordId ?? held.metadata.id;
      if (ticketId == null) continue;
      await releaseSeatHold(
        event: event,
        seatMeta: held.metadata,
        customerId: customerId,
        ticketId: ticketId,
        eventDate: held.metadata.eventDate,
      );
    }
  }

  /// Optional: merge API row then overlay booking fields and strip unwanted keys.
  static Map<String, dynamic> buildSeatTicketUpdateFromExisting({
    required OrgEventModel event,
    required Ticket seatMeta,
    required int customerId,
    required bool block,
    String? eventDate,
    Map<String, dynamic>? existingRow,
  }) {
    final fields = buildSeatTicketFields(
      event: event,
      seatMeta: seatMeta,
      customerId: customerId,
      block: block,
      eventDate: eventDate,
    );
    if (!block && !isTicketStatusBooked(seatMeta)) {
      fields['status'] = TicketSeatStatus.open;
      fields['blocked_time'] = '';
      fields['blocked_by'] = null;
    }

    final merged = <String, dynamic>{
      if (existingRow != null) ...existingRow,
      ...fields,
    };
    for (final key in kSeatTicketStripKeys) {
      merged.remove(key);
    }
    return toTicketPayloadMap(merged);
  }

  static String _resolveTierName(
    OrgEventModel event,
    Ticket seatMeta,
    int tierIndex,
  ) {
    final fromMeta = (seatMeta.tierName ?? '').trim();
    if (fromMeta.isNotEmpty) return fromMeta;

    return tierCategoryNameForIndex(event, tierIndex);
  }

  static dynamic _normalizeEventId(dynamic raw) {
    final parsed = parseOrgEventId(raw);
    return parsed ?? raw;
  }

  static Map<String, dynamic>? parseResponseBody(String rawBody) {
    try {
      final decoded = jsonDecode(rawBody);
      return decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{'raw': decoded};
    } catch (_) {
      return null;
    }
  }

  static bool isSuccess(Map<String, dynamic>? body) {
    if (body == null) return false;
    return body['success'] == 1 &&
        (body['status_code'] == 200 || body['status_code'] == 201);
  }

  static List<Ticket> parseTickets(Map<String, dynamic>? body) {
    return _extractRows(body)
        .map((row) => Ticket.fromJson(row))
        .toList(growable: false);
  }

  static List<Map<String, dynamic>> _extractRows(Map<String, dynamic>? body) {
    if (body == null) return const <Map<String, dynamic>>[];
    final result = body['result'];
    if (result is List) {
      return List<Map<String, dynamic>>.from(result);
    }
    if (result is Map && result['data'] is List) {
      return List<Map<String, dynamic>>.from(result['data']);
    }
    return const <Map<String, dynamic>>[];
  }

  /// Ticket document id returned from create/update.
  static int? extractTicketId(Map<String, dynamic>? body) {
    if (body == null) return null;
    final result = body['result'];
    if (result is Map<String, dynamic>) {
      final id = parseTicketId(result['id'] ?? result['_id']);
      if (id != null) return id;
      final data = result['data'];
      if (data is Map<String, dynamic>) {
        return parseTicketId(data['id'] ?? data['_id']);
      }
    }
    final rows = _extractRows(body);
    if (rows.isNotEmpty) {
      return parseTicketId(rows.first['id'] ?? rows.first['_id']);
    }
    return null;
  }

  static int? parseTicketId(dynamic value) {
    if (value is int) return value;
    if (value is String) return int.tryParse(value.trim());
    return null;
  }
}
