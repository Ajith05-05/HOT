/// Unified talent payload matching final API `_talentData` product shape.
class TalentProductPayload {
  const TalentProductPayload();

  /// Default empty talent using the same keys as API `_talentData`.
  static Map<String, dynamic> emptyTemplate() => {
        'name': '',
        'email': '',
        'phone_number': '',
        'status': 'approved',
        'organization_id': 0,
        'is_active': true,
        'about': '',
        'age': 0,
        'assets': <Map<String, dynamic>>[],
        'available_events': <Map<String, dynamic>>[],
        'business_contacts': {
          'name': '',
          'phone_number': '',
          'email_id': '',
        },
        'categories': <Map<String, dynamic>>[],
        'govt_id_front_url': '',
        'govt_id_type': '',
        'industry_experiences': '',
        'modified_by': 0,
        'product_type': ' ',
        'profile_image': '',
        'sku': '',
        'pr_manage_events': false,
        'categorynames': <Map<String, String>>[],
        'parentcategories': <Map<String, String>>[],
        'search': <Map<String, dynamic>>[],
        'weight_range': '',
        'govt_id_back_url': '',
        'gender': '',
        'industry': '',
        'date_of_birth': '',
        'category': <String>[],
        'notable_works': <String>[],
        'awards': <String>[],
        'height': '',
        'eye_color': '',
        'tattoo': false,
        'skin_tone': '',
        'city': '',
        'language_spoken': <String>[],
        'performance_language': <String>[],
        'availabilities': Map<String, bool>.from(_defaultAvailabilities),
        'known_for': <String>[],
        'skills': <String>[],
        'state': '',
        'advance_required': '',
        'negotiable': false,
      };

  static const _defaultAvailabilities = <String, bool>{
    'photoshoots': false,
    'ramp_show': false,
    'tv_commercials': false,
    'music_videos': false,
    'feature_films': false,
    'tv_shows': false,
    'web_series': false,
    'outstation': false,
    'international': false,
    'stay_food_travel': false,
  };

  static List<Map<String, dynamic>> talentsFromImportBundle(
    dynamic bundle,
  ) {
    if (bundle is List) {
      return bundle
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (bundle is Map<String, dynamic>) {
      final raw = bundle['talents'];
      if (raw is List) {
        return raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return const [];
  }
}
