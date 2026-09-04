import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';
import 'package:house_of_talent/screens/organization/org_events_screen.dart';
import 'package:house_of_talent/screens/events/user_org_event_detail_screen.dart';
import 'package:house_of_talent/screens/talent/talent_work_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/screens/talent/talent_auditions_screen.dart';
import 'package:house_of_talent/screens/talent/verify_talent_details_screen.dart';
import 'package:house_of_talent/screens/pr/pr_work_screen.dart';
import 'package:house_of_talent/screens/events/events_screen.dart';
import 'package:house_of_talent/screens/events/user_org_events_screen.dart';
import 'package:house_of_talent/providers/public_org_events_provider.dart';
import 'package:house_of_talent/utils/org_event_responsive.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';
import 'package:house_of_talent/widgets/user_org_event_card.dart';
import 'package:house_of_talent/screens/events/events_providers.dart';
import 'package:house_of_talent/screens/events/event_detail_screen.dart';
import 'package:house_of_talent/screens/home/talents_list_screen.dart';
import 'package:house_of_talent/screens/feed/feed_screen.dart';
import 'package:house_of_talent/screens/home/home_providers.dart';
import 'package:house_of_talent/screens/organization/org_home_screen.dart';
import 'package:house_of_talent/screens/organization/org_auditions_screen.dart';
import 'package:house_of_talent/providers/org_user_provider.dart';
import 'package:house_of_talent/providers/pre_selected_talent_provider.dart';
import 'package:house_of_talent/screens/events/create_event_step1_screen.dart';
import 'package:house_of_talent/screens/plans/choose_plan_screen.dart';
import 'package:house_of_talent/widgets/filter_bottom_sheet.dart';
import 'package:house_of_talent/widgets/app_nav_header.dart';
import 'package:house_of_talent/widgets/shimmer_widgets.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final int? initialTabIndex;

  const HomeScreen({super.key, this.initialTabIndex});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const double _scrollToTopThresholdPx = 200;

  int _selectedIndex = 0;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _homeScrollController = ScrollController();
  final ValueNotifier<bool> _showScrollToTop = ValueNotifier<bool>(false);
  final List<String> _homeSearchHints = <String>[
    'Search for talent...',
    'Try: wedding comedian',
    'Try: shop opening MC',
    'Try: music anchor',
  ];
  Timer? _homeSearchHintTimer;
  int _homeSearchHintIndex = 0;
  String? _businessType;
  String? _status;
  DateTime? _lastBackPressedAt;
  String _searchQuery = '';
  bool _openTalentsInFeedInitially = false;

  void _onHomeScroll() {
    if (!_homeScrollController.hasClients) return;
    final show = _homeScrollController.offset > _scrollToTopThresholdPx;
    if (show != _showScrollToTop.value) {
      _showScrollToTop.value = show;
    }
  }

  @override
  void initState() {
    super.initState();
    _homeScrollController.addListener(_onHomeScroll);
    _homeSearchHintTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (!mounted || _homeSearchHints.length < 2) return;
      setState(() {
        _homeSearchHintIndex =
            (_homeSearchHintIndex + 1) % _homeSearchHints.length;
      });
    });
    if (widget.initialTabIndex != null) {
      _selectedIndex = widget.initialTabIndex!;
      _openTalentsInFeedInitially = widget.initialTabIndex == 1;
    }

    // Defer provider mutations so we don't modify providers during the initial build
    Future.microtask(() {
      if (!mounted) return;
      // Refresh subscription plan whenever HomeScreen is created
      if (mounted) {
        _loadBusinessType();
        _checkStatusAndFetchData();
        ref.read(subscriptionProvider.notifier).refreshSubscriptionPlan();
        final image = HiveStorageService.getProfileImage();
        ref.read(profileImageProvider.notifier).setImage(image);
        ref.read(eventCategoriesStateProvider.notifier).fetchEventCategories();
        ref.read(homeTalentsProvider.notifier).fetchTalentsAndCategories();
      }
    });
  }

  void _loadBusinessType() {
    _businessType = HiveStorageService.getBusinessType();
    _status = HiveStorageService.getStatus();
    setState(() {});
  }

  Future<void> _checkStatusAndFetchData() async {
    final futures = <Future<void>>[
      ref.read(upcomingEventsProvider.notifier).fetchUpcomingEvents(),
      ref.read(homeTalentsProvider.notifier).fetchTalentsAndCategories(),
    ];
    if (HiveStorageService.getBusinessType()?.toLowerCase() == 'customer') {
      futures.add(ref.read(publicOrgEventsProvider.notifier).fetchEvents());
    }
    await Future.wait(futures);

    // For talent users, check status
    if (_businessType == 'talent') {
      await _checkTalentStatus();
    }
  }

  @override
  void dispose() {
    _homeScrollController.removeListener(_onHomeScroll);
    _homeScrollController.dispose();
    _showScrollToTop.dispose();
    _homeSearchHintTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _checkTalentStatus() async {
    try {
      final phoneNumber = HiveStorageService.getPhoneNumber();
      if (phoneNumber == null) return;

      final storedStatus = HiveStorageService.getStatus();

      // If status is already approved, show Talent icon
      if (storedStatus == 'approved') {
        setState(() {
          _status = 'approved';
        });
        return;
      }

      // If status is pending, check with API
      if (storedStatus == 'pending' || storedStatus == null) {
        final response =
            await UserServices.getUserDetailsByPhoneNumber(phoneNumber);
        final data = jsonDecode(response.body);

        if (data['success'] == 1 &&
            data['result'] != null &&
            data['result']['data'] != null &&
            data['result']['data'].isNotEmpty) {
          final userData = data['result']['data'][0];
          final apiStatus = (userData['status'] as String?)?.toLowerCase();

          if (apiStatus == 'approved') {
            // Update local storage and refresh UI
            await HiveStorageService.saveStatus('approved');
            setState(() {
              _status = 'approved';
            });
          } else if (apiStatus == 'pending') {
            // Keep status as pending, show verify icon
            setState(() {
              _status = 'pending';
            });
          }
        }
      }
    } catch (e) {
      print('Error checking talent status: $e');
    }
  }

  void _onItemTapped(int index) {
    // If talent tab is selected and status is pending, navigate to verify screen
    // Read status directly from storage for real-time updates
    final currentStatus = HiveStorageService.getStatus();
    final statusForCheck = currentStatus ?? _status;
    if (_businessType == 'talent' &&
        index == 3 &&
        statusForCheck == 'pending') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const VerifyTalentDetailsScreen(),
        ),
      );
      return;
    }
    setState(() {
      _selectedIndex = index;
    });
    // When navigating to Home or My Events tab, refresh related data & subscription
    if (index == 0) {
      // Safe to modify providers here (user interaction, not during build)
      _loadBusinessType();
      _checkStatusAndFetchData();
      ref.read(subscriptionProvider.notifier).refreshSubscriptionPlan();
    } else if (index == 2) {
      if (HiveStorageService.getBusinessType()?.toLowerCase() == 'customer') {
        ref.read(publicOrgEventsProvider.notifier).fetchEvents();
      }
    } else if (index == 3 &&
        HiveStorageService.getBusinessType()?.toLowerCase() == 'customer') {
      // My Events tab
    }
  }

  Widget _buildNavIcon(String imagePath, String selectedImagePath, int index) {
    final isSelected = _selectedIndex == index;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isTablet = screenWidth > 600;
    final iconExtent = isTablet ? 30.0 : 24.0;
    final icon = ColorFiltered(
      colorFilter: ColorFilter.mode(
        isSelected ? Colors.white : Colors.grey,
        BlendMode.srcIn,
      ),
      child: SizedBox(
        height: iconExtent,
        width: iconExtent,
        child: Transform.scale(
          // Selected assets contain extra inner padding, so scale slightly.
          scale: isSelected ? 1.0 : 1.0,
          child: Image.asset(
            isSelected ? selectedImagePath : imagePath,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );

    if (!isSelected) return icon;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: isTablet ? 22 : 18,
          height: 2.5,
          decoration: BoxDecoration(
            gradient: AppColors.rainbowGradient,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 4),
        icon,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final isTablet = screenWidth > 600;

    // Refresh status and business type from storage to ensure it's up-to-date
    final currentStatus = HiveStorageService.getStatus();
    final currentBusinessType = HiveStorageService.getBusinessType();

    if (currentStatus != _status) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _status = currentStatus;
          });
        }
      });
    }

    if (currentBusinessType != _businessType) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _businessType = currentBusinessType;
          });
        }
      });
    }

    // Use current business type for navigation
    final businessTypeForNav = currentBusinessType ?? _businessType;
    final businessTypeLower = (businessTypeForNav ?? '').toLowerCase().trim();

    // Determine bottom nav items based on business_type
    final List<BottomNavigationBarItem> navItems;

    if (businessTypeLower == 'customer') {
      navItems = [
        BottomNavigationBarItem(
          icon: _buildNavIcon(
            'assets/images/homoicon.png',
            'assets/images/homefilled.png',
            0,
          ),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: _buildNavIcon(
              'assets/images/feedicon.png', 'assets/images/feedfilled.png', 1),
          label: 'Feed',
        ),
        BottomNavigationBarItem(
          icon: _buildNavIcon(
              'assets/images/ticket.png', 'assets/images/ticketfilled.png', 2),
          label: 'Events',
        ),
        BottomNavigationBarItem(
          icon: _buildNavIcon('assets/images/myeventicon.png',
              'assets/images/eventsfilled.png', 3),
          label: 'My Events',
        ),
        // BottomNavigationBarItem(
        //   icon: _buildNavIcon(
        //       'assets/images/chaticon.png', 'assets/images/chatfilled.png', 3),
        //   label: 'Chat',
        // ),
      ];
    } else {
      // For PR or Talent users - read status directly from storage for real-time updates
      final statusForNav = currentStatus ?? _status;

      // Determine the last tab based on business type
      final BottomNavigationBarItem lastTabItem;
      if (businessTypeLower == 'pr') {
        lastTabItem = BottomNavigationBarItem(
          icon: _buildNavIcon('assets/images/myworkicon.png',
              'assets/images/workfilled.png', 3),
          label: 'My Work',
        );
      } else if (businessTypeLower == 'org') {
        lastTabItem = BottomNavigationBarItem(
          icon: _buildNavIcon(
            'assets/images/ticket.png',
            'assets/images/ticketfilled.png',
            3,
          ),
          label: 'Events',
        );
      } else if (businessTypeLower == 'talent' && statusForNav == 'pending') {
        lastTabItem = BottomNavigationBarItem(
          icon: Icon(
            Icons.verified_user_outlined,
            color: _selectedIndex == 3 ? Colors.white : Colors.grey,
          ),
          label: 'Verify',
        );
      } else {
        lastTabItem = BottomNavigationBarItem(
          icon: _buildNavIcon('assets/images/myeventicon.png',
              'assets/images/eventsfilled.png', 3),
          label: 'My Events',
        );
      }

      navItems = [
        BottomNavigationBarItem(
          icon: _buildNavIcon(
              'assets/images/homoicon.png', 'assets/images/homefilled.png', 0),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: _buildNavIcon(
              'assets/images/feedicon.png', 'assets/images/feedfilled.png', 1),
          label: 'Feed',
        ),
        BottomNavigationBarItem(
          icon: _buildNavIcon('assets/images/myeventicon.png',
              'assets/images/eventsfilled.png', 2),
          label: (businessTypeLower == 'org' || businessTypeLower == 'talent')
              ? 'Auditions'
              : 'My Event',
        ),
        // BottomNavigationBarItem(
        //   icon: _buildNavIcon(
        //       'assets/images/chaticon.png', 'assets/images/chatfilled.png', 3),
        //   label: 'Chat',
        // ),
        lastTabItem,
      ];
    }

    final orgLogo = businessTypeLower == 'org'
        ? (ref.watch(orgUserProvider).user?.organizationLogo ?? '').trim()
        : '';

    return WillPopScope(
      onWillPop: _handleWillPop,
      child: Scaffold(
        backgroundColor: AppColors.homeGradientBottom,
        body: Column(
          children: [
            AppNavHeader(
              includeTopInset: true,
              profileImageUrl: orgLogo.isNotEmpty ? orgLogo : null,
            ),
            Expanded(child: _getSelectedScreen(screenWidth)),
          ],
        ),
        bottomNavigationBar: BottomNavigationBar(
          items: navItems,
          currentIndex: _selectedIndex,
          selectedItemColor: Colors.white,
          unselectedItemColor: Colors.grey,
          backgroundColor: AppColors.primary,
          type: BottomNavigationBarType.fixed,
          onTap: _onItemTapped,
          selectedLabelStyle: TextStyle(
            fontSize: isTablet ? 16 : screenWidth * 0.03,
          ),
          unselectedLabelStyle: TextStyle(
            fontSize: isTablet ? 16 : screenWidth * 0.03,
          ),
        ),
      ),
    );
  }

  Widget _getSelectedScreen(double screenWidth) {
    final businessTypeLower =
        (HiveStorageService.getBusinessType() ?? _businessType ?? '')
            .toLowerCase()
            .trim();
    switch (_selectedIndex) {
      case 0:
        if (businessTypeLower == 'org') {
          return const OrganizationHomeScreen();
        }
        final bottomSafe = MediaQuery.paddingOf(context).bottom;
        return RefreshIndicator(
          onRefresh: () async {
            ref.read(homeExploreFilterProvider.notifier).clearAll();
            // Refresh main home data
            await ref.read(homeTalentsProvider.notifier).refresh();
            // Refresh upcoming events section as well
            await ref.read(upcomingEventsProvider.notifier).refresh();
            if (businessTypeLower == 'customer') {
              await ref.read(publicOrgEventsProvider.notifier).refresh();
            }
            // For talent users, also re-check status
            if (_businessType == 'talent') {
              await _checkTalentStatus();
            }
            // Also refresh subscription plan details
            await ref
                .read(subscriptionProvider.notifier)
                .refreshSubscriptionPlan();
          },
          color: Colors.white,
          backgroundColor: Colors.black,
          displacement: screenWidth * 0.2,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              _buildHomeContent(),
              Positioned(
                right: screenWidth * 0.04,
                bottom: bottomSafe + 12,
                child: ValueListenableBuilder<bool>(
                  valueListenable: _showScrollToTop,
                  builder: (context, showScrollToTop, child) {
                    return AnimatedOpacity(
                      opacity: showScrollToTop ? 1 : 0,
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOut,
                      child: AnimatedSlide(
                        offset: showScrollToTop
                            ? Offset.zero
                            : const Offset(0, 0.35),
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        child: IgnorePointer(
                          ignoring: !showScrollToTop,
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: Material(
                    elevation: 8,
                    shadowColor: Colors.black54,
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    child: Ink(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.rainbowAccent,
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          if (_homeScrollController.hasClients) {
                            _homeScrollController.animateTo(
                              0,
                              duration: const Duration(milliseconds: 1000),
                              curve: Curves.easeOutCubic,
                            );
                          }
                        },
                        child: Padding(
                          padding: EdgeInsets.all(screenWidth * 0.035),
                          child: Icon(
                            Icons.keyboard_arrow_up_rounded,
                            color: Colors.white,
                            size: screenWidth * 0.07,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      case 1:
        final shouldOpenTalents = _openTalentsInFeedInitially;
        if (shouldOpenTalents) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() {
              _openTalentsInFeedInitially = false;
            });
          });
        }
        return FeedScreen(
          openTalentsInitially: shouldOpenTalents,
        );
      case 2:
        if (businessTypeLower == 'customer') {
          return const UserOrgEventsScreen();
        }
        if (businessTypeLower == 'org') {
          return const OrganizationAuditionsScreen();
        }
        if (businessTypeLower == 'talent') {
          return const TalentAuditionsScreen();
        }
        return const EventsScreen();
      case 3:
        if (businessTypeLower == 'customer') {
          return const EventsScreen();
        }
        // For talent users, show work screen, otherwise show verify or talent details
        if (businessTypeLower == 'talent') {
          // Read status directly from storage for real-time updates
          final currentStatus = HiveStorageService.getStatus();
          final statusForCheck = currentStatus ?? _status;
          if (statusForCheck == 'pending') {
            // Show verify talent details screen
            return const VerifyTalentDetailsScreen();
          } else {
            // Show talent work screen
            return const TalentWorkScreen();
          }
        } else if (businessTypeLower == 'pr') {
          // Show PR work screen for PR business type
          return const PRWorkScreen();
        } else if (businessTypeLower == 'org') {
          return const OrgEventsScreen();
        }
        return _buildComingSoon(screenWidth, 'Talent');
      default:
        return _buildHomeContent();
    }
  }

  Future<bool> _handleWillPop() async {
    // If not on Home tab, go to Home tab instead of popping the route
    if (_selectedIndex != 0) {
      setState(() {
        _selectedIndex = 0;
      });
      return false;
    }

    // On Home tab: first back should bring list to top.
    if (_homeScrollController.hasClients &&
        _homeScrollController.offset > _scrollToTopThresholdPx) {
      _homeScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
      return false;
    }

    // On Home tab: require double back press to exit
    final now = DateTime.now();
    if (_lastBackPressedAt == null ||
        now.difference(_lastBackPressedAt!) > const Duration(seconds: 2)) {
      _lastBackPressedAt = now;
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.clearSnackBars();
        AppMessenger.showSnackBar(context, 
          SnackBar(
            content: const Text('Press back again to exit the app.'),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return false;
    }

    SystemNavigator.pop();
    return false;
  }

  Widget _buildComingSoon(double screenWidth, String feature) {
    return Center(
      child: Text(
        '$feature Coming Soon',
        style: TextStyle(
          color: Colors.white,
          fontSize: screenWidth * 0.05,
        ),
        textScaler: const TextScaler.linear(1.0),
      ),
    );
  }

  Widget _buildHomeContent() {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    final talentsState = ref.watch(homeTalentsProvider);
    final List<Map<String, dynamic>> talents =
        talentsState.talents.map((talent) => talent.toMap()).toList();
    final eventsState = ref.watch(upcomingEventsProvider);
    final exploreFilter = ref.watch(homeExploreFilterProvider);
    final businessTypeLower =
        (HiveStorageService.getBusinessType() ?? _businessType ?? '')
            .toLowerCase()
            .trim();
    final isCustomer = businessTypeLower == 'customer';
    final publicEventsState = ref.watch(publicOrgEventsProvider);

    // Show shimmer for all sections until BOTH events and talents are loaded
    final bool isLoading = talentsState.isLoading ||
        eventsState.isLoading ||
        (isCustomer && publicEventsState.isLoading);

    final List<Widget> contentChildren = [
      _buildHeaderSection(screenWidth, screenHeight),
    ];

    final bool hasSearch = _searchQuery.isNotEmpty;

    if (isLoading) {
      contentChildren.addAll([
        SizedBox(height: screenHeight * 0.02),
        _buildShimmerSectionHeader(screenWidth),
        SizedBox(height: screenHeight * 0.02),
        _buildShimmerHorizontalList(screenWidth, screenHeight),
        SizedBox(height: screenHeight * 0.03),
        _buildShimmerSectionHeader(screenWidth),
        SizedBox(height: screenHeight * 0.02),
        _buildShimmerHorizontalList(screenWidth, screenHeight),
        SizedBox(height: screenHeight * 0.03),
        _buildShimmerSectionHeader(screenWidth, widthFactor: 0.5),
        SizedBox(height: screenHeight * 0.02),
        _buildShimmerGrid(screenWidth, screenHeight),
        SizedBox(height: screenHeight * 0.02),
      ]);
    } else if (talents.isEmpty && !hasSearch) {
      contentChildren.addAll([
        SizedBox(height: screenHeight * 0.04),
        Center(
          child: Text(
            'No talents available',
            style: TextStyle(
              color: Colors.white,
              fontSize: screenWidth * 0.04,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ),
        SizedBox(height: screenHeight * 0.04),
      ]);
    } else {
      // If there is an active search query, show only search results section
      if (hasSearch) {
        final List<Map<String, dynamic>> searchResults =
            _filterTalentsBySearchQuery(_searchQuery, talents);

        contentChildren.addAll([
          Padding(
            padding: EdgeInsets.all(screenHeight * 0.02),
            child: Container(
              height: 1.5,
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      colors: [Colors.grey[700]!, Colors.transparent])),
            ),
          ),
          if (searchResults.isEmpty) ...[
            Padding(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
              child: Text(
                'No matches found for "$_searchQuery"',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: screenWidth * 0.04,
                ),
                textScaler: const TextScaler.linear(1.0),
              ),
            ),
            SizedBox(height: screenHeight * 0.02),
          ] else ...[
            _buildAllStarsSection(
                screenWidth: screenWidth,
                screenHeight: screenHeight,
                talentsOverride: searchResults,
                change: searchResults.isNotEmpty),
            SizedBox(height: screenHeight * 0.02),
          ],
        ]);
      } else {
        final bool hasCategoryFilter =
            exploreFilter.talentCategoryNames.isNotEmpty;
        final bool hasEventTypeFilter = exploreFilter.eventTypeNames.isNotEmpty;
        final bool hasAnyExploreFilter =
            hasCategoryFilter || hasEventTypeFilter;

        if (hasAnyExploreFilter) {
          var filteredTalents = talents;
          if (hasCategoryFilter) {
            filteredTalents = _filterTalentsBySelectedCategories(
                filteredTalents, exploreFilter.talentCategoryNames);
          }
          if (hasEventTypeFilter) {
            filteredTalents = _filterTalentsByEventTypes(
                filteredTalents, exploreFilter.eventTypeNames);
          }

          String emptyFilterMessage() {
            if (hasCategoryFilter && hasEventTypeFilter) {
              return 'No talents match your selected categories and event types';
            }
            if (hasCategoryFilter) {
              return 'No talents found for selected categories';
            }
            return 'No talents offer the selected event types';
          }

          contentChildren.addAll([
            Padding(
              padding: EdgeInsets.all(screenHeight * 0.02),
              child: Container(
                height: 1.5,
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: [Colors.grey[700]!, Colors.transparent])),
              ),
            ),
            if (filteredTalents.isEmpty) ...[
              Padding(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                child: Text(
                  emptyFilterMessage(),
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: screenWidth * 0.04,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
              ),
              SizedBox(height: screenHeight * 0.02),
            ] else ...[
              _buildAllStarsSection(
                  screenWidth: screenWidth,
                  screenHeight: screenHeight,
                  talentsOverride: filteredTalents,
                  change: false),
              SizedBox(height: screenHeight * 0.02),
            ],
          ]);
        } else {
          // No filters: full Trending, Most Loved, All Stars
          final List<Map<String, dynamic>> trendingSorted =
              _getTalentsSortedByHotRating(talents);
          final List<Map<String, dynamic>> trendingTop4 =
              trendingSorted.length > 4
                  ? trendingSorted.sublist(0, 4)
                  : trendingSorted;

          final List<Map<String, dynamic>> mostLovedSorted =
              _getTalentsSortedByLikes(talents);
          final List<Map<String, dynamic>> mostLovedTop2 =
              mostLovedSorted.length > 2
                  ? mostLovedSorted.sublist(0, 2)
                  : mostLovedSorted;

          contentChildren.addAll([
            Padding(
              padding: EdgeInsets.all(screenHeight * 0.02),
              child: Container(
                height: 1.5,
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: [Colors.grey[700]!, Colors.transparent])),
              ),
            ),
            _buildSection(
              title: 'Trending Icons',
              totalCount: trendingSorted.length,
              talents: trendingTop4,
              screenWidth: screenWidth,
              screenHeight: screenHeight,
              onSeeAllPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => TalentsListScreen(
                      title: 'Trending Icons',
                      talents: trendingSorted,
                      isLoading: talentsState.isLoading,
                    ),
                  ),
                );
              },
            ),
            Padding(
              padding: EdgeInsets.all(screenHeight * 0.02),
              child: Container(
                height: 1.5,
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: [Colors.grey[700]!, Colors.transparent])),
              ),
            ),
            _buildMostLovedSection(
              title: 'Most Loved Talents',
              totalCount: mostLovedSorted.length,
              talents: mostLovedTop2,
              screenWidth: screenWidth,
              screenHeight: screenHeight,
              onSeeAllPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => TalentsListScreen(
                      title: 'Most Loved Talents',
                      talents: mostLovedSorted,
                      isLoading: talentsState.isLoading,
                    ),
                  ),
                );
              },
            ),
            Padding(
              padding: EdgeInsets.all(screenHeight * 0.02),
              child: Container(
                height: 1.5,
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: [Colors.grey[700]!, Colors.transparent])),
              ),
            ),
            _buildAllStarsSection(
                screenWidth: screenWidth,
                screenHeight: screenHeight,
                change: false),
            SizedBox(height: screenHeight * 0.02),
          ]);
        }
      }
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.screenScaffoldGradient,
      ),
      child: ListView(
        controller: _homeScrollController,
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: contentChildren,
      ),
    );
  }

  Future<void> _openCreateEvent() async {
    await ref.read(subscriptionProvider.notifier).refreshSubscriptionPlan();
    if (!mounted) return;
    final hasActivePlan = ref.read(subscriptionProvider).hasActivePlan;
    if (hasActivePlan) {
      ref.read(preSelectedTalentIdProvider.notifier).state = null;
      ref.read(preSelectedTalentCategoryProvider.notifier).state = null;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const CreateEventStep1Screen(),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const ChoosePlanScreen(),
        ),
      );
    }
  }

  // Widget _buildCustomerHomeHero(double screenWidth, double screenHeight) {
  //   return Padding(
  //     padding: EdgeInsets.fromLTRB(
  //       screenWidth * 0.04,
  //       screenHeight * 0.02,
  //       screenWidth * 0.04,
  //       screenHeight * 0.03,
  //     ),
  //     child: Column(
  //       crossAxisAlignment: CrossAxisAlignment.start,
  //       children: [
  //         GradientColorize(
  //           child: Text(
  //             'Start by creating your event and bring people together.',
  //             style: AppFonts.fullBoldStyle(
  //               color: Colors.white,
  //               fontSize: screenWidth * 0.07,
  //               height: 1.15,
  //             ),
  //           ),
  //         ),
  //         SizedBox(height: screenHeight * 0.015),
  //         Text(
  //           'Plan, manage, and track everything in one place.',
  //           style: AppFonts.regularStyle(
  //             color: Colors.white,
  //             fontSize: screenWidth * 0.035,
  //             height: 1.5,
  //           ),
  //         ),
  //         SizedBox(height: screenHeight * 0.025),
  //         GestureDetector(
  //           onTap: _openCreateEvent,
  //           child: Container(
  //             width: double.infinity,
  //             height: 56,
  //             decoration: BoxDecoration(
  //               color: AppColors.rainbowAccent,
  //               borderRadius: BorderRadius.circular(50),
  //             ),
  //             alignment: Alignment.center,
  //             child: Row(
  //               mainAxisAlignment: MainAxisAlignment.center,
  //               children: [
  //                 Icon(
  //                   Icons.auto_awesome,
  //                   color: Colors.white,
  //                   size: screenWidth * 0.05,
  //                 ),
  //                 const SizedBox(width: 8),
  //                 Text(
  //                   'Create an event',
  //                   style: AppFonts.boldStyle(
  //                     color: Colors.white,
  //                     fontSize: screenWidth * 0.042,
  //                   ),
  //                 ),
  //               ],
  //             ),
  //           ),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  Widget _buildHeaderSection(double screenWidth, double screenHeight) {
    final eventsState = ref.watch(upcomingEventsProvider);
    final talentsState = ref.watch(homeTalentsProvider);
    final exploreFilter = ref.watch(homeExploreFilterProvider);
    final isCustomer =
        (HiveStorageService.getBusinessType() ?? _businessType ?? '')
                .toLowerCase() ==
            'customer';
    final publicEventsState = ref.watch(publicOrgEventsProvider);
    // Show shimmer for all sections until BOTH events and talents are loaded
    final bool isLoading = eventsState.isLoading ||
        talentsState.isLoading ||
        (isCustomer && publicEventsState.isLoading);

    return ClipRRect(
      child: Container(
        color: Colors.transparent,
        child: Column(
          children: [
            //if (isCustomer) _buildCustomerHomeHero(screenWidth, screenHeight),

            // Search Bar and Filter
            Padding(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.04,
                        vertical: screenHeight * 0.005,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black45,
                        // const Color(0xff474747),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search,
                            color: Colors.white60,
                            size: screenWidth * 0.06,
                          ),
                          SizedBox(width: screenWidth * 0.03),
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: Stack(
                                alignment: Alignment.centerRight,
                                children: [
                                  Stack(
                                    alignment: Alignment.centerLeft,
                                    children: [
                                      TextField(
                                        controller: _searchController,
                                        onChanged: (value) {
                                          setState(() {
                                            _searchQuery = value.trim();
                                          });
                                        },
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: screenWidth * 0.04,
                                        ),
                                        cursorColor: Colors.white,
                                        decoration:
                                            const InputDecoration.collapsed(
                                          hintText: '',
                                        ),
                                      ),
                                      if (_searchController.text.isEmpty)
                                        Row(
                                          children: [
                                            IgnorePointer(
                                              child: AnimatedSwitcher(
                                                duration: const Duration(
                                                    milliseconds: 400),
                                                transitionBuilder:
                                                    (child, animation) {
                                                  return SlideTransition(
                                                    position: Tween<Offset>(
                                                      begin:
                                                          const Offset(0, 0.5),
                                                      end: Offset.zero,
                                                    ).animate(animation),
                                                    child: FadeTransition(
                                                      opacity: animation,
                                                      child: child,
                                                    ),
                                                  );
                                                },
                                                child: Text(
                                                  _homeSearchHints[
                                                      _homeSearchHintIndex %
                                                          _homeSearchHints
                                                              .length],
                                                  key: ValueKey(
                                                      _homeSearchHintIndex),
                                                  style: TextStyle(
                                                    color: Colors.white60,
                                                    fontSize:
                                                        screenWidth * 0.04,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                  if (_searchQuery.isNotEmpty)
                                    IconButton(
                                      icon: Icon(
                                        Icons.close,
                                        color: Colors.white70,
                                        size: screenWidth * 0.05,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _searchController.clear();
                                          _searchQuery = '';
                                        });
                                        FocusScope.of(context).unfocus();
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(width: screenWidth * 0.03),
                  GestureDetector(
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        constraints: BoxConstraints(
                          minWidth: MediaQuery.of(context).size.width,
                          maxWidth: MediaQuery.of(context).size.width,
                        ),
                        builder: (context) => SizedBox(
                          height: MediaQuery.of(context).size.height * 0.72,
                          child: const FilterBottomSheet(),
                        ),
                      );
                    },
                    child: Container(
                      padding: EdgeInsets.all(screenWidth * 0.035),
                      decoration: BoxDecoration(
                        color: Color(0xff313133),
                        shape: BoxShape.circle,
                        border: (exploreFilter.eventTypeNames.isNotEmpty ||
                                exploreFilter.talentCategoryNames.isNotEmpty)
                            ? Border.all(
                                color: AppColors.rainbowAccent,
                                width: 1.5,
                              )
                            : null,
                      ),
                      child: Icon(
                        Icons.tune,
                        color: (exploreFilter.eventTypeNames.isNotEmpty ||
                                exploreFilter.talentCategoryNames.isNotEmpty)
                            ? AppColors.rainbowAccent
                            : Colors.white,
                        size: screenWidth * 0.06,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: screenHeight * 0.01),

            if (_searchQuery.isEmpty) ...[
              if (isCustomer) ...[
                if (isLoading)
                  _buildRecentPublicEventsShimmer(screenWidth)
                else if (publicEventsState.events.isNotEmpty)
                  _buildRecentPublicEventsSection(screenWidth),
                if (isLoading || publicEventsState.events.isNotEmpty)
                  SizedBox(height: screenHeight * 0.02),
              ],
              // Upcoming Events Section - show shimmer if either events or talents are loading
              if (isLoading)
                _buildUpcomingEventsShimmer(screenWidth, screenHeight)
              else if (eventsState.events.isNotEmpty)
                _buildUpcomingEventsSection(screenWidth, screenHeight),
              // SizedBox(height: screenHeight * 0.01),
              isLoading
                  ? Align(
                      alignment: AlignmentGeometry.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.04),
                        child: ShimmerWidget.rectangular(
                          height: screenHeight * 0.025,
                          width: screenWidth * 0.4,
                        ),
                      ),
                    )
                  : Row(
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: screenWidth * 0.04),
                          child: Text(
                            'Popular Categories',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.04,
                              fontWeight: FontWeight.bold,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ),
                      ],
                    ),

              SizedBox(height: screenHeight * 0.01),

              // Category Chips - only show if not loading
              if (!isLoading)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      alignment: WrapAlignment.start,
                      crossAxisAlignment: WrapCrossAlignment.start,
                      textDirection: TextDirection.ltr,
                      spacing: screenWidth * 0.02,
                      runSpacing: screenHeight * 0.01,
                      children: talentsState.categories.map<Widget>((category) {
                        final String name = category['name'] ?? 'Category';
                        final bool isSelected =
                            exploreFilter.talentCategoryNames.contains(name);
                        void toggle() => ref
                            .read(homeExploreFilterProvider.notifier)
                            .toggleTalentCategory(name);
                        return GestureDetector(
                          onTap: toggle,
                          child: _buildCategoryChip(
                            name,
                            screenWidth,
                            isSelected: isSelected,
                            onTap: toggle,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),

              // Applied event types from filter — label + selected chips only (X clears)
              if (!isLoading && exploreFilter.eventTypeNames.isNotEmpty) ...[
                Padding(
                  padding: EdgeInsets.all(screenHeight * 0.02),
                  child: Container(
                    height: 1.5,
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            colors: [Colors.grey[700]!, Colors.transparent])),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Events',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.04,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ),
                ),
                SizedBox(height: screenHeight * 0.01),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      alignment: WrapAlignment.start,
                      crossAxisAlignment: WrapCrossAlignment.start,
                      spacing: screenWidth * 0.02,
                      runSpacing: screenHeight * 0.01,
                      children: (List<String>.from(exploreFilter.eventTypeNames)
                            ..sort())
                          .map<Widget>((name) {
                        void remove() => ref
                            .read(homeExploreFilterProvider.notifier)
                            .removeEventTypeName(name);
                        return GestureDetector(
                          onTap: remove,
                          child: _buildCategoryChip(
                            name,
                            screenWidth,
                            isSelected: true,
                            onTap: remove,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ]

            // SizedBox(height: screenHeight * 0.02),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip(String label, double screenWidth,
      {required bool isSelected, required void Function() onTap}) {
    return SelectableChip(
      label: label,
      isSelected: isSelected,
      onTap: onTap,
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.03,
        vertical: screenWidth * 0.02,
      ),
      trailing: isSelected
          ? const Icon(
              Icons.cancel,
              color: Color(0xFF9E9E9E),
              size: 16,
            )
          : null,
    );
  }

  Widget _buildSection({
    required String title,
    int? totalCount,
    required List<Map<String, dynamic>> talents,
    required double screenWidth,
    required double screenHeight,
    required VoidCallback onSeeAllPressed,
    bool showSeeAllCard = false,
  }) {
    final count = totalCount ?? talents.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onSeeAllPressed,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '$title ($count)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: screenWidth * 0.04,
                      fontWeight: FontWeight.bold,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.white,
                  size: screenWidth * 0.07,
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: screenHeight * 0.015),
        SizedBox(
          height: screenWidth * 0.28 + 62,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            itemCount: talents.length + (showSeeAllCard ? 1 : 0),
            itemBuilder: (context, index) {
              if (showSeeAllCard && index == talents.length) {
                return GestureDetector(
                  onTap: onSeeAllPressed,
                  child: Container(
                    width: screenWidth * 0.2,
                    margin: EdgeInsets.only(right: screenWidth * 0.04),
                    decoration: BoxDecoration(
                      color: Colors.grey[900],
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Center(
                      child: Text(
                        'See all',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.035,
                          fontWeight: FontWeight.w600,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                  ),
                );
              }

              final talent = talents[index];
              return _buildCompactTalentCard(talent, screenWidth, screenHeight);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMostLovedSection({
    required String title,
    required int totalCount,
    required List<Map<String, dynamic>> talents,
    required double screenWidth,
    required double screenHeight,
    required VoidCallback onSeeAllPressed,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '$title ($totalCount)',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: screenWidth * 0.04,
                    fontWeight: FontWeight.bold,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
              ),
              GestureDetector(
                onTap: onSeeAllPressed,
                child: Text(
                  'View all',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: screenWidth * 0.035,
                    fontWeight: FontWeight.w600,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: screenHeight * 0.015),
        ...talents.map(
          (talent) => Padding(
            padding: EdgeInsets.fromLTRB(
              screenWidth * 0.04,
              0,
              screenWidth * 0.04,
              screenHeight * 0.015,
            ),
            child: _buildMostLovedTalentCard(talent, screenWidth, screenHeight),
          ),
        ),
      ],
    );
  }

  Widget _buildShimmerSectionHeader(double screenWidth,
      {double widthFactor = 0.35}) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
      child: shimmerLine(
        width: screenWidth * widthFactor,
        height: screenWidth * 0.05,
        borderRadius: 12,
      ),
    );
  }

  Widget _buildShimmerHorizontalList(double screenWidth, double screenHeight) {
    return SizedBox(
      height: screenWidth * 0.32 +
          screenWidth * 0.12, // Image (1:1) + text space below
      child: ListView.separated(
        padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          return SizedBox(
            width: screenWidth * 0.32, // Matches card width
            child: const TalentCardShimmer(),
          );
        },
        separatorBuilder: (_, __) => SizedBox(width: screenWidth * 0.04),
        itemCount: 3,
      ),
    );
  }

  Widget _buildShimmerGrid(double screenWidth, double screenHeight) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 6,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: screenWidth * 0.04,
          mainAxisSpacing: screenHeight * 0.02,
          childAspectRatio: 0.75,
        ),
        itemBuilder: (context, index) {
          return TalentListingSchimmer(screenWidth: screenWidth);
        },
      ),
    );
  }

  Widget _buildAllStarsSection(
      {required double screenWidth,
      required double screenHeight,
      List<Map<String, dynamic>>? talentsOverride,
      required bool change}) {
    final talentsState = ref.read(homeTalentsProvider);
    final List<Map<String, dynamic>> sourceTalents = talentsOverride ??
        talentsState.talents.map((talent) => talent.toMap()).toList();

    final isTablet = screenWidth > 600;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header
        Padding(
          padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
          child: Text(
            change ? 'Search Results' : 'All Stars',
            style: TextStyle(
              color: Colors.white,
              fontSize: screenWidth * 0.05,
              fontWeight: FontWeight.bold,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ),

        // SizedBox(height: screenHeight * 0.015),

        // Grid of all talents
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isTablet ? 3 : 2,
              crossAxisSpacing:
                  isTablet ? screenWidth * 0.02 : screenWidth * 0.03,
              mainAxisSpacing:
                  isTablet ? screenWidth * 0.02 : screenWidth * 0.03,
              childAspectRatio: isTablet ? 0.7 : 0.65,
            ),
            itemCount: sourceTalents.length,
            itemBuilder: (context, index) {
              final talent = sourceTalents[index];
              return TalentCard(
                  talent: TalentModel.fromJson(talent, 0),
                  screenWidth: screenWidth,
                  screenHeight: screenHeight);
            },
          ),
        ),
      ],
    );
  }

  /// Filter talents by selected category names
  List<Map<String, dynamic>> _filterTalentsBySelectedCategories(
    List<Map<String, dynamic>> talents,
    Set<String> selectedCategories,
  ) {
    if (selectedCategories.isEmpty) return talents;

    return talents.where((talent) {
      final dynamic categoryNames = talent['categorynames'];
      if (categoryNames is! List) return false;

      for (final cat in categoryNames) {
        if (cat is Map && cat['name'] != null) {
          final String name = cat['name'].toString();
          if (selectedCategories.contains(name)) {
            return true;
          }
        }
      }
      return false;
    }).toList();
  }

  List<Map<String, dynamic>> _filterTalentsByEventTypes(
    List<Map<String, dynamic>> talents,
    Set<String> eventTypeNames,
  ) {
    if (eventTypeNames.isEmpty) return talents;

    return talents.where((talent) {
      final raw = talent['available_events'];
      if (raw is! List) return false;
      for (final item in raw) {
        if (item is Map) {
          final n = (item['name'] ?? '').toString().trim();
          if (n.isNotEmpty && eventTypeNames.contains(n)) return true;
        }
      }
      return false;
    }).toList();
  }

  /// Intent-based search:
  /// ranks by event/category/name token matches + synonym expansion.
  List<Map<String, dynamic>> _filterTalentsBySearchQuery(
      String query, List<Map<String, dynamic>> talents) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return talents;

    // 1) primary list: direct product name search (startsWith, then contains)
    final List<Map<String, dynamic>> lexical = [];
    final Set<dynamic> lexicalIds = <dynamic>{};
    for (final t in talents) {
      final name = (t['name'] ?? '').toString().toLowerCase();
      if (name.isEmpty) continue;

      int rank = 999;
      if (name.startsWith(q)) {
        rank = 0;
      } else if (name.contains(q)) {
        rank = 1;
      }
      if (rank == 999) continue;

      final copy = Map<String, dynamic>.from(t);
      copy['__lex_rank'] = rank;
      lexical.add(copy);
      lexicalIds.add(copy['id'] ?? copy.hashCode);
    }

    lexical.sort((a, b) {
      final ra = (a['__lex_rank'] as int?) ?? 99;
      final rb = (b['__lex_rank'] as int?) ?? 99;
      if (ra != rb) return ra.compareTo(rb);
      final na = (a['name'] ?? '').toString().toLowerCase();
      final nb = (b['name'] ?? '').toString().toLowerCase();
      return na.compareTo(nb);
    });

    // 2) secondary list: intent/ML-style search (excluding primary results)
    final queryTokens = _tokenizeText(query);
    if (queryTokens.isEmpty) return lexical;
    final expandedQuery = _expandIntentTokens(queryTokens);

    final List<Map<String, dynamic>> semantic = [];
    for (final t in talents) {
      final talent = Map<String, dynamic>.from(t);
      final id = talent['id'] ?? talent.hashCode;
      if (lexicalIds.contains(id)) continue;
      final score =
          _scoreTalentForIntentSearch(talent, queryTokens, expandedQuery);
      if (score <= 0) continue;
      talent['__search_score'] = score;
      semantic.add(talent);
    }

    semantic.sort((a, b) {
      final sa = (a['__search_score'] as int?) ?? 0;
      final sb = (b['__search_score'] as int?) ?? 0;
      if (sa != sb) return sb.compareTo(sa);
      final na = (a['name'] ?? '').toString().toLowerCase();
      final nb = (b['name'] ?? '').toString().toLowerCase();
      return na.compareTo(nb);
    });

    return [...lexical, ...semantic];
  }

  Set<String> _expandIntentTokens(Set<String> queryTokens) {
    final expanded = <String>{...queryTokens};
    for (final q in queryTokens) {
      // Exact-key synonym expansion
      expanded.addAll(_intentSynonymMap[q] ?? const <String>[]);

      // Prefix-key synonym expansion (e.g. "wed" -> "wedding" -> "marriage")
      if (q.length >= 3) {
        for (final entry in _intentSynonymMap.entries) {
          if (entry.key.startsWith(q)) {
            expanded.add(entry.key);
            expanded.addAll(entry.value);
          }
        }
      }
    }
    print(expanded.toString());
    return expanded;
  }

  static const Map<String, List<String>> _intentSynonymMap = {
    'wedding': ['marriage'],
    'marriage': ['wedding'],
    'host': ['mc', 'anchor', 'emcee'],
    'cinema': ['comedian', 'actor', 'film'],
    'anchor': ['mc', 'host', 'speech'],
    'mc': ['host', 'anchor', 'emcee'],
    'comedian': ['comedy'],
    'comedy': ['comedian'],
    'music': ['musician', 'singer', 'band'],
    'musician': ['music', 'singer', 'band'],
    'singer': ['music'],
    'dancers': ['actors', 'actresses', 'actress', 'music'],
    'actor': ['film', 'movie', 'cinema', 'dancers', 'dance', 'dancer'],
    'film': ['actor', 'cinema', 'actors', 'actress', 'actresses'],
    'shop': ['opening'],
    'opening': ['shop'],
    'birthday': ['party', 'celebration', 'bday'],
    'bday': ['birthday', 'party', 'celebration'],
    'party': ['birthday', 'celebration'],
    'celebration': ['birthday', 'party'],
  };

  int _scoreTalentForIntentSearch(
    Map<String, dynamic> talent,
    Set<String> queryTokens,
    Set<String> expandedQuery,
  ) {
    final eventTokens = _extractTalentEventTokens(talent);
    final categoryTokens = _extractTalentCategoryTokens(talent);
    final nameTokens = _tokenizeText((talent['name'] ?? '').toString());

    int score = 0;

    for (final token in queryTokens) {
      if (eventTokens.contains(token)) score += 6;
      if (categoryTokens.contains(token)) score += 6;
      if (nameTokens.contains(token)) score += 2;

      // Partial token intent match (e.g. "come" -> "comedian"/"comedy")
      if (_hasPrefixTokenMatch(eventTokens, token)) score += 3;
      if (_hasPrefixTokenMatch(categoryTokens, token)) score += 3;
      if (_hasPrefixTokenMatch(nameTokens, token)) score += 1;
    }
    for (final token in expandedQuery) {
      if (!queryTokens.contains(token) && eventTokens.contains(token)) {
        score += 4;
      }
      if (!queryTokens.contains(token) && categoryTokens.contains(token)) {
        score += 4;
      }
      if (!queryTokens.contains(token) && nameTokens.contains(token)) {
        score += 1;
      }
    }

    return score;
  }

  bool _hasPrefixTokenMatch(Set<String> corpus, String queryToken) {
    final q = queryToken.trim().toLowerCase();
    if (q.length < 3) return false;
    for (final token in corpus) {
      if (token.startsWith(q)) return true;
    }
    return false;
  }

  Set<String> _extractTalentEventTokens(Map<String, dynamic> talent) {
    final out = <String>{};
    final raw = talent['available_events'];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          out.addAll(_tokenizeText((item['name'] ?? '').toString()));
        }
      }
    }
    return out;
  }

  Set<String> _extractTalentCategoryTokens(Map<String, dynamic> talent) {
    final out = <String>{};
    final keys = ['categorynames', 'categories', 'parentcategories'];
    for (final key in keys) {
      final raw = talent[key];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map) {
            final val = item['name'] ?? item['categories'] ?? '';
            out.addAll(_tokenizeText(val.toString()));
          } else {
            out.addAll(_tokenizeText(item.toString()));
          }
        }
      }
    }
    return out;
  }

  Set<String> _tokenizeText(String input) {
    return input
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((e) => e.trim().isNotEmpty)
        .where((e) => !_searchStopWords.contains(e))
        .toSet();
  }

  static const Set<String> _searchStopWords = <String>{
    'i',
    'me',
    'my',
    'we',
    'our',
    'need',
    'needs',
    'want',
    'wants',
    'for',
    'to',
    'a',
    'an',
    'the',
    'talent',
    'please',
  };

  /// Return talents sorted by like_count descending
  List<Map<String, dynamic>> _getTalentsSortedByLikes(
      List<Map<String, dynamic>> talents) {
    final List<Map<String, dynamic>> list =
        List<Map<String, dynamic>>.from(talents);

    int _parseLikes(dynamic value) {
      if (value is int) return value;
      return int.tryParse(value?.toString() ?? '') ?? 0;
    }

    list.sort((a, b) {
      final int likesB = _parseLikes(b['like_count']);
      final int likesA = _parseLikes(a['like_count']);
      return likesB.compareTo(likesA); // descending
    });

    return list;
  }

  /// Return talents sorted by "hot rating" descending
  /// Uses same basic logic as TalentDetailScreen._calculateHotRating:
  /// more available_events -> higher hot rating.
  List<Map<String, dynamic>> _getTalentsSortedByHotRating(
      List<Map<String, dynamic>> talents) {
    final List<Map<String, dynamic>> list =
        List<Map<String, dynamic>>.from(talents);

    double _calculateHot(Map<String, dynamic> talent) {
      final dynamic eventsRaw = talent['available_events'];
      if (eventsRaw is List) {
        final int len = eventsRaw.length;
        if (len > 5) return 80.0;
        return len * 16.0;
      }
      return 50.0;
    }

    list.sort((a, b) {
      final double hotB = _calculateHot(b);
      final double hotA = _calculateHot(a);
      return hotB.compareTo(hotA); // descending
    });

    return list;
  }

  Widget _buildTalentCard(
      dynamic talent, double screenWidth, double screenHeight) {
    final name = talent['name'] ?? 'Unknown';
    final category = _getCategory(talent);
    final likeCount = (talent['like_count'] is int)
        ? talent['like_count'] as int
        : int.tryParse('${talent['like_count']}') ?? 90;

    // Get first image from assets
    String? imageUrl;
    if (talent['assets'] != null && talent['assets'] is List) {
      final assets = talent['assets'] as List;
      if (assets.isNotEmpty && assets[0]['image_source'] != null) {
        imageUrl = assets[0]['image_source'];
      }
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TalentDetailScreen(
              talentId: talent['id'],
            ),
          ),
        );
      },
      child: Container(
        width: screenWidth * 0.4,
        // margin: EdgeInsets.only(right: screenWidth * 0.03),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.grey[900]?.withOpacity(0.3),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Background image
              imageUrl != null
                  ? Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Image.asset(
                          'assets/images/placeholder.png',
                          fit: BoxFit.cover,
                        );
                      },
                    )
                  : Image.asset(
                      'assets/images/placeholder.png',
                      fit: BoxFit.cover,
                    ),

              // Gradient overlay
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: screenHeight * 0.12,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.8),
                      ],
                    ),
                  ),
                ),
              ),

              // Like badge
              Positioned(
                top: screenHeight * 0.01,
                right: screenWidth * 0.02,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.02,
                    vertical: screenHeight * 0.005,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/images/likecount.png',
                        scale: 3,
                        color: Colors.red,
                      ),
                      SizedBox(width: screenWidth * 0.01),
                      Text(
                        likeCount.toString(),
                        style: TextStyle(
                          color: Colors.red,
                          fontSize: screenWidth * 0.03,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ],
                  ),
                ),
              ),

              // Talent info
              Positioned(
                bottom: screenHeight * 0.015,
                left: screenWidth * 0.03,
                right: screenWidth * 0.03,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.04,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    SizedBox(height: screenHeight * 0.003),
                    Text(
                      category,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: screenWidth * 0.032,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: const TextScaler.linear(1.0),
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

  Widget _buildCompactTalentCard(
      dynamic talent, double screenWidth, double screenHeight) {
    final name = talent['name'] ?? 'Unknown';
    final category = _getRolesLabel(talent);
    final likeCount = _parseLikeCount(talent);
    final imageUrl = _talentImageUrl(talent);
    final avatarSize = screenWidth * 0.28;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TalentDetailScreen(
              talentId: talent['id'],
            ),
          ),
        );
      },
      child: Container(
        width: avatarSize + 8,
        margin: EdgeInsets.only(right: screenWidth * 0.04),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: avatarSize,
              height: avatarSize,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  ClipOval(
                    child: imageUrl != null
                        ? Image.network(
                            imageUrl,
                            width: avatarSize,
                            height: avatarSize,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Image.asset(
                                'assets/images/placeholder.png',
                                width: avatarSize,
                                height: avatarSize,
                                fit: BoxFit.cover,
                              );
                            },
                          )
                        : Image.asset(
                            'assets/images/placeholder.png',
                            width: avatarSize,
                            height: avatarSize,
                            fit: BoxFit.cover,
                          ),
                  ),
                  Positioned(
                    top: 0,
                    right: -2,
                    child: _heartBadge(likeCount, screenWidth, compact: true),
                  ),
                ],
              ),
            ),
            SizedBox(height: screenHeight * 0.008),
            Text(
              '$name ✨',
              style: TextStyle(
                color: Colors.white,
                fontSize: screenWidth * 0.032,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              textScaler: const TextScaler.linear(1.0),
            ),
            Text(
              category,
              style: TextStyle(
                color: Colors.white54,
                fontSize: screenWidth * 0.026,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              textScaler: const TextScaler.linear(1.0),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMostLovedTalentCard(
      dynamic talent, double screenWidth, double screenHeight) {
    final name = talent['name'] ?? 'Unknown';
    final category = _getRolesLabel(talent);
    final likeCount = _parseLikeCount(talent);
    final imageUrl = _talentImageUrl(talent);
    final cardHeight = screenWidth * 0.52;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TalentDetailScreen(
              talentId: talent['id'],
            ),
          ),
        );
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          width: double.infinity,
          height: cardHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              imageUrl != null
                  ? Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Image.asset(
                          'assets/images/placeholder.png',
                          fit: BoxFit.cover,
                        );
                      },
                    )
                  : Image.asset(
                      'assets/images/placeholder.png',
                      fit: BoxFit.cover,
                    ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: cardHeight * 0.45,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.85),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: _heartBadge(likeCount, screenWidth),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$name ✨',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.042,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      category,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: screenWidth * 0.032,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: const TextScaler.linear(1.0),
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

  Widget _heartBadge(int likeCount, double screenWidth,
      {bool compact = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: const Color(0xE6121212),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.favorite,
            color: const Color(0xFFE53935),
            size: compact ? 11 : 13,
          ),
          const SizedBox(width: 4),
          Text(
            '$likeCount',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? screenWidth * 0.026 : screenWidth * 0.03,
              fontWeight: FontWeight.w600,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ],
      ),
    );
  }

  int _parseLikeCount(dynamic talent) {
    final value = talent['like_count'];
    if (value is int) return value;
    return int.tryParse('${value ?? ''}') ?? 0;
  }

  String? _talentImageUrl(dynamic talent) {
    if (talent['assets'] != null && talent['assets'] is List) {
      final assets = talent['assets'] as List;
      if (assets.isNotEmpty && assets[0]['image_source'] != null) {
        return assets[0]['image_source'] as String?;
      }
    }
    return null;
  }

  String _getRolesLabel(dynamic talent) {
    if (talent['categorynames'] is List) {
      final names = (talent['categorynames'] as List)
          .map((cat) {
            if (cat is Map && cat['name'] != null)
              return cat['name'].toString();
            return '';
          })
          .where((name) => name.isNotEmpty)
          .take(2)
          .toList();
      if (names.isNotEmpty) return names.join(' | ');
    }
    return _getCategory(talent);
  }

  String _getCategory(dynamic talent) {
    if (talent['categorynames'] != null && talent['categorynames'] is List) {
      final categories = talent['categorynames'] as List;
      if (categories.isNotEmpty && categories[0]['name'] != null) {
        return categories[0]['name'];
      }
    }
    return 'Host';
  }

  Widget _buildRecentPublicEventsSection(double screenWidth) {
    final publicState = ref.watch(publicOrgEventsProvider);
    final events = publicState.events;
    if (events.isEmpty) return const SizedBox.shrink();

    final cardWidth = orgEventCarouselCardWidth(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
          child: Text(
            'Recent events',
            style: TextStyle(
              color: Colors.white,
              fontSize: screenWidth * 0.04,
              fontWeight: FontWeight.bold,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: cardWidth * (9 / 16),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            itemCount: events.length,
            separatorBuilder: (_, __) => SizedBox(width: screenWidth * 0.03),
            itemBuilder: (context, index) {
              final event = events[index];
              final eventId = parseOrgEventId(event.id);
              return UserOrgEventCard(
                event: event,
                width: cardWidth,
                onTap: eventId == null
                    ? null
                    : () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                UserOrgEventDetailScreen(eventId: eventId),
                          ),
                        );
                      },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRecentPublicEventsShimmer(double screenWidth) {
    final cardWidth = orgEventCarouselCardWidth(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
          child: ShimmerWidget.rectangular(
            height: screenWidth * 0.06,
            width: screenWidth * 0.4,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: cardWidth * (9 / 16),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            itemCount: 3,
            separatorBuilder: (_, __) => SizedBox(width: screenWidth * 0.03),
            itemBuilder: (_, __) => ShimmerWidget.rectangular(
              height: cardWidth * (9 / 16),
              width: cardWidth,
              borderRadius: 16,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUpcomingEventsSection(double screenWidth, double screenHeight) {
    final eventsState = ref.watch(upcomingEventsProvider);
    final exploreFilter = ref.watch(homeExploreFilterProvider);
    // Filter out events where ALL talents are declined / not interested.
    var visibleEvents = eventsState.events.where((eventGroup) {
      final talents =
          eventGroup['talents'] as List<Map<String, dynamic>>? ?? const [];
      if (talents.isEmpty) return false;
      // Keep the event if at least one talent is not in a "not interested" / "declined" state.
      final hasActiveTalent = talents.any((t) {
        final status = (t['status'] as String?)?.toLowerCase().trim() ?? '';
        return status != 'not interested' && status != 'declined';
      });
      return hasActiveTalent;
    }).toList();

    if (exploreFilter.eventTypeNames.isNotEmpty) {
      visibleEvents = visibleEvents.where((eventGroup) {
        final ed = eventGroup['event_data'];
        if (ed is! Map) return false;
        final name = (ed['event_categories_name'] ?? '').toString().trim();
        return exploreFilter.eventTypeNames.contains(name);
      }).toList();
    }

    // If there are no visible events after filtering, hide the entire section
    // (including the "Upcoming event" label).
    if (visibleEvents.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
          child: Text(
            'Upcoming event',
            style: TextStyle(
              color: Colors.white,
              fontSize: screenWidth * 0.06,
              fontWeight: FontWeight.w600,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ),
        SizedBox(height: screenHeight * 0.01),
        SizedBox(
          height: screenWidth * 0.62 * (9 / 16), // 16:9 aspect ratio
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            itemCount: visibleEvents.length,
            itemBuilder: (context, index) {
              return _buildEventCard(
                visibleEvents[index],
                screenWidth,
                screenHeight,
                index,
              );
            },
          ),
        ),
        // SizedBox(height: screenHeight * 0.02),
      ],
    );
  }

  Widget _buildEventCard(Map<String, dynamic> eventData, double screenWidth,
      double screenHeight, int index) {
    final event = eventData['event_data'];
    final talents = eventData['talents'] as List<Map<String, dynamic>>;

    final String eventName = event['user_event_name'] ?? 'Event';
    final String eventDateStr = event['event_date'] ?? '';

    // Parse event details from forms
    String eventTime = '';
    String eventLocation = '';
    if (event['forms'] != null &&
        event['forms'] is List &&
        (event['forms'] as List).isNotEmpty) {
      final forms = event['forms'][0];
      eventTime = forms['event_time'] ?? '';
      eventLocation = forms['address'] ?? '';

      // Extract city and state from address
      if (eventLocation.isNotEmpty) {
        final parts = eventLocation.split(',');
        if (parts.length >= 2) {
          eventLocation =
              '${parts[parts.length - 2].trim()}, ${parts[parts.length - 1].trim()}';
        }
      }
    }

    // Format date
    String formattedDate = '';
    if (eventDateStr.isNotEmpty) {
      try {
        final eventDate = DateTime.parse(eventDateStr);
        formattedDate =
            '${eventDate.day.toString().padLeft(2, '0')}-${eventDate.month.toString().padLeft(2, '0')}-${eventDate.year}';
      } catch (e) {
        formattedDate = eventDateStr;
      }
    }

    // Calculate days left
    int daysLeft = 0;
    if (eventDateStr.isNotEmpty) {
      try {
        final eventDate = DateTime.parse(eventDateStr);
        final now = DateTime.now();
        daysLeft = eventDate.difference(now).inDays;
      } catch (e) {
        print('Error calculating days left: $e');
      }
    }

    // Helper function to get talent image URL
    String? _getTalentImageUrl(int index) {
      if (index >= talents.length) return null;
      final talent = talents[index];
      if (talent['assets'] != null && talent['assets'] is List) {
        final assets = talent['assets'] as List;
        if (assets.isNotEmpty && assets[0]['image_source'] != null) {
          return assets[0]['image_source'];
        }
      }
      return null;
    }

    final int visibleTalents = talents.length > 2 ? 2 : talents.length;
    final double avatarDiameter = screenWidth * 0.08;
    final double avatarSpacing = screenWidth * 0.055;
    final double avatarsWidth = talents.length > 2
        ? avatarDiameter +
            avatarSpacing +
            avatarDiameter * 0.7 +
            avatarSpacing * 0.5
        : visibleTalents <= 1
            ? avatarDiameter
            : avatarDiameter + (visibleTalents - 1) * avatarSpacing;

    return GestureDetector(
      onTap: () {
        // Navigate to event detail screen
        final dynamic idDynamic = event['event_id'];
        int? eventId;
        if (idDynamic is int) {
          eventId = idDynamic;
        } else if (idDynamic is String) {
          eventId = int.tryParse(idDynamic);
        }
        if (eventId == null) return;

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => EventDetailScreen(
              eventId: eventId!,
            ),
          ),
        );
      },
      child: Container(
        width: screenWidth * 0.55,
        margin: EdgeInsets.only(right: screenWidth * 0.02),
        child: Stack(
          children: [
            // Background image - alternate between events.png and events_2.png
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset(
                index % 2 == 0
                    ? 'assets/images/events.png'
                    : 'assets/images/events_2.png',
                width: screenWidth * 0.55,
                height: screenWidth * 0.55 * (9 / 16),
                fit: BoxFit.cover,
              ),
            ),
            // Event details overlay
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.all(screenWidth * 0.025),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Talent profile images
                          Row(
                            mainAxisSize: MainAxisSize.max,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              SizedBox(
                                height: avatarDiameter,
                                width: avatarsWidth,
                                child: Stack(
                                  children: [
                                    // Show first 2 profile images
                                    for (int i = 0; i < visibleTalents; i++)
                                      Positioned(
                                        left: i * screenWidth * 0.055,
                                        child: ProfileImageWidget(
                                          imageUrl: _getTalentImageUrl(i),
                                          size: screenWidth * 0.08,
                                          borderColor: Colors.white,
                                          borderWidth: 1.5,
                                        ),
                                      ),
                                    // Show +N indicator if more than 2 talents
                                    if (talents.length > 2)
                                      Positioned(
                                        left: 2 * screenWidth * 0.055 +
                                            (screenWidth * 0.08 -
                                                    screenWidth * 0.08 * 0.7) /
                                                2,
                                        top: (screenWidth * 0.08 -
                                                screenWidth * 0.08 * 0.7) /
                                            2,
                                        child: Container(
                                          width: screenWidth * 0.08 * 0.7,
                                          height: screenWidth * 0.08 * 0.7,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: LinearGradient(
                                              colors: [
                                                Color(0xFF0014E6),
                                                Color(0xFF000B80),
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ),
                                            border: Border.all(
                                              color: Colors.transparent,
                                              width: 2,
                                            ),
                                          ),
                                          child: Center(
                                            child: Text(
                                              '+${talents.length - 2}',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: screenWidth * 0.025,
                                                fontWeight: FontWeight.bold,
                                              ),
                                              textScaler:
                                                  const TextScaler.linear(1.0),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              // Days left
                              Flexible(
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: screenWidth * 0.03,
                                    vertical: screenWidth * 0.015,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: AppColors.rainbowGradient,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    daysLeft == 0
                                        ? 'Today'
                                        : daysLeft == 1
                                            ? 'Tomorrow'
                                            : '$daysLeft days left',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: screenWidth * 0.03,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: screenWidth * 0.025),
                          // Event name
                          SizedBox(
                            width: constraints.maxWidth,
                            child: Text(
                              eventName,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenWidth * 0.042,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: const TextScaler.linear(1.0),
                            ),
                          ),
                          SizedBox(height: screenWidth * 0.012),
                          // Event date and time
                          Row(
                            children: [
                              Icon(
                                Icons.calendar_today,
                                color: Colors.white70,
                                size: screenWidth * 0.028,
                              ),
                              SizedBox(width: screenWidth * 0.01),
                              Expanded(
                                child: Text(
                                  '$formattedDate | $eventTime',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: screenWidth * 0.025,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: screenWidth * 0.008),
                          // Event location
                          Row(
                            children: [
                              Icon(
                                Icons.location_on,
                                color: Colors.white70,
                                size: screenWidth * 0.028,
                              ),
                              SizedBox(width: screenWidth * 0.01),
                              Expanded(
                                child: Text(
                                  eventLocation,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: screenWidth * 0.025,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ),
                            ],
                          ),
                        ],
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

  Widget _buildUpcomingEventsShimmer(double screenWidth, double screenHeight) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
          child: ShimmerWidget.rectangular(
            height: screenHeight * 0.025,
            width: screenWidth * 0.4,
          ),
        ),
        SizedBox(height: screenHeight * 0.015),
        SizedBox(
          height: screenWidth * 0.62 * (9 / 16), // 16:9 aspect ratio
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            itemCount: 2,
            itemBuilder: (context, index) {
              return Container(
                width: screenWidth * 0.62,
                margin: EdgeInsets.only(right: screenWidth * 0.04),
                child: ShimmerWidget.rectangular(
                  height: screenWidth * 0.62 * (9 / 16), // 16:9 aspect ratio
                  borderRadius: 20,
                ),
              );
            },
          ),
        ),
        SizedBox(height: screenHeight * 0.02),
      ],
    );
  }
}
