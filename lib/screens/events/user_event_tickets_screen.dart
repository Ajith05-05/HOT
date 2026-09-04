import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/screens/events/ticket_preview_screen.dart';
import 'package:house_of_talent/screens/events/user_org_event_detail_screen.dart';
import 'package:house_of_talent/screens/organization/org_auditions_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/org_event_service.dart';
import 'package:house_of_talent/services/ticket_service.dart';
import 'package:house_of_talent/utils/org_event_responsive.dart';
import 'package:house_of_talent/utils/user_org_event_display.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/event_ticket_ui.dart';
import 'package:shimmer/shimmer.dart';

class UserEventTicketsScreen extends StatefulWidget {
  const UserEventTicketsScreen({super.key});

  @override
  State<UserEventTicketsScreen> createState() => _UserEventTicketsScreenState();
}

class _UserEventTicketsScreenState extends State<UserEventTicketsScreen> {
  bool _loading = true;
  List<Ticket> _bookedTickets = const <Ticket>[];
  final Map<String, OrgEventModel?> _eventById = <String, OrgEventModel?>{};

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  Future<void> _loadTickets() async {
    final customerId = HiveStorageService.getUserId();
    if (customerId == null) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _bookedTickets = const <Ticket>[];
      });
      return;
    }

    setState(() => _loading = true);
    final tickets = await TicketService.fetchTickets(
      find: TicketService.buildBookedTicketsForCustomerFind(
        customerId: customerId,
      ),
    );

    final eventIds = tickets
        .map((t) => (t.eventId ?? '').trim())
        .where((id) => id.isNotEmpty)
        .toSet();
    await Future.wait(eventIds.map(_resolveEventById));

    if (!mounted) return;
    setState(() {
      _bookedTickets = tickets.where((t) {
        final id = (t.eventId ?? '').trim();
        return id.isNotEmpty && _eventById[id] != null;
      }).toList();
      _loading = false;
    });
  }

  Future<void> _resolveEventById(String eventId) async {
    if (_eventById.containsKey(eventId)) return;
    try {
      final res = await OrgEventService.getAll(find: <String, dynamic>{
        'id': int.tryParse(eventId) ?? eventId,
      });
      final decoded = jsonDecode(res.body);
      final body = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{'raw': decoded};
      final rows = _extractRows(body);
      _eventById[eventId] = rows.isEmpty
          ? null
          : OrgEventModel.fromJson(Map<String, dynamic>.from(rows.first));
    } catch (_) {
      _eventById[eventId] = null;
    }
  }

  List<Map<String, dynamic>> _extractRows(Map<String, dynamic> body) {
    if (body['result'] is List) {
      return List<Map<String, dynamic>>.from(body['result']);
    }
    if (body['result'] is Map && body['result']['data'] is List) {
      return List<Map<String, dynamic>>.from(body['result']['data']);
    }
    return const <Map<String, dynamic>>[];
  }

  List<_TicketGroup> _groups() {
    final byKey = <String, List<Ticket>>{};
    for (final t in _bookedTickets) {
      final eventId = (t.eventId ?? '').trim();
      if (eventId.isEmpty) continue;
      final date = (t.eventDate ?? '').trim();
      final key = '$eventId|$date';
      byKey.putIfAbsent(key, () => <Ticket>[]).add(t);
    }
    return byKey.entries.map((e) {
      final split = e.key.split('|');
      return _TicketGroup(
        eventId: split.first,
        eventDate: split.length > 1 ? split[1] : '',
        tickets: e.value,
      );
    }).toList()
      ..sort((a, b) => b.eventDate.compareTo(a.eventDate));
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final groups = _groups();

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Container(
        decoration:
            const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  left: 4,
                  right: screenWidth * 0.04,
                  top: screenWidth * 0.02,
                ),
                child: Row(
                  children: [
                    AppBarCircularBackLeading(
                      onTap: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PageHeader(
                        title: 'MY TICKETS',
                        subtitle: 'Your confirmed event bookings',
                        screenWidth: screenWidth,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: OrgEventResponsiveBody(
                  child: RefreshIndicator(
                    onRefresh: _loadTickets,
                    color: Colors.white,
                    child: _loading
                        ? _buildShimmerList()
                        : groups.isEmpty
                            ? _buildEmptyState()
                            : ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: orgEventListPadding(context).copyWith(
                                  top: 8,
                                  bottom: 24,
                                ),
                                itemCount: groups.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 14),
                                itemBuilder: (context, index) {
                                  return _buildGroupCard(groups[index]);
                                },
                              ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShimmerList() {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (_, __) => Shimmer.fromColors(
        baseColor: const Color(0xFF1A1A1A),
        highlightColor: Colors.grey[700]!,
        child: Container(
          height: 104,
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.sizeOf(context).height * 0.12),
        Icon(
          Icons.confirmation_number_outlined,
          size: 64,
          color: AppColors.notice.withValues(alpha: 0.6),
        ),
        const SizedBox(height: 16),
        const Text(
          'No tickets yet',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            'Book seats from Events and your tickets will show up here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  int? parseOrgEventId(dynamic raw) {
    if (raw is int) return raw;
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  Widget _buildGroupCard(_TicketGroup group) {
    final event = _eventById[group.eventId];
    if (event == null) return const SizedBox.shrink();

    final title = (event.eventBasics?.title ?? '').trim().isNotEmpty
        ? event.eventBasics!.title!.trim()
        : (group.tickets.first.eventName ?? 'Untitled event');
    final venue = userOrgEventLocationLine(event);
    final dateLabel = group.eventDate.isEmpty
        ? userOrgEventDateLine(event)
        : formatEventDateChipLabel(group.eventDate);
    final fromTicket = (group.tickets.first.eventBanner ?? '').trim();
    final bannerUrl = userOrgEventBannerUrl(event).isNotEmpty
        ? userOrgEventBannerUrl(event)
        : fromTicket;

    return SizedBox(
      width: double.infinity,
      child: EventTicketListCard(
        title: title,
        venue: venue,
        dateLabel: dateLabel,
        ticketCount: group.tickets.length,
        bannerUrl: bannerUrl.isEmpty ? null : bannerUrl,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TicketPreviewScreen(
                title: title,
                venue: venue,
                eventId: group.eventId,
                eventDate: group.eventDate.isEmpty ? null : group.eventDate,
                tickets: group.tickets,
              ),
            ),
          );
        },
        onBannerTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => UserOrgEventDetailScreen(
                  eventId: parseOrgEventId(group.eventId)),
            ),
          );
        },
      ),
    );
  }
}

class _TicketGroup {
  final String eventId;
  final String eventDate;
  final List<Ticket> tickets;

  const _TicketGroup({
    required this.eventId,
    required this.eventDate,
    required this.tickets,
  });
}
