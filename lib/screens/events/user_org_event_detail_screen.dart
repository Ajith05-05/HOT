import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/providers/public_org_events_provider.dart';
import 'package:house_of_talent/screens/events/user_event_booking_screen.dart';
import 'package:house_of_talent/screens/organization/org_event_detail_screen.dart';
import 'package:house_of_talent/screens/organization/widgets/concert_event_form_widgets.dart';
import 'package:house_of_talent/utils/org_event_responsive.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';
import 'package:house_of_talent/utils/user_org_event_display.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/event_show_date_selector.dart';
import 'package:house_of_talent/widgets/user_event_banner_carousel.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

const _surface = Color(0xFF141414);
const _border = Color(0xFF2E2E2E);
const _muted = Color(0xFF8A8A8A);

/// Customer-facing event detail — banner carousel first, title below, no app bar title.
class UserOrgEventDetailScreen extends ConsumerStatefulWidget {
  final dynamic eventId;

  const UserOrgEventDetailScreen({
    super.key,
    required this.eventId,
  });

  @override
  ConsumerState<UserOrgEventDetailScreen> createState() =>
      _UserOrgEventDetailScreenState();
}

class _UserOrgEventDetailScreenState
    extends ConsumerState<UserOrgEventDetailScreen> {
  String? _selectedEventDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadEvent());
  }

  Future<void> _loadEvent() async {
    await ref
        .read(publicOrgEventsProvider.notifier)
        .fetchEventById(widget.eventId);
    if (!mounted) return;
    final event = ref.read(publicOrgEventsProvider).eventDetail;
    if (event != null) {
      setState(() {
        _selectedEventDate ??= defaultBookingEventDate(event);
      });
    }
  }

  void _onShowDateSelected(OrgEventModel event, String date) {
    if (_selectedEventDate == date) return;
    setState(() => _selectedEventDate = date);
  }

  void _openBooking(OrgEventModel event) {
    if (eventRequiresDateSelection(event) &&
        (_selectedEventDate == null || _selectedEventDate!.trim().isEmpty)) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(content: Text('Select a show date first.')),
      );
      return;
    }
    final eventId = parseOrgEventId(event.id);
    if (eventId == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UserEventBookingScreen(
          eventId: eventId,
          initialBookingEventDate: _selectedEventDate,
        ),
      ),
    );
  }

  AppBar _detailAppBar(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return AppBar(
      toolbarHeight: kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
      backgroundColor: Colors.transparent,
      elevation: 0,
      leadingWidth: AppBarCircularBackLeading.leadingWidth(screenWidth),
      leading: AppBarCircularBackLeading(
        leftInset: orgEventIsTablet(screenWidth) ? 12 : 8,
        onTap: () => Navigator.pop(context),
      ),
      title: SizedBox.shrink(),
    );
  }

  void _openBannerGallery(
    BuildContext context,
    List<String> urls,
    int initialIndex,
  ) {
    if (urls.isEmpty) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (dialogContext) => BannerGalleryDialog(
        imageUrls: urls,
        initialIndex: initialIndex.clamp(0, urls.length - 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(publicOrgEventsProvider);
    final event = state.eventDetail;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final layoutBase = concertLayoutBaseSize(context);
    final bannerHeight =
        orgEventIsTablet(screenWidth) ? 280.0 : layoutBase * 0.48;

    if (event == null && state.isLoading) {
      return _loadingScaffold(context);
    }

    if (event == null) {
      return _errorScaffold(context, state.error, _loadEvent);
    }

    final basics = event.eventBasics;
    final venue = event.venueDetails;
    final bannerUrls = basics?.resolvedBannerImages ?? const <String>[];
    final canBook = (event.ticketCategories?.isNotEmpty ?? false) ||
        orgEventUsesSeatMap(event);
    final needsDatePick =
        orgEventUsesSeatMap(event) && eventRequiresDateSelection(event);

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      extendBody: true,
      appBar: _detailAppBar(context),
      floatingActionButton: canBook
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFE931E).withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: GradientButton(
                    onPressed: () => _openBooking(event),
                    borderRadius: 24,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.confirmation_number_outlined,
                            size: 16, color: Colors.white),
                        SizedBox(width: 8),
                        Text(
                          'Book Tickets',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : null,
      floatingActionButtonAnimator: FloatingActionButtonAnimator.noAnimation,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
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
                  SliverToBoxAdapter(
                    child: Container(
                      height: 70 + MediaQuery.of(context).padding.top,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Stack(
                      children: [
                        UserEventBannerCarousel(
                          imageUrls: bannerUrls,
                          height: bannerHeight,
                          onOpenGallery: (index) => _openBannerGallery(
                            context,
                            bannerUrls,
                            index,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        Text(
                          event.displayTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 24,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _MetaRow(
                          icon: Icons.location_on_outlined,
                          text: userOrgEventLocationLine(event),
                        ),
                        const SizedBox(height: 6),
                        _MetaRow(
                          icon: Icons.calendar_today_outlined,
                          text: userOrgEventDateLine(event),
                          accent: true,
                        ),
                        if ((basics?.eventType ?? '').trim().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _ChipLabel(basics!.eventType!.trim()),
                        ],
                        if ((basics?.description ?? '').trim().isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            basics!.description!.trim(),
                            style: const TextStyle(
                              color: _muted,
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        _SectionCard(
                          title: 'Schedule',
                          icon: Icons.schedule_rounded,
                          child: _ScheduleBody(
                            event: event,
                            venue: venue,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _SectionCard(
                          title: 'Venue',
                          icon: Icons.location_on_rounded,
                          child: _VenueBody(venue: venue),
                        ),
                        if ((event.talentDetails?.length ?? 0) > 0) ...[
                          const SizedBox(height: 14),
                          _SectionCard(
                            title: 'Line-up',
                            icon: Icons.mic_external_on_rounded,
                            child: _LineupBody(
                              talents: event.talentDetails!,
                            ),
                          ),
                        ],
                        if (needsDatePick) ...[
                          const SizedBox(height: 14),
                          EventShowDateSelector(
                            dates: bookableEventDates(event),
                            selectedDate: _selectedEventDate,
                            onDateSelected: (date) =>
                                _onShowDateSelected(event, date),
                          ),
                        ],
                        if ((event.ticketCategories?.length ?? 0) > 0) ...[
                          const SizedBox(height: 14),
                          _SectionCard(
                            title: 'Tickets',
                            icon: Icons.confirmation_number_rounded,
                            child: _TicketsBody(
                              tiers: event.ticketCategories!,
                              isSeatMap: orgEventUsesSeatMap(event),
                              selectedShowDate: _selectedEventDate,
                            ),
                          ),
                        ],
                      ]),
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

  Widget _loadingScaffold(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: _detailAppBar(context),
      body: const DecoratedBox(
        decoration: BoxDecoration(gradient: AppColors.screenScaffoldGradient),
        child: OrgEventResponsiveBody(
          child: Center(
            child: GradientCircularProgressIndicator(),
          ),
        ),
      ),
    );
  }

  Widget _errorScaffold(
    BuildContext context,
    String? message,
    Future<void> Function() onRetry,
  ) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: _detailAppBar(context),
      body: DecoratedBox(
        decoration:
            const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
        child: OrgEventResponsiveBody(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message ?? 'Could not load event',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: onRetry,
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
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool accent;

  const _MetaRow({
    required this.icon,
    required this.text,
    this.accent = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (accent)
          GradientColorize(
            child: Icon(
              icon,
              size: 16,
              color: Colors.white,
            ),
          )
        else
          Icon(
            icon,
            size: 16,
            color: Colors.white54,
          ),
        const SizedBox(width: 8),
        Expanded(
          child: accent
              ? GradientColorize(
                  child: Text(
                    text,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              : Text(
                  text,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                ),
        ),
      ],
    );
  }
}

class _ChipLabel extends StatelessWidget {
  final String label;

  const _ChipLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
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
          label.toUpperCase(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  padding: const EdgeInsets.all(1.5),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: AppColors.rainbowGradient.colors
                          .map((c) => c.withValues(alpha: 0.8))
                          .toList(),
                      stops: AppColors.rainbowGradient.stops,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF17171D),
                      borderRadius: BorderRadius.circular(8.5),
                    ),
                    child: Center(
                      child: GradientColorize(
                        child: Icon(icon, color: Colors.white, size: 18),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFF282834)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _ScheduleBody extends StatelessWidget {
  final OrgEventModel event;
  final VenueDetails? venue;

  const _ScheduleBody({required this.event, required this.venue});

  @override
  Widget build(BuildContext context) {
    if (venue == null) {
      return const Text('No schedule available.',
          style: TextStyle(color: _muted));
    }
    final dates = venue!.eventDates ?? const <String>[];
    final gates =
        (venue!.gatesOpenTimeDisplay ?? venue!.gatesOpenTime ?? '').trim();
    final show =
        (venue!.showStartTimeDisplay ?? venue!.showStartTime ?? '').trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (dates.isNotEmpty)
          Text(
            dates.map(_formatDate).join(' • '),
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        if (gates.isNotEmpty || show.isNotEmpty) ...[
          const SizedBox(height: 10),
          if (gates.isNotEmpty)
            Text('Gates: $gates', style: const TextStyle(color: _muted)),
          if (show.isNotEmpty)
            Text('Show: $show', style: const TextStyle(color: _muted)),
        ],
        if (event.isMultiDayEvent)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Multi-day event',
                style: TextStyle(color: AppColors.notice)),
          ),
      ],
    );
  }
}

class _VenueBody extends StatelessWidget {
  final VenueDetails? venue;

  const _VenueBody({required this.venue});

  @override
  Widget build(BuildContext context) {
    if (venue == null) {
      return const Text('Venue not set.', style: TextStyle(color: _muted));
    }
    final name = (venue!.venueName ?? '').trim();
    final city = (venue!.city ?? '').trim();
    final address = (venue!.venueAddress ?? '').trim();
    final mapQuery =
        [name, address, city].where((p) => p.isNotEmpty).join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (name.isNotEmpty)
          Text(name, style: const TextStyle(color: Colors.white, fontSize: 15)),
        if (city.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(city, style: const TextStyle(color: _muted)),
        ],
        if (address.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(address, style: const TextStyle(color: _muted, fontSize: 13)),
        ],
        if (mapQuery.isNotEmpty) ...[
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () async {
              final uri = Uri.parse(
                'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(mapQuery)}',
              );
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
            icon: GradientColorize(
              child: const Icon(Icons.map_outlined, size: 18, color: Colors.white),
            ),
            label: GradientColorize(
              child: const Text(
                'Open in Maps',
                style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _LineupBody extends StatelessWidget {
  final List<TalentDetails> talents;

  const _LineupBody({required this.talents});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: talents.map((t) {
        final name = (t.name ?? '').trim();
        final activity = (t.activityDescription ?? '').trim();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                padding: const EdgeInsets.all(1.8),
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
                  backgroundColor: const Color(0xFF1E1E24),
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'T',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Talent' : name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    if (activity.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        activity,
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _TicketsBody extends StatelessWidget {
  final List<TicketCategory> tiers;
  final bool isSeatMap;
  final String? selectedShowDate;

  const _TicketsBody({
    required this.tiers,
    required this.isSeatMap,
    this.selectedShowDate,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (isSeatMap) ...[
          if (selectedShowDate != null && selectedShowDate!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Booking for ${formatEventDateChipLabel(selectedShowDate!)} — choose seats on the next screen.',
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text(
                'Choose your seats on the next screen.',
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ),
        ],
        ...tiers.asMap().entries.map((entry) {
          final tier = entry.value;
          final name = (tier.categoryName ?? 'Tier ${entry.key + 1}').trim();
          final price = tier.basePriceInr;
          final color = tierColorForIndex(entry.key);

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                border: Border.all(
                  color: color.withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 24,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  if (price != null)
                    GradientColorize(
                      child: Text(
                        '₹${price.round()}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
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

String _formatDate(String raw) {
  final parsed = DateTime.tryParse(raw.trim());
  if (parsed == null) return raw;
  final d = parsed.day.toString().padLeft(2, '0');
  final m = parsed.month.toString().padLeft(2, '0');
  return '$d/$m/${parsed.year}';
}
