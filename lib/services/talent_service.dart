import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';

import 'package:house_of_talent/services/http_logger.dart';

/// Same URL style as [EventServices] and other app services.
Uri _apiUri(String endpoint) =>
    Uri.parse('${PrimaryConfigData.domainName}:$endpoint');

Map<String, String> get _jsonHeaders => <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };

class FilterService {
  static Future<http.Response> getFilterProducts({bool isEvent = false}) async {
    final find = <String, dynamic>{
      'category': [],
      'last90days': true,
      'last30days': false,
      'includeoutofstock': false,
      'isglobalfilter': false,
    };

    return http.post(
      _apiUri(ApiEndPoints.getTalents),
      body: jsonEncode(<String, dynamic>{
        'domain_name': PrimaryConfigData.domainName,
        'extras': {
          'find': find,
          'pagination': false,
          'paginationDetails': {'limit': 1, 'pagesize': 25},
          'sorting': true,
          'sortingDetails': {'sortfield': 'name', 'sortorder': -1},
          'subcategoryfilter': false,
        },
      }),
      headers: _jsonHeaders,
    );
  }

  static Future<http.Response> getFilterProductsWithParams(
    dynamic params,
  ) async {
    if (params is! Map) {
      throw ArgumentError('getFilterProductsWithParams expects a Map');
    }
    final find = Map<String, dynamic>.from(
      params.map((k, v) => MapEntry(k.toString(), v)),
    );
    find['category'] = find['categories'];
    find.remove('categories');
    find['last90days'] = true;
    find['last30days'] = false;
    find['includeoutofstock'] = false;
    find['isglobalfilter'] = false;

    return http.post(
      _apiUri(ApiEndPoints.filterProduct),
      body: jsonEncode(<String, dynamic>{
        'domain_name': PrimaryConfigData.domainName,
        'extras': {
          'find': find,
          'pagination': false,
          'paginationDetails': {'limit': 1, 'pagesize': 25},
          'sorting': true,
          'sortingDetails': {'sortfield': 'name', 'sortorder': -1},
          'subcategoryfilter': false,
        },
      }),
      headers: _jsonHeaders,
    );
  }
}

class TalentService {
  /// Build product/getall `find` from role creation fields.
  /// Only includes keys that were filled so empty filters are not applied.
  static Map<String, dynamic> buildFindFromRoleFields({
    List<String> category = const [],
    String gender = '',
    int? ageMin,
    int? ageMax,
    String city = '',
    String state = '',
    String experience = '',
    List<String> languages = const [],
    String eyeColor = '',
    String skinTone = '',
  }) {
    final find = <String, dynamic>{};

    final categories = category
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    if (categories.isNotEmpty) {
      find['category'] = categories;
    }

    final genderValue = gender.trim();
    if (genderValue.isNotEmpty) {
      find['gender'] = genderValue;
    }

    if (ageMin != null) {
      find['age_min'] = ageMin;
    }
    if (ageMax != null) {
      find['age_max'] = ageMax;
    }

    final cityValue = city.trim();
    if (cityValue.isNotEmpty) {
      find['city'] = cityValue;
    }

    final stateValue = state.trim();
    if (stateValue.isNotEmpty) {
      find['state'] = stateValue;
    }

    final eye = eyeColor.trim();
    if (eye.isNotEmpty) {
      find['eye_color'] = eye;
    }

    final skin = skinTone.trim();
    if (skin.isNotEmpty) {
      find['skin_tone'] = skin;
    }

    final langs = languages
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e.toLowerCase() != 'any')
        .toList(growable: false);
    if (langs.isNotEmpty) {
      find['language_spoken'] = langs;
    }

    final exp = experience.trim();
    if (exp.isNotEmpty) {
      final values = _experienceYearValues(exp);
      if (values != null && values.isNotEmpty) {
        // Product field is `industry_experiences` (e.g. "7"), not `experience`.
        find['industry_experiences'] = values;
      }
    }

    return find;
  }

  /// Discrete years for `industry_experiences` in the find payload.
  static List<int>? _experienceYearValues(String experience) {
    switch (experience.trim().toLowerCase()) {
      case 'fresher':
        return [0];
      case '0-1 yrs':
        return [0, 1];
      case '1-3 yrs':
        return [1, 2, 3];
      case '3-7 yrs':
        return [3, 4, 5, 6, 7];
      case '7+ yrs':
        return List<int>.generate(24, (i) => i + 7);
      default:
        return null;
    }
  }

  static Future<http.Response> getTalents({
    Map<String, dynamic>? find,
  }) async {
    final uri = _apiUri(ApiEndPoints.getTalents);
    final payload = <String, dynamic>{
      'domain_name': PrimaryConfigData.domainName,
      'user_id': PrimaryConfigData.userId,
      'extras': {
        'find': find ?? <String, dynamic>{},
        'pagination': false,
        'paginationDetails': {'limit': 1, 'pageSize': 100},
        'sorting': true,
        'sortingDetails': {'sortfield': 'name', 'sortorder': 1},
      },
    };
    final encoded = jsonEncode(payload);

    return HttpLogger.logRequest(
      tag: 'TalentService.getTalents',
      method: 'POST',
      uri: uri,
      headers: _jsonHeaders,
      body: encoded,
      send: () => http.post(
        uri,
        body: encoded,
        headers: _jsonHeaders,
      ),
    );
  }

  static Future<http.Response> getTalentById(int id) async {
    final uri = _apiUri(ApiEndPoints.getTalents);
    final payload = <String, dynamic>{
      'domain_name': PrimaryConfigData.domainName,
      'extras': {
        'find': {
          'id': id,
          'last90days': true,
          'last30days': false,
          'includeoutofstock': false,
          'isglobalfilter': false,
        },
        'pagination': false,
        'paginationDetails': {'limit': 1, 'pagesize': 25},
        'sorting': true,
        'sortingDetails': {'sortfield': 'name', 'sortorder': -1},
        'subcategoryfilter': false,
      },
    };
    final encoded = jsonEncode(payload);

    return HttpLogger.logRequest(
      tag: 'TalentService.getTalentById',
      method: 'POST',
      uri: uri,
      headers: _jsonHeaders,
      body: encoded,
      send: () => http.post(
        uri,
        body: encoded,
        headers: _jsonHeaders,
      ),
    );
  }
}
