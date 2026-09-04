import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/providers/public_org_events_provider.dart';
import 'package:house_of_talent/screens/feed/feed_screen.dart';
import 'package:house_of_talent/screens/organization/org_auditions_screen.dart';
import 'package:house_of_talent/screens/events/user_org_event_detail_screen.dart';
import 'package:house_of_talent/screens/events/user_event_tickets_screen.dart';
import 'package:house_of_talent/utils/org_event_responsive.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';
import 'package:house_of_talent/widgets/user_org_event_card.dart';
import 'package:shimmer/shimmer.dart';

class UserOrgEventsScreen extends ConsumerStatefulWidget {
  const UserOrgEventsScreen({super.key});

  @override
  ConsumerState<UserOrgEventsScreen> createState() =>
      _UserOrgEventsScreenState();
}

class _UserOrgEventsScreenState extends ConsumerState<UserOrgEventsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadEvents());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadEvents() async {
    await ref.read(publicOrgEventsProvider.notifier).fetchEvents();
  }

  List<OrgEventModel> _filtered(List<OrgEventModel> events) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return events;
    return events.where((event) {
      final title = event.displayTitle.toLowerCase();
      final city = (event.venueDetails?.city ?? '').toLowerCase();
      final venue = (event.venueDetails?.venueName ?? '').toLowerCase();
      return title.contains(q) || city.contains(q) || venue.contains(q);
    }).toList();
  }

  void _openEvent(OrgEventModel event) {
    final eventId = parseOrgEventId(event.id);
    if (eventId == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UserOrgEventDetailScreen(eventId: eventId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final state = ref.watch(publicOrgEventsProvider);
    final filtered = _filtered(state.events);
    final cardWidth = orgEventListCardWidth(context);

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      floatingActionButton: SizedBox(
        height: 44,
        child: ElevatedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const UserEventTicketsScreen(),
              ),
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.notice,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          icon: Image.asset(
            'assets/images/ticket.png',
            color: Colors.white,
            width: 14,
            height: 14,
          ),
          label: const Text('My Tickets'),
        ),
      ),
      body: Container(
        decoration:
            const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
        child: SafeArea(
          top: false,
          child: OrgEventResponsiveBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(0, screenWidth * 0.02, 0, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      HorizontalPadding(
                        child: PageHeader(
                          title: 'EVENTS',
                          subtitle:
                              'Discover concerts and live events near you',
                          screenWidth: screenWidth,
                        ),
                      ),
                      const SizedBox(height: 18),
                      HorizontalPadding(child: _buildSearchRow(screenWidth)),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
                Expanded(
                  child: state.isLoading
                      ? _buildLoadingList(context, cardWidth)
                      : filtered.isEmpty
                          ? Center(
                              child: Text(
                                _query.isNotEmpty
                                    ? 'No events match your search'
                                    : 'No events available',
                                style: const TextStyle(color: Colors.white70),
                              ),
                            )
                          : RefreshIndicator(
                              color: Colors.white,
                              onRefresh: _loadEvents,
                              child: ListView.separated(
                                padding: orgEventListPadding(context),
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 16),
                                itemBuilder: (context, index) {
                                  final event = filtered[index];
                                  return Center(
                                    child: UserOrgEventCard(
                                      event: event,
                                      width: cardWidth,
                                      onTap: () => _openEvent(event),
                                    ),
                                  );
                                },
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

  Widget _buildSearchRow(double screenWidth) {
    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF242424),
              borderRadius: BorderRadius.circular(28),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: 'Search events',
                hintStyle: TextStyle(color: Colors.white38),
                prefixIcon: Icon(Icons.search, color: Colors.white38),
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingList(BuildContext context, double cardWidth) {
    return ListView.separated(
      padding: orgEventListPadding(context),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (_, __) => Center(
        child: Shimmer.fromColors(
          baseColor: const Color(0xFF1A1A1A),
          highlightColor: Colors.grey[700]!,
          child: Container(
            width: cardWidth,
            height: cardWidth * (9 / 16),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A1A),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ),
    );
  }
}
