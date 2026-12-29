import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/providers/org_event_provider.dart';
import 'package:house_of_talent/screens/feed/feed_screen.dart';
import 'package:house_of_talent/screens/organization/create_event_screen.dart';
import 'package:house_of_talent/screens/organization/org_event_detail_screen.dart';
import 'package:house_of_talent/utils/org_event_responsive.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/screens/organization/org_auditions_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:shimmer/shimmer.dart';

enum _EventTab { all, upcoming, completed }

class OrgEventsScreen extends ConsumerStatefulWidget {
  const OrgEventsScreen({super.key});

  @override
  ConsumerState<OrgEventsScreen> createState() => _OrgEventsScreenState();
}

class _OrgEventsScreenState extends ConsumerState<OrgEventsScreen> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      getEventsData();
    });
  }

  _EventTab eventTab = _EventTab.all;
  Future<void> getEventsData() async {
    final creatorId = HiveStorageService.getUserId();
    HttpLogger.logEvent('OrgEventsScreen.getEventsData', 'Loading organization events', {
      'creatorId': creatorId,
      'activeTab': eventTab.name,
    });
    await ref.read(orgEventProvider.notifier).getAllEvents(
          find: creatorId != null && creatorId > 0
              ? <String, dynamic>{'creator_id': creatorId}
              : null,
        );
  }

  List<OrgEventModel> _filteredEvents(List<OrgEventModel> events) {
    final q = query.trim().toLowerCase();
    return events.where((event) {
      if (q.isNotEmpty) {
        final title = event.displayTitle.toLowerCase();
        final city = (event.venueDetails?.city ?? '').toLowerCase();
        if (!title.contains(q) && !city.contains(q)) return false;
      }
      final dates = event.venueDetails?.eventDates ?? const <String>[];
      if (dates.isEmpty) return eventTab == _EventTab.all;
      final parsed = dates
          .map(DateTime.tryParse)
          .whereType<DateTime>()
          .map((d) => DateTime(d.year, d.month, d.day))
          .toList();
      if (parsed.isEmpty) return eventTab == _EventTab.all;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final lastDate = parsed.reduce((a, b) => a.isAfter(b) ? a : b);
      switch (eventTab) {
        case _EventTab.upcoming:
          return !lastDate.isBefore(today);
        case _EventTab.completed:
          return lastDate.isBefore(today);
        case _EventTab.all:
          return true;
      }
    }).toList();
  }

  final TextEditingController searchController = TextEditingController();
  String query = '';
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final eventsState = ref.watch(orgEventProvider);
    final filtered = _filteredEvents(eventsState.events);

    return Container(
      decoration:
          const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
      child: SafeArea(
        top: false,
        child: OrgEventResponsiveBody(
          child: Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      0,
                      screenWidth * 0.02,
                      0,
                      8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        HorizontalPadding(
                          child: PageHeader(
                            title: 'EVENTS',
                            subtitle:
                                'Create, manage, and track your ongoing and upcoming event experiences',
                            screenWidth: screenWidth,
                          ),
                        ),
                        const SizedBox(height: 18),
                        HorizontalPadding(child: _buildSearchRow(screenWidth)),
                        const SizedBox(height: 12),
                        _buildFilterTabs(screenWidth),
                      ],
                    ),
                  ),
                  Expanded(
                    child: eventsState.isLoading
                        ? _buildLoadingCards(context)
                        : filtered.isEmpty
                            ? Center(
                                child: Text(
                                  query.isNotEmpty
                                      ? 'No events match your search'
                                      : 'No events found',
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              )
                            : RefreshIndicator(
                                color: Colors.white,
                                onRefresh: getEventsData,
                                child: ListView.separated(
                                  padding: orgEventListPadding(
                                    context,
                                    bottom: 120,
                                  ),
                                  itemCount: filtered.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 14),
                                  itemBuilder: (context, index) {
                                    return _OrgEventListCard(
                                      event: filtered[index],
                                    );
                                  },
                                ),
                              ),
                  ),
                ],
              ),
              Positioned(
                right: 16,
                bottom: 16,
                child: GradientButton(
                  borderRadius: 999,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CreateEventScreen(),
                      ),
                    );
                    if (!mounted) return;
                    await getEventsData();
                  },
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, color: Colors.white),
                      SizedBox(width: 8),
                      Text(
                        'New Event',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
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
              borderRadius: BorderRadius.circular(14),
            ),
            child: TextField(
              controller: searchController,
              onChanged: (value) {
                final trimmed = value.trim().toLowerCase();
                HttpLogger.logEvent('OrgEventsScreen.search', 'Filtering events by search query', {
                  'query': trimmed,
                });
                setState(() {
                  query = trimmed;
                });
              },
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: 'Search events',
                hintStyle: TextStyle(color: Colors.white38, fontSize: 12),
                prefixIcon: Icon(Icons.search, color: Colors.white38),
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFF242424),
            borderRadius: BorderRadius.circular(24),
          ),
          child: const Icon(
            Icons.swap_vert_outlined,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  Widget _buildFilterTabs(double screenWidth) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            SizedBox(
              width: screenWidth * 0.04,
            ),
            _chip('All', _EventTab.all),
            _chip('Upcoming', _EventTab.upcoming),
            _chip('Completed', _EventTab.completed),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, _EventTab tab) {
    final selected = eventTab == tab;
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: SelectableChip(
        label: label,
        isSelected: selected,
        onTap: () {
          HttpLogger.logEvent('OrgEventsScreen.filterTab', 'Selected event tab filter', {
            'tab': tab.name,
            'label': label,
          });
          setState(() {
            eventTab = tab;
          });
        },
      ),
    );
  }

  Widget _buildLoadingCards(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: orgEventListPadding(context, bottom: 120),
      itemCount: 6,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (_, __) => Shimmer.fromColors(
        baseColor: const Color(0xFF1A1A1A),
        highlightColor: Colors.grey[700]!,
        child: Container(
          height: 120,
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }
}

class _OrgEventListCard extends StatelessWidget {
  final OrgEventModel event;

  const _OrgEventListCard({
    required this.event,
  });

  @override
  Widget build(BuildContext context) {
    final basics = event.eventBasics;
    final venue = event.venueDetails;
    final dates = venue?.eventDates ?? const <String>[];
    final talentCount = event.talentDetails?.length ?? 0;

    final bannerUrls = basics?.resolvedBannerImages ?? const <String>[];

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () {
          final eventId = parseOrgEventId(event.id);
          if (eventId == null) return;
          HttpLogger.logEvent('OrgEventsScreen.onTapEvent', 'Opening event analysis screen', {
            'eventId': eventId,
            'title': event.displayTitle,
            'eventType': event.eventBasics?.eventType,
            'talentCount': talentCount,
            'datesCount': dates.length,
          });
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => OrgEventDetailScreen(eventId: eventId),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF171717),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: const Color(0xFF2B2B2B),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (bannerUrls.isNotEmpty)
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: _ListEventBannerCarousel(bannerUrls: bannerUrls),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    /// Event Type + Status
                    Row(
                      children: [
                        if ((basics?.eventType ?? '').isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.notice.withOpacity(.15),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              basics!.eventType!,
                              style: const TextStyle(
                                color: AppColors.notice,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(.12),
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: const Text(
                            'LIVE',
                            style: TextStyle(
                              color: Colors.green,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    /// Title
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

                    const SizedBox(height: 6),

                    /// Description
                    // if ((basics?.description ?? '').isNotEmpty)
                    //   Text(
                    //     basics!.description!,
                    //     maxLines: 2,
                    //     overflow: TextOverflow.ellipsis,
                    //     style: const TextStyle(
                    //       color: Colors.white60,
                    //       fontSize: 13,
                    //       height: 1.4,
                    //     ),
                    //   ),

                    // const SizedBox(height: 6),

                    /// Venue
                    _infoTile(
                      Icons.location_on_outlined,
                      '${venue?.venueName ?? ''}'
                      '${(venue?.venueName ?? '').isNotEmpty ? ', ' : ''}'
                      '${venue?.city ?? ''}',
                    ),

                    if (dates.isNotEmpty) ...[
                      const SizedBox(height: 6),

                      /// Dates
                      _infoTile(
                        Icons.calendar_month_outlined,
                        dates.join(' • '),
                      ),
                    ],

                    const SizedBox(height: 6),

                    /// Talents
                    _infoTile(
                      Icons.people_alt_outlined,
                      '$talentCount Talent${talentCount == 1 ? '' : 's'}',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoTile(
    IconData icon,
    String text,
  ) {
    return Row(
      children: [
        Icon(
          icon,
          color: Colors.white38,
          size: 16,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _bannerPlaceholder() {
    return Container(
      color: const Color(0xFF252525),
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_outlined,
        color: Colors.white24,
        size: 40,
      ),
    );
  }
}

class _ListEventBannerCarousel extends StatefulWidget {
  final List<String> bannerUrls;

  const _ListEventBannerCarousel({required this.bannerUrls});

  @override
  State<_ListEventBannerCarousel> createState() =>
      _ListEventBannerCarouselState();
}

class _ListEventBannerCarouselState extends State<_ListEventBannerCarousel> {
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

  void _goTo(int page) {
    if (page < 0 || page >= widget.bannerUrls.length) return;
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.bannerUrls;
    if (urls.isEmpty) {
      return Container(
        color: const Color(0xFF252525),
        alignment: Alignment.center,
        child:
            const Icon(Icons.image_outlined, color: Colors.white24, size: 40),
      );
    }

    if (urls.length == 1) {
      return Image.network(
        urls.first,
        fit: BoxFit.cover,
        width: double.infinity,
        errorBuilder: (_, __, ___) => Container(
          color: const Color(0xFF252525),
          alignment: Alignment.center,
          child: const Icon(Icons.broken_image_outlined,
              color: Colors.white24, size: 40),
        ),
      );
    }

    return Stack(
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
                color: const Color(0xFF252525),
                alignment: Alignment.center,
                child: const Icon(Icons.broken_image_outlined,
                    color: Colors.white24, size: 40),
              ),
            );
          },
        ),
        Positioned(
          bottom: 10,
          right: 20,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
                color: Colors.black45, borderRadius: BorderRadius.circular(10)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(urls.length, (i) {
                final active = i == _page;
                return InkWell(
                  onTap: () => _goTo(i),
                  child: Container(
                    width: active ? 16 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: active
                          ? AppColors.notice
                          : Colors.white.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }
}
