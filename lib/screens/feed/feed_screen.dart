import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/providers/feed_post_actions_provider.dart';
import 'package:house_of_talent/providers/feed_posts_provider.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';
import 'package:house_of_talent/providers/image_upload_provider.dart';
import 'package:house_of_talent/screens/home/home_providers.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/services/feeds_service.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/widgets/shimmer_widgets.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:share_plus/share_plus.dart';

Future<void> shareFeedPost({
  required BuildContext context,
  required Map<String, dynamic> post,
}) async {
  HapticFeedback.lightImpact();
  final caption =
      (post['caption'] ?? post['description'] ?? '').toString().trim();
  final talentName = (post['talentName'] ??
          post['talent_name'] ??
          post['name'] ??
          post['author'] ??
          '')
      .toString()
      .trim();
  final postUrl = (post['postUrl'] ??
          post['share_url'] ??
          post['shareUrl'] ??
          post['url'] ??
          '')
      .toString()
      .trim();
  final imageUrl = (post['imageUrl'] ??
          (post['imageUrls'] is List && (post['imageUrls'] as List).isNotEmpty
              ? post['imageUrls'][0]
              : ''))
      .toString()
      .trim();

  final buffer = StringBuffer();
  if (talentName.isNotEmpty) {
    buffer.writeln('✨ $talentName on House of Talent');
  }
  if (caption.isNotEmpty) {
    buffer.writeln(caption);
  }
  if (postUrl.isNotEmpty) {
    buffer.writeln('\n🔗 $postUrl');
  } else if (imageUrl.isNotEmpty && imageUrl.startsWith('http')) {
    buffer.writeln('\n🖼️ $imageUrl');
  }

  final shareText = buffer.toString().trim().isNotEmpty
      ? buffer.toString().trim()
      : 'Check out this post on House of Talent!';

  if (Platform.isAndroid) {
    try {
      final intent = AndroidIntent(
        action: 'android.intent.action.SEND',
        type: 'text/plain',
        arguments: <String, dynamic>{
          'android.intent.extra.TEXT': shareText,
          'android.intent.extra.SUBJECT': 'House of Talent Post',
        },
      );
      await intent.launchChooser('Share Post');
      return;
    } catch (e) {
      debugPrint('AndroidIntent failed, falling back to Share.share: $e');
    }
  }

  try {
    await SharePlus.instance.share(ShareParams(
      text: shareText,
      subject: 'House of Talent Post',
    ));
  } catch (e) {
    debugPrint('Share.share failed: $e');
    if (context.mounted) {
      Clipboard.setData(ClipboardData(text: shareText));
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Post link copied to clipboard'),
        ),
      );
    }
  }
}

enum _DiscoverTab { hotFeed, talents }

class FeedScreen extends ConsumerStatefulWidget {
  final bool openTalentsInitially;
  const FeedScreen({
    super.key,
    this.openTalentsInitially = false,
  });

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  final TextEditingController _captionController = TextEditingController();
  final TextEditingController _talentsSearchController =
      TextEditingController();
  final List<String> _postHintCarouselTexts = <String>[
    'What\'s new...',
    'Share your latest event moment...',
    'Post a behind-the-scenes update...',
    'Tell your audience what you are working on...',
  ];
  Timer? _postHintTimer;
  int _postHintIndex = 0;
  bool _isLoadingPosts = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  bool _isLoadingComments = false;
  List<Map<String, dynamic>> _feedPosts = [];
  final Set<int> _expandedCaptionPostIds = <int>{};
  final Set<int> _bookmarkedPostIds = <int>{};
  int? _currentUserId;
  _DiscoverTab _discoverTab = _DiscoverTab.hotFeed;
  String _talentsSearchQuery = '';
  String _selectedTalentCategory = 'All';
  int _currentPage = 1;
  final ScrollController _scrollController = ScrollController();

  String? _normalizeImageUrl(dynamic rawUrl) {
    final value = rawUrl?.toString().trim() ?? '';
    if (value.isEmpty) return null;

    final lower = value.toLowerCase();
    if (lower == 'null' || lower == 'undefined') return null;

    final sanitized = value.replaceAll('\\', '/');
    if (sanitized.startsWith('http://') || sanitized.startsWith('https://')) {
      return sanitized;
    }

    final domain = PrimaryConfigData.domainName.replaceAll(RegExp(r'/$'), '');
    if (sanitized.startsWith('/')) {
      return '$domain$sanitized';
    }
    return '$domain/$sanitized';
  }

