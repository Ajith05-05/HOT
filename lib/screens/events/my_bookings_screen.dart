import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/models/audition_model.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/screens/events/ticket_preview_screen.dart';
import 'package:house_of_talent/services/audition_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/org_event_service.dart';
import 'package:house_of_talent/services/ticket_service.dart';

enum _BookingTab { event, audition }

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  _BookingTab _activeTab = _BookingTab.event;
  bool _loading = true;
  List<Ticket> _bookedTickets = const <Ticket>[];
  final Map<String, OrgEventModel?> _eventById = <String, OrgEventModel?>{};
  final Map<String, Audition?> _auditionById = <String, Audition?>{};

  @override
  void initState() {
    super.initState();
    _loadBookings();
  }

  Future<void> _loadBookings() async {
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

    await Future.wait([
      _resolveEvents(eventIds),
      _resolveAuditions(eventIds),
    ]);

    if (!mounted) return;
    setState(() {
      _bookedTickets = tickets;
      _loading = false;
    });
  }

  Future<void> _resolveEvents(Set<String> ids) async {
    await Future.wait(ids.map((id) async {
      if (_eventById.containsKey(id)) return;
      try {
        final res = await OrgEventService.getAll(find: <String, dynamic>{
          'id': int.tryParse(id) ?? id,
        });
        final decoded = jsonDecode(res.body);
        final body = decoded is Map<String, dynamic>
            ? decoded
            : <String, dynamic>{'raw': decoded};
        final rows = _extractRows(body);
        _eventById[id] =
            rows.isEmpty ? null : OrgEventModel.fromJson(Map<String, dynamic>.from(rows.first));
      } catch (_) {
        _eventById[id] = null;
      }
    }));
  }

  Future<void> _resolveAuditions(Set<String> ids) async {
    await Future.wait(ids.map((id) async {
      if (_auditionById.containsKey(id)) return;
      try {
        final res = await AuditionService.getAuditions(find: <String, dynamic>{
          'id': int.tryParse(id) ?? id,
          'is_event': false,
        });
        final decoded = jsonDecode(res.body);
        final body = decoded is Map<String, dynamic>
            ? decoded
            : <String, dynamic>{'raw': decoded};
        final rows = _extractRows(body);
        _auditionById[id] =
            rows.isEmpty ? null : Audition.fromJson(Map<String, dynamic>.from(rows.first));
      } catch (_) {
        _auditionById[id] = null;
      }
    }));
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

  List<_TicketGroup> get _eventGroups => _groupTickets().where((g) {
        final id = g.eventId;
        if (id.isEmpty) return false;
        final event = _eventById[id];
        return event != null;
      }).toList();

  List<_TicketGroup> get _auditionGroups => _groupTickets().where((g) {
        final id = g.eventId;
        if (id.isEmpty) return false;
        final audition = _auditionById[id];
        return audition != null;
      }).toList();

  List<_TicketGroup> _groupTickets() {
    final byKey = <String, List<Ticket>>{};
    for (final ticket in _bookedTickets) {
      final eventId = (ticket.eventId ?? '').trim();
      if (eventId.isEmpty) continue;
      final dateKey = (ticket.eventDate ?? '').trim();
      final key = '$eventId|$dateKey';
      byKey.putIfAbsent(key, () => <Ticket>[]).add(ticket);
    }

    return byKey.entries.map((entry) {
      final split = entry.key.split('|');
      return _TicketGroup(
        eventId: split.first,
        eventDate: split.length > 1 ? split[1] : '',
        tickets: entry.value,
      );
    }).toList()
      ..sort((a, b) => b.eventDate.compareTo(a.eventDate));
  }

  @override
  Widget build(BuildContext context) {
    final groups =
        _activeTab == _BookingTab.event ? _eventGroups : _auditionGroups;

    return Container(
      decoration: const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 14),
            const Text(
              'MY BOOKINGS',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            _TabButtons(
              activeTab: _activeTab,
              onChanged: (tab) => setState(() => _activeTab = tab),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadBookings,
                color: Colors.white,
                child: _loading
                    ? const Center(
                        child: GradientCircularProgressIndicator(),
                      )
                    : groups.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 130),
                              Center(
                                child: Text(
                                  'No booked tickets found',
                                  style: TextStyle(color: Colors.white70),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: groups.length,
                            itemBuilder: (context, index) {
                              final group = groups[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _TicketStubCard(
                                  tab: _activeTab,
                                  group: group,
                                  event: _eventById[group.eventId],
                                  audition: _auditionById[group.eventId],
                                ),
                              );
                            },
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabButtons extends StatelessWidget {
  final _BookingTab activeTab;
  final ValueChanged<_BookingTab> onChanged;

  const _TabButtons({
    required this.activeTab,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: _tabChip(
              label: 'Event',
              selected: activeTab == _BookingTab.event,
              onTap: () => onChanged(_BookingTab.event),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _tabChip(
              label: 'Audition',
              selected: activeTab == _BookingTab.audition,
              onTap: () => onChanged(_BookingTab.audition),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.notice : const Color(0xFF252525),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.notice : const Color(0xFF444444),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white70,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _TicketStubCard extends StatelessWidget {
  final _BookingTab tab;
  final _TicketGroup group;
  final OrgEventModel? event;
  final Audition? audition;

  const _TicketStubCard({
    required this.tab,
    required this.group,
    required this.event,
    required this.audition,
  });

  @override
  Widget build(BuildContext context) {
    final title = tab == _BookingTab.event
        ? (event?.eventBasics?.title?.trim().isNotEmpty == true
            ? event!.eventBasics!.title!.trim()
            : 'Untitled event')
        : (audition?.project.title.trim().isNotEmpty == true
            ? audition!.project.title.trim()
            : 'Untitled audition');
    final venue = tab == _BookingTab.event
        ? [
            event?.venueDetails?.venueName ?? '',
            event?.venueDetails?.city ?? '',
          ].where((part) => part.trim().isNotEmpty).join(', ')
        : audition?.project.location ?? '';

    return InkWell(
      borderRadius: BorderRadius.circular(18),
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
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1B1B1B),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF3C3C3C)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Text(
                tab == _BookingTab.event ? 'EVENT' : 'AUDITION',
                style: const TextStyle(
                  color: AppColors.notice,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  letterSpacing: 1,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
              child: Text(
                venue.trim().isEmpty ? '-' : venue,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
            const Divider(color: Color(0xFF414141), height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      group.eventDate.isEmpty ? '-' : group.eventDate,
                      style:
                          const TextStyle(color: Colors.white60, fontSize: 11),
                    ),
                  ),
                  Text(
                    '${group.tickets.length} ticket(s)',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
