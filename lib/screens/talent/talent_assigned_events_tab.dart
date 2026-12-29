import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/providers/public_org_events_provider.dart';
import 'package:house_of_talent/screens/organization/org_event_detail_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:intl/intl.dart';

/// "Assigned" tab of the talent My Events screen: events created by an
/// organization that list the logged-in talent in `talent_details`.
class TalentAssignedEventsTab extends ConsumerStatefulWidget {
  const TalentAssignedEventsTab({super.key});

  @override
  ConsumerState<TalentAssignedEventsTab> createState() =>
      _TalentAssignedEventsTabState();
}

class _TalentAssignedEventsTabState
    extends ConsumerState<TalentAssignedEventsTab> {
  bool _initialLoadDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await ref.read(publicOrgEventsProvider.notifier).fetchEvents();
    if (!mounted) return;
    setState(() => _initialLoadDone = true);
  }

  /// Upcoming events (soonest first), then past events (most recent first).
  List<OrgEventModel> _assignedEvents(List<OrgEventModel> events) {
    final talentId = HiveStorageService.getProductId() ?? 0;
    final mine = events.where((e) => e.hasTalent(talentId)).toList();

    final today = _dateOnly(DateTime.now());
    final upcoming = <OrgEventModel>[];
    final past = <OrgEventModel>[];
    for (final event in mine) {
      (_isPast(event, today) ? past : upcoming).add(event);
    }

    upcoming.sort((a, b) {
      final da = _firstDate(a);
      final db = _firstDate(b);
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return da.compareTo(db);
    });
    past.sort((a, b) => _lastDate(b)!.compareTo(_lastDate(a)!));
    return [...upcoming, ...past];
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(publicOrgEventsProvider);
    final assigned = _assignedEvents(state.events);

    if (!_initialLoadDone || (state.isLoading && assigned.isEmpty)) {
      return const Center(child: GradientCircularProgressIndicator());
    }

    if (assigned.isEmpty && state.error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Could not load assigned events',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            GradientButton(
              onPressed: _load,
              borderRadius: 20,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: Colors.white,
      onRefresh: _load,
      child: assigned.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 32),
              children: const [
                SizedBox(height: 120),
                Text(
                  'No assigned events yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                ),
                SizedBox(height: 8),
                Text(
                  'When an organization adds you to an event, it will show up here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white38, fontSize: 13),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: assigned.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (context, index) => _AssignedEventCard(
                event: assigned[index],
                isPast: _isPast(assigned[index], _dateOnly(DateTime.now())),
              ),
            ),
    );
  }
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

List<DateTime> _parsedDates(OrgEventModel event) => event.eventDates
    .map(DateTime.tryParse)
    .whereType<DateTime>()
    .map(_dateOnly)
    .toList();

DateTime? _firstDate(OrgEventModel event) {
  final dates = _parsedDates(event);
  if (dates.isEmpty) return null;
  return dates.reduce((a, b) => a.isBefore(b) ? a : b);
}

DateTime? _lastDate(OrgEventModel event) {
  final dates = _parsedDates(event);
  if (dates.isEmpty) return null;
  return dates.reduce((a, b) => a.isAfter(b) ? a : b);
}

/// Events without a parseable date are treated as upcoming.
bool _isPast(OrgEventModel event, DateTime today) {
  final last = _lastDate(event);
  return last != null && last.isBefore(today);
}

String _formatDate(String raw) {
  final parsed = DateTime.tryParse(raw);
  return parsed == null ? raw : DateFormat('d MMM yyyy').format(parsed);
}

class _AssignedEventCard extends StatelessWidget {
  final OrgEventModel event;
  final bool isPast;

  const _AssignedEventCard({required this.event, required this.isPast});

  @override
  Widget build(BuildContext context) {
    final basics = event.eventBasics;
    final venue = event.venueDetails;
    final talentId = HiveStorageService.getProductId() ?? 0;
    final activity =
        (event.talentDetailFor(talentId)?.activityDescription ?? '').trim();
    final orgName = (event.organisation?.organisationName ?? '').trim();
    final banners = basics?.resolvedBannerImages ?? const <String>[];
    final location = [
      (venue?.venueName ?? '').trim(),
      (venue?.city ?? '').trim(),
    ].where((s) => s.isNotEmpty).join(', ');
    final dates = event.eventDates.map(_formatDate).toList();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () {
          final eventId = parseOrgEventId(event.id);
          if (eventId == null) return;
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => OrgEventDetailScreen(
                eventId: eventId,
                isPublicBrowse: true,
              ),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF171717),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFF2B2B2B)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (banners.isNotEmpty)
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.network(
                    banners.first,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const ColoredBox(
                      color: Color(0xFF252525),
                      child: Icon(
                        Icons.image_outlined,
                        color: Colors.white24,
                        size: 40,
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if ((basics?.eventType ?? '').isNotEmpty)
                          _chip(basics!.eventType!, AppColors.notice,
                              isRainbow: true),
                        const Spacer(),
                        _chip(
                          isPast ? 'COMPLETED' : 'ASSIGNED',
                          isPast ? Colors.grey : Colors.green,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      event.displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        height: 1.3,
                      ),
                    ),
                    if (orgName.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'by $orgName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _infoRow(Icons.location_on_outlined, location),
                    ],
                    if (dates.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _infoRow(
                        Icons.calendar_month_outlined,
                        dates.join(' • '),
                      ),
                    ],
                    if (activity.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.notice.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Your role',
                              style: TextStyle(
                                color: AppColors.notice,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              activity,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, Color color, {bool isRainbow = false}) {
    if (isRainbow) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          gradient: AppColors.rainbowGradient,
          borderRadius: BorderRadius.circular(100),
          boxShadow: [
            BoxShadow(
              color: AppColors.rainbowAccent.withValues(alpha: 0.3),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, color: Colors.white38, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
        ),
      ],
    );
  }
}
