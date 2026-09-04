import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/models/seat_structure_config.dart';
import 'package:house_of_talent/providers/public_org_events_provider.dart';
import 'package:house_of_talent/screens/organization/widgets/seat_structure_editor.dart';
import 'package:house_of_talent/screens/plans/payment_response_screen.dart';
import 'package:house_of_talent/screens/plans/payment_web_view.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/event_show_date_selector.dart';
import 'package:house_of_talent/services/event_booking_payment_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/ticket_service.dart';
import 'package:house_of_talent/utils/org_event_responsive.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';
import 'package:house_of_talent/utils/ticket_status_utils.dart';
import 'package:house_of_talent/utils/ticket_tier_utils.dart';
import 'package:house_of_talent/utils/user_org_event_display.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class UserEventBookingScreen extends ConsumerStatefulWidget {
  final dynamic eventId;
  final String? initialBookingEventDate;

  const UserEventBookingScreen({
    super.key,
    required this.eventId,
    this.initialBookingEventDate,
  });

  @override
  ConsumerState<UserEventBookingScreen> createState() =>
      _UserEventBookingScreenState();
}

class _HeldSeat {
  final String seatKey;
  final int row;
  final int col;
  int? ticketRecordId;
  Ticket metadata;

  _HeldSeat({
    required this.seatKey,
    required this.row,
    required this.col,
    required this.metadata,
    this.ticketRecordId,
  });
}

