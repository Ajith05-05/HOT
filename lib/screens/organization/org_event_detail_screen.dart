import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/models/seat_structure_config.dart';
import 'package:house_of_talent/providers/org_event_provider.dart';
import 'package:house_of_talent/providers/public_org_events_provider.dart';
import 'package:house_of_talent/screens/organization/widgets/seat_structure_editor.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/services/ticket_service.dart';
import 'package:house_of_talent/utils/org_event_responsive.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';
import 'package:house_of_talent/utils/user_org_event_display.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/event_show_date_selector.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

const _surface = Color(0xFF141414);
const _surfaceElevated = Color(0xFF1E1E1E);
const _border = Color(0xFF2E2E2E);
const _muted = Color(0xFF8A8A8A);

class OrgEventDetailScreen extends ConsumerStatefulWidget {
  final dynamic eventId;

  /// User browse flow: `getall` with `is_event` only (no creator_id in find).
  final bool isPublicBrowse;

  const OrgEventDetailScreen({
    super.key,
    required this.eventId,
    this.isPublicBrowse = false,
  });

  @override
  ConsumerState<OrgEventDetailScreen> createState() =>
      _OrgEventDetailScreenState();
}

class _OrgEventDetailScreenState extends ConsumerState<OrgEventDetailScreen> {
  List<Ticket> _apiTickets = const <Ticket>[];
  bool _ticketsLoaded = false;
  bool _ticketsLoading = false;
  String? _selectedEventDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadEvent());
  }

  OrgEventModel? _currentEvent() {
    if (widget.isPublicBrowse) {
      return ref.read(publicOrgEventsProvider).eventDetail;
    }
    return ref.read(orgEventProvider).eventDetail;
  }

  Future<void> _loadEvent() async {
    HttpLogger.logEvent(
      'OrgEventDetailScreen._loadEvent',
      'Loading event analysis and details',
      {
        'eventId': widget.eventId,
        'isPublicBrowse': widget.isPublicBrowse,
      },
    );
    if (widget.isPublicBrowse) {
      await ref
          .read(publicOrgEventsProvider.notifier)
          .fetchEventById(widget.eventId);
    } else {
      await ref.read(orgEventProvider.notifier).getEventById(widget.eventId);
    }
    if (!mounted) return;
    final event = _currentEvent();
    if (event != null) {
      HttpLogger.logEvent(
        'OrgEventDetailScreen._loadEvent',
        'Event analysis loaded',
        {
          'eventId': event.id,
          'title': event.displayTitle,
          'eventType': event.eventBasics?.eventType,
          'usesSeatMap': orgEventUsesSeatMap(event),
          'isMultiDay': event.isMultiDayEvent,
          'dates': event.venueDetails?.eventDates,
          'talentsCount': event.talentDetails?.length ?? 0,
          'ticketTiersCount': event.ticketCategories?.length ?? 0,
        },
      );
      if (orgEventUsesSeatMap(event)) {
        _selectedEventDate ??= defaultBookingEventDate(event);
        await _refreshTicketsFromApi(event);
      }
    } else if (mounted) {
      HttpLogger.logEvent(
        'OrgEventDetailScreen._loadEvent',
        'Event analysis load returned null (not found or error)',
        {'eventId': widget.eventId},
      );
      setState(() {
        _apiTickets = const <Ticket>[];
        _ticketsLoaded = false;
        _ticketsLoading = false;
      });
    }
  }

  Future<void> _refreshTicketsFromApi(OrgEventModel event) async {
    if (!mounted) return;
    setState(() => _ticketsLoading = true);
    HttpLogger.logEvent(
      'OrgEventDetailScreen._refreshTicketsFromApi',
      'Fetching tickets and seat analytics for event',
      {
        'eventId': event.id,
        'eventDate': _selectedEventDate,
      },
    );
    final tickets = await TicketService.fetchTickets(
      find: TicketService.buildEventTicketsFind(
        eventId: event.id,
        eventDate: _selectedEventDate,
      ),
    );
    if (!mounted) return;

    final seatConfig = orgEventUsesSeatMap(event)
        ? seatConfigFromOrgEvent(
            event,
            bookingEventDate: _selectedEventDate,
            liveTicketsOverride: tickets,
          )
        : null;
    final booked = seatConfig != null ? bookedSeatsOnConfig(seatConfig) : bookedSeatCount(event);
    final held = seatConfig != null ? heldSeatsOnConfig(seatConfig) : 0;
    final available = seatConfig != null ? availableSeatsOnConfig(seatConfig) : availableSeatCount(event);

    HttpLogger.logEvent(
      'OrgEventDetailScreen._refreshTicketsFromApi',
      'Event seat and ticket analysis computed',
      {
        'eventId': event.id,
        'eventDate': _selectedEventDate,
        'ticketsFetched': tickets.length,
        'bookedSeats': booked,
        'heldSeats': held,
        'availableSeats': available,
        'totalCapacity': (booked + held + available),
      },
    );

    setState(() {
      _apiTickets = tickets;
      _ticketsLoaded = true;
      _ticketsLoading = false;
    });
  }

  Future<void> _onShowDateSelected(OrgEventModel event, String date) async {
    if (_selectedEventDate == date) return;
    HttpLogger.logEvent(
      'OrgEventDetailScreen._onShowDateSelected',
      'Switching analysis show date',
      {
        'eventId': event.id,
        'previousDate': _selectedEventDate,
        'selectedDate': date,
      },
    );
    setState(() {
      _selectedEventDate = date;
      _ticketsLoaded = false;
    });
    await _refreshTicketsFromApi(event);
  }

  @override
  Widget build(BuildContext context) {
    final OrgEventModel? event;
    final bool isLoading;
    final String? loadError;

    if (widget.isPublicBrowse) {
      final state = ref.watch(publicOrgEventsProvider);
      event = state.eventDetail;
      isLoading = state.isLoading;
      loadError = state.error;
    } else {
      final state = ref.watch(orgEventProvider);
      event = state.eventDetail;
      isLoading = state.isLoading;
      loadError = state.error;
    }

    if (event == null && isLoading) {
      return Scaffold(
        body: Container(
          decoration:
              const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
          child: SafeArea(
            child: OrgEventResponsiveBody(
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _backButton(context),
                  ),
                  const Expanded(
                    child: Center(
                      child: GradientCircularProgressIndicator(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (event == null) {
      return Scaffold(
        body: Container(
          decoration:
              const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
          child: SafeArea(
            child: OrgEventResponsiveBody(
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _backButton(context),
                  ),
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              loadError ?? 'Could not load event',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70),
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _loadEvent,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.notice,
                              ),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final OrgEventModel ev = event;
    final basics = ev.eventBasics;
    final venue = ev.venueDetails;
    final isSeatMap = orgEventUsesSeatMap(ev);
    final seatConfig = isSeatMap
        ? seatConfigFromOrgEvent(
            ev,
            bookingEventDate: _selectedEventDate,
            liveTicketsOverride: _ticketsLoaded ? _apiTickets : null,
          )
        : null;
    final bookedCount = seatConfig != null && _ticketsLoaded
        ? bookedSeatsOnConfig(seatConfig)
        : (isSeatMap ? bookedSeatCount(ev) : 0);
    final heldCount = seatConfig != null && _ticketsLoaded
        ? heldSeatsOnConfig(seatConfig)
        : 0;
    final availableCount = seatConfig != null && _ticketsLoaded
        ? availableSeatsOnConfig(seatConfig)
        : (isSeatMap ? availableSeatCount(ev) : 0);
    final tiers = ev.ticketCategories ?? const <TicketCategory>[];
    final layoutUrl = ev.ticketSelection?.layoutImage ?? '';
    final bannerUrls = basics?.resolvedBannerImages ?? const <String>[];
    final hasBanner = bannerUrls.isNotEmpty;
    final appBarHeight = orgEventDetailBannerHeight(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: AppColors.screenScaffoldGradient,
              ),
            ),
          ),
          OrgEventResponsiveBody(
            child: RefreshIndicator(
              color: Colors.white,
              onRefresh: _loadEvent,
              child: CustomScrollView(
                slivers: [
                  if (hasBanner)
                    SliverAppBar(
                      expandedHeight: appBarHeight,
                      pinned: true,
                      stretch: true,
                      backgroundColor: AppColors.brandBlue,
                      leadingWidth: 80,
                      leading: _backButton(context),
                      flexibleSpace: FlexibleSpaceBar(
                        stretchModes: const [
                          StretchMode.zoomBackground,
                          StretchMode.blurBackground,
                        ],
                        centerTitle: false,
                        title: Text(
                          ev.displayTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        background: _EventBannerCarousel(
                          imageUrls: bannerUrls,
                          onOpenGallery: (index) => _openBannerGallery(
                            context,
                            bannerUrls,
                            index,
                          ),
                        ),
                      ),
                    )
                  else
                    SliverAppBar(
                      pinned: true,
                      backgroundColor: const Color(0xFF1A1A1A),
                      leading: _backButton(context),
                      title: Text(
                        ev.displayTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  SliverList(
                    delegate: SliverChildListDelegate([
                      if (hasBanner)
                        Transform.translate(
                          offset: const Offset(0, -18),
                          child: _HeroSummaryCard(
                            event: ev,
                            basics: basics,
                            venue: venue,
                            showTitle: false,
                          ),
                        )
                      else ...[
                        const SizedBox(height: 8),
                        _HeroSummaryCard(
                          event: ev,
                          basics: basics,
                          venue: venue,
                          showTitle: true,
                        ),
                      ],
                      if (!hasBanner) const SizedBox(height: 12),
                      _QuickStatsRow(event: ev, venue: venue),
                      const SizedBox(height: 12),
                      _GlassSection(
                        title: 'Schedule',
                        icon: Icons.schedule_rounded,
                        child: _ScheduleContent(
                          venue: venue,
                          isMultiDayEvent: ev.isMultiDayEvent,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _GlassSection(
                        title: 'Venue',
                        icon: Icons.location_on_rounded,
                        child: _VenueContent(
                          context: context,
                          venue: venue,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _GlassSection(
                        title: 'Line-up',
                        icon: Icons.mic_external_on_rounded,
                        trailing: _countBadge(
                          ev.talentDetails?.length ?? 0,
                          'talents',
                        ),
                        child: _LineupContent(talents: ev.talentDetails),
                      ),
                      if (isSeatMap && eventRequiresDateSelection(ev)) ...[
                        const SizedBox(height: 14),
                        EventShowDateSelector(
                          dates: bookableEventDates(ev),
                          selectedDate: _selectedEventDate,
                          onDateSelected: (date) =>
                              _onShowDateSelected(ev, date),
                          padding: EdgeInsets.symmetric(horizontal: 16),
                        ),
                      ],
                      const SizedBox(height: 14),
                      _GlassSection(
                        title: 'Tickets',
                        icon: Icons.confirmation_number_rounded,
                        trailing: _countBadge(tiers.length, 'tiers'),
                        child: _TicketsContent(
                          tiers: tiers,
                          event: ev,
                          isSeatMap: isSeatMap,
                          bookedCount: bookedCount,
                          availableCount: availableCount,
                          heldCount: heldCount,
                          ticketsLive: _ticketsLoaded,
                          selectedShowDate: _selectedEventDate,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _GlassSection(
                        title: isSeatMap ? 'Seat map' : 'Venue layout',
                        icon: Icons.event_seat_rounded,
                        child: _LayoutContent(
                          isSeatMap: isSeatMap,
                          seatConfig: seatConfig,
                          layoutUrl: layoutUrl,
                          showBookingStatus: _ticketsLoaded,
                          ticketsLoading: _ticketsLoading,
                          selectedShowDate: _selectedEventDate,
                          bookedCount: bookedCount,
                          heldCount: heldCount,
                        ),
                      ),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _backButton(BuildContext context) {
    return AppBarCircularBackLeading(
      onTap: () => Navigator.pop(context),
      leftInset: 8,
    );
  }

  static Widget _countBadge(int count, String noun) {
    if (count == 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F28),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFFE931E).withValues(alpha: 0.45),
          width: 1,
        ),
      ),
      child: GradientColorize(
        child: Text(
          '$count $noun',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Overlapping hero card (pulls up over banner when present).
class _HeroSummaryCard extends StatelessWidget {
  final OrgEventModel event;
  final EventBasics? basics;
  final VenueDetails? venue;
  final bool showTitle;

  const _HeroSummaryCard({
    required this.event,
    required this.basics,
    required this.venue,
    required this.showTitle,
  });

  @override
  Widget build(BuildContext context) {
    final orgName = event.organisation?.organisationName?.trim() ?? '';
    final eventType = (basics?.eventType ?? '').trim();
    final description = (basics?.description ?? '').trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: AppColors.rainbowGradient.colors
              .map((c) => c.withValues(alpha: 0.55))
              .toList(),
          stops: AppColors.rainbowGradient.stops,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF17171E),
          borderRadius: BorderRadius.circular(18.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (eventType.isNotEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: AppColors.rainbowGradient.colors
                        .map((c) => c.withValues(alpha: 0.2))
                        .toList(),
                    stops: AppColors.rainbowGradient.stops,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFFFE931E).withValues(alpha: 0.5),
                  ),
                ),
                child: GradientColorize(
                  child: Text(
                    eventType.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
            if (showTitle) ...[
              if (eventType.isNotEmpty) const SizedBox(height: 12),
              Text(
                event.displayTitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                  height: 1.2,
                ),
              ),
            ],
            if (orgName.isNotEmpty) ...[
              SizedBox(height: showTitle ? 8 : 10),
              Row(
                children: [
                  Icon(
                    Icons.business_outlined,
                    size: 14,
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      orgName,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                description,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _muted,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QuickStatsRow extends StatelessWidget {
  final OrgEventModel event;
  final VenueDetails? venue;

  const _QuickStatsRow({required this.event, required this.venue});

  @override
  Widget build(BuildContext context) {
    final dateCount = venue?.eventDates?.length ?? 0;
    final talentCount = event.talentDetails?.length ?? 0;
    final capacity = venue?.totalVenueCapacity;
    final scheduleLabel = event.isMultiDayEvent
        ? (dateCount > 1 ? '$dateCount days' : 'Multi-day')
        : 'Single day';

    String datesValue = '—';
    if (dateCount == 1) {
      datesValue = _formatEventDateString(venue!.eventDates!.first);
    } else if (dateCount > 1) {
      datesValue = '$dateCount dates';
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          const SizedBox(width: 16),
          _StatPill(
            icon: Icons.calendar_month_rounded,
            label: 'Dates',
            value: datesValue,
          ),
          const SizedBox(width: 10),
          _StatPill(
            icon: Icons.timelapse_rounded,
            label: 'Format',
            value: scheduleLabel,
          ),
          const SizedBox(width: 10),
          _StatPill(
            icon: Icons.people_alt_rounded,
            label: 'Talents',
            value: talentCount > 0 ? '$talentCount' : '—',
          ),
          const SizedBox(width: 10),
          _StatPill(
            icon: Icons.chair_alt_rounded,
            label: 'Capacity',
            value: (capacity ?? 0) > 0 ? '$capacity' : '—',
          ),
          const SizedBox(width: 16),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatPill({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 112,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF22222B),
            Color(0xFF17171D),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF2E2E3C),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF282834),
              borderRadius: BorderRadius.circular(8),
            ),
            child: GradientColorize(
              child: Icon(icon, color: Colors.white, size: 18),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: const TextStyle(
              color: _muted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  const _GlassSection({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF1E1E26),
              Color(0xFF141418),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFF2C2C38),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: Color(0xFF2A2A36),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    padding: const EdgeInsets.all(1.5),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: AppColors.rainbowGradient.colors
                            .map((c) => c.withValues(alpha: 0.8))
                            .toList(),
                        stops: AppColors.rainbowGradient.stops,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF17171D),
                        borderRadius: BorderRadius.circular(9.5),
                      ),
                      child: Center(
                        child: GradientColorize(
                          child: Icon(icon, color: Colors.white, size: 19),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleContent extends StatelessWidget {
  final VenueDetails? venue;
  final bool isMultiDayEvent;

  const _ScheduleContent({
    required this.venue,
    required this.isMultiDayEvent,
  });

  @override
  Widget build(BuildContext context) {
    if (venue == null) {
      return const _EmptyHint('No schedule saved for this event.');
    }

    if (isMultiDayEvent) {
      return _MultiDaySchedule(venue: venue!);
    }
    return _SingleDaySchedule(venue: venue!);
  }
}

class _SingleDaySchedule extends StatelessWidget {
  final VenueDetails venue;

  const _SingleDaySchedule({required this.venue});

  @override
  Widget build(BuildContext context) {
    final dates = venue.eventDates ?? const <String>[];
    final dateLabel =
        dates.isNotEmpty ? _formatEventDateString(dates.first) : 'Date not set';
    final gates = _displayTime(
      venue.gatesOpenTimeDisplay,
      venue.gatesOpenTime,
    );
    final showStart = _displayTime(
      venue.showStartTimeDisplay,
      venue.showStartTime,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.event, color: _muted, size: 16),
            const SizedBox(width: 8),
            Text(
              dateLabel,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _TimeBlock(
                label: 'Gates open',
                time: gates.isEmpty ? '—' : gates,
                icon: Icons.door_front_door_outlined,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: GradientColorize(
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
            Expanded(
              child: _TimeBlock(
                label: 'Show starts',
                time: showStart.isEmpty ? '—' : showStart,
                icon: Icons.theaters_outlined,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MultiDaySchedule extends StatelessWidget {
  final VenueDetails venue;

  const _MultiDaySchedule({required this.venue});

  @override
  Widget build(BuildContext context) {
    final sameForAll = venue.usesSameTimesForAllDays;
    final templateStart = _displayTime(
      venue.templateStartTimeDisplay,
      venue.templateStartTime,
    );
    final templateEnd = _displayTime(
      venue.templateEndTimeDisplay,
      venue.templateEndTime,
    );

    if (sameForAll && (templateStart.isNotEmpty || templateEnd.isNotEmpty)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Row(
              children: [
                GradientColorize(
                  child: const Icon(
                    Icons.repeat_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Same times every day · $templateStart – $templateEnd',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ..._buildTimelineEntries(venue),
        ],
      );
    }

    final entries = _timelineFromDays(venue);
    if (entries.isEmpty) {
      return Column(children: _buildTimelineEntries(venue));
    }
    return Column(children: entries);
  }

  List<Widget> _buildTimelineEntries(VenueDetails venue) {
    final dates = venue.eventDates ?? const <String>[];
    if (dates.isEmpty) {
      return [const _EmptyHint('No event dates listed.')];
    }
    final days = venue.days ?? const <EventDay>[];
    final dayByDate = {
      for (final d in days)
        if ((d.date ?? '').isNotEmpty) d.date!: d,
    };

    return List.generate(dates.length, (index) {
      final raw = dates[index];
      final day = dayByDate[raw];
      final start =
          day != null ? _displayTime(day.startTimeDisplay, day.startTime) : '';
      final end =
          day != null ? _displayTime(day.endTimeDisplay, day.endTime) : '';
      final timeLine = [
        if (start.isNotEmpty) start,
        if (end.isNotEmpty) end,
      ].join(' – ');

      return _TimelineRow(
        isLast: index == dates.length - 1,
        date: _formatEventDateString(raw),
        subtitle: timeLine.isEmpty ? 'Times not set' : timeLine,
      );
    });
  }

  List<Widget> _timelineFromDays(VenueDetails venue) {
    final days = venue.days ?? const <EventDay>[];
    if (days.isEmpty) return const [];
    return List.generate(days.length, (index) {
      final day = days[index];
      final start = _displayTime(day.startTimeDisplay, day.startTime);
      final end = _displayTime(day.endTimeDisplay, day.endTime);
      return _TimelineRow(
        isLast: index == days.length - 1,
        date: _formatEventDateString(day.date ?? ''),
        subtitle: [
          if (start.isNotEmpty) start,
          if (end.isNotEmpty) end,
        ].join(' – '),
      );
    });
  }
}

class _TimelineRow extends StatelessWidget {
  final bool isLast;
  final String date;
  final String subtitle;

  const _TimelineRow({
    required this.isLast,
    required this.date,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: AppColors.notice,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white24, width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: _border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      date.isEmpty ? 'Day' : date,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle.isEmpty ? '—' : subtitle,
                      style: const TextStyle(color: _muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeBlock extends StatelessWidget {
  final String label;
  final String time;
  final IconData icon;

  const _TimeBlock({
    required this.label,
    required this.time,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.notice, size: 18),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              color: _muted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            time,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _VenueContent extends StatelessWidget {
  final BuildContext context;
  final VenueDetails? venue;

  const _VenueContent({
    required this.context,
    required this.venue,
  });

  @override
  Widget build(BuildContext context) {
    final venueName = (venue?.venueName ?? '').trim();
    final address = (venue?.venueAddress ?? '').trim();
    final city = (venue?.city ?? '').trim();
    final canOpenMap = address.isNotEmpty;

    if (venueName.isEmpty && address.isEmpty && city.isEmpty) {
      return const _EmptyHint('Venue details not added.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (venueName.isNotEmpty)
          Text(
            venueName,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        if (address.isNotEmpty || city.isNotEmpty) ...[
          if (venueName.isNotEmpty) const SizedBox(height: 8),
          Text(
            [address, city].where((s) => s.isNotEmpty).join('\n'),
            style: const TextStyle(
              color: _muted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
        if (canOpenMap) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _openVenueOnMap(this.context, venue),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.notice,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.map_outlined, size: 20),
              label: const Text(
                'Open in Google Maps',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _LineupContent extends StatelessWidget {
  final List<TalentDetails>? talents;

  const _LineupContent({required this.talents});

  @override
  Widget build(BuildContext context) {
    final list = talents ?? const <TalentDetails>[];
    if (list.isEmpty) {
      return const _EmptyHint('No performing talents assigned yet.');
    }

    return SizedBox(
      height: 200,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          return _TalentShowcaseCard(talent: list[index]);
        },
      ),
    );
  }
}

class _TalentShowcaseCard extends StatelessWidget {
  final TalentDetails talent;

  const _TalentShowcaseCard({required this.talent});

  @override
  Widget build(BuildContext context) {
    final name =
        (talent.name ?? '').trim().isNotEmpty ? talent.name!.trim() : 'Talent';
    final activity = (talent.activityDescription ?? '').trim();
    final imageUrl = _talentImageUrl(talent);
    final talentId = talent.id ?? talent.customerId;
    final hasStatus = talent.hasAccepted || talent.hasDeclined;
    final statusColor = talent.hasAccepted ? Colors.green : Colors.redAccent;

    return GestureDetector(
      onTap: talentId != null
          ? () {
              HttpLogger.logEvent(
                'OrgEventDetailScreen.talentLineup',
                'Tapped lineup talent to view profile',
                {
                  'talentId': talentId,
                  'name': name,
                  'hasAccepted': talent.hasAccepted,
                },
              );
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TalentDetailScreen(talentId: talentId),
                ),
              );
            }
          : null,
      child: Container(
        width: 156,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF22222B),
              Color(0xFF17171D),
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2E2E3A)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.rainbowGradient,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFE931E).withValues(alpha: 0.25),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: CircleAvatar(
                radius: 34,
                backgroundColor: const Color(0xFF1E1E24),
                backgroundImage:
                    imageUrl.isNotEmpty ? NetworkImage(imageUrl) : null,
                child: imageUrl.isEmpty
                    ? const Icon(Icons.person, color: Colors.white38, size: 30)
                    : null,
              ),
            ),
            const SizedBox(height: 10),
            GradientColorize(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
            if (hasStatus) ...[
              const SizedBox(height: 4),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  talent.hasAccepted ? 'ACCEPTED' : 'DECLINED',
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Expanded(
              child: Text(
                activity.isNotEmpty ? activity : 'No activity set',
                maxLines: hasStatus ? 2 : 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: activity.isNotEmpty ? _muted : Colors.white30,
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketsContent extends StatelessWidget {
  final List<TicketCategory> tiers;
  final OrgEventModel event;
  final bool isSeatMap;
  final int bookedCount;
  final int availableCount;
  final int heldCount;
  final bool ticketsLive;
  final String? selectedShowDate;

  const _TicketsContent({
    required this.tiers,
    required this.event,
    required this.isSeatMap,
    required this.bookedCount,
    required this.availableCount,
    required this.heldCount,
    required this.ticketsLive,
    this.selectedShowDate,
  });

  @override
  Widget build(BuildContext context) {
    if (tiers.isEmpty) {
      return const _EmptyHint('No ticket tiers configured.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isSeatMap) ...[
          if (!ticketsLive)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Loading seat status…',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ),
        ],
        ...List.generate(tiers.length, (index) {
          final tier = tiers[index];
          final color = tierColorForIndex(index);
          final seatCount = isSeatMap
              ? seatCountForTier(event, index)
              : (tier.totalTickets ?? 0);
          final label = tier.categoryName?.trim().isNotEmpty == true
              ? tier.categoryName!.trim()
              : 'Tier ${index + 1}';
          final qtyLabel =
              isSeatMap ? '$seatCount seats' : '$seatCount tickets';

          return Padding(
            padding: EdgeInsets.only(bottom: index < tiers.length - 1 ? 10 : 0),
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF22222B),
                    Color(0xFF17171D),
                  ],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 5,
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [color, color.withValues(alpha: 0.5)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(14),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  label,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  qtyLabel,
                                  style: const TextStyle(
                                    color: _muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '₹${tier.basePriceInr ?? 0}',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _SeatStatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool filled;

  const _SeatStatusChip({
    required this.label,
    required this.color,
    required this.filled,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: filled ? color : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: filled ? Colors.white : color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _LayoutContent extends StatelessWidget {
  final bool isSeatMap;
  final SeatStructureConfig? seatConfig;
  final String layoutUrl;
  final bool showBookingStatus;
  final bool ticketsLoading;
  final String? selectedShowDate;
  final int bookedCount;
  final int heldCount;

  const _LayoutContent({
    required this.isSeatMap,
    required this.seatConfig,
    required this.layoutUrl,
    required this.showBookingStatus,
    required this.ticketsLoading,
    this.selectedShowDate,
    this.bookedCount = 0,
    this.heldCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final config = seatConfig;
    if (isSeatMap && config != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showBookingStatus) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _SeatStatusChip(
                  label: 'Available',
                  color: AppColors.notice,
                  filled: false,
                ),
                _SeatStatusChip(
                  label: 'Booked ($bookedCount)',
                  color: kOrgEventBookedSeatFill,
                  filled: true,
                ),
                if (heldCount > 0)
                  _SeatStatusChip(
                    label: 'In-Progress ($heldCount)',
                    color: kOrgEventBlockedSeatFill,
                    filled: true,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                Container(
                  color: _surfaceElevated,
                  padding: const EdgeInsets.all(12),
                  child: SeatGridEditor(
                    config: config,
                    readOnly: true,
                    readonlySeatsOnly: true,
                    showBookingStatus: showBookingStatus,
                    showBookedHeldBreakdown: showBookingStatus,
                    tierColors: kOrgEventTicketTierColors,
                  ),
                ),
                if (ticketsLoading)
                  const Positioned.fill(
                    child: ColoredBox(
                      color: Color(0x88000000),
                      child: Center(
                        child: GradientCircularProgressIndicator(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }
    if (layoutUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          layoutUrl,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _layoutPlaceholder(),
        ),
      );
    }
    return const _EmptyHint('No layout image for this event.');
  }

  Widget _layoutPlaceholder() {
    return Container(
      height: 160,
      alignment: Alignment.center,
      color: _surfaceElevated,
      child: const Icon(Icons.map_outlined, color: Colors.white24, size: 48),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  final String message;

  const _EmptyHint(this.message);

  @override
  Widget build(BuildContext context) {
    return Text(
      message,
      style: const TextStyle(color: _muted, fontSize: 13),
    );
  }
}

String _displayTime(String? display, String? fallback24) {
  final d = (display ?? '').trim();
  if (d.isNotEmpty) return d;
  return (fallback24 ?? '').trim();
}

String _formatEventDateString(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final parsed = DateTime.tryParse(trimmed);
  if (parsed == null) return trimmed;
  final d = parsed.day.toString().padLeft(2, '0');
  final m = parsed.month.toString().padLeft(2, '0');
  return '$d/$m/${parsed.year}';
}

String _talentImageUrl(TalentDetails talent) {
  final profile = (talent.profileImage ?? '').trim();
  if (profile.isNotEmpty) return profile;
  for (final asset in talent.assets ?? const <AssetModel>[]) {
    final src = (asset.imageSource ?? '').trim();
    if (src.isNotEmpty) return src;
  }
  return '';
}

void _openBannerGallery(
  BuildContext context,
  List<String> urls,
  int initialIndex,
) {
  if (urls.isEmpty) return;
  HttpLogger.logEvent(
    'OrgEventDetailScreen.bannerGallery',
    'Opening event banner gallery',
    {
      'initialIndex': initialIndex,
      'totalBanners': urls.length,
    },
  );
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.92),
    builder: (dialogContext) => BannerGalleryDialog(
      imageUrls: urls,
      initialIndex: initialIndex.clamp(0, urls.length - 1),
    ),
  );
}

class _EventBannerCarousel extends StatefulWidget {
  final List<String> imageUrls;
  final void Function(int index) onOpenGallery;

  const _EventBannerCarousel({
    required this.imageUrls,
    required this.onOpenGallery,
  });

  @override
  State<_EventBannerCarousel> createState() => _EventBannerCarouselState();
}

class _EventBannerCarouselState extends State<_EventBannerCarousel> {
  late final PageController _pageController;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.imageUrls;
    if (urls.isEmpty) {
      return Container(
        color: const Color(0xFF2A2A2A),
        child: const Center(
          child: Icon(Icons.image_outlined, color: Colors.white24, size: 40),
        ),
      );
    }

    return GestureDetector(
      onTap: () => widget.onOpenGallery(_page),
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: urls.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, index) {
              return Image.network(
                urls[index],
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xFF2A2A2A),
                  child: const Center(
                    child: Icon(Icons.broken_image_outlined,
                        color: Colors.white24, size: 40),
                  ),
                ),
              );
            },
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.15),
                  Colors.black.withValues(alpha: 0.65),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.zoom_out_map, color: Colors.white, size: 16),
                  SizedBox(width: 4),
                  Text(
                    'View',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BannerGalleryDialog extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;

  const BannerGalleryDialog({
    required this.imageUrls,
    required this.initialIndex,
  });

  @override
  State<BannerGalleryDialog> createState() => BannerGalleryDialogState();
}

class BannerGalleryDialogState extends State<BannerGalleryDialog> {
  late final PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _controller = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.imageUrls;
    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _controller,
              itemCount: urls.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) {
                return InteractiveViewer(
                  minScale: 0.85,
                  maxScale: 3,
                  child: Center(
                    child: Image.network(
                      urls[i],
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white38,
                        size: 64,
                      ),
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 8,
              left: 8,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
              ),
            ),
            if (urls.length > 1)
              Positioned(
                top: 16,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_index + 1} / ${urls.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> _openVenueOnMap(BuildContext context, VenueDetails? venue) async {
  final address = (venue?.venueAddress ?? '').trim();
  HttpLogger.logEvent(
    'OrgEventDetailScreen.venueMap',
    'Opening venue location in maps',
    {
      'venueName': venue?.venueName,
      'address': address,
      'city': venue?.city,
    },
  );
  if (address.isEmpty) {
    AppMessenger.showSnackBar(context, 
      const SnackBar(
        content: Text('No venue address available'),
        backgroundColor: Colors.red,
      ),
    );
    return;
  }
  final city = (venue?.city ?? '').trim();
  final query = Uri.encodeComponent(
    '$address${city.isEmpty ? '' : ', $city'}',
  );
  final uri =
      Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    if (!context.mounted) return;
    AppMessenger.showSnackBar(context, 
      const SnackBar(
        content: Text('Could not open maps'),
        backgroundColor: Colors.red,
      ),
    );
  }
}
