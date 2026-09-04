import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/feeds_service.dart';

class FeedPostActionsState {
  final Set<int> deletingPostIds;

  const FeedPostActionsState({
    required this.deletingPostIds,
  });

  factory FeedPostActionsState.initial() =>
      const FeedPostActionsState(deletingPostIds: <int>{});

  FeedPostActionsState copyWith({
    Set<int>? deletingPostIds,
  }) {
    return FeedPostActionsState(
      deletingPostIds: deletingPostIds ?? this.deletingPostIds,
    );
  }
}

class FeedPostActionsNotifier extends StateNotifier<FeedPostActionsState> {
  FeedPostActionsNotifier() : super(FeedPostActionsState.initial());

  Future<bool> deletePostById(int postId) async {
    final next = Set<int>.from(state.deletingPostIds)..add(postId);
    state = state.copyWith(deletingPostIds: next);

    try {
      final response = await DeletePostService.deletePost(postId: postId);
      if (response.statusCode != 200 && response.statusCode != 201) {
        return false;
      }
      final decoded = jsonDecode(response.body);
      return decoded['success'] == 1;
    } catch (_) {
      return false;
    } finally {
      final updated = Set<int>.from(state.deletingPostIds)..remove(postId);
      state = state.copyWith(deletingPostIds: updated);
    }
  }
}

final feedPostActionsProvider =
    StateNotifierProvider<FeedPostActionsNotifier, FeedPostActionsState>(
  (ref) => FeedPostActionsNotifier(),
);
