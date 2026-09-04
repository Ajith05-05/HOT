import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/models/talent_profile_extended_data.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/screens/events/event_edit_review_bottom_sheet.dart';
import 'package:house_of_talent/screens/events/review_event_details_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class TalentSelectionScreen extends ConsumerStatefulWidget {
  final List<Map<String, dynamic>> talents;
  final String eventName;
  final int eventCategoryId;
  final String eventCategoryName;
  final String eventDate;
  final Map<String, dynamic> eventDetails;
  final Set<int> initialSelectedTalentIds;
  final Set<int> lockedTalentIds;

  const TalentSelectionScreen({
    super.key,
    required this.talents,
    required this.eventName,
    required this.eventCategoryId,
    required this.eventCategoryName,
    required this.eventDate,
    required this.eventDetails,
    this.initialSelectedTalentIds = const <int>{},
    this.lockedTalentIds = const <int>{},
  });

  @override
  ConsumerState<TalentSelectionScreen> createState() =>
      _TalentSelectionScreenState();
}

class _TalentSelectionScreenState extends ConsumerState<TalentSelectionScreen> {
  final Set<int> _selectedTalentIds = {};
  late List<Map<String, dynamic>> _talents;
  late String _eventName;
  late int _eventCategoryId;
  late String _eventCategoryName;
  late String _eventDate;
  late Map<String, dynamic> _eventDetails;

  @override
  void initState() {
    super.initState();
    _talents = List<Map<String, dynamic>>.from(widget.talents);
    _eventName = widget.eventName;
    _eventCategoryId = widget.eventCategoryId;
    _eventCategoryName = widget.eventCategoryName;
    _eventDate = widget.eventDate;
    _eventDetails = Map<String, dynamic>.from(widget.eventDetails);
    _selectedTalentIds.addAll(widget.initialSelectedTalentIds);
    // Refresh subscription plan when entering talent selection
    Future.microtask(() {
      ref.read(subscriptionProvider.notifier).refreshSubscriptionPlan();
    });
  }

  List<Map<String, dynamic>> _getSelectedTalentsList() {
    if (_selectedTalentIds.isEmpty) return [];
    return _talents
        .where((talent) => _selectedTalentIds.contains(talent['id']))
        .toList();
  }

