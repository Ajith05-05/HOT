import 'dart:convert';

import 'package:http/http.dart' as http;

class MapService {
  static const String apiKey = 'AIzaSyAhAB4uEj4Mw-Pf2Yv_Fcb6sy08krnUGrU';

  static Future<Map<String, dynamic>> reverseGeocoding({
    required double latitude,
    required double longitude,
  }) async {
    final response = await http.get(Uri.https(
      'maps.googleapis.com',
      '/maps/api/geocode/json',
      {
        'latlng': '$latitude,$longitude',
        'key': apiKey,
      },
    ));

    final data = _decodeResponse(response);
    final results = data['results'];
    if (results is! List || results.isEmpty) {
      throw Exception('No address found for this location');
    }

    return Map<String, dynamic>.from(results.first as Map);
  }

  static Future<List<Map<String, dynamic>>> getAddressSuggestion({
    required String addressHint,
  }) async {
    if (addressHint.trim().isEmpty) return [];

    final response = await http.get(Uri.https(
      'maps.googleapis.com',
      '/maps/api/place/autocomplete/json',
      {
        'input': addressHint.trim(),
        'components': 'country:in',
        'key': apiKey,
      },
    ));

    final data = _decodeResponse(response);
    final predictions = data['predictions'];
    if (predictions is! List) return [];

    return predictions
        .whereType<Map>()
        .map((prediction) => Map<String, dynamic>.from(prediction))
        .toList(growable: false);
  }

  static Future<Map<String, dynamic>> geocodeAddress(String address) async {
    final response = await http.get(Uri.https(
      'maps.googleapis.com',
      '/maps/api/geocode/json',
      {
        'address': address,
        'region': 'in',
        'key': apiKey,
      },
    ));

    final data = _decodeResponse(response);
    final results = data['results'];
    if (results is! List || results.isEmpty) {
      throw Exception('Unable to locate this address');
    }

    return Map<String, dynamic>.from(results.first as Map);
  }

  static Map<String, dynamic> _decodeResponse(http.Response response) {
    if (response.statusCode != 200) {
      throw Exception('Map request failed (${response.statusCode})');
    }

    final data = jsonDecode(response.body);
    if (data is! Map ||
        data['status'] != 'OK' && data['status'] != 'ZERO_RESULTS') {
      throw Exception('Map request failed');
    }

    return Map<String, dynamic>.from(data);
  }
}