class _UserEventBookingScreenState
    extends ConsumerState<UserEventBookingScreen> {
  SeatStructureConfig? _seatConfig;
  final Set<String> _selectedKeys = {};
  final Map<String, _HeldSeat> _heldByKey = {};
  bool _isProcessingTap = false;
  String? _selectedEventDate;
  List<Ticket> _apiTickets = const <Ticket>[];
  bool _ticketsLoaded = false;
  bool _ticketsLoading = false;
  Timer? _ticketPollTimer;
  OrgEventModel? _cachedEvent;
  bool _exitReleaseInProgress = false;
  bool _isPaying = false;
  bool _bookingConfirmed = false;
  bool _skipExitRelease = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadEvent());
  }

  @override
  void deactivate() {
    if (!_skipExitRelease && !_bookingConfirmed) {
      unawaited(_releaseAllHeldSeatsOnExit());
    }
    super.deactivate();
  }

  @override
  void dispose() {
    _ticketPollTimer?.cancel();
    if (!_skipExitRelease && !_bookingConfirmed) {
      unawaited(_releaseAllHeldSeatsOnExit());
    }
    super.dispose();
  }

  void _cacheEvent(OrgEventModel? event) {
    if (event != null) _cachedEvent = event;
  }

  /// Each held ticket → update with `status: open`, `blocked_time: ''`.
  Future<void> _releaseHeldTicketsOnly() async {
    if (_heldByKey.isEmpty) return;

    final customerId = _customerId;
    final event = _cachedEvent;
    final holds = _heldByKey.values
        .map(
          (h) => (
            metadata: h.metadata,
            ticketRecordId: h.ticketRecordId,
            row: h.row,
            col: h.col,
          ),
        )
        .toList();

    _heldByKey.clear();
    _selectedKeys.clear();
    _seatConfig?.blockedKeys.clear();

    if (customerId == null || event == null) return;

    await TicketService.releaseAllSeatHolds(
      event: event,
      holds: holds,
      customerId: customerId,
    );
  }

  /// dispose / back: release holds then stop polling.
  Future<void> _releaseAllHeldSeatsOnExit() async {
    if (_bookingConfirmed || _skipExitRelease) return;
    if (_exitReleaseInProgress) return;
    _exitReleaseInProgress = true;
    _ticketPollTimer?.cancel();
    try {
      await _releaseHeldTicketsOnly();
    } finally {
      _exitReleaseInProgress = false;
    }
  }

  Future<void> _loadEvent() async {
    await ref
        .read(publicOrgEventsProvider.notifier)
        .fetchEventById(widget.eventId);
    if (!mounted) return;
    final event = ref.read(publicOrgEventsProvider).eventDetail;
    if (event == null) return;
    _cacheEvent(event);
    _selectedEventDate ??=
        widget.initialBookingEventDate ?? defaultBookingEventDate(event);
    await _refreshTicketsFromApi(showLoading: true);
    _startTicketPolling();
    _rebuildSeatConfig();
  }

  void _startTicketPolling() {
    _ticketPollTimer?.cancel();
    _ticketPollTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _refreshTicketsFromApi(),
    );
  }

  Future<void> _refreshTicketsFromApi({bool showLoading = false}) async {
    final event = ref.read(publicOrgEventsProvider).eventDetail;
    if (event == null || !mounted) return;
    if (showLoading && mounted) {
      setState(() => _ticketsLoading = true);
    }

    final showDate = _selectedEventDate ?? defaultBookingEventDate(event);
    final tickets = await TicketService.fetchTickets(
      find: TicketService.buildEventTicketsFind(
        eventId: event.id,
        eventDate: showDate,
      ),
    );

    if (!mounted) return;
    setState(() {
      _apiTickets = tickets;
      _ticketsLoaded = true;
      _ticketsLoading = false;
    });
    _syncLocalHoldsWithApi();
    _rebuildSeatConfig(notify: false);
    if (mounted) setState(() {});
  }

  void _syncLocalHoldsWithApi() {
    if (!_ticketsLoaded) return;
    final config = _seatConfig;
    final customerId = _customerId;
    if (config == null || customerId == null) return;

    final keysToRemove = <String>[];
    for (final entry in _heldByKey.entries) {
      final held = entry.value;
      final ticket = ticketForSeatKey(
        config,
        _apiTickets,
        held.row,
        held.col,
      );
      if (ticket == null || !isSeatHeldByCustomer(ticket, customerId)) {
        keysToRemove.add(entry.key);
      }
    }
    for (final key in keysToRemove) {
      _heldByKey.remove(key);
      _selectedKeys.remove(key);
      config.blockedKeys.remove(key);
    }

    for (final ticket in _apiTickets) {
      if (!isSeatHeldByCustomer(ticket, customerId)) continue;
      final row = ticket.row;
      final col = ticket.col;
      if (row == null || col == null || !config.isSeat(row, col)) continue;

      final key = config.keyFor(row, col);
      _selectedKeys.add(key);

      final existing = _heldByKey[key];
      if (existing != null) {
        existing.ticketRecordId = ticket.id ?? existing.ticketRecordId;
        existing.metadata = ticket;
      } else {
        _heldByKey[key] = _HeldSeat(
          seatKey: key,
          row: row,
          col: col,
          metadata: ticket,
          ticketRecordId: ticket.id,
        );
      }
    }
  }

  void _rebuildSeatConfig({bool notify = true}) {
    final event = ref.read(publicOrgEventsProvider).eventDetail;
    _cacheEvent(event);
    if (event == null) {
      if (notify) setState(() => _seatConfig = null);
      return;
    }
    _selectedEventDate ??= defaultBookingEventDate(event);
    final config = seatConfigFromOrgEvent(
      event,
      bookingEventDate: _selectedEventDate,
      liveTicketsOverride: _ticketsLoaded ? _apiTickets : const <Ticket>[],
    );
    if (config == null) {
      if (notify) setState(() => _seatConfig = null);
      return;
    }
    for (final key in _selectedKeys) {
      if (!config.blockedKeys.contains(key) &&
          config.selectedKeys.contains(key)) {
        config.blockedKeys.add(key);
      }
    }
    if (notify) {
      setState(() => _seatConfig = config);
    } else {
      _seatConfig = config;
    }
  }

  /// Set from the first seat selected; other tiers are disabled until all released.
  int? get _lockedTierIndex {
    if (_heldByKey.isEmpty) return null;
    return _heldByKey.values.first.metadata.ticketTierIndex;
  }

  bool _isTierChipDisabled(int tierIndex) {
    final locked = _lockedTierIndex;
    if (locked == null) return false;
    return locked != tierIndex;
  }

  bool _isSeatUnavailableOnGrid(int row, int col) {
    if (!_ticketsLoaded) return false;

    final config = _seatConfig;
    if (config == null || !config.isSeat(row, col)) return false;

    final customerId = _customerId;
    final key = config.keyFor(row, col);
    final ticket = ticketForSeatKey(config, _apiTickets, row, col);
    final isUserSelected = _selectedKeys.contains(key) ||
        (customerId != null &&
            ticket != null &&
            isSeatHeldByCustomer(ticket, customerId));
    final event = ref.read(publicOrgEventsProvider).eventDetail;
    return isSeatUnavailableForBooking(
      ticket: ticket,
      event: event,
      isUserSelected: isUserSelected,
      currentCustomerId: customerId,
    );
  }

  Future<void> _releaseAllHeldSeats({bool silent = true}) async {
    await _releaseHeldTicketsOnly();
    if (!silent && mounted) {
      await _refreshTicketsFromApi();
      _rebuildSeatConfig();
    }
  }

  Future<void> _onBookingDateSelected(String date) async {
    if (_selectedEventDate == date) return;
    if (_heldByKey.isNotEmpty) {
      setState(() => _isProcessingTap = true);
      await _releaseAllHeldSeats();
      if (mounted) setState(() => _isProcessingTap = false);
    }
    setState(() {
      _selectedEventDate = date;
      _ticketsLoaded = false;
    });
    await _refreshTicketsFromApi(showLoading: true);
    _rebuildSeatConfig();
  }

  int _heldCountForTier(int tierIndex) {
    return countHeldSeatsForTier(
      _heldByKey.values.map((h) => h.metadata),
      tierIndex,
    );
  }

  bool _canAddSeatForTier(OrgEventModel event, int tierIndex) {
    final tier = tierCategoryForIndex(event, tierIndex);
    if (tier == null || isTierBlockedForBooking(tier)) return false;
    if (!isBookingsOpenForTier(event, tierIndex)) return false;
    final max = maxTicketsPerBookingForTier(tier);
    if (max == null) return true;
    return _heldCountForTier(tierIndex) < max;
  }

  TierBookingWindowStatus _bookingWindowStatus(OrgEventModel event) {
    return bookingWindowStatusForBookingScreen(
      event,
      lockedTierIndex: _lockedTierIndex,
    );
  }

  int? get _customerId => HiveStorageService.getUserId();

  String _tierNameForSeat(OrgEventModel event, Ticket meta) {
    final fromMeta = (meta.tierName ?? '').trim();
    if (fromMeta.isNotEmpty) return fromMeta;
    return tierCategoryNameForIndex(event, meta.ticketTierIndex ?? 0);
  }

  /// Fresh ticket getall before payment — hold must match [customerId] on API row.
  Future<List<int>> _refreshAndValidateHoldsBeforePay(
    OrgEventModel event,
    int customerId,
  ) async {
    final showDate = _selectedEventDate ?? defaultBookingEventDate(event);
    final tickets = await TicketService.fetchTickets(
      find: TicketService.buildEventTicketsFind(
        eventId: event.id,
        eventDate: showDate,
      ),
    );
    if (!mounted) return const <int>[];

    final holdsSnapshot = _heldByKey.values
        .map(
          (h) => (
            row: h.row,
            col: h.col,
            seatNumber: h.metadata.seatNumber,
          ),
        )
        .toList();

    final config = seatConfigFromOrgEvent(
      event,
      bookingEventDate: showDate,
      liveTicketsOverride: tickets,
    );

    final invalid = config == null
        ? <int>[]
        : seatNumbersNotHeldByCustomer(
            config: config,
            tickets: tickets,
            holds: holdsSnapshot,
            customerId: customerId,
          );

    setState(() {
      _apiTickets = tickets;
      _ticketsLoaded = true;
      _ticketsLoading = false;
    });
    _syncLocalHoldsWithApi();
    _rebuildSeatConfig(notify: false);
    if (mounted) setState(() {});

    return invalid;
  }

  void _showSeatsUnavailableSnack(List<int> seatNumbers) {
    if (seatNumbers.isEmpty) {
      _showSnack('Ticket unavailable');
      return;
    }
    if (seatNumbers.length == 1) {
      _showSnack('Seat ${seatNumbers.first} is unavailable');
      return;
    }
    _showSnack('Seats ${seatNumbers.join(', ')} are unavailable');
  }

  Future<void> _onSeatTap(int row, int col) async {
    if (_isProcessingTap || _seatConfig == null) return;
    if (!_ticketsLoaded || _ticketsLoading) {
      _showSnack('Loading seat availability…');
      return;
    }

    final config = _seatConfig!;
    final key = config.keyFor(row, col);
    final event = ref.read(publicOrgEventsProvider).eventDetail;
    final customerId = _customerId;

    if (event == null || customerId == null) {
      _showSnack('Please sign in to select seats.');
      return;
    }

    final showDate = _selectedEventDate ?? defaultBookingEventDate(event);
    if (eventRequiresDateSelection(event) &&
        (showDate == null || showDate.trim().isEmpty)) {
      _showSnack('Select an event date first.');
      return;
    }

    if (_selectedKeys.contains(key)) {
      await _releaseSeat(key, event, customerId);
      return;
    }

    final seatTier = config.seatTierIndex(row, col);
    final lockedTier = _lockedTierIndex;

    if (lockedTier != null && seatTier != lockedTier) {
      final tierName =
          tierCategoryForIndex(event, lockedTier)?.categoryName ?? 'your tier';
      _showSnack('You can only add seats in $tierName (from your first pick).');
      return;
    }

    final tier = tierCategoryForIndex(event, seatTier);
    if (tier == null || isTierBlockedForBooking(tier)) {
      _showSnack('This tier is not available for booking.');
      return;
    }

    final window = tierBookingWindowStatus(tier);
    if (window == TierBookingWindowStatus.notYetOpen) {
      _showSnack('Booking not open yet for this tier.');
      return;
    }
    if (window == TierBookingWindowStatus.closed) {
      _showSnack('Booking closed for this tier.');
      return;
    }
    if (window == TierBookingWindowStatus.noSchedule) {
      _showSnack('Booking is not available for this tier.');
      return;
    }

    if (!_canAddSeatForTier(event, seatTier)) {
      final max = maxTicketsPerBookingForTier(tier);
      _showSnack(
        max != null
            ? 'Maximum limit reached!'
            : 'Seat limit reached for this tier.',
      );
      return;
    }

    if (_isSeatUnavailableOnGrid(row, col)) {
      _showSnack('Ticket unavailable');
      return;
    }

    final seatNumber = config.seatNumberFor(row, col) ?? 0;
    final meta = buildSeatTicketMeta(config, row, col, _apiTickets)
      ..eventId = event.id?.toString()
      ..eventDate = showDate
      ..seatNumber = seatNumber
      ..seatId = seatNumber.toString()
      ..ticketTierIndex = seatTier
      ..tierName = tierCategoryNameForIndex(event, seatTier);

    setState(() => _isProcessingTap = true);
    try {
      final existing = await TicketService.fetchSeatTicket(
        eventId: event.id,
        eventDate: showDate,
        seatNumber: seatNumber,
        row: row,
        col: col,
      );

      if (TicketService.isSeatUnavailableForCustomer(existing, customerId)) {
        _showSnack('Ticket unavailable');
        await _refreshTicketsFromApi();
        return;
      }

      final result = await TicketService.holdSeat(
        event: event,
        seatMeta: meta,
        customerId: customerId,
        eventDate: showDate,
      );

      if (!result.ok) {
        _showSnack('Ticket unavailable');
        await _refreshTicketsFromApi();
        return;
      }

      final ticketId = result.ticketId ?? existing?.id;
      meta
        ..id = ticketId
        ..status = TicketSeatStatus.blocked
        ..blockedBy = customerId
        ..customerId = customerId
        ..blockedTime = DateTime.now().toUtc().toIso8601String();

      _heldByKey[key] = _HeldSeat(
        seatKey: key,
        row: row,
        col: col,
        metadata: meta,
        ticketRecordId: ticketId,
      );
      _selectedKeys.add(key);
      config.blockedKeys.add(key);
      await _refreshTicketsFromApi();
    } catch (_) {
      _showSnack('Could not hold seat.');
    } finally {
      if (mounted) setState(() => _isProcessingTap = false);
    }
  }

  Future<void> _releaseSeat(
    String key,
    OrgEventModel event,
    int customerId,
  ) async {
    final held = _heldByKey[key];
    if (held == null) return;
    setState(() => _isProcessingTap = true);
    try {
      await _unblockSeat(held, customerId);
      _heldByKey.remove(key);
      _selectedKeys.remove(key);
      _seatConfig?.blockedKeys.remove(key);
      if (mounted) setState(() {});
    } finally {
      if (mounted) setState(() => _isProcessingTap = false);
    }
  }

  Future<void> _unblockSeat(
    _HeldSeat held,
    int customerId, {
    bool silent = false,
  }) async {
    final ticketId = held.ticketRecordId ?? held.metadata.id;
    if (ticketId == null) {
      if (!silent) {
        _showSnack('Could not release seat — ticket id missing.');
      }
      return;
    }

    final event = _cachedEvent ?? ref.read(publicOrgEventsProvider).eventDetail;
    if (event == null) return;

    final ok = await TicketService.releaseSeatHold(
      event: event,
      seatMeta: held.metadata,
      customerId: customerId,
      ticketId: ticketId,
      eventDate: held.metadata.eventDate,
    );

    if (!silent && !ok) {
      _showSnack('Could not release seat hold.');
    } else if (!silent) {
      await _refreshTicketsFromApi();
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    AppMessenger.showSnackBar(context, 
      SnackBar(
          content: Text(message),
          duration: Duration(seconds: 1),
          behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(publicOrgEventsProvider);
    final event = state.eventDetail;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isTablet = orgEventIsTablet(screenWidth);
    return PopScope(
      canPop: !_isProcessingTap && !_exitReleaseInProgress && !_isPaying,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) {
          await _releaseAllHeldSeatsOnExit();
          if (context.mounted) {
            Navigator.of(context).pop();
          }
        }
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leadingWidth: AppBarCircularBackLeading.leadingWidth(screenWidth),
          leading: AppBarCircularBackLeading(
            leftInset: isTablet ? 12 : 8,
            onTap: () async {
              await _releaseAllHeldSeatsOnExit();
              if (context.mounted) Navigator.pop(context);
            },
          ),
          title: const SizedBox.shrink(),
        ),
        body: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppColors.screenScaffoldGradient,
                ),
              ),
            ),
            SafeArea(
              child: OrgEventResponsiveBody(
                child: event == null && state.isLoading
                    ? Center(
                        child: Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: screenWidth / 4),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              minHeight: 8,
                              color: AppColors.notice,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.22),
                            ),
                          ),
                        ),
                      )
                    : event == null
                        ? Center(
                            child: Text(
                              state.error ?? 'Could not load event',
                              style: const TextStyle(color: Colors.white70),
                            ),
                          )
                        : _buildContent(context, event),
              ),
            ),
            if (_isProcessingTap || _isPaying)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0x44000000),
                  child: Center(
                    child: Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: screenWidth / 4),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          minHeight: 8,
                          color: AppColors.notice,
                          backgroundColor: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: event != null && orgEventUsesSeatMap(event)
            ? _selectedKeys.isEmpty
                ? null
                : _buildBottomBar(context, event)
            : null,
      ),
    );
  }

  Widget _buildContent(BuildContext context, OrgEventModel event) {
    final config = _seatConfig;
    final usesSeat = orgEventUsesSeatMap(event) && config != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(
            event.displayTitle,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            _bookingHintText(event),
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ),
        const SizedBox(height: 8),
        if (usesSeat) ...[
          if (eventRequiresDateSelection(event)) ...[
            EventShowDateSelector(
              dates: bookableEventDates(event),
              selectedDate: _selectedEventDate,
              onDateSelected: _onBookingDateSelected,
            ),
            const SizedBox(height: 8),
          ],
          _TierStatusBar(
            event: event,
            lockedTierIndex: _lockedTierIndex,
            heldCountForTier: _heldCountForTier,
            isTierDisabled: _isTierChipDisabled,
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _BookingLegend(
              selectedCount: _selectedKeys.length,
              lockedTierIndex: _lockedTierIndex,
              event: event,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Builder(
              builder: (context) {
                final windowStatus = _bookingWindowStatus(event);
                final showBookingWindowOverlay =
                    windowStatus != TierBookingWindowStatus.open;

                return Stack(
                  children: [
                    SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1A1A),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFF2E2E2E)),
                        ),
                        child: SeatGridEditor(
                          config: config,
                          readOnly: true,
                          readonlySeatsOnly: true,
                          showBookingStatus: _ticketsLoaded,
                          selectedSeatKeys: _selectedKeys,
                          onSeatTap:
                              showBookingWindowOverlay ? null : _onSeatTap,
                          isSeatUnavailable: _isSeatUnavailableOnGrid,
                          bookingActiveTierIndex: _lockedTierIndex,
                          bookingEvent: event,
                          tierColors: kOrgEventTicketTierColors,
                        ),
                      ),
                    ),
                    if (_ticketsLoading || !_ticketsLoaded)
                      const Positioned.fill(
                        child: ColoredBox(
                          color: Color(0x88000000),
                          child: Center(
                            child: GradientCircularProgressIndicator(),
                          ),
                        ),
                      ),
                    if (_ticketsLoaded && showBookingWindowOverlay)
                      Positioned.fill(
                        child: AbsorbPointer(
                          child: ColoredBox(
                            color: Colors.black.withValues(alpha: 0.72),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      windowStatus ==
                                              TierBookingWindowStatus.notYetOpen
                                          ? Icons.schedule_rounded
                                          : Icons.lock_clock_rounded,
                                      color: AppColors.notice,
                                      size: 40,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      tierBookingWindowOverlayMessage(
                                        windowStatus,
                                      ),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ] else
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Seat map is not available for this event.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context, OrgEventModel event) {
    final total = _bookingTotalAmount(event);
    final payLabel = total > 0 ? 'Pay ₹${formatInrAmount(total)}' : 'Pay';

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF141414),
        border: Border(top: BorderSide(color: Color(0xFF2E2E2E))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _bottomBarLabel(event),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          FilledButton(
            onPressed: _selectedKeys.isEmpty || _isPaying
                ? null
                : () => _onPayNow(context, event),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.notice,
              disabledBackgroundColor: const Color(0xFF3A3A3A),
            ),
            child: Text(
              payLabel,
              style: TextStyle(
                  color: _selectedKeys.isEmpty ? Colors.grey : Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  num _bookingTotalAmount(OrgEventModel event) {
    final tier = _lockedTierIndex == null
        ? null
        : tierCategoryForIndex(event, _lockedTierIndex!);
    return bookingLineTotal(_selectedKeys.length, tier);
  }

  Future<void> _onPayNow(BuildContext context, OrgEventModel event) async {
    final customerId = _customerId;
    if (customerId == null) {
      _showSnack('Please sign in to pay.');
      return;
    }
    if (_heldByKey.isEmpty) {
      _showSnack('Select at least one seat.');
      return;
    }

    final amount = _bookingTotalAmount(event).toDouble();
    if (amount <= 0) {
      _showSnack('Invalid payment amount.');
      return;
    }

    final email = HiveStorageService.getEmail() ?? '';
    final phone = HiveStorageService.getPhoneNumber() ?? '';
    final name = HiveStorageService.getName() ?? '';
    final businessType = HiveStorageService.getBusinessType() ?? '';

    setState(() => _isPaying = true);

    final navigator = Navigator.of(context);

    try {
      final invalidSeats =
          await _refreshAndValidateHoldsBeforePay(event, customerId);
      if (!mounted) return;
      if (invalidSeats.isNotEmpty) {
        _showSeatsUnavailableSnack(invalidSeats);
        return;
      }
      if (_heldByKey.isEmpty) {
        _showSnack('Select at least one seat.');
        return;
      }

      _skipExitRelease = true;
      _ticketPollTimer?.cancel();

      final seatRows = _heldByKey.values
          .map(
            (h) => <String, dynamic>{
              'ticket_id': h.ticketRecordId ?? h.metadata.id,
              'seat_number': h.metadata.seatNumber,
              'seat_id': h.metadata.seatId,
              'row': h.metadata.row,
              'col': h.metadata.col,
              'row_label': h.metadata.rowLabel,
              'col_label': h.metadata.colLabel,
              'ticket_tier_index': h.metadata.ticketTierIndex,
              'tier_name': _tierNameForSeat(event, h.metadata),
              'event_date': h.metadata.eventDate,
            },
          )
          .toList();

      final orderId = await EventBookingPaymentService.createPaymentOrder(
        EventBookingPaymentService.buildOrderPayload(
          customerId: customerId,
          customerName: name,
          email: email,
          phone: phone,
          businessType: businessType,
          amount: amount,
          eventDetails: EventBookingPaymentService.buildEventDetails(
            event: event,
            amount: amount,
            ticketCount: _selectedKeys.length,
            bookingEventDate: _selectedEventDate,
            lockedTierIndex: _lockedTierIndex,
            seats: seatRows,
          ),
        ),
      );

      if (!mounted) return;
      if (orderId == null) {
        _showSnack('Could not start payment. Please try again.');
        return;
      }
      final paymentData = EventBookingPaymentService.buildPaymentWebViewData(
        customerId: customerId,
        customerName: name,
        email: email,
        phone: phone,
        amount: amount,
        orderId: orderId,
      );

      final paymentResult = await navigator.push<String>(
        MaterialPageRoute(
          builder: (ctx) => PaymentWebView(
            paymentData: paymentData,
          ),
        ),
      );

      if (!mounted) return;

      if (paymentResult == 'success') {
        final holds = _heldByKey.values
            .map(
              (h) => (
                metadata: h.metadata,
                ticketRecordId: h.ticketRecordId,
                row: h.row,
                col: h.col,
              ),
            )
            .toList();

        final booked = await TicketService.confirmAllHeldSeatsAfterPayment(
          event: event,
          holds: holds,
          customerId: customerId,
        );

        if (!mounted) return;

        if (booked) {
          _bookingConfirmed = true;
          _heldByKey.clear();
          _selectedKeys.clear();
          _seatConfig?.blockedKeys.clear();
          _seatConfig?.bookedKeys.addAll(
            holds.map((h) => '${h.row},${h.col}'),
          );

          if (!context.mounted) return;
          await navigator.pushReplacement(
            MaterialPageRoute(
              builder: (ctx) => const PaymentResponseScreen(success: true),
            ),
          );
        } else {
          _showSnack(
            'Payment received but some seats could not be confirmed. Contact support.',
          );
        }
      } else if (paymentResult == 'failed') {
        if (!context.mounted) return;
        await navigator.push(
          MaterialPageRoute(
            builder: (ctx) => const PaymentResponseScreen(success: false),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        _showSnack('Payment failed. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPaying = false;
          if (!_bookingConfirmed) {
            _skipExitRelease = false;
            _startTicketPolling();
          }
        });
      } else if (!_bookingConfirmed) {
        _skipExitRelease = false;
      }
    }
  }

  String _bookingHintText(OrgEventModel event) {
    if (eventRequiresDateSelection(event) && _selectedEventDate == null) {
      return 'Pick a show date, then tap any available seat.';
    }
    if (_lockedTierIndex == null) {
      return 'Tap a select seats';
    }
    final name = tierCategoryForIndex(event, _lockedTierIndex!)?.categoryName;
    if (name != null && name.isNotEmpty) {
      return 'Booking $name — release all seats to pick a different tier.';
    }
    return 'Only seats in your selected tier can be added.';
  }

  String _bottomBarLabel(OrgEventModel event) {
    if (_selectedKeys.isEmpty) {
      if (eventRequiresDateSelection(event) && _selectedEventDate == null) {
        return 'Select a show date';
      }
      return '';
    }
    final tier = _lockedTierIndex == null
        ? null
        : tierCategoryForIndex(event, _lockedTierIndex!);
    final count = _selectedKeys.length;
    final line = bookingTotalLine(count: count, tier: tier);
    if (line.isNotEmpty) return line;
    return '';
  }
}

/// Shows tiers; highlights the tier from the user's first seat (not tappable).
class _TierStatusBar extends StatelessWidget {
  final OrgEventModel event;
  final int? lockedTierIndex;
  final int Function(int tierIndex) heldCountForTier;
  final bool Function(int tierIndex) isTierDisabled;

  const _TierStatusBar({
    required this.event,
    required this.lockedTierIndex,
    required this.heldCountForTier,
    required this.isTierDisabled,
  });

  @override
  Widget build(BuildContext context) {
    final tiers = event.ticketCategories ?? const <TicketCategory>[];
    if (tiers.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          'No ticket tiers configured.',
          style: TextStyle(color: Colors.white54, fontSize: 12),
        ),
      );
    }

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: tiers.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final tier = tiers[index];
          final tierIndex = resolveTicketTierIndex(tier, index);
          final isPublic = isTierPublicForBooking(tier);
          final isLocked = lockedTierIndex == tierIndex;
          final disabled = !isPublic || isTierDisabled(tierIndex);
          final color = kOrgEventTicketTierColors[
              tierIndex % kOrgEventTicketTierColors.length];

          return Opacity(
            opacity: disabled ? 0.38 : 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isLocked
                    ? color.withValues(alpha: 0.35)
                    : const Color(0xFF242424),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isLocked
                      ? color
                      : isPublic
                          ? const Color(0xFF3A3A3A)
                          : const Color(0xFF5A2A2A),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tier.categoryName ?? 'Tier ${index + 1}',
                    style: TextStyle(
                      color: disabled
                          ? Colors.white38
                          : isLocked
                              ? Colors.white
                              : Colors.white70,
                      fontWeight: isLocked ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '₹${tier.basePriceInr.toString()}',
                    style: TextStyle(
                      color: disabled
                          ? Colors.white38
                          : isLocked
                              ? Colors.white
                              : Colors.white70,
                      fontWeight: isLocked ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 12,
                    ),
                  ),
                  if (!isPublic) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.lock_outline,
                        size: 14, color: Colors.white38),
                  ],
                  // if (isLocked && held > 0) ...[
                  //   const SizedBox(width: 6),
                  //   Text(
                  //     bookingTotalLine(count: held, tier: tier),
                  //     style: const TextStyle(
                  //       color: AppColors.notice,
                  //       fontSize: 11,
                  //       fontWeight: FontWeight.w600,
                  //     ),
                  //   ),
                  // ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BookingLegend extends StatelessWidget {
  final int selectedCount;
  final int? lockedTierIndex;
  final OrgEventModel event;

  const _BookingLegend({
    required this.selectedCount,
    required this.lockedTierIndex,
    required this.event,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: const [
            _LegendDot(
              color: kOrgEventSelectedSeatFill,
              border: kOrgEventSelectedSeatBorder,
              label: 'Your selection',
            ),
            _LegendDot(
              color: kOrgEventUnavailableSeatFill,
              border: kOrgEventUnavailableSeatBorder,
              label: 'Unavailable',
            ),
          ],
        ),
        // if (selectedCount > 0 && lockedTierIndex != null)
        //   Padding(
        //     padding: const EdgeInsets.only(top: 6),
        //     child: Text(
        //       bookingTotalLine(
        //         count: selectedCount,
        //         tier: tierCategoryForIndex(event, lockedTierIndex!),
        //       ),
        //       style: const TextStyle(color: AppColors.notice, fontSize: 11),
        //     ),
        //   ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final Color? border;
  final String label;

  const _LegendDot({
    required this.color,
    required this.label,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: border ?? color, width: 1.5),
          ),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 11)),
      ],
    );
  }
}
