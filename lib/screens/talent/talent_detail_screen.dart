import 'dart:convert';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/models/talent_profile_extended_data.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/screens/events/create_event_step1_screen.dart';
import 'package:house_of_talent/providers/pre_selected_talent_provider.dart';
import 'package:house_of_talent/screens/plans/choose_plan_screen.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/widgets/shimmer_widgets.dart';
import 'package:house_of_talent/widgets/social_platform_icon.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/providers/public_org_events_provider.dart';
import 'package:house_of_talent/screens/events/user_org_event_detail_screen.dart';
import 'package:house_of_talent/providers/favorites_provider.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';

class TalentDetailScreen extends ConsumerStatefulWidget {
  final int talentId;
  final bool hideBookNow;

  const TalentDetailScreen({
    super.key,
    required this.talentId,
    this.hideBookNow = false,
  });

  @override
  ConsumerState<TalentDetailScreen> createState() => _TalentDetailScreenState();
}

class _TalentDetailScreenState extends ConsumerState<TalentDetailScreen> {
  static const double _tabletBreakpoint = 600;
  static const double _contentMaxWidth = 900;

  Map<String, dynamic>? _talentData;
  bool _isLoading = true;
  int _selectedImageIndex = 0;
  late final ScrollController _scrollController;
  double _appBarOpacity = 0.0;
  bool loading = false;
  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_handleScroll);
    _fetchTalentDetails();
    Future.microtask(() {
      if (!mounted) return;
      ref.read(publicOrgEventsProvider.notifier).fetchEvents();
      ref.read(favoriteTalentsProvider.notifier).load();
    });
  }

  void _handleScroll() {
    // Header image height is 50% of screen height
    final screenHeight = MediaQuery.of(context).size.height;
    final imageHeight = screenHeight * 0.5;

    // Start fading in app bar & title when half the image is hidden
    final startFadeOffset = imageHeight * 0.3; // 50% hidden
    final endFadeOffset = imageHeight * 0.6; // 75% hidden

    final offset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;

    double newOpacity;
    if (offset <= startFadeOffset) {
      newOpacity = 0.0;
    } else if (offset >= endFadeOffset) {
      newOpacity = 1.0;
    } else {
      newOpacity =
          (offset - startFadeOffset) / (endFadeOffset - startFadeOffset);
    }

    if (newOpacity != _appBarOpacity) {
      setState(() {
        _appBarOpacity = newOpacity.clamp(0.0, 1.0);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchTalentDetails() async {
    try {
      final response = await TalentService.getTalentById(widget.talentId);
      final data = jsonDecode(response.body);

      if (data['success'] == 1 && data['result']?['data'] != null) {
        setState(() {
          _talentData = data['result']['data'][0];
          // _talentData = {
          //   "name": "Aravindh seiju",
          //   "email": "aravindh@gmail.com",
          //   "phone_number": "6381872183",
          //   "status": "approved",
          //   "organization_id": 23,
          //   "is_active": true,
          //   "about":
          //       "Seiju took part in various cultural events and performed mimicry and hosted multiple events as emcee during his college years. After completing his studies, he moved to Chennai to pursue his career in cinema and television. During his initial days in Chennai, he struggled a lot along with his best friend Vishnu while pursuing their career in cinema by attending auditions in various channels and was rejected then.",
          //   "age": 0,
          //   "assets": [
          //     {
          //       "image_source":
          //           "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192176899%20-%201000236434.jpg",
          //       "image_width": 0,
          //       "image_height": 0
          //     },
          //     {
          //       "image_source":
          //           "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192177522%20-%201000236433.jpg",
          //       "image_width": 0,
          //       "image_height": 0
          //     },
          //     {
          //       "image_source":
          //           "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192178224%20-%201000236432.jpg",
          //       "image_width": 0,
          //       "image_height": 0
          //     }
          //   ],
          //   "available_events": [
          //     {
          //       "id": 1,
          //       "name": "Shop Opening",
          //       "details": {
          //         "price": 80000,
          //         "negotiable": false,
          //         "along_mutilple_celebrity": false,
          //         "selfie_in_photobooth": false
          //       }
          //     }
          //   ],
          //   "business_contacts": {
          //     "name": "Seiju",
          //     "phone_number": "9876543210",
          //     "email_id": "seiju@gmail.com"
          //   },
          //   "categories": [
          //     {"id": 54, "categories": "Flim Actor", "path": "/Flim Actor"}
          //   ],
          //   "govt_id_front_url":
          //       "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192247757%20-%201000236433.jpg",
          //   "govt_id_type": "Pan Card",
          //   "industry_experiences": "5",
          //   "modified_by": 17,
          //   "product_type": " ",
          //   "profile_image":
          //       "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192176899%20-%201000236434.jpg",
          //   "sku": "Aravindhseiju_SKU",
          //   "pr_manage_events": true,
          //   "categorynames": [
          //     {"name": "Flim Actor"},
          //     {"name": "MC"},
          //     {"name": "Music"}
          //   ],
          //   "parentcategories": [
          //     {"name": "Flim Actor"},
          //     {"name": "MC"},
          //     {"name": "Music"}
          //   ],
          //   "search": [
          //     {"name": "Aravindhseiju_SKU", "type": "SKU"},
          //     {"name": "Aravindh seiju", "type": "Product Name"},
          //     {"name": "Flim Actor", "type": "Category", "name1": "Flim Actor"},
          //     {"name": "MC", "type": "Category", "name1": "MC"},
          //     {"name": "Music", "type": "Category", "name1": "Music"}
          //   ],
          //   "weight_range": "80",
          //   "govt_id_back_url": "",
          //   "gender": "Male",
          //   "industry": "Tamil",
          //   "date_of_birth": "1995-01-01",
          //   "category": ["Flim Actor"],
          //   "notable_works": [
          //     "Ayyanar Thunai",
          //     "Kana Kaanum Kaalangal",
          //     "Black Sheep"
          //   ],
          //   "awards": ["Find of the year - Male (2025)"],
          //   "height": "5'9",
          //   "eye_color": "Black",
          //   "tattoo": false,
          //   "skin_tone": "Wheatish",
          //   "city": "Chennai",
          //   "language_spoken": ["English", "Hindi", "Malayalam", "Telugu"],
          //   "performance_language": ["English", "Hindi", "Tamil"],
          //   "availabilities": {
          //     "photoshoots": true,
          //     "ramp_show": false,
          //     "tv_commercials": true,
          //     "music_videos": true,
          //     "feature_films": true,
          //     "tv_shows": true,
          //     "web_series": true,
          //     "outstation": true,
          //     "international": true,
          //     "stay_food_travel": true
          //   }
          // };

          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print('Error fetching talent details: $e');
    }
    ref.read(preSelectedTalentIdProvider.notifier).state = null;
  }

  static const _availabilityLabels = <String, String>{
    'photoshoots': 'Photoshoots',
    'ramp_show': 'Ramp show',
    'tv_commercials': 'TV commercials',
    'music_videos': 'Music videos',
    'feature_films': 'Feature films',
    'tv_shows': 'TV shows',
    'web_series': 'Web series',
    'outstation': 'Outstation',
    'international': 'International',
    'stay_food_travel': 'Stay, food, travel',
  };

  List<String> _categoryLabels(Map<String, dynamic> data) {
    final fromCategory = data['category'];
    if (fromCategory is List && fromCategory.isNotEmpty) {
      return fromCategory
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList(growable: false);
    }
    final categoryNames = data['categorynames'] as List? ?? [];
    if (categoryNames.isNotEmpty) {
      return categoryNames
          .map((c) {
            if (c is Map)
              return (c['name'] ?? c['categories'] ?? '').toString();
            return c.toString();
          })
          .where((s) => s.trim().isNotEmpty)
          .toList(growable: false);
    }
    final categories = data['categories'] as List? ?? [];
    if (categories.isNotEmpty) {
      return categories
          .map((c) {
            if (c is Map) {
              return (c['categories'] ?? c['name'] ?? '').toString();
            }
            return c.toString();
          })
          .where((s) => s.trim().isNotEmpty)
          .toList(growable: false);
    }
    return const <String>[];
  }

  String _formatDateOfBirth(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return '';
    try {
      final dt = DateTime.parse(text);
      return '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';
    } catch (_) {
      return text;
    }
  }

  double _calculateHotRating() {
    // Simple calculation - you can adjust this logic
    if (_talentData?['available_events'] != null) {
      final events = _talentData!['available_events'] as List;
      return events.length > 5 ? 80 : events.length * 16.0;
    }
    return 50.0;
  }

  bool _isCaptionExpanded = false;
  bool saveFlag = false;
  bool liked = false;
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.homeGradientBottom,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            const TalentDetailHeaderShimmer(),
            Padding(
              padding: EdgeInsets.all(screenWidth * 0.05),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  shimmerLine(
                    width: screenWidth * 0.5,
                    height: screenWidth * 0.06,
                    borderRadius: 14,
                  ),
                  SizedBox(height: screenHeight * 0.015),
                  shimmerLine(
                    width: screenWidth * 0.35,
                    height: screenWidth * 0.045,
                    borderRadius: 10,
                  ),
                  SizedBox(height: screenHeight * 0.03),
                  shimmerLine(
                    width: screenWidth * 0.8,
                    height: screenWidth * 0.04,
                  ),
                  SizedBox(height: screenHeight * 0.015),
                  shimmerLine(
                    width: screenWidth * 0.75,
                    height: screenWidth * 0.04,
                  ),
                  SizedBox(height: screenHeight * 0.03),
                  shimmerLine(
                    width: screenWidth * 0.45,
                    height: screenWidth * 0.045,
                  ),
                  SizedBox(height: screenHeight * 0.02),
                  Row(
                    children: [
                      shimmerLine(
                        width: screenWidth * 0.2,
                        height: screenWidth * 0.035,
                      ),
                      SizedBox(width: screenWidth * 0.04),
                      shimmerLine(
                        width: screenWidth * 0.25,
                        height: screenWidth * 0.035,
                      ),
                    ],
                  ),
                  SizedBox(height: screenHeight * 0.03),
                  Wrap(
                    spacing: screenWidth * 0.02,
                    runSpacing: screenHeight * 0.015,
                    children: List.generate(
                      4,
                      (index) => shimmerLine(
                        width: screenWidth * 0.3,
                        height: screenWidth * 0.08,
                        borderRadius: 20,
                      ),
                    ),
                  ),
                  SizedBox(height: screenHeight * 0.03),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: screenWidth * 0.04,
                      mainAxisSpacing: screenHeight * 0.02,
                      childAspectRatio: 1.2,
                    ),
                    itemCount: 4,
                    itemBuilder: (context, index) {
                      return const TalentCardShimmer();
                    },
                  ),
                  SizedBox(height: screenHeight * 0.05),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (_talentData == null) {
      return Scaffold(
        backgroundColor: AppColors.homeGradientBottom,
        body: Center(
          child: Text(
            'Talent not found',
            style: TextStyle(color: Colors.white, fontSize: screenWidth * 0.05),
            textScaleFactor: 1.0,
          ),
        ),
      );
    }

    final name = _talentData!['name'] ?? 'Unknown';
    final about = (_talentData!['about'] ?? '').toString().trim();
    final aboutDisplay = about.isEmpty ? 'No description available' : about;
    final extended = TalentProfileExtendedData.fromProductJson(
      Map<String, dynamic>.from(_talentData!),
    );
    final categoryLabels = _categoryLabels(_talentData!);
    final assets = _talentData!['assets'] as List? ?? [];
    final validAssets = assets
        .whereType<Map>()
        .map<Map<String, dynamic>>((a) => Map<String, dynamic>.from(a))
        .where((a) => (a['image_source']?.toString() ?? '').trim().isNotEmpty)
        .toList(growable: false);
    final availableEvents = _talentData!['available_events'] as List? ?? [];
    final availableForLabels = availableEvents
        .whereType<Map>()
        .map((event) => (event['name'] ?? '').toString().trim())
        .where((name) => name.isNotEmpty)
        .toList(growable: false);
    final hasAvailableFor = availableForLabels.isNotEmpty;
    final hotRating = _calculateHotRating();
    final activeAvailabilities = TalentProfileExtendedData.availabilityKeys
        .where((k) => extended.availabilities[k] == true)
        .map((k) => _availabilityLabels[k] ?? k)
        .toList(growable: false);
    final productId = HiveStorageService.getProductId();
    final businessType =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
    final isOrgUser = businessType == 'org';
    final isOwnProfile = productId != null && productId == widget.talentId;
    final publicOrgEventsState = ref.watch(publicOrgEventsProvider);
    final assignedOrgEvents = publicOrgEventsState.events
        .where((e) => e.hasTalent(widget.talentId))
        .toList();
    final hasAssignedEvents = assignedOrgEvents.isNotEmpty;
    final hasAvailableEvents = availableEvents.isNotEmpty;
    final canBook = !widget.hideBookNow && !isOrgUser;
    final hasGalleryImages = validAssets.isNotEmpty;
    final profileImageUrl =
        (_talentData!['profile_image']?.toString() ?? '').trim();
    final profileCompleted = _talentData!['profile_completion'] == true ||
        _talentData!['profile_completion']?.toString().toLowerCase() == 'true';
    final socialLinkItems = <_SocialLinkItem>[
      if (extended.instagramUrl.trim().isNotEmpty)
        _SocialLinkItem(
          label: 'Instagram',
          assetPath: SocialPlatformAssets.instagram,
          url: TalentProfileExtendedData.normalizeSocialUrl(
            extended.instagramUrl.trim(),
          ),
        ),
      if (extended.youtubeUrl.trim().isNotEmpty)
        _SocialLinkItem(
          label: 'YouTube',
          assetPath: SocialPlatformAssets.youtube,
          url: TalentProfileExtendedData.normalizeSocialUrl(
            extended.youtubeUrl.trim(),
          ),
        ),
      if (extended.twitterUrl.trim().isNotEmpty)
        _SocialLinkItem(
          label: 'Twitter / X',
          assetPath: SocialPlatformAssets.twitter,
          url: TalentProfileExtendedData.normalizeSocialUrl(
            extended.twitterUrl.trim(),
          ),
        ),
      if (extended.facebookUrl.trim().isNotEmpty)
        _SocialLinkItem(
          label: 'Facebook',
          assetPath: SocialPlatformAssets.facebook,
          url: TalentProfileExtendedData.normalizeSocialUrl(
            extended.facebookUrl.trim(),
          ),
        ),
      if (extended.imdbUrl.trim().isNotEmpty)
        _SocialLinkItem(
          label: 'IMDb',
          assetPath: SocialPlatformAssets.imdb,
          url: TalentProfileExtendedData.normalizeSocialUrl(
            extended.imdbUrl.trim(),
          ),
        ),
    ];
    final hasSocialLinks = socialLinkItems.isNotEmpty;

    return Scaffold(
      extendBodyBehindAppBar: hasGalleryImages,
      appBar: AppBar(
        toolbarHeight:
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
        elevation: 0,
        backgroundColor: AppColors.primary.withOpacity(
          hasGalleryImages ? _appBarOpacity : 1.0,
        ),
        leadingWidth: AppBarCircularBackLeading.leadingWidth(screenWidth),
        leading: AppBarCircularBackLeading(
          leftInset: isTablet ? 12 : 8,
          onTap: () => Navigator.pop(context),
        ),
        title: Opacity(
          opacity: hasGalleryImages ? _appBarOpacity : 1.0,
          child: Row(
            children: [
              // ProfileImageWidget(
              //   imageUrl: assets.isNotEmpty
              //       ? (assets[0]['image_source'] as String?)
              //       : null,
              //   size: screenWidth * 0.12,
              //   backgroundColor: Colors.grey[800],
              //   placeholderIcon: Icons.person,
              //   placeholderIconColor: Colors.grey[600],
              // ),
              // SizedBox(width: screenWidth * 0.03),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isTablet
                            ? (screenWidth * 0.032).clamp(22.0, 28.0)
                            : screenWidth * 0.055,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaleFactor: 1.0,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          Padding(
            padding: EdgeInsets.all(
              isTablet ? 16 : screenWidth * 0.04,
            ),
            child: Builder(
              builder: (context) {
                final favorites = ref.watch(favoriteTalentsProvider);
                final isFavorite = favorites.any((t) => t.id == widget.talentId);
                return InkWell(
                  borderRadius: const BorderRadius.all(Radius.circular(10)),
                  onTap: () async {
                    final snapshot = _talentData != null
                        ? FavoriteTalent.fromMap({
                            ..._talentData!,
                            'id': widget.talentId,
                          })
                        : FavoriteTalent(
                            id: widget.talentId,
                            name: 'Talent',
                          );
                    final added = await ref
                        .read(favoriteTalentsProvider.notifier)
                        .toggle(snapshot);
                    if (!context.mounted) return;
                    AppMessenger.showSnackBar(
                      context,
                      SnackBar(
                        content: Text(
                          added
                              ? '${snapshot.name} added to Favorites'
                              : '${snapshot.name} removed from Favorites',
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  child: Container(
                    padding: EdgeInsets.all(isTablet ? 8 : screenWidth * 0.01),
                    child: Image.asset(
                      'assets/images/likecount.png',
                      color: isFavorite ? Colors.red : Colors.white,
                    ),
                  ),
                );
              },
            ),
          ),

          // Padding(
          //   padding: EdgeInsets.only(
          //     right: screenWidth * 0.04,
          //   ),
          //   child: Container(
          //     padding: EdgeInsets.all(screenWidth * 0.03),
          //     decoration: BoxDecoration(
          //       gradient: AppColors.rainbowGradient,
          //       borderRadius: BorderRadius.circular(15),
          //     ),
          //     child: Icon(
          //       Icons.bookmark_border,
          //       color: Colors.white,
          //       size: screenWidth * 0.06,
          //     ),
          //   ),
          // ),
        ],
      ),
      backgroundColor: AppColors.homeGradientBottom,
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          if (hasGalleryImages)
            SliverToBoxAdapter(
              child: SizedBox(
                height: screenHeight * 0.5,
                child: Stack(
                  children: [
                    Stack(children: [
                      PageView.builder(
                        itemCount: validAssets.length,
                        onPageChanged: (index) {
                          setState(() {
                            _selectedImageIndex = index;
                          });
                        },
                        itemBuilder: (context, index) {
                          final imageUrl =
                              validAssets[index]['image_source'].toString();
                          return Container(
                            decoration: BoxDecoration(
                              borderRadius: const BorderRadius.only(
                                bottomLeft: Radius.circular(30),
                                bottomRight: Radius.circular(30),
                              ),
                            ),
                            child: Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Image.asset(
                                  'assets/images/placeholder.png',
                                  fit: BoxFit.cover,
                                );
                              },
                            ),
                          );
                        },
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        left: 0,
                        child: IgnorePointer(
                          child: Container(
                            height: 80,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  AppColors.homeGradientBottom.withOpacity(1.0),
                                  AppColors.homeGradientBottom
                                      .withOpacity(0.75),
                                  AppColors.homeGradientBottom
                                      .withOpacity(0.40),
                                  AppColors.homeGradientBottom
                                      .withOpacity(0.15),
                                  AppColors.homeGradientBottom.withOpacity(0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        left: 0,
                        child: IgnorePointer(
                          child: Container(
                            height: 60,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  AppColors.homeGradientBottom.withOpacity(1.0),
                                  AppColors.homeGradientBottom
                                      .withOpacity(0.75),
                                  AppColors.homeGradientBottom
                                      .withOpacity(0.40),
                                  AppColors.homeGradientBottom
                                      .withOpacity(0.15),
                                  AppColors.homeGradientBottom.withOpacity(0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      )
                    ]),
                    if (validAssets.length > 1)
                      Positioned(
                        bottom: screenHeight * 0.02,
                        right: screenWidth * 0.01,
                        child: Transform.scale(
                          scale: 0.5,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(40),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                              child: Container(
                                height: screenWidth * 0.1,
                                padding: EdgeInsets.symmetric(
                                  horizontal: screenWidth * 0.035,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.4),
                                  borderRadius: BorderRadius.circular(40),
                                  border: Border.all(
                                    color: Colors.black.withOpacity(0.25),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(
                                    validAssets.length,
                                    (index) => Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: _selectedImageIndex == index
                                            ? screenWidth * 0.02
                                            : screenWidth * 0.012,
                                      ),
                                      child: AnimatedScale(
                                        scale: _selectedImageIndex == index
                                            ? 2
                                            : 1.0,
                                        duration:
                                            const Duration(milliseconds: 220),
                                        curve: Curves.easeOutBack,
                                        child: Container(
                                          width: screenWidth * 0.024,
                                          height: screenWidth * 0.024,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: _selectedImageIndex == index
                                                ? AppColors.rainbowAccent
                                                : Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(
                top: hasGalleryImages ? 0 : kToolbarHeight * 0.4,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isTablet ? 32 : screenWidth * 0.04,
                  vertical: isTablet ? 20 : screenWidth * 0.04,
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isTablet ? _contentMaxWidth : double.infinity,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Profile Info Row
                        Row(
                          children: [
                            Expanded(
                              flex: 1,
                              child: ProfileImageWidget(
                                imageUrl: validAssets.isNotEmpty
                                    ? validAssets[0]['image_source'] as String?
                                    : (profileImageUrl.isNotEmpty
                                        ? profileImageUrl
                                        : null),
                                size: screenWidth * 0.18,
                                backgroundColor: Colors.grey[800],
                                placeholderIconColor: Colors.grey[600],
                              ),
                            ),
                            SizedBox(width: screenWidth * 0.03),
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: isTablet
                                          ? (screenWidth * 0.032)
                                              .clamp(22.0, 28.0)
                                          : screenWidth * 0.055,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textScaleFactor: 1.0,
                                  ),
                                  Text(
                                    categoryLabels.isNotEmpty
                                        ? categoryLabels.join(' | ')
                                        : 'Host',
                                    style: TextStyle(
                                      color: Colors.grey,
                                      fontSize: isTablet
                                          ? (screenWidth * 0.02)
                                              .clamp(13.0, 16.0)
                                          : screenWidth * 0.035,
                                    ),
                                    textScaleFactor: 1.0,
                                  ),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        'House Of Talent Rating - ',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: isTablet
                                              ? (screenWidth * 0.02)
                                                  .clamp(13.0, 16.0)
                                              : screenWidth * 0.035,
                                          // fontWeight: FontWeight.bold,
                                        ),
                                        textScaleFactor: 1.0,
                                      ),
                                      Text(
                                        '${hotRating.toInt()}%',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: isTablet
                                              ? (screenWidth * 0.02)
                                                  .clamp(13.0, 16.0)
                                              : screenWidth * 0.035,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        textScaleFactor: 1.0,
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: screenHeight * 0.01),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(5),
                                    child: LinearProgressIndicator(
                                      value: hotRating / 100,
                                      backgroundColor: Colors.white,
                                      color: AppColors.rainbowAccent,
                                      minHeight: screenHeight * 0.008,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 1,
                              child: Column(
                                children: [
                                  // Padding(
                                  //   padding: EdgeInsets.all(
                                  //     screenWidth * 0.04,
                                  //   ),
                                  //   child: InkWell(
                                  //     borderRadius:
                                  //         BorderRadius.all(Radius.circular(10)),
                                  //     onTap: () {
                                  //       setState(() {
                                  //         liked = !liked;
                                  //       });
                                  //     },
                                  //     child: Container(
                                  //       padding: EdgeInsets.all(screenWidth * 0.01),
                                  //       child: Image.asset(
                                  //         'assets/images/likecount.png',
                                  //         color: liked ? Colors.red : Colors.white,

                                  //         // scale: 4,
                                  //       ),
                                  //     ),
                                  //   ),
                                  // ),

                                  // Padding(
                                  //   padding: EdgeInsets.all(
                                  //     screenWidth * 0.04,
                                  //   ),
                                  //   child: InkWell(
                                  //     borderRadius:
                                  //         BorderRadius.all(Radius.circular(10)),
                                  //     onTap: () {
                                  //       setState(() {
                                  //         saveFlag = !saveFlag;
                                  //       });
                                  //     },
                                  //     child: Container(
                                  //       padding:
                                  //           EdgeInsets.all(screenWidth * 0.01),
                                  //       decoration: BoxDecoration(
                                  //         color: saveFlag
                                  //             ? AppColors.rainbowAccent
                                  //             : Colors.transparent,
                                  //         borderRadius:
                                  //             BorderRadius.circular(10),
                                  //       ),
                                  //       child: Image.asset(
                                  //         'assets/images/saveflagicon.png',
                                  //         scale: 4,
                                  //       ),
                                  //     ),
                                  //   ),
                                  // ),
                                ],
                              ),
                            )
                          ],
                        ),

                        SizedBox(height: screenHeight * 0.03),

                        // About — tap text or More/Less to expand or collapse
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final textSpan = TextSpan(
                              text: aboutDisplay,
                              style: TextStyle(
                                color: Colors.grey[300],
                                fontSize: screenWidth * 0.035,
                              ),
                            );

                            final textPainter = TextPainter(
                              text: textSpan,
                              maxLines: 4,
                              textDirection:
                                  Directionality.maybeOf(context) ??
                                      TextDirection.ltr,
                            )..layout(maxWidth: constraints.maxWidth);

                            final needsMore = textPainter.didExceedMaxLines;
                            textPainter.dispose();

                            void toggleAbout() {
                              if (!needsMore) return;
                              setState(() {
                                _isCaptionExpanded = !_isCaptionExpanded;
                              });
                            }

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: needsMore ? toggleAbout : null,
                                  child: Text(
                                    aboutDisplay,
                                    style: TextStyle(
                                      color: Colors.grey[300],
                                      fontSize: screenWidth * 0.035,
                                    ),
                                    maxLines: _isCaptionExpanded ? null : 4,
                                    overflow: _isCaptionExpanded
                                        ? TextOverflow.visible
                                        : TextOverflow.ellipsis,
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                ),
                                if (needsMore && !_isCaptionExpanded)
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: toggleAbout,
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                          top: screenHeight * 0.008),
                                      child: Text(
                                        'More',
                                        style: TextStyle(
                                          color: AppColors.notice,
                                          fontSize: screenWidth * 0.035,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        textScaler:
                                            const TextScaler.linear(1.0),
                                      ),
                                    ),
                                  ),
                                if (needsMore && _isCaptionExpanded)
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: toggleAbout,
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                          top: screenHeight * 0.008),
                                      child: Text(
                                        'Less',
                                        style: TextStyle(
                                          color: AppColors.notice,
                                          fontSize: screenWidth * 0.035,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        textScaler:
                                            const TextScaler.linear(1.0),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),

                        _sectionDivider(screenHeight),
                        _sectionTitle('PROFILE DETAILS', screenWidth,
                            isTablet: isTablet),
                        SizedBox(height: screenHeight * 0.012),
                        _profileDetailsCard(
                          screenWidth: screenWidth,
                          screenHeight: screenHeight,
                          isTablet: isTablet,
                          rows: [
                            if (extended.gender.trim().isNotEmpty)
                              _ProfileDetailRow('Gender', extended.gender),
                            if (extended.yearsOfExperience > 0)
                              _ProfileDetailRow(
                                'Experience',
                                '${extended.yearsOfExperience} years',
                              ),
                            if (extended.industry.trim().isNotEmpty)
                              _ProfileDetailRow('Industry', extended.industry),
                            if (extended.dateOfBirth.trim().isNotEmpty)
                              _ProfileDetailRow(
                                'Date of birth',
                                _formatDateOfBirth(extended.dateOfBirth),
                              ),
                            if (extended.height.trim().isNotEmpty)
                              _ProfileDetailRow(
                                  'Height',
                                  // extended.height
                                  '${extended.height} inches'),
                            if (extended.weightRange.trim().isNotEmpty)
                              _ProfileDetailRow(
                                  'Weight',
                                  // extended.weightRange,
                                  '${extended.weightRange} cm'),
                            if (extended.eyeColor.trim().isNotEmpty)
                              _ProfileDetailRow('Eye color', extended.eyeColor),
                            if (extended.skinTone.trim().isNotEmpty)
                              _ProfileDetailRow('Skin tone', extended.skinTone),
                            _ProfileDetailRow(
                              'Tattooed',
                              extended.tattoo ? 'Yes' : 'No',
                            ),
                            if (profileCompleted)
                              const _ProfileDetailRow(
                                'Profile',
                                'Complete',
                              ),
                            if (extended.state.trim().isNotEmpty)
                              _ProfileDetailRow('State', extended.state),
                            if (extended.city.trim().isNotEmpty)
                              _ProfileDetailRow('City', extended.city),
                            if (extended.languageSpoken.isNotEmpty)
                              _ProfileDetailRow(
                                'Language spoken',
                                extended.languageSpoken.join(', '),
                              ),
                            if (extended.performanceLanguage.isNotEmpty)
                              _ProfileDetailRow(
                                'Performance language',
                                extended.performanceLanguage.join(', '),
                              ),
                          ],
                        ),

                        if (extended.notableWorks.isNotEmpty) ...[
                          SizedBox(height: screenHeight * 0.02),
                          _sectionTitle('NOTABLE WORKS', screenWidth,
                              isTablet: isTablet),
                          SizedBox(height: screenHeight * 0.01),
                          Wrap(
                            spacing: screenWidth * 0.02,
                            runSpacing: screenHeight * 0.01,
                            children: extended.notableWorks
                                .map(
                                  (work) => SelectableChip(
                                    label: work,
                                    isSelected: false,
                                    onTap: () {},
                                  ),
                                )
                                .toList(),
                          ),
                        ],

                        if (extended.awards.isNotEmpty) ...[
                          SizedBox(height: screenHeight * 0.02),
                          _sectionTitle('AWARDS', screenWidth,
                              isTablet: isTablet),
                          SizedBox(height: screenHeight * 0.01),
                          Wrap(
                            spacing: screenWidth * 0.02,
                            runSpacing: screenHeight * 0.01,
                            children: extended.awards
                                .map(
                                  (award) => SelectableChip(
                                    label: award,
                                    isSelected: false,
                                    onTap: () {},
                                  ),
                                )
                                .toList(),
                          ),
                        ],

                        if (activeAvailabilities.isNotEmpty) ...[
                          SizedBox(height: screenHeight * 0.02),
                          _sectionTitle('AVAILABILITIES', screenWidth,
                              isTablet: isTablet),
                          SizedBox(height: screenHeight * 0.01),
                          Wrap(
                            spacing: screenWidth * 0.02,
                            runSpacing: screenHeight * 0.01,
                            children: activeAvailabilities
                                .map(
                                  (work) => SelectableChip(
                                    label: work,
                                    isSelected: false,
                                    onTap: () {},
                                  ),
                                )
                                .toList(),
                          ),
                          // Wrap(
                          //   spacing: screenWidth * 0.02,
                          //   runSpacing: screenHeight * 0.01,
                          //   children: activeAvailabilities
                          //       .map(
                          //         (label) => _buildEventChip(label, screenWidth),
                          //       )
                          //       .toList(),
                          // ),
                        ],

                        if (hasSocialLinks) ...[
                          _sectionDivider(screenHeight),
                          _sectionTitle('SOCIAL MEDIA', screenWidth,
                              isTablet: isTablet),
                          SizedBox(height: screenHeight * 0.015),
                          Wrap(
                            spacing: screenWidth * 0.045,
                            runSpacing: screenHeight * 0.012,
                            children: socialLinkItems
                                .map(
                                  (item) => SocialPlatformLinkIcon(
                                    assetPath: item.assetPath,
                                    label: item.label,
                                    size: isTablet ? 44 : 40,
                                    borderRadius: 10,
                                    showLabel: false,
                                    onTap: () => _openExternalUrl(item.url),
                                  ),
                                )
                                .toList(growable: false),
                          ),
                        ],

                        if (hasAvailableFor) ...[
                          _sectionDivider(screenHeight),
                          _sectionTitle('AVAILABLE FOR', screenWidth,
                              isTablet: isTablet),
                          SizedBox(height: screenHeight * 0.015),
                          Wrap(
                            spacing: screenWidth * 0.02,
                            runSpacing: screenHeight * 0.01,
                            children: availableForLabels
                                .map(
                                  (label) => SelectableChip(
                                    label: label,
                                    isSelected: false,
                                    onTap: () {},
                                  ),
                                )
                                .toList(growable: false),
                          ),
                        ],

                        // Recent Events Section (Real Event Cards & Details)
                        if (hasAssignedEvents) ...[
                          _sectionDivider(screenHeight),
                          _sectionTitle('RECENT EVENTS', screenWidth,
                              isTablet: isTablet),
                          SizedBox(height: screenHeight * 0.015),
                          ...assignedOrgEvents.map(
                            (event) => _buildAssignedEventCard(
                              event,
                              screenWidth,
                              screenHeight,
                              isTablet,
                            ),
                          ),
                        ] else if (hasAvailableEvents) ...[
                          _sectionDivider(screenHeight),
                          _sectionTitle('RECENT & AVAILABLE EVENTS', screenWidth,
                              isTablet: isTablet),
                          SizedBox(height: screenHeight * 0.015),
                          ...availableEvents
                              .whereType<Map>()
                              .map(
                                (e) => _buildAvailableEventPackageCard(
                                  Map<String, dynamic>.from(e),
                                  screenWidth,
                                  screenHeight,
                                  isTablet,
                                  canBook,
                                ),
                              ),
                        ],

                        // Event Gallery & Moments
                        if (hasGalleryImages) ...[
                          _sectionDivider(screenHeight),
                          _sectionTitle('EVENT MOMENTS & GALLERY', screenWidth,
                              isTablet: isTablet),
                          SizedBox(height: screenHeight * 0.015),
                          GridView.builder(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: isTablet ? 4 : 2,
                              crossAxisSpacing: screenWidth * 0.03,
                              mainAxisSpacing: screenHeight * 0.015,
                              childAspectRatio: isTablet ? 1.1 : 1.2,
                            ),
                            itemCount: validAssets.length,
                            itemBuilder: (context, index) {
                              final asset = validAssets[index];
                              final imageUrl = asset['image_source'] as String?;

                              return GestureDetector(
                                onTap: imageUrl != null && imageUrl.isNotEmpty
                                    ? () => _openImagePreview(imageUrl, index)
                                    : null,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.grey[900],
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.08),
                                      width: 1,
                                    ),
                                    image: imageUrl != null && imageUrl.isNotEmpty
                                        ? DecorationImage(
                                            image: NetworkImage(imageUrl),
                                            fit: BoxFit.cover,
                                          )
                                        : null,
                                  ),
                                  child: Stack(
                                    children: [
                                      Positioned(
                                        bottom: 0,
                                        left: 0,
                                        right: 0,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius: const BorderRadius.vertical(
                                              bottom: Radius.circular(16),
                                            ),
                                            gradient: LinearGradient(
                                              begin: Alignment.bottomCenter,
                                              end: Alignment.topCenter,
                                              colors: [
                                                Colors.black.withOpacity(0.75),
                                                Colors.transparent,
                                              ],
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                'Moment #${index + 1}',
                                                style: const TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                              const Icon(
                                                Icons.fullscreen_rounded,
                                                color: Colors.white70,
                                                size: 16,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],

                        SizedBox(height: screenHeight * 0.1),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButtonAnimator: FloatingActionButtonAnimator.noAnimation,
      floatingActionButton: (widget.hideBookNow || isOrgUser)
          ? null
          : Padding(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
              child: SizedBox(
                width: double.infinity,
                height: 44,
                // margin: EdgeInsets.only(left: screenWidth * 0.08),
                child: ElevatedButton(
                  onPressed: () async {
                    setState(() {
                      loading = true;
                    });

                    // Talents (or when booking themselves) skip customer subscription checks
                    if (isOwnProfile || businessType == 'talent') {
                      ref
                          .read(preSelectedTalentIdProvider.notifier)
                          .state = widget.talentId;
                      final cats = _talentData == null
                          ? const <String>[]
                          : _categoryLabels(_talentData!);
                      if (cats.isNotEmpty) {
                        ref
                            .read(preSelectedTalentCategoryProvider.notifier)
                            .state = cats.first;
                      }

                      if (!mounted) return;
                      setState(() {
                        loading = false;
                      });

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              const CreateEventStep1Screen(),
                        ),
                      );
                      return;
                    }

                    // Small delay for button press feedback
                    await Future.delayed(
                        const Duration(milliseconds: 300));
                    if (!mounted) return;
                    await ref
                        .read(subscriptionProvider.notifier)
                        .refreshSubscriptionPlan();
                    final subsState = ref.read(subscriptionProvider);
                    final hasActivePlan = subsState.hasActivePlan;

                    if (hasActivePlan) {
                      // Save the pre-selected talent ID and category for later validation
                      ref
                          .read(preSelectedTalentIdProvider.notifier)
                          .state = widget.talentId;
                      // Save category from talent data
                      final cats = _talentData == null
                          ? const <String>[]
                          : _categoryLabels(_talentData!);
                      if (cats.isNotEmpty) {
                        final categoryName = cats.first;
                        ref
                            .read(preSelectedTalentCategoryProvider
                                .notifier)
                            .state = categoryName;
                      }

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              const CreateEventStep1Screen(),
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

                    if (!mounted) return;
                    setState(() {
                      loading = false;
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        loading ? Colors.transparent : AppColors.rainbowAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: loading
                      ? const GradientCircularProgressIndicator()
                      : Text(
                          isOwnProfile ? 'Create Event' : 'Book Now',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          textScaleFactor: 1.0,
                        ),
                ),
              ),
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _sectionDivider(double screenHeight) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: screenHeight * 0.02),
      child: Container(
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.grey[700]!,
              Colors.grey[800]!,
              Colors.transparent,
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, double screenWidth,
      {bool isTablet = false}) {
    return Text(
      title,
      style: TextStyle(
        color: Colors.white,
        fontSize: isTablet ? 16 : screenWidth * 0.04,
        fontWeight: FontWeight.bold,
      ),
      textScaleFactor: 1.0,
    );
  }

  Future<void> _openExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalNonBrowserApplication,
    );
    if (!launched) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Widget _profileDetailRow(_ProfileDetailRow row, double screenWidth,
      {bool isTablet = false}) {
    final labelWidth = isTablet ? 150.0 : screenWidth * 0.34;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: labelWidth,
          child: Text(
            row.label,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: isTablet ? 14 : screenWidth * 0.032,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            row.value,
            style: TextStyle(
              color: Colors.white,
              fontSize: isTablet ? 15 : screenWidth * 0.034,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _profileDetailsCard({
    required double screenWidth,
    required double screenHeight,
    required bool isTablet,
    List<_ProfileDetailRow> rows = const [],
  }) {
    if (rows.isEmpty) {
      return Text(
        'No profile details available',
        style: TextStyle(
          color: Colors.grey[500],
          fontSize: isTablet ? 14 : screenWidth * 0.035,
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isTablet ? 20 : screenWidth * 0.04),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF333333)),
      ),
      child: isTablet && rows.length > 4
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      for (var i = 0; i < (rows.length / 2).ceil(); i++) ...[
                        if (i > 0) SizedBox(height: screenHeight * 0.012),
                        _profileDetailRow(rows[i], screenWidth,
                            isTablet: isTablet),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    children: [
                      for (var j = 0;
                          j < rows.length - (rows.length / 2).ceil();
                          j++) ...[
                        if (j > 0) SizedBox(height: screenHeight * 0.012),
                        _profileDetailRow(
                          rows[j + (rows.length / 2).ceil()],
                          screenWidth,
                          isTablet: isTablet,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            )
          : Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) SizedBox(height: screenHeight * 0.012),
                  _profileDetailRow(rows[i], screenWidth, isTablet: isTablet),
                ],
              ],
            ),
    );
  }

  Widget _buildEventChip(String label, double screenWidth) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.04,
        vertical: screenWidth * 0.025,
      ),
      decoration: BoxDecoration(
        color: Color(0xff313133),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey[800]!),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white,
          fontSize: screenWidth * 0.035,
        ),
        textScaleFactor: 1.0,
      ),
    );
  }

  String _formatEventDate(String iso) {
    try {
      final dt = DateTime.parse(iso);
      return DateFormat('d MMM yyyy').format(dt);
    } catch (_) {
      return iso;
    }
  }

  void _openImagePreview(String imageUrl, int index) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Event Moment #${index + 1}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child:
                        const Icon(Icons.close, color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Center(
                  child: Icon(Icons.broken_image,
                      color: Colors.white54, size: 48),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAssignedEventCard(
    OrgEventModel event,
    double screenWidth,
    double screenHeight,
    bool isTablet,
  ) {
    final basics = event.eventBasics;
    final venue = event.venueDetails;
    final activity = (event.talentDetailFor(widget.talentId)?.activityDescription ??
            '')
        .trim();
    final orgName = (event.organisation?.organisationName ?? '').trim();
    final banners = basics?.resolvedBannerImages ?? const <String>[];
    final imageUrl = banners.isNotEmpty ? banners.first : '';
    final location = [
      (venue?.venueName ?? '').trim(),
      (venue?.city ?? '').trim(),
    ].where((s) => s.isNotEmpty).join(', ');
    final dates = event.eventDates.map(_formatEventDate).toList();
    final eventId = parseOrgEventId(event.id);

    return Container(
      margin: EdgeInsets.only(bottom: screenHeight * 0.02),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF222232),
            Color(0xFF161622),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withOpacity(0.08),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner / Poster Image
              if (imageUrl.isNotEmpty)
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(
                          color: Color(0xFF252525),
                          child: Center(
                            child: Icon(
                              Icons.event_outlined,
                              color: Colors.white24,
                              size: 40,
                            ),
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(0.7),
                            ],
                          ),
                        ),
                      ),
                      // Top Badges
                      Positioned(
                        top: 12,
                        left: 12,
                        right: 12,
                        child: Row(
                          children: [
                            if ((basics?.eventType ?? '').isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  gradient: AppColors.rainbowGradient,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  basics!.eventType!.toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.65),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.2),
                                  width: 1,
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.verified,
                                    color: Colors.greenAccent,
                                    size: 13,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'FEATURED',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              // Event Details Body
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isTablet ? 18 : 16,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    if (orgName.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Organized by $orgName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.6),
                          fontSize: isTablet ? 13 : 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),

                    // Dates
                    if (dates.isNotEmpty) ...[
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_month_outlined,
                            size: 16,
                            color: AppColors.rainbowAccent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              dates.join(' • '),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],

                    // Location
                    if (location.isNotEmpty) ...[
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 16,
                            color: Colors.redAccent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],

                    // Talent's Role / Activity Box
                    if (activity.isNotEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.rainbowAccent.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.rainbowAccent.withOpacity(0.2),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  color: AppColors.rainbowAccent,
                                  size: 14,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'TALENT ROLE',
                                  style: TextStyle(
                                    color: AppColors.rainbowAccent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              activity,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Action: View Details link
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          'View Event Details',
                          style: TextStyle(
                            color: AppColors.rainbowAccent,
                            fontSize: isTablet ? 14 : 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 12,
                          color: AppColors.rainbowAccent,
                        ),
                      ],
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

  Widget _buildAvailableEventPackageCard(
    Map<String, dynamic> event,
    double screenWidth,
    double screenHeight,
    bool isTablet,
    bool canBook,
  ) {
    final name = (event['name'] ?? 'Event').toString().trim();
    final details = event['details'] is Map
        ? Map<String, dynamic>.from(event['details'])
        : <String, dynamic>{};
    final rawPrice = details['price'];
    final price = rawPrice is int
        ? rawPrice
        : int.tryParse(rawPrice?.toString() ?? '') ?? 0;
    final isNegotiable = details['negotiable'] == true;
    final hasPhotobooth = details['selfie_in_photobooth'] == true;
    final hasMultiCelebrity = details['along_mutilple_celebrity'] == true;

    return Container(
      margin: EdgeInsets.only(bottom: screenHeight * 0.015),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF222230),
            Color(0xFF161622),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withOpacity(0.08),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.rainbowAccent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.event_available_rounded,
                  color: AppColors.rainbowAccent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isTablet ? 17 : 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (price > 0)
                      Text(
                        '₹${NumberFormat('#,##,###').format(price)} ${isNegotiable ? '(Negotiable)' : ''}',
                        style: const TextStyle(
                          color: AppColors.notice,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              if (canBook)
                ElevatedButton(
                  onPressed: () {
                    ref.read(preSelectedTalentIdProvider.notifier).state =
                        widget.talentId;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const CreateEventStep1Screen(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.rainbowAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  ),
                  child: Text(
                    (HiveStorageService.getProductId() == widget.talentId)
                        ? 'Create Event'
                        : 'Book',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                ),
            ],
          ),
          if (hasPhotobooth || hasMultiCelebrity) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (hasPhotobooth)
                  _featureBadge(
                      'Selfie in Photobooth', Icons.camera_alt_outlined),
                if (hasMultiCelebrity)
                  _featureBadge('Multi-Celebrity Event', Icons.groups_outlined),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _featureBadge(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white70),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _ProfileDetailRow {
  final String label;
  final String value;

  const _ProfileDetailRow(this.label, this.value);
}

class _SocialLinkItem {
  final String label;
  final String url;
  final String assetPath;

  const _SocialLinkItem({
    required this.label,
    required this.url,
    required this.assetPath,
  });
}
