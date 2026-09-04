import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/talent_service.dart';

class TalentModel {
  final int id;
  final int customerId;
  final String name;
  final String image;
  final String profileImage;
  final int industryExperience;
  final bool allowPr;
  final int age;
  final String about;
  final String gender;
  final int likeCount;
  final List<String> categoryNames;
  final List<Map<String, dynamic>> assets;
  final List<Map<String, dynamic>> categories;
  final List<EventModel> events;

  TalentModel({
    required this.id,
    required this.customerId,
    required this.allowPr,
    required this.industryExperience,
    required this.name,
    required this.image,
    required this.profileImage,
    required this.categoryNames,
    this.assets = const [],
    this.categories = const [],
    required this.age,
    required this.about,
    required this.gender,
    required this.likeCount,
    required this.events,
  });

  static List<Map<String, dynamic>> parseAssetsFromJson(
    Map<String, dynamic> json,
  ) {
    if (json['assets'] is List) {
      return (json['assets'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .map(
            (e) => <String, dynamic>{
              'image_source': (e['image_source'] ?? '').toString(),
              'image_width': int.tryParse('${e['image_width']}') ?? 0,
              'image_height': int.tryParse('${e['image_height']}') ?? 0,
            },
          )
          .where((a) => (a['image_source'] as String).isNotEmpty)
          .toList();
    }
    final fallback = (json['image'] ?? json['profile_image'] ?? '').toString();
    if (fallback.isEmpty) return [];
    return [
      {
        'image_source': fallback,
        'image_width': 0,
        'image_height': 0,
      },
    ];
  }

  static List<Map<String, dynamic>> parseCategoriesFromJson(
    Map<String, dynamic> json,
  ) {
    if (json['categories'] is List) {
      final list = json['categories'] as List;
      if (list.isNotEmpty && list.first is Map) {
        return list
            .whereType<Map>()
            .map((c) => Map<String, dynamic>.from(c))
            .map(
              (c) => <String, dynamic>{
                'id': int.tryParse('${c['id']}') ?? 0,
                'categories': (c['categories'] ?? '').toString(),
                'path': (c['path'] ?? '').toString(),
              },
            )
            .where((c) => (c['categories'] as String).isNotEmpty)
            .toList();
      }
    }
    if (json['categorynames'] is List) {
      return (json['categorynames'] as List)
          .whereType<Map>()
          .map((c) => Map<String, dynamic>.from(c))
          .map((c) {
            final label = (c['name'] ?? c['categories'] ?? '').toString();
            return <String, dynamic>{
              'id': int.tryParse('${c['id']}') ?? 0,
              'categories': label,
              'path': (c['path'] ?? '/$label').toString(),
            };
          })
          .where((c) => (c['categories'] as String).isNotEmpty)
          .toList();
    }
    return [];
  }

  static List<String> categoryNamesFromJson(Map<String, dynamic> json) {
    final fromCategories = parseCategoriesFromJson(json)
        .map((c) => c['categories']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toList();
    if (fromCategories.isNotEmpty) return fromCategories;

    if (json['categorynames'] is List) {
      return (json['categorynames'] as List)
          .whereType<Map<String, dynamic>>()
          .map((c) => c['name']?.toString() ?? '')
          .where((name) => name.isNotEmpty)
          .toList();
    }
    return [];
  }

  static String primaryImageFromAssets(List<Map<String, dynamic>> assets) {
    for (final asset in assets) {
      final url = asset['image_source']?.toString() ?? '';
      if (url.isNotEmpty) return url;
    }
    return '';
  }

  factory TalentModel.fromJson(
    Map<String, dynamic> json,
    int customerId,
  ) {
    final parsedAssets = parseAssetsFromJson(json);
    final parsedCategories = parseCategoriesFromJson(json);
    return TalentModel(
      id: int.tryParse('${json['id']}') ?? 0,
      customerId: customerId,
      name: json['name']?.toString() ?? '',
      industryExperience: int.tryParse('${json['industry_experiences']}') ?? 0,
      allowPr: json['pr_manage_events'] == true,
      age: int.tryParse('${json['age']}') ?? 0,
      about: json['about']?.toString() ?? '',
      gender: json['gender']?.toString() ?? '',
      likeCount: int.tryParse('${json['like_count']}') ?? 90,
      profileImage:
          (json['profile_image']?.toString() ?? '').replaceAll('%22', ''),
      assets: parsedAssets,
      categories: parsedCategories,
      image: primaryImageFromAssets(parsedAssets),
      categoryNames: categoryNamesFromJson(json),
      events: (json['available_events'] is List)
          ? (json['available_events'] as List)
              .map((e) => EventModel.fromJson(e))
              .toList()
          : [],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'customer_id': customerId,
      'name': name,
      'profile_image': profileImage,
      'assets': assets,
      'categories': categories,
      'industry_experiences': industryExperience,
      'pr_manage_events': allowPr,
      'age': age,
      'about': about,
      'gender': gender,
      'like_count': likeCount,
      'categorynames': categories
          .map(
            (c) => {
              'id': c['id'],
              'name': c['categories'],
            },
          )
          .toList(),
      'available_events': events.map((e) => e.toMap()).toList(),
    };
  }

  /// Same shape as [toMap]; used for audition draft / API payloads.
  Map<String, dynamic> toDraftSnapshot() => toMap();

  /// Minimal map for audition role `selected_talents` (request/response).
  Map<String, dynamic> toAuditionSelectionSnapshot() {
    final url = image.isNotEmpty ? image : profileImage;
    return {
      'id': id,
      'name': name,
      'category': List<String>.from(categoryNames),
      'exp': industryExperience,
      'image': url,
    };
  }

  factory TalentModel.fromDraftSnapshot(Map<String, dynamic> stored) {
    final cid = int.tryParse('${stored['customer_id']}') ?? 0;
    return TalentModel.fromJson(Map<String, dynamic>.from(stored), cid);
  }

  /// Parses one item from `roles[].selected_talents[]`: compact snapshot or legacy full product map.
  factory TalentModel.fromSelectedTalentJson(Map<String, dynamic> json) {
    if (_isLegacySelectedTalentMap(json)) {
      final cid = int.tryParse('${json['customer_id']}') ?? 0;
      return TalentModel.fromJson(Map<String, dynamic>.from(json), cid);
    }
    final cid = int.tryParse('${json['customer_id']}') ?? 0;
    final parsedAssets = parseAssetsFromJson(json);
    final parsedCategories = parseCategoriesFromJson(json);
    final imageUrl = primaryImageFromAssets(parsedAssets).isNotEmpty
        ? primaryImageFromAssets(parsedAssets)
        : _imageUrlFromSelectedTalentJson(json);
    return TalentModel(
      id: int.tryParse('${json['id']}') ?? 0,
      customerId: cid,
      allowPr: json['pr_manage_events'] == true,
      industryExperience:
          int.tryParse('${json['exp'] ?? json['industry_experiences'] ?? 0}') ??
              0,
      name: json['name']?.toString() ?? '',
      image: imageUrl,
      profileImage:
          (json['profile_image']?.toString() ?? imageUrl).replaceAll('%22', ''),
      assets: parsedAssets,
      categories: parsedCategories.isNotEmpty
          ? parsedCategories
          : _categoriesFromSelectedTalentJson(json),
      categoryNames: categoryNamesFromJson(json).isNotEmpty
          ? categoryNamesFromJson(json)
          : _categoryStringsFromSelectedTalentJson(json),
      age: int.tryParse('${json['age']}') ?? 0,
      about: json['about']?.toString() ?? '',
      gender: json['gender']?.toString() ?? '',
      likeCount: int.tryParse('${json['like_count']}') ?? 0,
      events: const [],
    );
  }

  static List<Map<String, dynamic>> _categoriesFromSelectedTalentJson(
    Map<String, dynamic> json,
  ) {
    return _categoryStringsFromSelectedTalentJson(json)
        .map(
          (name) => <String, dynamic>{
            'id': 0,
            'categories': name,
            'path': '/$name',
          },
        )
        .toList();
  }

  static bool _isLegacySelectedTalentMap(Map<String, dynamic> json) {
    if (json.containsKey('assets')) return true;
    final cn = json['categorynames'];
    if (cn is List && cn.isNotEmpty && cn.first is Map) return true;
    return false;
  }

  static String _imageUrlFromSelectedTalentJson(Map<String, dynamic> json) {
    final direct =
        (json['image'] ?? json['profile_image'] ?? '').toString().replaceAll(
              '%22',
              '',
            );
    if (direct.isNotEmpty) return direct;
    if (json['assets'] is List) {
      for (final e in json['assets'] as List) {
        if (e is Map) {
          final u = e['image_source']?.toString() ?? '';
          if (u.isNotEmpty) return u;
        }
      }
    }
    return '';
  }

  static List<String> _categoryStringsFromSelectedTalentJson(
    Map<String, dynamic> json,
  ) {
    final c = json['category'];
    if (c is List) {
      return c.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
    }
    final cats = json['categories'];
    if (cats is List &&
        (cats.isEmpty || cats.first is String || cats.first is num)) {
      return cats.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
    }
    return [];
  }
}

class EventModel {
  final int id;
  final String name;
  final int price;
  final bool negotiable;

  EventModel({
    required this.id,
    required this.name,
    required this.price,
    required this.negotiable,
  });

  factory EventModel.fromJson(Map<String, dynamic> json) {
    final details = json['details'] ?? {};

    return EventModel(
      id: int.tryParse('${json['id']}') ?? 0,
      name: json['name']?.toString() ?? '',
      price: int.tryParse('${details['price']}') ?? 0,
      negotiable: details['negotiable'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'details': {
        'price': price,
        'negotiable': negotiable,
      },
    };
  }
}

class TalentsState {
  final List<TalentModel> talents;
  final bool isLoading;
  final String? error;

  const TalentsState({
    required this.talents,
    required this.isLoading,
    this.error,
  });

  TalentsState copyWith({
    List<TalentModel>? talents,
    bool? isLoading,
    String? error,
  }) {
    return TalentsState(
      talents: talents ?? this.talents,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class GetTalentsNotifier extends StateNotifier<TalentsState> {
  GetTalentsNotifier()
      : super(const TalentsState(
          talents: [],
          isLoading: false,
        ));

  void clearTalents() {
    state = state.copyWith(talents: []);
  }

  Future<void> getTalents({
    required Map<int, int> talentCustomerMap,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await TalentService.getTalents();
      final parsed = jsonDecode(response.body);

      if (parsed['success'] == 1 && parsed['status_code'] == 200) {
        final List allTalents =
            parsed['result']['data'] is List ? parsed['result']['data'] : [];
        final filteredTalents = allTalents
            .whereType<Map<String, dynamic>>()
            .map((json) {
              final talentId = int.tryParse(json['id']?.toString() ?? '');

              if (talentId == null) return null;

              final customerId = talentCustomerMap[talentId];

              if (customerId == null) return null;

              return TalentModel.fromJson(
                json,
                customerId,
              );
            })
            .whereType<TalentModel>()
            .toList();
        state = state.copyWith(
          talents: filteredTalents,
          isLoading: false,
        );
      } else {
        state = state.copyWith(
          talents: [],
          isLoading: false,
          error: "Failed to load talents",
        );
      }
    } catch (e) {
      state = state.copyWith(
        talents: [],
        isLoading: false,
        error: "Something went wrong",
      );
    }
  }
}

final getTalentsProvider =
    StateNotifierProvider<GetTalentsNotifier, TalentsState>(
  (ref) => GetTalentsNotifier(),
);
