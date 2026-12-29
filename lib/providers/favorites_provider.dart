import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';

/// Immutable snapshot of a favorited talent persisted locally per user.
class FavoriteTalent {
  final int id;
  final String name;
  final String profileImage;
  final String category;
  final String city;

  const FavoriteTalent({
    required this.id,
    required this.name,
    this.profileImage = '',
    this.category = '',
    this.city = '',
  });

  factory FavoriteTalent.fromMap(Map<String, dynamic> map) {
    final rawId = map['id'] ?? map['product_id'];
    final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '') ?? 0;

    String profileImage = (map['profile_image'] ?? '').toString().trim();
    if (profileImage.isEmpty && map['assets'] is List) {
      final assets = map['assets'] as List;
      if (assets.isNotEmpty && assets.first is Map) {
        profileImage =
            ((assets.first as Map)['image_source'] ?? '').toString().trim();
      }
    }

    String category = '';
    final rawCategory = map['category'] ?? map['categories'];
    if (rawCategory is String) {
      category = rawCategory.trim();
    } else if (rawCategory is List && rawCategory.isNotEmpty) {
      final first = rawCategory.first;
      category = first is Map
          ? (first['name'] ?? '').toString().trim()
          : first.toString().trim();
    }

    final city = (map['city'] ?? map['location'] ?? '').toString().trim();

    return FavoriteTalent(
      id: id,
      name: (map['name'] ?? 'Talent').toString().trim(),
      profileImage: profileImage,
      category: category,
      city: city,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'profile_image': profileImage,
        'category': category,
        'city': city,
      };
}

class FavoriteTalentsNotifier extends StateNotifier<List<FavoriteTalent>> {
  FavoriteTalentsNotifier() : super(const []) {
    load();
  }

  int? _currentUserId() {
    try {
      return HiveStorageService.getUserId();
    } catch (_) {
      return null;
    }
  }

  void load() {
    final userId = _currentUserId();
    final saved = HiveStorageService.getFavoriteTalents(userId);
    state = saved
        .map(FavoriteTalent.fromMap)
        .where((t) => t.id > 0)
        .toList(growable: false);
  }

  bool isFavorite(int talentId) => state.any((t) => t.id == talentId);

  /// Toggles a talent in favorites and persists the change to Hive.
  /// Returns `true` if the talent is now favorited, `false` if removed.
  Future<bool> toggle(FavoriteTalent talent) async {
    final exists = isFavorite(talent.id);
    final updated = exists
        ? state.where((t) => t.id != talent.id).toList(growable: false)
        : [talent, ...state.where((t) => t.id != talent.id)];

    state = updated;
    final userId = _currentUserId();
    await HiveStorageService.saveFavoriteTalents(
      userId,
      updated.map((t) => t.toMap()).toList(growable: false),
    );
    return !exists;
  }

  Future<void> remove(int talentId) async {
    if (!isFavorite(talentId)) return;
    final updated =
        state.where((t) => t.id != talentId).toList(growable: false);
    state = updated;
    final userId = _currentUserId();
    await HiveStorageService.saveFavoriteTalents(
      userId,
      updated.map((t) => t.toMap()).toList(growable: false),
    );
  }
}

final favoriteTalentsProvider =
    StateNotifierProvider<FavoriteTalentsNotifier, List<FavoriteTalent>>(
  (ref) => FavoriteTalentsNotifier(),
);
