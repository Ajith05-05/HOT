import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/feeds_service.dart';

class FeedPostsState {
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final int currentPage;
  final List<Map<String, dynamic>> posts;

  const FeedPostsState({
    required this.isLoading,
    required this.isLoadingMore,
    required this.hasMore,
    required this.currentPage,
    required this.posts,
  });

  factory FeedPostsState.initial() => const FeedPostsState(
        isLoading: false,
        isLoadingMore: false,
        hasMore: true,
        currentPage: 1,
        posts: <Map<String, dynamic>>[],
      );

  FeedPostsState copyWith({
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    int? currentPage,
    List<Map<String, dynamic>>? posts,
  }) {
    return FeedPostsState(
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      currentPage: currentPage ?? this.currentPage,
      posts: posts ?? this.posts,
    );
  }
}

class FeedPostsNotifier extends StateNotifier<FeedPostsState> {
  FeedPostsNotifier() : super(FeedPostsState.initial());

  int _extractCreatedPostId(Map<String, dynamic> responseData) {
    final result = responseData['result'];
    dynamic data;
    if (result is Map<String, dynamic>) {
      data = result['data'];
    }

    if (data is Map) {
      final rawId = data['id'];
      if (rawId is int) return rawId;
      return int.tryParse(rawId?.toString() ?? '') ??
          DateTime.now().millisecondsSinceEpoch;
    }

    if (data is List && data.isNotEmpty) {
      final first = data.first;
      if (first is Map) {
        final rawId = first['id'];
        if (rawId is int) return rawId;
        return int.tryParse(rawId?.toString() ?? '') ??
            DateTime.now().millisecondsSinceEpoch;
      }
    }

    return DateTime.now().millisecondsSinceEpoch;
  }

  Map<String, dynamic> _mapApiPostToFeedPost(
    Map<String, dynamic> apiPost,
    int? currentUserId,
  ) {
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
      } catch (_) {}
    }

    final likedByRaw = apiPost['liked_by'] as List<dynamic>? ?? [];
    final likedBy = likedByRaw
        .map((e) => e is int ? e : int.tryParse(e.toString()))
        .whereType<int>()
        .toList();
    final isLiked = currentUserId != null && likedBy.contains(currentUserId);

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

  Future<bool> fetchInitial({required int? currentUserId}) async {
    state = state.copyWith(
      isLoading: true,
      currentPage: 1,
      hasMore: true,
    );
    try {
      final response = await GetAllPostsService.getAllPosts(
        limit: 5,
        pageSize: 1,
        sortingField: 'id',
        sortingOrder: -1,
      );
      if (response.statusCode != 200 && response.statusCode != 201) {
        state = state.copyWith(isLoading: false, posts: const []);
        return false;
      }
      final data = jsonDecode(response.body);
      if (data['success'] == 1 && data['result'] != null) {
        final List<dynamic> postsData = data['result']['data'] ?? [];
        final mapped = postsData
            .whereType<Map<String, dynamic>>()
            .map((p) => _mapApiPostToFeedPost(p, currentUserId))
            .toList();
        state = state.copyWith(
          posts: mapped,
          hasMore: postsData.isNotEmpty,
          currentPage: postsData.isNotEmpty ? 2 : 1,
          isLoading: false,
        );
        return true;
      }
      state = state.copyWith(isLoading: false, posts: const []);
      return false;
    } catch (_) {
      state = state.copyWith(isLoading: false, posts: const []);
      return false;
    }
  }

  Future<void> loadMore({required int? currentUserId}) async {
    if (state.isLoadingMore || !state.hasMore || state.isLoading) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final response = await GetAllPostsService.getAllPosts(
        limit: 5,
        pageSize: state.currentPage,
        sortingField: 'id',
        sortingOrder: -1,
      );
      if (response.statusCode != 200 && response.statusCode != 201) {
        state = state.copyWith(isLoadingMore: false, hasMore: false);
        return;
      }
      final data = jsonDecode(response.body);
      final List<dynamic> postsData =
          (data['success'] == 1 && data['result'] != null)
              ? (data['result']['data'] ?? [])
              : <dynamic>[];

      final mapped = postsData
          .whereType<Map<String, dynamic>>()
          .map((p) => _mapApiPostToFeedPost(p, currentUserId))
          .toList();
      state = state.copyWith(
        posts: [...state.posts, ...mapped],
        hasMore: postsData.isNotEmpty,
        currentPage:
            postsData.isNotEmpty ? state.currentPage + 1 : state.currentPage,
        isLoadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<bool> createPost({
    required int talentId,
    required String talentName,
    required String talentImage,
    required String caption,
    required List<String> categoryNames,
    required List<String> imageUrls,
  }) async {
    final response = await UploadPostService.uploadPost(
      talentId: talentId,
      talentName: talentName,
      talentImage: talentImage,
      caption: caption,
      categoryNames: categoryNames,
      imageUrls: imageUrls,
    );

    if (response.statusCode != 200 && response.statusCode != 201) return false;
    final responseData = jsonDecode(response.body);
    if (responseData['success'] != 1) return false;
    final createdPostId = _extractCreatedPostId(responseData);

    final primaryImage = imageUrls.isNotEmpty ? imageUrls.first : '';
    final isVideo = imageUrls.any(
      (url) => url.endsWith('.mp4') || url.endsWith('.mov'),
    );
    final newPost = {
      'id': createdPostId,
      'userName': talentName,
      'senderimage': talentImage,
      'timestamp': 'Just now',
      'imageUrl': primaryImage,
      'imageUrls': imageUrls,
      'mediaType': isVideo ? 'video' : 'image',
      'description': caption,
      'likes': 0,
      'likedBy': <int>[],
      'isLiked': false,
      'comments': <dynamic>[],
      'categories': categoryNames,
      'talentId': talentId,
      '_originalApiData': {
        'id': createdPostId,
        'talent_id': talentId,
        'talent_name': talentName,
        'caption': caption,
        'categories': categoryNames,
        'image_urls': imageUrls,
        'image_url': primaryImage,
        'media_type': isVideo ? 'video' : 'image',
        'timestamp': DateTime.now().toIso8601String(),
        'likes': 0,
        'liked_by': <int>[],
        'comments': <dynamic>[],
      },
    };
    state = state.copyWith(posts: [newPost, ...state.posts]);
    return true;
  }
}

final feedPostsProvider =
    StateNotifierProvider<FeedPostsNotifier, FeedPostsState>(
  (ref) => FeedPostsNotifier(),
);
    // "image_url" : "https://video.twimg.com/amplify_video/1729420296338251776/vid/avc1/640x360/7SjYv6GETpTqUJSO.mp4",
    // "media_type" : "video",