  @override
  void initState() {
    super.initState();
    _currentUserId = HiveStorageService.getUserId();
    _startPostHintCarousel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fetchFeedPosts();
      if (_isOrgUser) {
        _discoverTab = widget.openTalentsInitially
            ? _DiscoverTab.talents
            : _DiscoverTab.hotFeed;
        _fetchHomeTalentsIfNeeded();
      }
    });
  }

  void _startPostHintCarousel() {
    _postHintTimer?.cancel();
    _postHintTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted || _postHintCarouselTexts.length < 2) return;
      setState(() {
        _postHintIndex = (_postHintIndex + 1) % _postHintCarouselTexts.length;
      });
    });
  }

  Future<void> _ensureMinDelay(DateTime startedAt,
      {int minMilliseconds = 2000}) async {
    final elapsed = DateTime.now().difference(startedAt).inMilliseconds;
    if (elapsed < minMilliseconds) {
      await Future.delayed(Duration(milliseconds: minMilliseconds - elapsed));
    }
  }

  Future<void> createPost({
    required String caption,
    required List<String> imageUrls,
    List<String> categoryNames = const [],
  }) async {
    try {
      final talentId = HiveStorageService.getUserId();
      final talentImage = HiveStorageService.getProfileImage() ?? '';
      final talentName = HiveStorageService.getName() ?? 'Unknown';
      if (talentId == null) {
        AppMessenger.show(context, message: 'Failed to create post');
        return;
      }
      final ok = await ref.read(feedPostsProvider.notifier).createPost(
            talentId: talentId,
            talentName: talentName,
            talentImage: talentImage,
            caption: caption,
            categoryNames: categoryNames,
            imageUrls: imageUrls,
          );
      if (!mounted) return;
      if (ok) {
        setState(() {
          _feedPosts = List<Map<String, dynamic>>.from(
              ref.read(feedPostsProvider).posts);
        });
        AppMessenger.show(
          context,
          message: 'Post created successfully',
          backgroundColor: Colors.green,
          textColor: Colors.white,
        );
      } else {
        AppMessenger.show(
          context,
          message: 'Failed to create post',
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
      }
    } catch (e) {
      print('$e');
      if (!mounted) return;
      AppMessenger.show(
        context,
        message: 'Something went wrong!',
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }

  Future<void> _fetchFeedPosts() async {
    if (!mounted) return;

    setState(() {
      _isLoadingPosts = true;
      _currentPage = 1;
      _hasMore = true;
    });

    await ref
        .read(feedPostsProvider.notifier)
        .fetchInitial(currentUserId: _currentUserId);
    if (!mounted) return;
    final state = ref.read(feedPostsProvider);
    setState(() {
      _feedPosts = List<Map<String, dynamic>>.from(state.posts);
      _hasMore = state.hasMore;
      _currentPage = state.currentPage;
      _isLoadingPosts = state.isLoading;
    });
  }

  Future<void> _loadMorePosts() async {
    if (_isLoadingMore || !_hasMore || _isLoadingPosts) {
      print(
          '[Feed] Skipping loadMore: isLoadingMore=$_isLoadingMore hasMore=$_hasMore isLoadingPosts=$_isLoadingPosts');
      return;
    }

    setState(() {
      _isLoadingMore = true;
    });

    final startedAt = DateTime.now();
    await ref
        .read(feedPostsProvider.notifier)
        .loadMore(currentUserId: _currentUserId);
    if (!mounted) return;
    await _ensureMinDelay(startedAt);
    final state = ref.read(feedPostsProvider);
    setState(() {
      _feedPosts = List<Map<String, dynamic>>.from(state.posts);
      _hasMore = state.hasMore;
      _currentPage = state.currentPage;
      _isLoadingMore = state.isLoadingMore;
    });
  }

  bool get _isOrgUser =>
      (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim() ==
      'org';

  Future<void> _fetchHomeTalentsIfNeeded() async {
    final talentsState = ref.read(homeTalentsProvider);
    if (talentsState.isLoading || talentsState.talents.isNotEmpty) return;
    await ref.read(homeTalentsProvider.notifier).fetchTalentsAndCategories();
  }

  void _onDiscoverTabChanged(_DiscoverTab tab) {
    if (_discoverTab == tab) return;
    setState(() {
      _discoverTab = tab;
    });
    if (tab == _DiscoverTab.talents) {
      _fetchHomeTalentsIfNeeded();
    }
  }

  Future<void> _onRefresh() async {
    if (_isOrgUser && _discoverTab == _DiscoverTab.talents) {
      await ref.read(homeTalentsProvider.notifier).refresh();
      return;
    }
    await _fetchFeedPosts();
  }

  Widget _buildDiscoverSwitch(double screenWidth) {
    Widget option({
      required String label,
      required bool active,
      required VoidCallback onTap,
    }) {
      final isTablet = screenWidth > 600;
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: EdgeInsets.symmetric(vertical: isTablet ? 14 : 10),
            decoration: BoxDecoration(
              color: active
                  ? AppColors.rainbowAccent.withValues(alpha: 0.2)
                  : const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: active ? AppColors.rainbowAccent : Colors.transparent,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: active ? AppColors.rainbowAccent : Colors.white70,
                fontSize: isTablet ? screenWidth * 0.015 : screenWidth * 0.03,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          option(
            label: 'Hot Feed',
            active: _discoverTab == _DiscoverTab.hotFeed,
            onTap: () => _onDiscoverTabChanged(_DiscoverTab.hotFeed),
          ),
          option(
            label: 'Talents',
            active: _discoverTab == _DiscoverTab.talents,
            onTap: () => _onDiscoverTabChanged(_DiscoverTab.talents),
          ),
        ],
      ),
    );
  }

  List<String> _getDiscoverTalentCategories(HomeTalentsState talentsState) {
    final fromApi = talentsState.categories
        .whereType<Map>()
        .map((e) => (e['name'] ?? '').toString().trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ['All', ...fromApi];
  }

  List<Map<String, dynamic>> _filterDiscoverTalents(
    List<Map<String, dynamic>> talents,
  ) {
    final query = _talentsSearchQuery.toLowerCase().trim();
    final selectedCategory = _selectedTalentCategory.toLowerCase().trim();
    return talents.where((talent) {
      final name = (talent['name'] ?? '').toString().toLowerCase();
      final about = (talent['about'] ?? '').toString().toLowerCase();
      final categoriesRaw = talent['categorynames'];
      final categories = <String>[];
      if (categoriesRaw is List) {
        for (final item in categoriesRaw) {
          if (item is Map && item['name'] != null) {
            categories.add(item['name'].toString().toLowerCase().trim());
          } else if (item != null) {
            categories.add(item.toString().toLowerCase().trim());
          }
        }
      }

      final matchesCategory = selectedCategory == 'all' ||
          categories.any((category) => category == selectedCategory);

      final matchesSearch = query.isEmpty ||
          name.contains(query) ||
          about.contains(query) ||
          categories.any((category) => category.contains(query));

      return matchesCategory && matchesSearch;
    }).toList();
  }

  Widget _buildDiscoverTalentsControls(
    double screenWidth,
    double screenHeight,
    HomeTalentsState talentsState,
  ) {
    final categories = _getDiscoverTalentCategories(talentsState);
    final selectedCategory = categories.contains(_selectedTalentCategory)
        ? _selectedTalentCategory
        : 'All';

    return Column(
      children: [
        SizedBox(height: screenHeight * 0.015),
        HorizontalPadding(
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _talentsSearchController,
                  onChanged: (value) {
                    setState(() {
                      _talentsSearchQuery = value.trim();
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Search talents...',
                    hintStyle:
                        const TextStyle(color: Colors.white38, fontSize: 12),
                    prefixIcon: const Icon(Icons.search, color: Colors.white38),
                    filled: true,
                    fillColor: const Color(0xff1A1A1A),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              SizedBox(width: screenWidth * 0.03),
              Container(
                padding: EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.swap_vert,
                  color: Colors.white70,
                  size: 24,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: screenHeight * 0.015),
        Align(
          alignment: Alignment.centerLeft,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  SizedBox(width: screenWidth * 0.04),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: categories.map((label) {
                      final isSelected = selectedCategory == label;
                      return SelectableChip(
                          label: label,
                          isSelected: isSelected,
                          onTap: () {
                            setState(() {
                              _selectedTalentCategory = label;
                            });
                          });
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        )
      ],
    );
  }

  Map<String, dynamic> _mapApiPostToFeedPost(Map<String, dynamic> apiPost) {
    String timestamp = 'Just now';
    if (apiPost['timestamp'] != null) {
      try {
        final dateTime = DateTime.parse(apiPost['timestamp']);
        final now = DateTime.now();
        final difference = now.difference(dateTime);

        if (difference.inDays > 0) {
          timestamp = '${difference.inDays}d ago';
        } else if (difference.inHours > 0) {
          timestamp = '${difference.inHours}hr ago';
        } else if (difference.inMinutes > 0) {
          timestamp = '${difference.inMinutes}m ago';
        }
      } catch (e) {
        timestamp = 'Just now';
      }
    }

    // Check if user liked the post
    final likedByRaw = apiPost['liked_by'] as List<dynamic>? ?? [];
    final likedBy = likedByRaw
        .map((e) => e is int ? e : int.tryParse(e.toString()))
        .whereType<int>()
        .toList();
    final isLiked = _currentUserId != null && likedBy.contains(_currentUserId);

    final imageUrls = <String>[];
    final rawImageUrls = apiPost['image_urls'];
    if (rawImageUrls is List) {
      imageUrls.addAll(
        rawImageUrls.map((e) => e.toString()).where((e) => e.trim().isNotEmpty),
      );
    }
    final singleImageUrl = (apiPost['image_url'] ?? '').toString();
    if (imageUrls.isEmpty && singleImageUrl.trim().isNotEmpty) {
      imageUrls.add(singleImageUrl);
    }

    return {
      'id': apiPost['id'],
      'userName': apiPost['talent_name'] ?? 'Unknown',
      'senderimage': apiPost['senderimage'] ?? apiPost['talent_image'] ?? '',
      'timestamp': timestamp,
      'imageUrl': imageUrls.isNotEmpty ? imageUrls.first : '',
      'imageUrls': imageUrls,
      'mediaType': apiPost['media_type'] ?? 'image',
      'description': apiPost['caption'] ?? '',
      'likes': apiPost['likes'] ?? 0,
      'likedBy': likedBy,
      'isLiked': isLiked,
      'comments': apiPost['comments'] as List<dynamic>? ?? [],
      'categories': apiPost['categories'] as List<dynamic>? ?? [],
      'talentId': apiPost['talent_id'],
      '_originalApiData': apiPost,
    };
  }

  @override
  void dispose() {
    _postHintTimer?.cancel();
    _captionController.dispose();
    _talentsSearchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool _canUploadPost() {
    final businessType = HiveStorageService.getBusinessType();
    final status = HiveStorageService.getStatus();
    return businessType == 'talent' && status == 'approved';
  }

  void _showCreatePostSheet() {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    // Clear previous state
    final uploadNotifier = ref.read(imageUploadProvider.notifier);
    uploadNotifier.clear();
    _captionController.clear();

    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(
        minWidth: screenWidth,
        maxWidth: screenWidth,
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final uploadState = ref.watch(imageUploadProvider);
          final uploadNotifier = ref.read(imageUploadProvider.notifier);
          final isPosting = isSubmitting || uploadState.isUploading;
          final hasContent = _captionController.text.trim().isNotEmpty ||
              uploadState.selectedImages.isNotEmpty;

          return Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom),
            child: Container(
              height: screenHeight * 0.88,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF222230),
                    Color(0xFF14141E),
                  ],
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(28),
                  topRight: Radius.circular(28),
                ),
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withOpacity(0.12),
                    width: 1.0,
                  ),
                  left: BorderSide(
                    color: Colors.white.withOpacity(0.06),
                    width: 1.0,
                  ),
                  right: BorderSide(
                    color: Colors.white.withOpacity(0.06),
                    width: 1.0,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.5),
                    blurRadius: 20,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                bottom: true,
                top: false,
                child: Column(
                  children: [
                    // Pull Handle indicator
                    Container(
                      width: 42,
                      height: 4.5,
                      margin: const EdgeInsets.only(top: 12, bottom: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.22),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),

                    // Header
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.05,
                        vertical: screenHeight * 0.015,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: Colors.white.withOpacity(0.07),
                            width: 1.0,
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Close button
                          GestureDetector(
                            onTap: () {
                              if (!isPosting) Navigator.pop(context);
                            },
                            child: Container(
                              width: screenWidth * 0.1,
                              height: screenWidth * 0.1,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.08),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.1),
                                  width: 1,
                                ),
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: screenWidth * 0.055,
                              ),
                            ),
                          ),
                          // Title
                          Text(
                            'Create Post',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.048,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                          // Spacer to balance close button
                          SizedBox(
                            width: screenWidth * 0.1,
                            height: screenWidth * 0.1,
                          ),
                        ],
                      ),
                    ),

                    // Content area - scrollable
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.05,
                          vertical: screenHeight * 0.018,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: AppColors.rainbowGradient,
                                  ),
                                  child: ProfileImageWidget(
                                    imageUrl:
                                        HiveStorageService.getProfileImage() ??
                                            '',
                                    assetPath: 'assets/images/profile.png',
                                    size: screenWidth * 0.12,
                                  ),
                                ),
                                SizedBox(width: screenWidth * 0.035),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        HiveStorageService.getName() ?? 'Talent',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: screenWidth * 0.04,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      TextField(
                                        controller: _captionController,
                                        autofocus: true,
                                        maxLines: null,
                                        minLines: 2,
                                        onChanged: (_) => setModalState(() {}),
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: screenWidth * 0.042,
                                          height: 1.5,
                                        ),
                                        cursorColor: AppColors.rainbowAccent,
                                        decoration: InputDecoration(
                                          hintText: _postHintCarouselTexts[
                                              _postHintIndex],
                                          hintStyle: TextStyle(
                                            color: Colors.white.withOpacity(0.35),
                                            fontSize: screenWidth * 0.04,
                                          ),
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            SizedBox(height: screenHeight * 0.025),

                            // Selected images preview
                            if (uploadState.selectedImages.isNotEmpty) ...[
                              SizedBox(
                                height: screenWidth * 0.32,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount:
                                      uploadState.selectedImages.length,
                                  itemBuilder: (context, index) {
                                    final file =
                                        uploadState.selectedImages[index];
                                    return Container(
                                      width: screenWidth * 0.32,
                                      margin: EdgeInsets.only(
                                          right: screenWidth * 0.025),
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(16),
                                        border: Border.all(
                                          color: Colors.white.withOpacity(0.12),
                                          width: 1,
                                        ),
                                      ),
                                      child: Stack(
                                        children: [
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(15),
                                            child: Image.file(
                                              File(file.path),
                                              width: screenWidth * 0.32,
                                              height: screenWidth * 0.32,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                          Positioned(
                                            top: 6,
                                            right: 6,
                                            child: GestureDetector(
                                              onTap: () {
                                                uploadNotifier
                                                    .removeImageAt(index);
                                                setModalState(() {});
                                              },
                                              child: Container(
                                                width: 24,
                                                height: 24,
                                                decoration: BoxDecoration(
                                                  color: Colors.black
                                                      .withOpacity(0.65),
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: Colors.white
                                                        .withOpacity(0.3),
                                                    width: 1,
                                                  ),
                                                ),
                                                child: const Icon(
                                                  Icons.close,
                                                  size: 14,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.06),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.08),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.photo_size_select_actual_outlined,
                                        color: AppColors.rainbowAccent,
                                        size: 14,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${uploadState.selectedImages.length}/5 files selected',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: screenWidth * 0.032,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],

                            SizedBox(height: screenHeight * 0.02),
                          ],
                        ),
                      ),
                    ),

                    // Bottom action bar
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.05,
                        vertical: screenHeight * 0.016,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF171722),
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withOpacity(0.08),
                            width: 1,
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Gallery icon
                          GestureDetector(
                            onTap: isPosting
                                ? null
                                : () async {
                                    if (uploadState.selectedImages.length >= 5) {
                                      AppMessenger.showSnackBar(
                                        context,
                                        const SnackBar(
                                          content: Text(
                                              'Maximum 5 files can be selected'),
                                          duration: Duration(seconds: 2),
                                        ),
                                      );
                                      return;
                                    }
                                    await uploadNotifier.pickImages(
                                        maxSelection: 5);
                                    setModalState(() {});
                                  },
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: screenWidth * 0.04,
                                vertical: screenHeight * 0.012,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.07),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.1),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.photo_library_outlined,
                                    color: AppColors.rainbowAccent,
                                    size: screenWidth * 0.055,
                                  ),
                                  SizedBox(width: screenWidth * 0.02),
                                  Text(
                                    'Add Media',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: screenWidth * 0.035,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // Post button
                          GestureDetector(
                            onTap: isPosting
                                ? null
                                : () async {
                                    final caption =
                                        _captionController.text.trim();
                                    if (caption.isEmpty &&
                                        uploadState.selectedImages.isEmpty) {
                                      AppMessenger.showSnackBar(
                                        context,
                                        const SnackBar(
                                          content: Text(
                                              'Please add a caption or image'),
                                          duration: Duration(seconds: 2),
                                        ),
                                      );
                                      return;
                                    }

                                    setModalState(() {
                                      isSubmitting = true;
                                    });

                                    try {
                                      // Upload images if any
                                      if (uploadState.selectedImages.isNotEmpty) {
                                        await uploadNotifier.uploadAllImages(
                                          onComplete: (urls) async {
                                            if (!mounted) return;
                                            await createPost(
                                              caption: caption,
                                              imageUrls: urls,
                                            );
                                            // Clear state after creating the post
                                            uploadNotifier.clear();
                                            _captionController.clear();
                                            if (context.mounted) {
                                              Navigator.pop(context);
                                            }
                                          },
                                        );
                                      } else {
                                        await createPost(
                                          caption: caption,
                                          imageUrls: const [],
                                        );
                                        uploadNotifier.clear();
                                        _captionController.clear();
                                        if (context.mounted) {
                                          Navigator.pop(context);
                                        }
                                      }
                                    } catch (e) {
                                      debugPrint('Error creating post: $e');
                                    } finally {
                                      if (context.mounted) {
                                        setModalState(() {
                                          isSubmitting = false;
                                        });
                                      }
                                    }
                                  },
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 200),
                              opacity: isPosting
                                  ? 0.7
                                  : (hasContent ? 1.0 : 0.6),
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: screenWidth * 0.065,
                                  vertical: screenHeight * 0.014,
                                ),
                                decoration: BoxDecoration(
                                  gradient: AppColors.rainbowGradient,
                                  borderRadius: BorderRadius.circular(25),
                                  boxShadow: hasContent
                                      ? [
                                          BoxShadow(
                                            color: AppColors.rainbowAccent
                                                .withOpacity(0.35),
                                            blurRadius: 10,
                                            offset: const Offset(0, 3),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: isPosting
                                    ? SizedBox(
                                        width: screenWidth * 0.05,
                                        height: screenWidth * 0.05,
                                        child: const CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                  Colors.white),
                                        ),
                                      )
                                    : Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Post',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: screenWidth * 0.042,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.3,
                                            ),
                                            textScaler:
                                                const TextScaler.linear(1.0),
                                          ),
                                          SizedBox(width: screenWidth * 0.02),
                                          Icon(
                                            Icons.send_rounded,
                                            color: Colors.white,
                                            size: screenWidth * 0.048,
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showCommentsSheet(BuildContext context, Map<String, dynamic>? post) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;
    final sheetHeight = isTablet ? screenHeight * 0.78 : screenHeight * 0.85;
    final headerPad = isTablet ? 20.0 : screenWidth * 0.04;
    final headerFont =
        isTablet ? (screenWidth * 0.03).clamp(20.0, 28.0) : screenWidth * 0.04;
    final emptyFont =
        isTablet ? (screenWidth * 0.02).clamp(13.0, 16.0) : screenWidth * 0.045;
    final inputHintFont =
        isTablet ? (screenWidth * 0.018).clamp(12.0, 14.0) : screenWidth * 0.04;
    final inputPad = isTablet ? 18.0 : screenWidth * 0.04;
    final inputAvatar = isTablet ? 52.0 : screenWidth * 0.12;

    // Set loading state when opening comments
    setState(() {
      _isLoadingComments = true;
    });

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(
        minWidth: screenWidth,
        maxWidth: screenWidth,
      ),
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF2A2A2A),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(30),
            topRight: Radius.circular(30),
          ),
        ),
        child: SafeArea(
          child: StatefulBuilder(
            builder: (context, setModalState) {
              // Simulate API call - remove this when API is connected
              if (_isLoadingComments) {
                Future.delayed(const Duration(seconds: 1), () {
                  if (mounted) {
                    setState(() {
                      _isLoadingComments = false;
                    });
                    setModalState(() {});
                  }
                });
              }

              return Padding(
                  padding: EdgeInsets.only(
                      bottom: MediaQuery.of(context).viewInsets.bottom),
                  child: Container(
                    width: screenWidth,
                    height: sheetHeight,
                    decoration: const BoxDecoration(
                      color: Color(0xFF3A3A3A),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(30),
                        topRight: Radius.circular(30),
                      ),
                    ),
                    child: Column(
                      children: [
                        // Header
                        Padding(
                          padding: EdgeInsets.all(headerPad),
                          child: Column(
                            children: [
                              // Handle indicator
                              Container(
                                width: isTablet
                                    ? (screenWidth * 0.09).clamp(60.0, 96.0)
                                    : screenWidth * 0.15,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Colors.grey[600],
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              SizedBox(height: screenHeight * 0.02),
                              Text(
                                'Comments',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: headerFont,
                                  fontWeight: FontWeight.bold,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ],
                          ),
                        ),

                        // Loading or content
                        Expanded(
                          child: _isLoadingComments
                              ? _buildCommentsShimmer(screenWidth, screenHeight)
                              : post != null &&
                                      (post['comments'] as List<dynamic>? ?? [])
                                          .isNotEmpty
                                  ? _buildCommentsList(
                                      post['comments'] as List<dynamic>,
                                      screenWidth,
                                      screenHeight)
                                  : Center(
                                      child: Text(
                                        'Be the first to comment',
                                        style: TextStyle(
                                          color: Colors.grey[500],
                                          fontSize: emptyFont,
                                        ),
                                        textScaler:
                                            const TextScaler.linear(1.0),
                                      ),
                                    ),
                        ),

                        // Comment input
                        Container(
                          padding: EdgeInsets.all(inputPad),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2A2A2A),
                          ),
                          child: Row(
                            children: [
                              ProfileImageWidget(
                                imageUrl:
                                    HiveStorageService.getProfileImage() ?? '',
                                assetPath: 'assets/images/profile.png',
                                size: inputAvatar,
                              ),
                              SizedBox(
                                  width: isTablet ? 14 : screenWidth * 0.03),
                              Expanded(
                                child: TextField(
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: inputHintFont,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Write your comment...',
                                    hintStyle: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: inputHintFont,
                                    ),
                                    border: InputBorder.none,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: isTablet
                                          ? (screenWidth * 0.02)
                                              .clamp(14.0, 24.0)
                                          : screenWidth * 0.04,
                                      vertical:
                                          isTablet ? 12 : screenHeight * 0.015,
                                    ),
                                  ),
                                  onSubmitted: (value) {
                                    if (value.trim().isNotEmpty &&
                                        post != null) {
                                      _handleAddComment(post, value.trim());
                                      Navigator.pop(context);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ));
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;
    final isOrgUser = _isOrgUser;
    final talentsState = ref.watch(homeTalentsProvider);
    final talents =
        talentsState.talents.map((talent) => talent.toMap()).toList();
    final filteredTalents = _filterDiscoverTalents(talents);
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          RefreshIndicator(
            onRefresh: _onRefresh,
            color: Colors.white,
            backgroundColor: Colors.black,
            child: CustomScrollView(
              physics: (_isLoadingPosts || talentsState.isLoading)
                  ? NeverScrollableScrollPhysics()
                  : AlwaysScrollableScrollPhysics(),
              controller: _scrollController,
              slivers: [
                SliverToBoxAdapter(
                  child: isOrgUser
                      ? HorizontalPadding(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: SizedBox(
                              width: isTablet
                                  ? (screenWidth * 0.42).clamp(280.0, 420.0)
                                  : screenWidth / 2,
                              child: _buildDiscoverSwitch(screenWidth),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                if (_canUploadPost())
                  SliverToBoxAdapter(
                    child: GestureDetector(
                      onTap: _showCreatePostSheet,
                      child: Container(
                        margin: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                          vertical: screenHeight * 0.01,
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                          vertical: screenHeight * 0.014,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF262636),
                              Color(0xFF181824),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.1),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: AppColors.rainbowGradient,
                              ),
                              child: ProfileImageWidget(
                                imageUrl:
                                    HiveStorageService.getProfileImage() ?? '',
                                assetPath: 'assets/images/profile.png',
                                size: screenWidth * 0.11,
                              ),
                            ),
                            SizedBox(width: screenWidth * 0.035),
                            Expanded(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 280),
                                transitionBuilder: (child, animation) =>
                                    FadeTransition(
                                  opacity: animation,
                                  child: child,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _postHintCarouselTexts[_postHintIndex],
                                        key: ValueKey<int>(_postHintIndex),
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: screenWidth * 0.035,
                                          fontWeight: FontWeight.w400,
                                        ),
                                        textScaler: const TextScaler.linear(1.0),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(width: screenWidth * 0.02),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.rainbowAccent.withOpacity(0.12),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.rainbowAccent.withOpacity(0.25),
                                  width: 1,
                                ),
                              ),
                              child: Icon(
                                Icons.add_photo_alternate_rounded,
                                color: AppColors.rainbowAccent,
                                size: screenWidth * 0.05,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (isOrgUser && _discoverTab == _DiscoverTab.talents) ...[
                  SliverToBoxAdapter(
                    child: _buildDiscoverTalentsControls(
                      screenWidth,
                      screenHeight,
                      talentsState,
                    ),
                  ),
                  if (talentsState.isLoading)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.04,
                        vertical: screenHeight * 0.02,
                      ),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: isTablet ? 3 : 2,
                          crossAxisSpacing: isTablet
                              ? screenWidth * 0.02
                              : screenWidth * 0.03,
                          mainAxisSpacing: isTablet
                              ? screenWidth * 0.02
                              : screenWidth * 0.03,
                          childAspectRatio: isTablet ? 0.7 : 0.65,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => TalentListingSchimmer(
                            screenWidth: screenWidth,
                          ),
                          childCount: 9,
                        ),
                      ),
                    )
                  else if (filteredTalents.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                          vertical: screenHeight * 0.05,
                        ),
                        child: Center(
                          child: Text(
                            _talentsSearchQuery.isNotEmpty ||
                                    _selectedTalentCategory != 'All'
                                ? 'No talents match your filters'
                                : 'No talents available',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.045,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.04,
                        vertical: screenHeight * 0.02,
                      ),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: isTablet ? 3 : 2,
                          crossAxisSpacing: isTablet
                              ? screenWidth * 0.02
                              : screenWidth * 0.03,
                          mainAxisSpacing: isTablet
                              ? screenWidth * 0.02
                              : screenWidth * 0.03,
                          childAspectRatio: isTablet ? 0.7 : 0.65,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final talent =
                                TalentModel.fromJson(filteredTalents[index], 0);
                            return TalentCard(
                              talent: talent,
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                            );
                          },
                          childCount: filteredTalents.length,
                        ),
                      ),
                    ),
                ] else ...[
                  if (_isLoadingPosts)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(
                        vertical: screenHeight * 0.04,
                      ),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            return _buildFeedPostShimmer(
                                screenWidth, screenHeight);
                          },
                          childCount: 3,
                        ),
                      ),
                    )
                  else ...[
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          return _buildFeedPost(
                            context,
                            _feedPosts[index],
                            screenWidth,
                            screenHeight,
                          );
                        },
                        childCount: _feedPosts.length,
                      ),
                    ),
                    // SliverToBoxAdapter(
                    //   child: Padding(
                    //     padding: EdgeInsets.only(bottom: screenHeight * 0.02),
                    //     child: Center(
                    //       child: _hasMore
                    //           ? GradientButton(
                    //               borderRadius: 22,
                    //               onPressed:
                    //                   _isLoadingMore ? null : _loadMorePosts,
                    //               child: SizedBox(
                    //                 width: screenWidth * 0.35,
                    //                 height: screenHeight * 0.05,
                    //                 child: Stack(
                    //                   alignment: Alignment.center,
                    //                   children: [
                    //                     Opacity(
                    //                       opacity: _isLoadingMore ? 0 : 1,
                    //                       child: Row(
                    //                         mainAxisAlignment:
                    //                             MainAxisAlignment.center,
                    //                         mainAxisSize: MainAxisSize.min,
                    //                         children: const [
                    //                           Icon(
                    //                             Icons.keyboard_arrow_down_sharp,
                    //                             size: 26,
                    //                           ),
                    //                           SizedBox(width: 8),
                    //                           Text(
                    //                             'Load More',
                    //                             style: TextStyle(
                    //                                 fontWeight:
                    //                                     FontWeight.w600),
                    //                           ),
                    //                         ],
                    //                       ),
                    //                     ),
                    //                     if (_isLoadingMore)
                    //                       const SizedBox(
                    //                         height: 20,
                    //                         width: 20,
                    //                         child:
                    //                             const GradientCircularProgressIndicator(
                    //                           strokeWidth: 2,
                    //                         ),
                    //                       ),
                    //                   ],
                    //                 ),
                    //               ),
                    //             )
                    //           : const Padding(
                    //               padding: EdgeInsets.all(8.0),
                    //               child: Text(
                    //                 'No more posts.',
                    //                 style: TextStyle(
                    //                   color: Colors.grey,
                    //                 ),
                    //               ),
                    //             ),
                    //     ),
                    //   ),
                    // ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: isTablet ? 24.0 : 14.w,
                          right: isTablet ? 24.0 : 14.w,
                          bottom: screenHeight * 0.03,
                        ),
                        child: _hasMore
                            ? SizedBox(
                                width: double.infinity,
                                child: GradientButton(
                                  borderRadius: 22,
                                  onPressed:
                                      _isLoadingMore ? null : _loadMorePosts,
                                  child: SizedBox(
                                    height: screenHeight * 0.052,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Opacity(
                                          opacity: _isLoadingMore ? 0 : 1,
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: const [
                                              Icon(
                                                Icons.keyboard_arrow_down_sharp,
                                                size: 26,
                                              ),
                                              SizedBox(width: 8),
                                              Text(
                                                'Load More',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (_isLoadingMore)
                                          const SizedBox(
                                            height: 20,
                                            width: 20,
                                            child:
                                                GradientCircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(8.0),
                                  child: Text(
                                    'No more posts.',
                                    style: TextStyle(
                                      color: Colors.grey,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildFeedPost(
    BuildContext context,
    Map<String, dynamic> post,
    double screenWidth,
    double screenHeight,
  ) {
    final isTablet = screenWidth > 600;
    final postId = int.tryParse((post['id'] ?? '').toString()) ?? 0;
    final isCaptionExpanded = _expandedCaptionPostIds.contains(postId);
    final isBookmarked = _bookmarkedPostIds.contains(postId);
    final isLiked = post['isLiked'] == true;
    final likeCount = post['likes'] ?? 0;
    final comments = post['comments'] as List<dynamic>? ?? [];
    final commentCount = comments.length;
    final shareCount = post['shares'] ?? post['sharesCount'] ?? 22;

    final singleImageUrl = post['imageUrl'] as String? ?? '';
    final imageUrls = (post['imageUrls'] is List)
        ? (post['imageUrls'] as List)
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty)
            .toList()
        : <String>[];
    if (imageUrls.isEmpty && singleImageUrl.trim().isNotEmpty) {
      imageUrls.add(singleImageUrl);
    }

    final currentBusinessType =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
    final currentProductId = HiveStorageService.getProductId();
    final currentUserId = HiveStorageService.getUserId();
    final postTalentId =
        int.tryParse((post['talentId'] ?? post['talent_id'] ?? '').toString());
    final ownTalentPost = currentBusinessType == 'talent' &&
        postTalentId != null &&
        (postTalentId == currentProductId || postTalentId == currentUserId);
    final actionsState = ref.watch(feedPostActionsProvider);
    final isDeleting =
        postId > 0 && actionsState.deletingPostIds.contains(postId);
    final hasSingleMedia = imageUrls.length == 1;
    final hasVideoMedia = imageUrls.any(_isVideoUrl);

    final cardRadius = isTablet ? 28.0 : 24.r;
    final mediaRadius = isTablet ? 20.0 : 18.r;

    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isTablet ? 24.0 : 14.w,
        vertical: isTablet ? 12.0 : 8.h,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1B20),
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(
          color: Colors.white.withOpacity(0.08),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      padding: EdgeInsets.all(isTablet ? 20.0 : 15.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header Row (Avatar with decorative ring, Name + Verified Badge, Subtitle, 3-dots Menu)
          Row(
            children: [
              // Avatar with subtle decorative gradient ring matching app theme
              Container(
                width: isTablet ? 48.0 : 44.w,
                height: isTablet ? 48.0 : 44.w,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                    colors: [
                      Color(0xFFFF7A1A),
                      Color(0xFFAC8E3F),
                      Color(0xFF3FD6B8),
                      Color(0xFFFF7A1A),
                    ],
                  ),
                ),
                padding: const EdgeInsets.all(2.0),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF1B1B20),
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(1.5),
                  child: ProfileImageWidget(
                    imageUrl: (post['senderimage'] != null &&
                            post['senderimage'].toString().isNotEmpty)
                        ? post['senderimage'].toString()
                        : null,
                    assetPath: 'assets/images/profile.png',
                    size: isTablet ? 40.0 : 38.w,
                  ),
                ),
              ),
              SizedBox(width: isTablet ? 14.0 : 11.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            post['userName'] ?? 'Unknown',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isTablet ? 16.0 : 15.sp,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ),
                        SizedBox(width: 5.w),
                        Icon(
                          Icons.verified_rounded,
                          color: const Color(0xFF3897F0),
                          size: isTablet ? 17.0 : 15.5.sp,
                        ),
                      ],
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      'Posted by ${post['userName'] ?? 'Talent'} • ${post['timestamp'] ?? 'Just now'}',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: isTablet ? 12.0 : 11.5.sp,
                        fontWeight: FontWeight.w400,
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

          // 2. Post Description (Above Media, matching reference UI)
          if (post['description'] != null &&
              post['description'].toString().trim().isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.only(
                top: 11.h,
                bottom: 12.h,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final descText = post['description'].toString().trim();
                  final textStyle = TextStyle(
                    color: Colors.white.withOpacity(0.92),
                    fontSize: isTablet ? 14.5 : 13.5.sp,
                    height: 1.45,
                    fontWeight: FontWeight.w400,
                  );

                  // Measure whether the text exceeds 2 lines within available width
                  final textPainter = TextPainter(
                    text: TextSpan(text: descText, style: textStyle),
                    maxLines: 2,
                    textDirection: TextDirection.ltr,
                  )..layout(maxWidth: constraints.maxWidth);

                  final bool exceedsTwoLines = textPainter.didExceedMaxLines;

                  return GestureDetector(
                    onTap: exceedsTwoLines
                        ? () {
                            setState(() {
                              if (_expandedCaptionPostIds.contains(postId)) {
                                _expandedCaptionPostIds.remove(postId);
                              } else {
                                _expandedCaptionPostIds.add(postId);
                              }
                            });
                          }
                        : null,
                    child: RichText(
                      maxLines: isCaptionExpanded ? null : 2,
                      overflow: isCaptionExpanded
                          ? TextOverflow.visible
                          : (exceedsTwoLines
                              ? TextOverflow.ellipsis
                              : TextOverflow.visible),
                      text: TextSpan(
                        style: textStyle,
                        children: [
                          TextSpan(text: descText),
                          if (exceedsTwoLines && !isCaptionExpanded)
                            TextSpan(
                              text: ' ...more',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: isTablet ? 14.5 : 13.5.sp,
                              ),
                            ),
                          if (exceedsTwoLines && isCaptionExpanded)
                            TextSpan(
                              text: '  less',
                              style: TextStyle(
                                color: Colors.grey[400],
                                fontWeight: FontWeight.w600,
                                fontSize: isTablet ? 13.0 : 12.sp,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ] else ...[
            SizedBox(height: 10.h),
          ],

          // 3. Post Media (Rounded image/video with Double-tap to like)
          if (imageUrls.isNotEmpty) ...[
            _DoubleTapDetector(
              onSingleTap: hasVideoMedia
                  ? null
                  : () {
                      showGeneralDialog(
                        context: context,
                        barrierDismissible: true,
                        barrierLabel: "Post",
                        barrierColor: Colors.black.withOpacity(0.6),
                        transitionDuration: const Duration(milliseconds: 300),
                        pageBuilder: (context, animation, secondaryAnimation) {
                          return Material(
                            color: Colors.transparent,
                            child: PostPage(
                              post: post,
                              onLike: () => _handleLike(post),
                            ),
                          );
                        },
                        transitionBuilder:
                            (context, animation, secondaryAnimation, child) {
                          final curved = CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                            reverseCurve: Curves.linear,
                          );
                          final bool isClosing =
                              animation.status == AnimationStatus.reverse;
                          return IgnorePointer(
                            ignoring: isClosing,
                            child: Opacity(
                              opacity: isClosing ? 0.0 : curved.value,
                              child: Transform.scale(
                                scale: isClosing
                                    ? 1.0
                                    : Tween(begin: 0.96, end: 1.0)
                                        .evaluate(curved),
                                child: child,
                              ),
                            ),
                          );
                        },
                      );
                    },
              onDoubleTap: post['isLiked'] == true
                  ? null
                  : () {
                      _handleLike(post);
                    },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(mediaRadius),
                child: hasSingleMedia
                    ? AspectRatio(
                        aspectRatio: 1.15,
                        child: _isVideoUrl(imageUrls.first)
                            ? _buildVideoPlayer(
                                imageUrls.first,
                                screenWidth,
                                screenHeight,
                              )
                            : Image.network(
                                imageUrls.first,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: Colors.grey[900],
                                    child: Center(
                                      child: Icon(
                                        Icons.error_outline,
                                        color: Colors.grey[600],
                                        size: 40.sp,
                                      ),
                                    ),
                                  );
                                },
                                loadingBuilder:
                                    (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return Container(
                                    color: Colors.grey[900],
                                    child: const Center(
                                      child:
                                          GradientCircularProgressIndicator(),
                                    ),
                                  );
                                },
                              ),
                      )
                    : SizedBox(
                        height: screenWidth * 0.75,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: imageUrls.length,
                          separatorBuilder: (_, __) => SizedBox(width: 8.w),
                          itemBuilder: (context, index) {
                            final mediaUrl = imageUrls[index];
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(mediaRadius),
                              child: SizedBox.square(
                                dimension: screenWidth * 0.75,
                                child: _isVideoUrl(mediaUrl)
                                    ? _buildVideoPlayer(
                                        mediaUrl,
                                        screenWidth,
                                        screenHeight,
                                      )
                                    : Image.network(
                                        mediaUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) {
                                          return Container(
                                            color: Colors.grey[900],
                                            child: Center(
                                              child: Icon(
                                                Icons.error_outline,
                                                color: Colors.grey[600],
                                                size: 40.sp,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ),
            SizedBox(height: 14.h),
          ],

          // 4. Bottom Action Bar (Interaction Pills: Like, Comment, Repost/Share, Bookmark)
          Row(
            children: [
              // Like Pill
              InkWell(
                onTap: () => _handleLike(post),
                borderRadius: BorderRadius.circular(22.r),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isTablet ? 16.0 : 13.w,
                    vertical: isTablet ? 9.0 : 7.h,
                  ),
                  decoration: BoxDecoration(
                    color: isLiked
                        ? AppColors.notice.withOpacity(0.18)
                        : Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(22.r),
                    border: Border.all(
                      color: isLiked
                          ? AppColors.notice.withOpacity(0.40)
                          : Colors.white.withOpacity(0.06),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isLiked
                            ? Icons.thumb_up_alt_rounded
                            : Icons.thumb_up_alt_outlined,
                        size: isTablet ? 17.0 : 16.sp,
                        color: isLiked ? AppColors.notice : Colors.white,
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        likeCount > 0 ? '$likeCount' : '0',
                        style: TextStyle(
                          color: isLiked ? AppColors.notice : Colors.white,
                          fontSize: isTablet ? 13.5 : 12.5.sp,
                          fontWeight: FontWeight.w600,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 10.w),

              // Share Pill
              InkWell(
                onTap: () {
                  shareFeedPost(context: context, post: post);
                },
                borderRadius: BorderRadius.circular(22.r),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isTablet ? 16.0 : 14.w,
                    vertical: isTablet ? 9.0 : 7.h,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(22.r),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.06),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.share_outlined,
                        size: isTablet ? 17.0 : 16.sp,
                        color: Colors.white70,
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        'Share',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isTablet ? 13.5 : 12.5.sp,
                          fontWeight: FontWeight.w600,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVideoPlayer(
      String videoUrl, double screenWidth, double screenHeight) {
    return _TapToPlayNetworkVideo(
      videoUrl: videoUrl,
      playIconSize: screenWidth * 0.2,
      labelFontSize: screenWidth * 0.04,
    );
  }

  bool _isVideoUrl(String url) {
    final lower = url.toLowerCase();
    return lower.endsWith('.mp4') || lower.endsWith('.mov');
  }

  Future<void> _handleLike(Map<String, dynamic> post) async {
    if (_currentUserId == null) return;

    final postId = post['id'];

    // Store initial values from current state (for revert on error)
    final initialLikes = post['likes'] as int? ?? 0;
    final initialLikedBy =
        List<int>.from(post['likedBy'] as List<dynamic>? ?? []);
    final isCurrentlyLiked = post['isLiked'] == true;

    // First, fetch fresh post data from API to get current live state
    int? parsedPostId =
        postId is int ? postId : int.tryParse(postId.toString());
    if (parsedPostId == null) {
      debugPrint('Cannot like post: invalid postId');
      return;
    }

    Map<String, dynamic>? freshPostData;
    try {
      final freshPostResponse = await GetAllPostsService.getPostById(
        postId: parsedPostId,
      );

      final responseData = jsonDecode(freshPostResponse.body);
      if (responseData['success'] == 1 && responseData['result'] != null) {
        final List<dynamic> postsData = responseData['result']['data'] ?? [];
        if (postsData.isNotEmpty) {
          freshPostData = postsData.first as Map<String, dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error fetching fresh post data before like: $e');
      // Continue with local state if fetch fails
    }

    // Use fresh data if available, otherwise fall back to current post data
    final currentPostData = freshPostData ?? post['_originalApiData'] ?? post;

    // Get current like state from fresh/live data
    final currentLikes = currentPostData['likes'] as int? ?? 0;
    final currentLikedByRaw =
        currentPostData['liked_by'] as List<dynamic>? ?? [];
    final currentLikedBy = currentLikedByRaw
        .map((e) => e is int ? e : int.tryParse(e.toString()))
        .whereType<int>()
        .toList();
    final isLikedInLiveData = currentLikedBy.contains(_currentUserId);

    // Calculate new values based on live data
    final updatedLikedBy = List<int>.from(currentLikedBy);
    int updatedLikesCount;

    if (isLikedInLiveData) {
      // Remove like
      updatedLikedBy.remove(_currentUserId);
      updatedLikesCount = currentLikes > 0 ? currentLikes - 1 : 0;
    } else {
      // Add like
      if (!updatedLikedBy.contains(_currentUserId!)) {
        updatedLikedBy.add(_currentUserId!);
      }
      updatedLikesCount = currentLikes + 1;
    }

    // Optimistically update UI first
    setState(() {
      final index = _feedPosts.indexWhere((p) => p['id'] == postId);
      if (index != -1) {
        _feedPosts[index]['likes'] = updatedLikesCount;
        _feedPosts[index]['isLiked'] = !isLikedInLiveData;
        _feedPosts[index]['likedBy'] = updatedLikedBy;

        // Also update the original API data so subsequent updates use latest state
        final originalApiData =
            _feedPosts[index]['_originalApiData'] as Map<String, dynamic>?;
        if (originalApiData != null) {
          originalApiData['likes'] = updatedLikesCount;
          originalApiData['liked_by'] = updatedLikedBy;
        }
      }
    });

    // Prepare updated post data for API call using fresh data
    final updatedPostData = Map<String, dynamic>.from(currentPostData);

    // Update likes and liked_by in the post data
    updatedPostData['likes'] = updatedLikesCount;
    updatedPostData['liked_by'] = updatedLikedBy;

    // Store post ID before removing it (needed for extras.find.id)
    final postIdForApi = updatedPostData['id'] ?? updatedPostData['_id'];

    // Remove keys that shouldn't be sent to API
    const keysToRemove = [
      "organization_id",
      "store_id",
      "id",
      "_id",
      "created_on",
      "modified_on",
      "created_by",
      "is_deleted",
    ];

    for (final key in keysToRemove) {
      updatedPostData.remove(key);
    }

    // Update via API
    try {
      final response = await FeedsInteractionService.updatePostLikes(
        postData: updatedPostData,
        postId: postIdForApi,
        userId: _currentUserId!,
        updatedLikesCount: updatedLikesCount,
        updatedLikedByList: updatedLikedBy,
      );

      // Check response body for success status
      final responseData = jsonDecode(response.body);
      if (responseData['success'] != 1) {
        final errorMessage = responseData['message'] ?? 'Failed to update like';
        throw Exception(errorMessage);
      }

      // Fetch fresh post data from API to get latest state
      try {
        final int? parsedPostId = postIdForApi is int
            ? postIdForApi
            : (postIdForApi != null
                ? int.tryParse(postIdForApi.toString())
                : null);

        if (parsedPostId == null) {
          debugPrint('Cannot fetch fresh post: invalid postId');
          return;
        }

        final freshPostResponse = await GetAllPostsService.getPostById(
          postId: parsedPostId,
        );

        final freshPostData = jsonDecode(freshPostResponse.body);
        if (freshPostData['success'] == 1 && freshPostData['result'] != null) {
          final List<dynamic> postsData = freshPostData['result']['data'] ?? [];
          if (postsData.isNotEmpty && mounted) {
            final freshPost = postsData.first as Map<String, dynamic>;
            final mappedPost = _mapApiPostToFeedPost(freshPost);

            // Update the post in feed with fresh data
            setState(() {
              final index = _feedPosts.indexWhere((p) => p['id'] == postId);
              if (index != -1) {
                _feedPosts[index] = mappedPost;
              }
            });
          }
        }
      } catch (e) {
        debugPrint('Error fetching fresh post data: $e');
        // Continue even if fetching fresh data fails - optimistic update is already done
      }

      print('Like updated successfully');
    } catch (e) {
      // Revert UI on error - restore to previous state
      if (mounted) {
        setState(() {
          final index = _feedPosts.indexWhere((p) => p['id'] == postId);
          if (index != -1) {
            // Revert post data
            _feedPosts[index]['likes'] = initialLikes;
            _feedPosts[index]['isLiked'] = isCurrentlyLiked;
            _feedPosts[index]['likedBy'] = List<int>.from(initialLikedBy);

            // Also revert the original API data
            final originalApiData =
                _feedPosts[index]['_originalApiData'] as Map<String, dynamic>?;
            if (originalApiData != null) {
              originalApiData['likes'] = initialLikes;
              originalApiData['liked_by'] = List<int>.from(initialLikedBy);
            }
          }
        });

        // Show error message to user
        AppMessenger.showSnackBar(
          context,
          SnackBar(
            content: Text('Something went wrong. Please try again.'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Widget _buildFeedPostShimmer(double screenWidth, double screenHeight) {
    final isTablet = screenWidth > 600;
    final cardRadius = isTablet ? 28.0 : 24.r;
    final mediaRadius = isTablet ? 20.0 : 18.r;

    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isTablet ? 24.0 : 14.w,
        vertical: isTablet ? 12.0 : 8.h,
      ),
      padding: EdgeInsets.all(isTablet ? 20.0 : 15.w),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1B20),
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(
          color: Colors.white.withOpacity(0.08),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Post header shimmer
          Row(
            children: [
              ShimmerWidget.rectangular(
                width: isTablet ? 48.0 : 44.w,
                height: isTablet ? 48.0 : 44.w,
                borderRadius: (isTablet ? 48.0 : 44.w) / 2,
              ),
              SizedBox(width: isTablet ? 14.0 : 11.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerWidget.rectangular(
                      height: 14.h,
                      width: screenWidth * 0.35,
                      borderRadius: 4,
                    ),
                    SizedBox(height: 6.h),
                    ShimmerWidget.rectangular(
                      height: 10.h,
                      width: screenWidth * 0.25,
                      borderRadius: 4,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),

          // Post description shimmer
          ShimmerWidget.rectangular(
            height: 12.h,
            width: double.infinity,
            borderRadius: 4,
          ),
          SizedBox(height: 6.h),
          ShimmerWidget.rectangular(
            height: 12.h,
            width: screenWidth * 0.55,
            borderRadius: 4,
          ),
          SizedBox(height: 14.h),

          // Post image shimmer
          ShimmerWidget.rectangular(
            height: screenWidth * 0.68,
            width: double.infinity,
            borderRadius: mediaRadius,
          ),
          SizedBox(height: 14.h),

          // Post action pills shimmer (Like & Share only)
          Row(
            children: [
              ShimmerWidget.rectangular(
                height: 32.h,
                width: 68.w,
                borderRadius: 22,
              ),
              SizedBox(width: 10.w),
              ShimmerWidget.rectangular(
                height: 32.h,
                width: 68.w,
                borderRadius: 22,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCommentsShimmer(double screenWidth, double screenHeight) {
    final isTablet = screenWidth > 600;
    final listPad = isTablet ? 20.0 : screenWidth * 0.04;
    final itemGap = isTablet ? 18.0 : screenHeight * 0.02;
    final avatarSize = isTablet ? 52.0 : screenWidth * 0.12;
    final avatarRadius = avatarSize / 2;
    final rowGap = isTablet ? 14.0 : screenWidth * 0.03;
    final lineHeight = isTablet
        ? (screenWidth * 0.013).clamp(10.0, 12.0)
        : screenHeight * 0.015;
    final lineGapMain = isTablet ? 9.0 : screenHeight * 0.008;
    final lineGapSub = isTablet ? 7.0 : screenHeight * 0.005;
    final nameLineWidth = isTablet
        ? (screenWidth * 0.16).clamp(120.0, 180.0)
        : screenWidth * 0.25;
    final bodyLineWidth =
        isTablet ? (screenWidth * 0.52).clamp(320.0, 520.0) : screenWidth * 0.6;

    return ListView.builder(
      padding: EdgeInsets.all(listPad),
      itemCount: 5, // Show 5 shimmer comments
      itemBuilder: (context, index) {
        return Padding(
          padding: EdgeInsets.only(bottom: itemGap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerWidget.rectangular(
                height: avatarSize,
                width: avatarSize,
                borderRadius: avatarRadius,
              ),
              SizedBox(width: rowGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerWidget.rectangular(
                      height: lineHeight,
                      width: nameLineWidth,
                      borderRadius: 4,
                    ),
                    SizedBox(height: lineGapMain),
                    ShimmerWidget.rectangular(
                      height: lineHeight,
                      width: double.infinity,
                      borderRadius: 4,
                    ),
                    SizedBox(height: lineGapSub),
                    ShimmerWidget.rectangular(
                      height: lineHeight,
                      width: bodyLineWidth,
                      borderRadius: 4,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCommentsList(
      List<dynamic> comments, double screenWidth, double screenHeight) {
    final isTablet = screenWidth > 600;
    final listPad = isTablet ? 20.0 : screenWidth * 0.04;
    final avatarSize = isTablet ? 52.0 : screenWidth * 0.12;
    final nameFont =
        isTablet ? (screenWidth * 0.018).clamp(13.0, 16.0) : screenWidth * 0.04;
    final bodyFont = isTablet
        ? (screenWidth * 0.017).clamp(12.0, 15.0)
        : screenWidth * 0.038;
    final timeFont = isTablet
        ? (screenWidth * 0.014).clamp(10.0, 12.0)
        : screenWidth * 0.032;
    return ListView.builder(
      padding: EdgeInsets.all(listPad),
      itemCount: comments.length,
      itemBuilder: (context, index) {
        final comment = comments[index];
        return Padding(
          padding: EdgeInsets.only(bottom: screenHeight * 0.02),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProfileImageWidget(
                imageUrl: (comment['senderimage'] != null &&
                        comment['senderimage'].toString().isNotEmpty)
                    ? comment['senderimage'].toString()
                    : (comment['sender_image'] != null &&
                            comment['sender_image'].toString().isNotEmpty)
                        ? comment['sender_image'].toString()
                        : (comment['user_image'] != null &&
                                comment['user_image'].toString().isNotEmpty)
                            ? comment['user_image'].toString()
                            : null,
                assetPath: 'assets/images/profile.png',
                size: avatarSize,
              ),
              SizedBox(width: isTablet ? 14 : screenWidth * 0.03),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      comment['user_name'] ?? 'Unknown',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: nameFont,
                        fontWeight: FontWeight.w600,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    SizedBox(height: screenHeight * 0.005),
                    Text(
                      comment['comment'] ?? '',
                      style: TextStyle(
                        color: Colors.grey[300],
                        fontSize: bodyFont,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    SizedBox(height: screenHeight * 0.005),
                    Text(
                      _formatCommentTimestamp(comment['timestamp']),
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: timeFont,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatCommentTimestamp(String? timestamp) {
    if (timestamp == null) return 'Just now';
    try {
      final dateTime = DateTime.parse(timestamp);
      final now = DateTime.now();
      final difference = now.difference(dateTime);

      if (difference.inDays > 0) {
        return '${difference.inDays}d ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours}hr ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes}m ago';
      }
      return 'Just now';
    } catch (e) {
      return 'Just now';
    }
  }

  Future<void> _handleAddComment(
      Map<String, dynamic> post, String commentText) async {
    if (_currentUserId == null) return;

    final userName = HiveStorageService.getName() ??
        HiveStorageService.getPhoneNumber() ??
        'User';
    final postId = post['id'];

    // Store initial comments for revert on error
    final initialComments = List<Map<String, dynamic>>.from(
        post['comments'] as List<dynamic>? ?? []);

    // First, fetch fresh post data from API to get current live comments
    int? parsedPostId =
        postId is int ? postId : int.tryParse(postId.toString());
    if (parsedPostId == null) {
      debugPrint('Cannot add comment: invalid postId');
      return;
    }

    Map<String, dynamic>? freshPostData;
    try {
      final freshPostResponse = await GetAllPostsService.getPostById(
        postId: parsedPostId,
      );

      final responseData = jsonDecode(freshPostResponse.body);
      if (responseData['success'] == 1 && responseData['result'] != null) {
        final List<dynamic> postsData = responseData['result']['data'] ?? [];
        if (postsData.isNotEmpty) {
          freshPostData = postsData.first as Map<String, dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error fetching fresh post data before comment: $e');
      // Continue with local state if fetch fails
    }

    if (freshPostData == null) {
      throw Exception('Failed to fetch post data');
    }

    // At this point, freshPostData is guaranteed to be non-null
    final currentPostData = freshPostData;

    // Create new comment
    final newComment = {
      'user_id': _currentUserId,
      'user_name': userName,
      'comment': commentText,
      'sender_image': HiveStorageService.getProfileImage() ?? '',
      'timestamp': DateTime.now().toIso8601String(),
    };

    // Update UI optimistically
    setState(() {
      final index = _feedPosts.indexWhere((p) => p['id'] == postId);
      if (index != -1) {
        // Get current comments from fresh data
        final currentComments = List<Map<String, dynamic>>.from(
            currentPostData['comments'] as List<dynamic>? ?? []);
        currentComments.add(newComment);
        _feedPosts[index]['comments'] = currentComments;
      }
    });

    // Update via API
    try {
      // Remove unwanted fields before updating
      final cleanedPostData = Map<String, dynamic>.from(currentPostData)
        ..remove('_id')
        ..remove('created_on')
        ..remove('modified_on')
        ..remove('created_by')
        ..remove('is_deleted')
        ..remove('is_active')
        ..remove('organization_id')
        ..remove('store_id')
        ..remove('modified_by');

      // Get existing comments from fresh data and add new comment
      final existingComments = cleanedPostData['comments'] as List<dynamic>?;
      final updatedComments = List<Map<String, dynamic>>.from(
        existingComments ?? [],
      )..add(newComment);

      cleanedPostData['comments'] = updatedComments;

      print('Cleaned post data with new comment: $cleanedPostData');
      print('Comments array length: ${updatedComments.length}');

      // Update via API
      final response = await FeedsInteractionService.updatePostComments(
        postData: cleanedPostData,
        userId: _currentUserId ?? 0,
      );

      print('Update API response status: ${response?.statusCode}');
      print('Update API response body: ${response?.body}');

      // Check if API call was successful
      if (response != null &&
          (response.statusCode == 200 || response.statusCode == 201)) {
        final responseData = jsonDecode(response.body);
        if (responseData['success'] == 1) {
          print('Comment added successfully');

          // Fetch fresh post data from API to get latest state
          try {
            final freshPostResponse = await GetAllPostsService.getPostById(
              postId: postId,
            );

            final freshPostData = jsonDecode(freshPostResponse.body);
            if (freshPostData['success'] == 1 &&
                freshPostData['result'] != null) {
              final List<dynamic> postsData =
                  freshPostData['result']['data'] ?? [];
              if (postsData.isNotEmpty && mounted) {
                final freshPost = postsData.first as Map<String, dynamic>;
                final mappedPost = _mapApiPostToFeedPost(freshPost);

                // Update the post in feed with fresh data
                setState(() {
                  final index = _feedPosts.indexWhere((p) => p['id'] == postId);
                  if (index != -1) {
                    _feedPosts[index] = mappedPost;
                  }
                });
              }
            }
          } catch (e) {
            debugPrint('Error fetching fresh post data after comment: $e');
            // Continue even if fetching fresh data fails - optimistic update is already done
          }
        } else {
          throw Exception(responseData['message'] ?? 'Failed to add comment');
        }
      } else {
        final errorMessage = response != null
            ? 'Failed to update comment. Status: ${response.statusCode}. Response: ${response.body}'
            : 'Failed to update comment: No response from server';
        print(errorMessage);
        throw Exception(errorMessage);
      }
    } catch (e) {
      print('Error adding comment: $e');
      print('Stack trace: ${StackTrace.current}');

      // Revert UI on error
      if (mounted) {
        setState(() {
          final index = _feedPosts.indexWhere((p) => p['id'] == postId);
          if (index != -1) {
            _feedPosts[index]['comments'] = initialComments;
          }
        });

        // Show error message to user with more details
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text(
              'Could not post your comment. Please try again.',
            ),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }
}

class TalentCard extends StatelessWidget {
  final TalentModel talent;
  final double screenWidth;
  final double screenHeight;

  const TalentCard({
    super.key,
    required this.talent,
    required this.screenWidth,
    required this.screenHeight,
  });

  @override
  Widget build(BuildContext context) {
    const cardRadius = 18.0;
    final isTablet = screenWidth > 600;
    final cardHPad = isTablet ? 14.0 : 10.0;
    final titleFont = isTablet
        ? (screenWidth * 0.022).clamp(15.0, 19.0)
        : (screenWidth * 0.040).clamp(13.5, 16.5);
    final subFont = isTablet
        ? (screenWidth * 0.016).clamp(11.5, 14.0)
        : (screenWidth * 0.030).clamp(10.5, 12.0);
    final descFont = isTablet
        ? (screenWidth * 0.015).clamp(11.0, 13.5)
        : (screenWidth * 0.028).clamp(9.5, 11.0);

    final imageUrl = talent.image.isNotEmpty
        ? talent.image
        : (talent.profileImage.isNotEmpty ? talent.profileImage : '');

    final categoryLabel =
        talent.categoryNames.isNotEmpty ? talent.categoryNames.first : '';

    final subtitle = talent.categoryNames.isNotEmpty
        ? talent.categoryNames.take(2).join(' • ')
        : '';

    final desc = talent.events.isNotEmpty
        ? talent.events.map((event) => event.name).take(2).join(' • ')
        : (talent.about.trim().isNotEmpty
            ? talent.about.trim()
            : 'Available for events & projects');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TalentDetailScreen(
              talentId: talent.id,
            ),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1B1B24),
          borderRadius: BorderRadius.circular(cardRadius),
          border: Border.all(
            color: Colors.white.withOpacity(0.09),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.40),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Image Section
            Padding(
              padding: const EdgeInsets.all(5),
              child: AspectRatio(
                aspectRatio: 1.05,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(cardRadius - 4),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Talent Image
                      imageUrl.isNotEmpty
                          ? Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Image.asset(
                                'assets/images/placeholder.png',
                                fit: BoxFit.cover,
                              ),
                            )
                          : Image.asset(
                              'assets/images/placeholder.png',
                              fit: BoxFit.cover,
                            ),

                      // Subtle bottom gradient vignette
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 38,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withOpacity(0.65),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Top-Left Category Badge (if available)
                      if (categoryLabel.isNotEmpty)
                        Positioned(
                          top: 6,
                          left: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xD9101018),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color:
                                    const Color(0xFFFE931E).withOpacity(0.55),
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              categoryLabel.toUpperCase(),
                              style: const TextStyle(
                                color: Color(0xFFFE931E),
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: const TextScaler.linear(1.0),
                            ),
                          ),
                        ),

                      // Top-Right Glassmorphic Likes Counter
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xD90E0E14),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.18),
                              width: 0.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.35),
                                blurRadius: 4,
                                offset: const Offset(0, 1.5),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.favorite_rounded,
                                color: Color(0xFFFF3366),
                                size: 10.5,
                              ),
                              const SizedBox(width: 3.5),
                              Text(
                                '${talent.likeCount}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Bottom Content Section
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  cardHPad,
                  2,
                  cardHPad,
                  6,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Talent Name with Verified Badge
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                talent.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: titleFont.toDouble(),
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.all(1.2),
                              decoration: const BoxDecoration(
                                color: Color(0xFF1E88E5),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 9,
                              ),
                            ),
                          ],
                        ),

                        // Subtitle / Roles
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.70),
                              fontSize: subFont.toDouble(),
                              fontWeight: FontWeight.w500,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ],
                      ],
                    ),

                    // Events / Availability / Bio Row with Arrow
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            desc,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: const Color(0xFF8E95A5),
                              fontSize: descFont.toDouble(),
                              fontWeight: FontWeight.w500,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ),
                        const SizedBox(width: 4),
                        // Container(
                        //   width: 20,
                        //   height: 20,
                        //   decoration: BoxDecoration(
                        //     color: Colors.white.withOpacity(0.08),
                        //     shape: BoxShape.circle,
                        //   ),
                        //   child: const Center(
                        //     child: Icon(
                        //       Icons.arrow_forward_rounded,
                        //       color: Colors.white70,
                        //       size: 11,
                        //     ),
                        //   ),
                        // ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedMediaCarousel extends StatefulWidget {
  final List<String> mediaUrls;
  final double screenWidth;
  final double height;
  final BoxFit imageFit;
  final BorderRadius borderRadius;
  final bool enablePeek;
  final bool Function(String url) isVideoUrl;
  final Widget Function(String url, double screenWidth, double screenHeight)
      videoBuilder;

  const _FeedMediaCarousel({
    required this.mediaUrls,
    required this.screenWidth,
    required this.height,
    required this.imageFit,
    required this.borderRadius,
    required this.enablePeek,
    required this.isVideoUrl,
    required this.videoBuilder,
  });

  @override
  State<_FeedMediaCarousel> createState() => _FeedMediaCarouselState();
}

class _FeedMediaCarouselState extends State<_FeedMediaCarousel> {
  late final PageController _controller;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    final hasMultiple = widget.mediaUrls.length > 1;
    _controller = PageController(
      viewportFraction: hasMultiple && widget.enablePeek ? 0.92 : 1.0,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasMultiple = widget.mediaUrls.length > 1;
    return SizedBox(
      height: widget.height,
      child: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.mediaUrls.length,
            onPageChanged: (index) {
              if (!mounted) return;
              setState(() {
                _selectedIndex = index;
              });
            },
            itemBuilder: (context, index) {
              final mediaUrl = widget.mediaUrls[index];
              return Padding(
                padding: EdgeInsets.only(
                  right: hasMultiple && widget.enablePeek ? 8 : 0,
                ),
                child: ClipRRect(
                  borderRadius: widget.borderRadius,
                  child: widget.isVideoUrl(mediaUrl)
                      ? widget.videoBuilder(
                          mediaUrl,
                          widget.screenWidth,
                          widget.height,
                        )
                      : Image.network(
                          mediaUrl,
                          fit: widget.imageFit,
                          width: double.infinity,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: Colors.grey[900],
                              child: Center(
                                child: Icon(
                                  Icons.error_outline,
                                  color: Colors.grey[600],
                                  size: widget.screenWidth * 0.15,
                                ),
                              ),
                            );
                          },
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Container(
                              color: Colors.grey[900],
                              child: const Center(
                                child: GradientCircularProgressIndicator(),
                              ),
                            );
                          },
                        ),
                ),
              );
            },
          ),
          if (hasMultiple)
            Positioned(
              bottom: 10,
              right: 8,
              child: Transform.scale(
                scale: 0.7,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(40),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: Container(
                      height: widget.screenWidth * 0.1,
                      padding: EdgeInsets.symmetric(
                        horizontal: widget.screenWidth * 0.03,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(40),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.25),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children:
                            List.generate(widget.mediaUrls.length, (index) {
                          final isActive = _selectedIndex == index;
                          return Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal:
                                  isActive ? widget.screenWidth * 0.018 : 4,
                            ),
                            child: AnimatedScale(
                              scale: isActive ? 1.8 : 1.0,
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutBack,
                              child: Container(
                                width: widget.screenWidth * 0.02,
                                height: widget.screenWidth * 0.02,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isActive
                                      ? AppColors.rainbowAccent
                                      : Colors.white,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class PostPage extends StatefulWidget {
  final Map<String, dynamic> post;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  PostPage({
    super.key,
    required this.post,
    this.onLike,
    this.onComment,
  });

  @override
  State<PostPage> createState() => _PostPageState();
}

class _PostPageState extends State<PostPage> {
  bool _isCaptionExpanded = false;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;
    final captionFont =
        isTablet ? (screenWidth * 0.015).clamp(12.0, 14.0) : screenWidth * 0.04;
    final moreFont = isTablet
        ? (screenWidth * 0.014).clamp(11.5, 13.5)
        : screenWidth * 0.035;
    final actionFont =
        isTablet ? (screenWidth * 0.015).clamp(12.0, 14.0) : screenWidth * 0.04;
    final captionHPad = isTablet ? 24.0 : screenWidth * 0.04;

    final singleImageUrl = widget.post['imageUrl'] as String? ?? '';
    final imageUrls = (widget.post['imageUrls'] is List)
        ? (widget.post['imageUrls'] as List)
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty)
            .toList()
        : <String>[
            if (singleImageUrl.trim().isNotEmpty) singleImageUrl,
          ];
    final description = widget.post['description'] as String? ?? '';
    final likeCount = widget.post['likes'] as int? ?? 0;
    final isLiked = widget.post['isLiked'] == true;
    final comments = widget.post['comments'] as List<dynamic>? ?? [];
    final commentCount = comments.length;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: AppColors.homeGradientBottom,
      appBar: AppBar(
        toolbarHeight:
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
        elevation: 0,
        backgroundColor: Colors.transparent,
        leadingWidth: AppBarCircularBackLeading.leadingWidth(screenWidth),
        leading: AppBarCircularBackLeading(
          leftInset: 16,
          onTap: () => Navigator.pop(context),
        ),
        actions: [
          // GestureDetector(
          //   behavior: HitTestBehavior.opaque,
          //   onTap: () {},
          //   child: Container(
          //     padding: EdgeInsets.all(screenWidth * 0.03),
          //     decoration: const BoxDecoration(
          //       color: Colors.transparent,
          //       shape: BoxShape.circle,
          //     ),
          //     child: Icon(
          //       Icons.more_vert,
          //       color: Colors.white,
          //       size: screenWidth * 0.06,
          //     ),
          //   ),
          // )
        ],
      ),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          PostPanDismiss(
            child: imageUrls.isNotEmpty
                ? _FeedMediaCarousel(
                    mediaUrls: imageUrls,
                    screenWidth: screenWidth,
                    height: screenHeight,
                    borderRadius: BorderRadius.zero,
                    imageFit: BoxFit.contain,
                    enablePeek: false,
                    isVideoUrl: _isVideoUrl,
                    videoBuilder: _buildVideoPlayer,
                  )
                : Container(
                    color: Colors.grey[900],
                    child: Center(
                      child: Icon(
                        Icons.image_not_supported,
                        color: Colors.grey[600],
                        size: screenWidth * 0.15,
                      ),
                    ),
                  ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withOpacity(0.8),
                    Colors.black,
                  ],
                ),
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Caption section
                    if (description.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: captionHPad,
                          vertical: screenHeight * 0.01,
                        ),
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _isCaptionExpanded = !_isCaptionExpanded;
                            });
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final textSpan = TextSpan(
                                    text: description,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: captionFont,
                                      height: 1.4,
                                    ),
                                  );
                                  final textPainter = TextPainter(
                                    text: textSpan,
                                    maxLines: 2,
                                    textDirection: TextDirection.ltr,
                                  );
                                  textPainter.layout(
                                      maxWidth: constraints.maxWidth);
                                  final needsMore =
                                      textPainter.didExceedMaxLines;

                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        description,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: captionFont,
                                          height: 1.4,
                                        ),
                                        maxLines: _isCaptionExpanded ? null : 2,
                                        overflow: _isCaptionExpanded
                                            ? TextOverflow.visible
                                            : TextOverflow.ellipsis,
                                        textScaler:
                                            const TextScaler.linear(1.0),
                                      ),
                                      if (needsMore && !_isCaptionExpanded)
                                        Padding(
                                          padding: EdgeInsets.only(
                                            top: screenHeight * 0.005,
                                          ),
                                          child: Text(
                                            'More',
                                            style: TextStyle(
                                              color: AppColors.notice,
                                              fontSize: moreFont,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            textScaler:
                                                const TextScaler.linear(1.0),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Bottom action bar (like, comment, share)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: captionHPad,
                        vertical: screenHeight * 0.015,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.7),
                        border: Border(
                          top: BorderSide(
                            color: Colors.grey[800]!,
                            width: 0.5,
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          // Like button
                          GestureDetector(
                            onTap: () {
                              if (widget.onLike != null) {
                                widget.onLike!();
                                // Update local state optimistically
                                setState(() {
                                  widget.post['isLiked'] = !isLiked;
                                  widget.post['likes'] =
                                      isLiked ? likeCount - 1 : likeCount + 1;
                                });
                              }
                            },
                            child: Row(
                              children: [
                                Image.asset(
                                  widget.post['isLiked'] == true
                                      ? 'assets/images/likecountfilled.png'
                                      : 'assets/images/likecountunfilled.png',
                                  color: widget.post['isLiked'] == true
                                      ? null
                                      : Colors.white60,
                                  scale: 4,
                                ),
                                SizedBox(width: screenWidth * 0.02),
                                Text(
                                  likeCount > 0 ? '$likeCount' : 'Like',
                                  style: TextStyle(
                                    color: Colors.white60,
                                    fontSize: actionFont,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ],
                            ),
                          ),

                          // Comments disabled — like only for now.
                          // GestureDetector(
                          //   onTap: () {
                          //     if (widget.onComment != null) {
                          //       widget.onComment!();
                          //     }
                          //   },
                          //   child: Row(
                          //     children: [
                          //       Image.asset(
                          //         'assets/images/commentsicon.png',
                          //         color: Colors.white60,
                          //         scale: 4,
                          //       ),
                          //       SizedBox(width: screenWidth * 0.02),
                          //       Text(
                          //         commentCount > 0
                          //             ? '$commentCount'
                          //             : 'Comment',
                          //         style: TextStyle(
                          //           color: Colors.white60,
                          //           fontSize: actionFont,
                          //         ),
                          //         textScaler: const TextScaler.linear(1.0),
                          //       ),
                          //     ],
                          //   ),
                          // ),

                          // Share button
                          GestureDetector(
                            onTap: () {
                              shareFeedPost(context: context, post: widget.post);
                            },
                            child: Row(
                              children: [
                                Image.asset(
                                  'assets/images/shareicon.png',
                                  color: Colors.white,
                                  scale: 4,
                                ),
                                SizedBox(width: screenWidth * 0.02),
                                Text(
                                  'Share',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: actionFont,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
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
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoPlayer(
      String videoUrl, double screenWidth, double screenHeight) {
    return _TapToPlayNetworkVideo(
      videoUrl: videoUrl,
      playIconSize: screenWidth * 0.2,
      labelFontSize: screenWidth * 0.04,
    );
  }

  bool _isVideoUrl(String url) {
    final lower = url.toLowerCase();
    return lower.endsWith('.mp4') || lower.endsWith('.mov');
  }
}

class PostPanDismiss extends StatefulWidget {
  final Widget child;

  const PostPanDismiss({super.key, required this.child});

  @override
  State<PostPanDismiss> createState() => _PostPanDismissState();
}

class _PostPanDismissState extends State<PostPanDismiss>
    with SingleTickerProviderStateMixin {
  Offset _offset = Offset.zero;
  late AnimationController _controller;
  late Animation<Offset> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateBack() {
    _animation = Tween<Offset>(
      begin: _offset,
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _controller.forward(from: 0).then((_) {
      if (!mounted) return;
      setState(() => _offset = Offset.zero);
    });
  }

  void _animateDismiss() {
    final size = MediaQuery.of(context).size;

    _animation = Tween<Offset>(
      begin: _offset,
      end: Offset(_offset.dx * 1.2, size.height),
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));

    _controller.forward(from: 0).then((_) {
      if (!mounted) return;

      // ✅ hard reset to avoid ghost frame
      setState(() => _offset = Offset.zero);

      // ✅ pop after animation completes
      Future.microtask(() {
        if (mounted) Navigator.pop(context);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final dismissThreshold = size.height * 0.18;

    return GestureDetector(
      onPanUpdate: (details) {
        setState(() {
          _offset += details.delta;
        });
      },
      onPanEnd: (_) {
        if (_offset.distance > dismissThreshold) {
          _animateDismiss();
        } else {
          _animateBack();
        }
      },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final Offset effectiveOffset =
              _controller.isAnimating ? _animation.value : _offset;

          return Transform.translate(
            offset: effectiveOffset,
            child: Center(child: widget.child),
          );
        },
      ),
    );
  }
}

class HorizontalPadding extends StatelessWidget {
  final Widget child;

  const HorizontalPadding({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
      child: child,
    );
  }
}

class _TapToPlayNetworkVideo extends StatefulWidget {
  const _TapToPlayNetworkVideo({
    required this.videoUrl,
    required this.playIconSize,
    required this.labelFontSize,
  });

  final String videoUrl;
  final double playIconSize;
  final double labelFontSize;

  @override
  State<_TapToPlayNetworkVideo> createState() => _TapToPlayNetworkVideoState();
}

class _TapToPlayNetworkVideoState extends State<_TapToPlayNetworkVideo> {
  VideoPlayerController? _controller;
  bool _isInitializing = true;
  bool _hasError = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant _TapToPlayNetworkVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _disposeController();
      _initController();
    }
  }

  Future<void> _initController() async {
    setState(() {
      _isInitializing = true;
      _hasError = false;
      _errorMessage = null;
    });

    try {
      final controller =
          VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
      _controller = controller;
      await controller.initialize();
      await controller.setLooping(true);

      if (!mounted) {
        controller.dispose();
        return;
      }

      setState(() {
        _isInitializing = false;
      });
    } catch (error) {
      debugPrint(
          'Feed video init failed for ${widget.videoUrl}: ${error.toString()}');
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _hasError = true;
        _errorMessage = error.toString();
      });
    }
  }

  void _disposeController() {
    _controller?.dispose();
    _controller = null;
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  void _togglePlayPause() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    if (controller.value.isPlaying) {
      controller.pause();
    } else {
      controller.play();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitializing) {
      return Container(
        color: Colors.grey[900],
        child: const Center(
          child: GradientCircularProgressIndicator(),
        ),
      );
    }
    if (_hasError || _controller == null || !_controller!.value.isInitialized) {
      return Container(
        width: double.infinity,
        color: Colors.grey[900],
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.play_disabled_rounded,
              color: Colors.white54,
              size: widget.playIconSize,
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage == null
                  ? 'Unable to play video'
                  : 'Unable to play video',
              style: TextStyle(
                color: Colors.white70,
                fontSize: widget.labelFontSize,
              ),
              textAlign: TextAlign.center,
              textScaler: const TextScaler.linear(1.0),
            ),
          ],
        ),
      );
    }

    final controller = _controller!;
    final isPlaying = controller.value.isPlaying;
    final rawAspect = controller.value.aspectRatio;
    final safeAspect =
        (rawAspect.isFinite && rawAspect > 0) ? rawAspect : (16 / 9);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _togglePlayPause,
      child: Container(
        color: Colors.black,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: safeAspect,
                child: VideoPlayer(controller),
              ),
            ),
            if (!isPlaying)
              Icon(
                Icons.play_circle_fill_rounded,
                color: AppColors.notice,
                size: widget.playIconSize,
              ),
          ],
        ),
      ),
    );
  }
}

// Helper widget to handle single tap vs double tap
class _DoubleTapDetector extends StatefulWidget {
  final Widget child;
  final VoidCallback? onSingleTap;
  final VoidCallback? onDoubleTap;

  const _DoubleTapDetector({
    required this.child,
    this.onSingleTap,
    this.onDoubleTap,
  });

  @override
  State<_DoubleTapDetector> createState() => _DoubleTapDetectorState();
}

class _DoubleTapDetectorState extends State<_DoubleTapDetector> {
  Timer? _tapTimer;
  bool _hasDoubleTapped = false;

  @override
  void dispose() {
    _tapTimer?.cancel();
    super.dispose();
  }

  void _handleTap() {
    if (_hasDoubleTapped) {
      _hasDoubleTapped = false;
      return;
    }

    _tapTimer?.cancel();
    _tapTimer = Timer(const Duration(milliseconds: 200), () {
      if (!_hasDoubleTapped && widget.onSingleTap != null) {
        widget.onSingleTap!();
      }
      _hasDoubleTapped = false;
    });
  }

  void _handleDoubleTap() {
    _hasDoubleTapped = true;
    _tapTimer?.cancel();
    if (widget.onDoubleTap != null) {
      widget.onDoubleTap!();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleTap,
      onDoubleTap: _handleDoubleTap,
      child: widget.child,
    );
  }
}
