import 'dart:convert';

import 'package:house_of_talent/services/talent_service.dart';

/// Category helpers for filter-products + talent edit.
class CategoryUtils {
  CategoryUtils._();

  /// "TEacheR" → "Teacher", "moVIE aRTiST" → "Movie Artist"
  static String toTitleCaseCategory(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return '';
    return cleaned.split(' ').map((word) {
      if (word.isEmpty) return word;
      final lower = word.toLowerCase();
      return '${lower[0].toUpperCase()}${lower.substring(1)}';
    }).join(' ');
  }

  /// Pull unique category names from filter-products `result.filters`.
  static List<String> namesFromFilterProductsBody(dynamic decoded) {
    if (decoded is! Map) return const [];
    final result = decoded['result'];
    if (result is! Map) return const [];
    final filters = result['filters'];
    if (filters is! List) return const [];

    final names = <String>{};
    for (final entry in filters) {
      if (entry is! Map) continue;
      final categories = entry['categories'];
      if (categories is! List) continue;
      for (final cat in categories) {
        if (cat is! Map) continue;
        final name = toTitleCaseCategory((cat['name'] ?? '').toString());
        if (name.isNotEmpty) names.add(name);
      }
    }

    final sorted = names.toList()..sort((a, b) => a.compareTo(b));
    return sorted;
  }

  /// Also harvest category names from product rows as a fallback.
  static List<String> namesFromProductRows(dynamic decoded) {
    if (decoded is! Map) return const [];
    final result = decoded['result'];
    if (result is! Map) return const [];
    final data = result['data'];
    if (data is! List) return const [];

    final names = <String>{};
    for (final row in data) {
      if (row is! Map) continue;
      final category = row['category'];
      if (category is List) {
        for (final c in category) {
          final name = toTitleCaseCategory(c.toString());
          if (name.isNotEmpty) names.add(name);
        }
      }
      final categoryNames = row['categorynames'];
      if (categoryNames is List) {
        for (final c in categoryNames) {
          if (c is! Map) continue;
          final name = toTitleCaseCategory((c['name'] ?? '').toString());
          if (name.isNotEmpty) names.add(name);
        }
      }
    }
    final sorted = names.toList()..sort((a, b) => a.compareTo(b));
    return sorted;
  }

  /// Hit filter-products and return category option names.
  static Future<List<String>> fetchNamesFromFilterProducts() async {
    final response = await FilterService.getFilterProducts();
    final decoded = jsonDecode(response.body);
    if (decoded is! Map || decoded['success'] != 1) {
      return const [];
    }
    final fromFilters = namesFromFilterProductsBody(decoded);
    if (fromFilters.isNotEmpty) return fromFilters;
    return namesFromProductRows(decoded);
  }

  /// Category names from [homeTalentsProvider] / home talent listing chips.
  static List<String> namesFromHomeTalentCategories(List<dynamic> categories) {
    final names = <String>{};
    for (final entry in categories) {
      if (entry is! Map) continue;
      final name = toTitleCaseCategory((entry['name'] ?? '').toString());
      if (name.isNotEmpty) names.add(name);
    }
    final sorted = names.toList()..sort((a, b) => a.compareTo(b));
    return sorted;
  }

  /// Maps names into talent-edit category maps `{id, name, path}`.
  static List<Map<String, dynamic>> mapsFromNames(List<String> names) {
    return [
      for (var i = 0; i < names.length; i++)
        {
          'id': i + 1,
          'name': names[i],
          'path': '/${names[i]}',
        },
    ];
  }
}