  void _navigateToReview() {
    if (_selectedTalentIds.isEmpty) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Please select at least one talent'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReviewEventDetailsScreen(
          eventName: _eventName,
          eventCategoryId: _eventCategoryId,
          eventCategoryName: _eventCategoryName,
          eventDate: _eventDate,
          eventDetails: _eventDetails,
          selectedTalents: _getSelectedTalentsList(),
        ),
      ),
    );
  }

  void _openEditSheet() {
    EventEditReviewBottomSheet.show(
      context: context,
      eventName: _eventName,
      eventCategoryId: _eventCategoryId,
      eventCategoryName: _eventCategoryName,
      eventDate: _eventDate,
      eventDetails: _eventDetails,
      onSaved: _handleEventUpdated,
    );
  }

  void _handleEventUpdated({
    required String eventName,
    required int eventCategoryId,
    required String eventCategoryName,
    required String eventDate,
    required Map<String, dynamic> eventDetails,
    required List<Map<String, dynamic>> talents,
  }) {
    setState(() {
      _eventName = eventName;
      _eventCategoryId = eventCategoryId;
      _eventCategoryName = eventCategoryName;
      _eventDate = eventDate;
      _eventDetails = Map<String, dynamic>.from(eventDetails);
      _talents = List<Map<String, dynamic>>.from(talents);
      _selectedTalentIds.removeWhere(
        (id) => !_talents.any((t) => t['id'] == id),
      );
      if (_talents.isEmpty) {
        _selectedTalentIds.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: EdgeInsets.only(
                  left: screenWidth * 0.04,
                  right: screenWidth * 0.04,
                  top: screenWidth * 0.04,
                  bottom: screenWidth * 0.02,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: EdgeInsets.all(screenWidth * 0.03),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1B1B1D),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.chevron_left,
                          color: Color(0xFFE8E8E8),
                          size: 27,
                        ),
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.03),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _eventName,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: screenWidth * 0.065,
                                  fontWeight: FontWeight.bold,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                              SizedBox(height: screenHeight * 0.005),
                              Text(
                                '$_eventDate | ${_eventDetails['event_time'] ?? ''}',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: screenWidth * 0.038,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: _openEditSheet,
                          child: Container(
                            margin: EdgeInsets.only(left: screenWidth * 0.02),
                            padding: EdgeInsets.all(screenWidth * 0.025),
                            decoration: BoxDecoration(
                              color: Colors.grey[800],
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.edit,
                              color: Colors.white,
                              size: screenWidth * 0.06,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.only(
                  left: screenWidth * 0.04,
                  right: screenWidth * 0.3,
                ),
                child: Divider(
                  color: const Color(0xFF484848),
                  thickness: 1,
                ),
              ),
              SizedBox(height: screenHeight * 0.01),
              // Talents List
              Expanded(
                child: _talents.isEmpty
                    ? Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.08,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'No talents matches',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: screenWidth * 0.045,
                                  fontWeight: FontWeight.w500,
                                ),
                                textAlign: TextAlign.center,
                                textScaler: const TextScaler.linear(1.0),
                              ),
                              SizedBox(height: screenHeight * 0.02),
                              GestureDetector(
                                onTap: _openEditSheet,
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: screenWidth * 0.06,
                                    vertical: screenHeight * 0.012,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.rainbowAccent,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    'Edit events',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: screenWidth * 0.035,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                        ),
                        itemCount: _talents.length,
                        itemBuilder: (context, index) {
                          final talent = _talents[index];
                          final talentId = talent['id'] as int;
                          final social = TalentProfileExtendedData.fromProductJson(
                            Map<String, dynamic>.from(talent),
                          );
                          final isSelected =
                              _selectedTalentIds.contains(talentId);

                          return GestureDetector(
                            onTap: () async {
                              final currentTalentId =
                                  HiveStorageService.getProductId();
                              final subscriptionState =
                                  ref.read(subscriptionProvider);
                              final plan = subscriptionState.plan;
                              final isLocked = widget.lockedTalentIds.contains(
                                talentId,
                              );

                              if (currentTalentId == talentId) {
                                final messenger = ScaffoldMessenger.of(context);
                                messenger.clearSnackBars();
                                Future.delayed(
                                    const Duration(milliseconds: 800), () {
                                  AppMessenger.showSnackBar(context, 
                                    const SnackBar(
                                      content:
                                          Text('You Cannot Book Yourself!'),
                                      backgroundColor: Colors.orange,
                                    ),
                                  );
                                });
                                return;
                              }

                              setState(() {
                                if (isSelected) {
                                  if (isLocked) {
                                    final messenger =
                                        ScaffoldMessenger.of(context);
                                    messenger.clearSnackBars();
                                    AppMessenger.showSnackBar(context, 
                                      const SnackBar(
                                        content: Text(
                                            'Selected talent cannot be unselected'),
                                        backgroundColor: Colors.orange,
                                      ),
                                    );
                                    return;
                                  }
                                  _selectedTalentIds.remove(talentId);
                                } else {
                                  if (plan != null && !plan.isPro) {
                                    final int maxRequests =
                                        plan.requestPerMonth;
                                    if (maxRequests > 0 &&
                                        _selectedTalentIds.length >=
                                            maxRequests) {
                                      final messenger =
                                          ScaffoldMessenger.of(context);
                                      messenger.clearSnackBars();
                                      AppMessenger.showSnackBar(context, 
                                        const SnackBar(
                                          duration: Duration(seconds: 1),
                                          content: Text(
                                              style: TextStyle(
                                                  color: Colors.white),
                                              'Request limit reached for this plan'),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                      Future.delayed(
                                          const Duration(milliseconds: 800),
                                          () {
                                        AppMessenger.showSnackBar(context, 
                                          const SnackBar(
                                            content: Text(
                                                'Upgrade your plan to get more requests'),
                                            backgroundColor: Colors.orange,
                                          ),
                                        );
                                      });
                                      return;
                                    }
                                  }

                                  _selectedTalentIds.add(talentId);
                                }
                              });
                            },
                            child: Container(
                              margin: EdgeInsets.only(
                                bottom: screenHeight * 0.015,
                              ),
                              padding: EdgeInsets.all(screenWidth * 0.03),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1C1C1C),
                                borderRadius: BorderRadius.circular(15),
                                border: isSelected
                                    ? Border.all(
                                        color: const Color(0xFF3FD6B8),
                                        width: 3,
                                      )
                                    : null,
                              ),
                              child: Row(
                                children: [
                                  // Profile Image
                                  Stack(
                                    children: [
                                      ProfileImageWidget(
                                        imageUrl: (talent['assets'] != null &&
                                                (talent['assets'] as List)
                                                    .isNotEmpty &&
                                                talent['assets'][0]
                                                        ['image_source'] !=
                                                    null)
                                            ? talent['assets'][0]
                                                ['image_source']
                                            : null,
                                        size: screenWidth * 0.18,
                                        isCircular: false,
                                        borderRadius: 12,
                                      ),
                                      if (isSelected)
                                        Positioned(
                                          top: 5,
                                          left: 5,
                                          child: Container(
                                            padding: EdgeInsets.all(
                                                screenWidth * 0.01),
                                            decoration: const BoxDecoration(
                                              gradient: AppColors.rainbowGradient,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              Icons.check,
                                              color: Colors.white,
                                              size: screenWidth * 0.04,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  SizedBox(width: screenWidth * 0.03),

                                  // Talent Info
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          talent['name'] ?? 'Unknown',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: screenWidth * 0.045,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                        SizedBox(height: screenHeight * 0.005),
                                        Text(
                                          _getCategoriesText(
                                              talent['categories']),
                                          style: TextStyle(
                                            color: Colors.grey[400],
                                            fontSize: screenWidth * 0.035,
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                        SizedBox(height: screenHeight * 0.008),
                                        Row(
                                          children: [
                                            Text(
                                              'Event price range',
                                              style: TextStyle(
                                                color: Colors.grey[500],
                                                fontSize: screenWidth * 0.03,
                                              ),
                                              textScaler:
                                                  const TextScaler.linear(1.0),
                                            ),
                                          ],
                                        ),
                                        GradientColorize(
                                          child: Text(
                                          _getPriceText(talent),
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: screenWidth * 0.04,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Social Media Icons
                                  Column(
                                    children: [
                                      if (social.instagramFollowers > 0)
                                        _miniSocialCount(
                                          screenWidth: screenWidth,
                                          screenHeight: screenHeight,
                                          color: Colors.pink[400]!,
                                          icon: Icons.camera_alt,
                                          count: social.instagramFollowers,
                                        ),
                                      if (social.youtubeSubscribers > 0)
                                        _miniSocialCount(
                                          screenWidth: screenWidth,
                                          screenHeight: screenHeight,
                                          color: Colors.red[600]!,
                                          icon: Icons.play_arrow,
                                          count: social.youtubeSubscribers,
                                        ),
                                      if (social.twitterFollowers > 0)
                                        _miniSocialCount(
                                          screenWidth: screenWidth,
                                          screenHeight: screenHeight,
                                          color: Colors.lightBlueAccent,
                                          icon: Icons.flutter_dash,
                                          count: social.twitterFollowers,
                                        ),
                                      if (social.facebookFollowers > 0)
                                        _miniSocialCount(
                                          screenWidth: screenWidth,
                                          screenHeight: screenHeight,
                                          color: const Color(0xFF1877F2),
                                          icon: Icons.facebook,
                                          count: social.facebookFollowers,
                                        ),
                                    ],
                                  ),

                                  // Arrow
                                  GestureDetector(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              TalentDetailScreen(
                                            talentId: talentId,
                                            hideBookNow: true,
                                          ),
                                        ),
                                      );
                                    },
                                    child: Icon(
                                      Icons.chevron_right,
                                      color: Colors.white,
                                      size: screenWidth * 0.08,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),

              // Bottom Send Request Button
              if (_selectedTalentIds.isNotEmpty)
                SafeArea(
                  bottom: true,
                  child: Container(
                    padding: EdgeInsets.all(screenWidth * 0.04),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(20),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Profile images of selected talents (preview + indicator)
                            GestureDetector(
                              onTap: _showSelectedTalentsSheet,
                              child: SizedBox(
                                width: screenWidth * 0.28,
                                height: screenWidth * 0.1,
                                child: Stack(
                                  children: [
                                    for (int i = 0;
                                        i < _selectedTalentIds.length && i < 2;
                                        i++)
                                      Positioned(
                                        left: i * screenWidth * 0.06,
                                        child: ProfileImageWidget(
                                          imageUrl:
                                              _getSelectedTalentImageUrl(i),
                                          size: screenWidth * 0.1,
                                          borderColor: Colors.black,
                                          borderWidth: 2,
                                        ),
                                      ),
                                    if (_selectedTalentIds.length > 2)
                                      Positioned(
                                        left: 2 * screenWidth * 0.06 +
                                            (screenWidth * 0.1 -
                                                    screenWidth * 0.07) /
                                                2,
                                        top: (screenWidth * 0.1 -
                                                screenWidth * 0.07) /
                                            2,
                                        child: Container(
                                          width: screenWidth * 0.07,
                                          height: screenWidth * 0.07,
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
                                              '+${_selectedTalentIds.length - 2}',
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
                            ),
                            SizedBox(width: screenWidth * 0.03),
                            Expanded(
                              child: Text(
                                'Selected ${_selectedTalentIds.length} people. Send multiple requests.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: screenWidth * 0.035,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: screenHeight * 0.02),
                        GradientButton(
                          onPressed: _navigateToReview,
                          height: 44,
                          width: double.infinity,
                          borderRadius: 22,
                          child: const Text(
                            'Review Details',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                            textScaler: TextScaler.linear(1.0),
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

  String _getCategoriesText(dynamic categories) {
    if (categories == null || categories is! List || categories.isEmpty) {
      return 'Unknown';
    }
    return categories
        .map((cat) => cat['categories'] ?? '')
        .where((name) => name.isNotEmpty)
        .join(' | ');
  }

  String _getPriceText(Map<String, dynamic> talent) {
    final events = talent['available_events'];

    if (events is List) {
      for (var event in events) {
        if (event is Map<String, dynamic>) {
          final name = event['name']?.toString();

          if (name == _eventCategoryName) {
            final price = event['details']?['price'];

            final priceInt =
                (price is int) ? price : int.tryParse(price?.toString() ?? '');

            if (priceInt == null) {
              return 'Price not available';
            }

            if (priceInt >= 1000) {
              return '₹${(priceInt / 1000).toStringAsFixed(0)}k';
            }

            return '₹$priceInt';
          }
        }
      }
    }

    return 'Price not available';
  }

  String? _getSelectedTalentImageUrl(int index) {
    final selectedIds = _selectedTalentIds.toList();
    if (index >= selectedIds.length) return null;

    final talentId = selectedIds[index];
    final talent = _talents.firstWhere(
      (t) => t['id'] == talentId,
      orElse: () => {},
    );

    if (talent.isNotEmpty &&
        talent['assets'] != null &&
        (talent['assets'] as List).isNotEmpty &&
        talent['assets'][0]['image_source'] != null) {
      return talent['assets'][0]['image_source'];
    }
    return null;
  }

  void _showSelectedTalentsSheet() {
    if (_selectedTalentIds.isEmpty) return;

    final selectedIds = _selectedTalentIds.toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final size = MediaQuery.of(ctx).size;
        return Container(
          height: size.height * 0.35,
          padding: EdgeInsets.symmetric(
            horizontal: size.width * 0.06,
            vertical: size.height * 0.02,
          ),
          child: Column(
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[700],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              SizedBox(height: size.height * 0.015),
              Text(
                'Selected Talents (${selectedIds.length})',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: size.width * 0.045,
                  fontWeight: FontWeight.bold,
                ),
                textScaler: const TextScaler.linear(1.0),
              ),
              SizedBox(height: size.height * 0.01),
              Padding(
                padding: EdgeInsets.symmetric(vertical: size.width * 0.01),
                child: Divider(
                  color: const Color(0xFF5A5A5A).withOpacity(0.35),
                  thickness: 1,
                ),
              ),
              SizedBox(height: size.height * 0.01),
              Expanded(
                child: GridView.builder(
                  padding: EdgeInsets.zero,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: size.width * 0.04,
                    crossAxisSpacing: size.width * 0.04,
                  ),
                  itemCount: selectedIds.length,
                  itemBuilder: (context, index) {
                    return ProfileImageWidget(
                      imageUrl: _getSelectedTalentImageUrl(index),
                      size: size.width * 0.18,
                      borderColor: Colors.black,
                      borderWidth: 2,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _miniSocialCount({
    required double screenWidth,
    required double screenHeight,
    required Color color,
    required IconData icon,
    required int count,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: screenHeight * 0.01),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(screenWidth * 0.02),
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: screenWidth * 0.04,
            ),
          ),
          SizedBox(height: screenHeight * 0.005),
          Text(
            TalentProfileExtendedData.formatFollowerCount(count),
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: screenWidth * 0.025,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ],
      ),
    );
  }
}
