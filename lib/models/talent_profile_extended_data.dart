import 'package:flutter/material.dart';
import 'package:house_of_talent/data/india_locations.dart';

/// Extended talent profile fields for update/create flows.
class TalentProfileExtendedData {
  final String artistName;
  final String about;
  final String gender;
  final int yearsOfExperience;
  final String industry;
  final String dateOfBirth;
  final List<String> category;
  final List<String> notableWorks;
  final List<String> awards;
  final String height;
  final String weightRange;
  final String eyeColor;
  final bool tattoo;
  final String skinTone;
  final String state;
  final String city;
  final List<String> languageSpoken;
  final List<String> performanceLanguage;
  final Map<String, bool> availabilities;
  final String instagramUrl;
  final String youtubeUrl;
  final String twitterUrl;
  final String facebookUrl;
  final String imdbUrl;
  final int instagramFollowers;
  final int youtubeSubscribers;
  final int twitterFollowers;
  final int facebookFollowers;

  const TalentProfileExtendedData({
    required this.artistName,
    required this.about,
    required this.gender,
    required this.yearsOfExperience,
    required this.industry,
    required this.dateOfBirth,
    required this.category,
    required this.notableWorks,
    required this.awards,
    required this.height,
    required this.weightRange,
    required this.eyeColor,
    required this.tattoo,
    required this.skinTone,
    required this.state,
    required this.city,
    required this.languageSpoken,
    required this.performanceLanguage,
    required this.availabilities,
    this.instagramUrl = '',
    this.youtubeUrl = '',
    this.twitterUrl = '',
    this.facebookUrl = '',
    this.imdbUrl = '',
    this.instagramFollowers = 0,
    this.youtubeSubscribers = 0,
    this.twitterFollowers = 0,
    this.facebookFollowers = 0,
  });

  static const String instagramUrlExample =
      'https://www.instagram.com/username/';
  static const String youtubeUrlExample =
      'https://www.youtube.com/@channelname';
  static const String twitterUrlExample = 'https://x.com/username';
  static const String facebookUrlExample = 'https://www.facebook.com/pagename';
  static const String imdbUrlExample =
      'https://www.imdb.com/name/nm1234567/bio/';

  static const eyeColorOptions = ['Brown', 'Black', 'Green'];
  static const skinToneOptions = [
    'Very Fair',
    'Fair',
    'Wheatish',
    'Dusky',
  ];

  static List<String> get cityOptions => IndiaLocations.allCities;

  /// Regional film/entertainment industry (not spoken language).
  static const industryOptions = [
    'Tamil',
    'Malayalam',
    'Kannada',
    'Telugu',
  ];

  /// Spoken / performance language (shared list for both fields).
  static const languageOptions = [
    'Tamil',
    'English',
    'Hindi',
    'Telugu',
    'Malayalam',
    'Kannada',
  ];

  static const genderOptions = ['Male', 'Female', 'Non-binary'];

  /// Accent for option picker trailing icons, keyed by option text.
  static Color optionAccentColor(String value) {
    switch (value.trim().toLowerCase()) {
      // Regional industry
      case 'tamil':
        return const Color(0xFFE53935);
      case 'malayalam':
        return const Color(0xFF43A047);
      case 'kannada':
        return const Color(0xFFFDD835);
      case 'telugu':
        return const Color(0xFF1E88E5);
      case 'english':
        return const Color(0xFF5C6BC0);
      case 'hindi':
        return const Color(0xFFFF9800);
      // Eye color
      case 'brown':
        return const Color(0xFF8D6E63);
      case 'black':
        return const Color(0xFF616161);
      case 'green':
        return const Color(0xFF66BB6A);
      // Skin tone
      case 'very fair':
        return const Color(0xFFFFE0BD);
      case 'fair':
        return const Color(0xFFE8C4A0);
      case 'wheatish':
        return const Color(0xFFC68642);
      case 'dark':
        return const Color(0xFF5D4037);
      // City
      case 'chennai':
        return const Color(0xFF26C6DA);
      case 'mumbai':
        return const Color(0xFFAB47BC);
      case 'delhi':
        return const Color(0xFFFF7043);
      // Gender
      case 'male':
        return const Color(0xFF42A5F5);
      case 'female':
        return const Color(0xFFEC407A);
      case 'non-binary':
      case 'other':
        return const Color(0xFFAB47BC);
      default:
        return const Color(0xFFFF7A1A);
    }
  }

  static const availabilityKeys = <String>[
    'photoshoots',
    'ramp_show',
    'tv_commercials',
    'music_videos',
    'feature_films',
    'tv_shows',
    'web_series',
    'outstation',
    'international',
    'stay_food_travel',
  ];

  static const defaultAvailabilities = <String, bool>{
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

  /// Normalizes API height text before parsing (e.g. curly quotes, inch marks).
  static String normalizeHeightString(String raw) {
    return raw
        .trim()
        .replaceAll('\u2019', "'")
        .replaceAll('\u2032', "'")
        .replaceAll('′', "'")
        .replaceAll('"', '')
        .replaceAll('″', '');
  }

  /// Reads height from product JSON (`"5'9"`, map, or feet/inches keys).
  static String parseHeightFromJson(Map<String, dynamic> json) {
    final raw = json['height'];
    if (raw != null) {
      if (raw is Map) {
        final feet = raw['feet'] ?? raw['ft'];
        final inches = raw['inches'] ?? raw['in'];
        if (feet != null) {
          return formatHeightPayload(
            feet.toString(),
            (inches ?? '0').toString(),
          );
        }
      }
      final text = normalizeHeightString(raw.toString());
      if (text.isNotEmpty) return text;
    }
    final feet = json['height_feet'] ?? json['height_ft'];
    final inches = json['height_inches'] ?? json['height_in'];
    if (feet != null) {
      return formatHeightPayload(
        feet.toString(),
        (inches ?? '0').toString(),
      );
    }
    return '';
  }

  /// Parses stored height like `5'9` into feet and inches.
  static ({String feet, String inches}) parseHeightParts(String raw) {
    final trimmed = normalizeHeightString(raw);
    if (trimmed.isEmpty) {
      return (feet: '', inches: '');
    }
    final patterns = <RegExp>[
      RegExp(r"^(\d+)\s*'\s*(\d+)"),
      RegExp(r'^(\d+)\s*-\s*(\d+)'),
      RegExp(r'^(\d+)\s+(\d+)$'),
    ];
    for (final pattern in patterns) {
      final match = pattern.firstMatch(trimmed);
      if (match != null) {
        return (feet: match.group(1)!, inches: match.group(2)!);
      }
    }
    final feetOnly = RegExp(r'^(\d+)').firstMatch(trimmed);
    if (feetOnly != null) {
      return (feet: feetOnly.group(1)!, inches: '');
    }
    return (feet: '', inches: '');
  }

  /// Joins feet/inches for API, e.g. `5` + `9` → `5'9`.
  static String formatHeightPayload(String feet, String inches) {
    final f = feet.trim();
    final i = inches.trim();
    if (f.isEmpty) return '';
    final inchPart = i.isEmpty ? '0' : i;
    return "$f'$inchPart";
  }

  static String _socialUrlFromJson(
    Map<String, dynamic> json,
    List<String> keys,
  ) {
    for (final key in keys) {
      final value = json[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  static int _countFromJson(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value == null) continue;
      if (value is int) return value < 0 ? 0 : value;
      if (value is num) {
        final n = value.toInt();
        return n < 0 ? 0 : n;
      }
      final parsed = int.tryParse(
        value.toString().replaceAll(RegExp(r'[, ]'), ''),
      );
      if (parsed != null) return parsed < 0 ? 0 : parsed;
    }
    return 0;
  }

  static int parseFollowerCount(String raw) {
    final parsed = int.tryParse(raw.trim().replaceAll(RegExp(r'[, ]'), ''));
    if (parsed == null || parsed < 0) return 0;
    return parsed;
  }

  /// e.g. 106000 → `106K`
  static String formatFollowerCount(int count) {
    if (count <= 0) return '0';
    if (count < 1000) return '$count';
    if (count < 1000000) {
      final k = count / 1000;
      final text = (k >= 100 || count % 1000 == 0)
          ? k.toStringAsFixed(0)
          : k.toStringAsFixed(1);
      return '${text.replaceAll(RegExp(r'\.0$'), '')}K';
    }
    final m = count / 1000000;
    final text =
        count % 1000000 == 0 ? m.toStringAsFixed(0) : m.toStringAsFixed(1);
    return '${text.replaceAll(RegExp(r'\.0$'), '')}M';
  }

  /// Ensures scheme and trims; used before validation and save.
  static String normalizeSocialUrl(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return '';
    if (!value.startsWith(RegExp(r'https?://', caseSensitive: false))) {
      value = 'https://$value';
    }
    return value;
  }

  static String? validateInstagramUrl(String raw) {
    final url = normalizeSocialUrl(raw);
    if (url.isEmpty) return null;
    final ok = RegExp(
      r'^https?://(www\.)?instagram\.com/[A-Za-z0-9._]{1,30}/?$',
      caseSensitive: false,
    ).hasMatch(url);
    if (!ok) return 'Invalid Instagram URL';
    return null;
  }

  static String? validateYoutubeUrl(String raw) {
    final url = normalizeSocialUrl(raw);
    if (url.isEmpty) return null;
    final ok = RegExp(
      r'^https?://(www\.)?youtube\.com/(@[\w.-]+|channel/[\w-]+|c/[\w.-]+|user/[\w.-]+)/?$',
      caseSensitive: false,
    ).hasMatch(url);
    if (!ok) return 'Invalid YouTube URL';
    return null;
  }

  static String? validateTwitterUrl(String raw) {
    final url = normalizeSocialUrl(raw);
    if (url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    if (uri == null) return 'Invalid Twitter URL';

    final host = uri.host.toLowerCase();
    const allowedHosts = {
      'twitter.com',
      'www.twitter.com',
      'x.com',
      'www.x.com',
    };
    if (!allowedHosts.contains(host)) {
      return 'Invalid Twitter URL';
    }

    final handleSegments =
        uri.pathSegments.where((segment) => segment.trim().isNotEmpty).toList();
    if (handleSegments.length != 1) {
      return 'Invalid Twitter URL';
    }

    final handle = handleSegments.first;
    if (!RegExp(r'^[A-Za-z0-9_]{1,15}$').hasMatch(handle)) {
      return 'Invalid Twitter URL';
    }
    return null;
  }

  static String? validateFacebookUrl(String raw) {
    final url = normalizeSocialUrl(raw);
    if (url.isEmpty) return null;
    final ok = RegExp(
      r'^https?://(www\.)?facebook\.com/(profile\.php\?id=\d+|[A-Za-z0-9.]{3,})/?$',
      caseSensitive: false,
    ).hasMatch(url);
    if (!ok) return 'Invalid Facebook URL';
    return null;
  }

  static String? validateImdbUrl(String raw) {
    final url = normalizeSocialUrl(raw);
    if (url.isEmpty) return null;
    final ok = RegExp(
      r'^https?://(www\.)?imdb\.com/(name|title)/[\w-]+/?',
      caseSensitive: false,
    ).hasMatch(url);
    if (!ok) return 'Invalid IMDb URL';
    return null;
  }

  /// Reads `weight_range` (or legacy `weight`). Keeps digits only (`80kg` → `80`).
  /// Bucket values like `0-20` → empty.
  static String parseWeightRangeFromJson(Map<String, dynamic> json) {
    final raw =
        (json['weight_range'] ?? json['weight'] ?? '').toString().trim();
    if (raw.isEmpty) return '';
    if (raw == '0-20') return '';
    if (RegExp(r'^\d+\s*-\s*\d+$').hasMatch(raw) || raw == '100+') {
      return '';
    }
    return normalizeWeightRangeForPayload(raw);
  }

  /// Digits only for API (`"80kg"` / `"80 kg"` → `"80"`).
  static String normalizeWeightRangeForPayload(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    final asInt = int.tryParse(digits);
    if (asInt == null || asInt <= 0) return '';
    return asInt.toString();
  }

  /// Trimmed non-empty strings for API list fields (JSON `["a","b"]`).
  static List<String> apiStringList(Iterable<String> values) {
    return values
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
  }

  static List<String> _parseStringList(dynamic raw) {
    if (raw is List) {
      return apiStringList(
        raw.map((e) => e.toString()),
      );
    }
    final text = raw?.toString().trim() ?? '';
    if (text.isEmpty) return const <String>[];
    return text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
  }

  static Map<String, dynamic> flattenProductJson(Map<String, dynamic> json) {
    final flat = Map<String, dynamic>.from(json);
    final social = json['social_media_links'];
    if (social is Map) {
      for (final entry in social.entries) {
        final key = entry.key.toString();
        final existing = (flat[key]?.toString() ?? '').trim();
        if (existing.isNotEmpty) continue;
        flat[key] = entry.value;
      }
    }
    return flat;
  }

  factory TalentProfileExtendedData.fromProductJson(
    Map<String, dynamic> json,
  ) {
    final source = flattenProductJson(json);
    final avRaw = source['availabilities'];
    final av = Map<String, bool>.from(defaultAvailabilities);
    if (avRaw is Map) {
      for (final key in availabilityKeys) {
        final v = avRaw[key];
        if (v is bool) av[key] = v;
        if (v == true || v == 1 || v == 'true' || v == 'yes') av[key] = true;
        if (v == false || v == 0 || v == 'false' || v == 'no') av[key] = false;
      }
    }

    final tattooRaw = source['tattoo'];
    final tattoo = tattooRaw == true ||
        tattooRaw == 1 ||
        (tattooRaw?.toString().toLowerCase() == 'yes');

    final expRaw = source['industry_experiences']?.toString() ?? '';
    final years = int.tryParse(expRaw.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

    var category = _parseStringList(source['category']);
    if (category.isEmpty) {
      final cats = source['categories'];
      if (cats is List) {
        category = cats
            .map((e) {
              if (e is Map) {
                return (e['categories'] ?? e['name'] ?? '').toString().trim();
              }
              return e.toString().trim();
            })
            .where((s) => s.isNotEmpty)
            .toList(growable: false);
      }
    }

    final city = (source['city'] ?? '').toString();
    var state = (source['state'] ?? '').toString();
    if (state.trim().isEmpty && city.trim().isNotEmpty) {
      state = IndiaLocations.stateForCity(city) ?? '';
    }

    return TalentProfileExtendedData(
      artistName: (source['name'] ?? '').toString(),
      about: (source['about'] ?? '').toString(),
      gender: (source['gender'] ?? '').toString(),
      yearsOfExperience: years,
      industry: (source['industry'] ?? '').toString(),
      dateOfBirth: (source['date_of_birth'] ?? '').toString(),
      category: category,
      notableWorks: _parseStringList(source['notable_works']),
      awards: _parseStringList(source['awards']),
      height: parseHeightFromJson(source),
      weightRange: parseWeightRangeFromJson(source),
      eyeColor: (source['eye_color'] ?? source['eye_colour'] ?? '').toString(),
      tattoo: tattoo,
      skinTone: (source['skin_tone'] ?? '').toString(),
      state: state,
      city: city,
      languageSpoken: _parseStringList(source['language_spoken']),
      performanceLanguage: _parseStringList(source['performance_language']),
      availabilities: av,
      instagramUrl: _socialUrlFromJson(source, [
        'instagram_url',
        'instagram_link',
        'instagram',
      ]),
      youtubeUrl: _socialUrlFromJson(source, [
        'youtube_url',
        'youtube_link',
        'youtube',
      ]),
      twitterUrl: _socialUrlFromJson(source, [
        'twitter_url',
        'twitter_link',
        'twitter',
        'x_url',
      ]),
      facebookUrl: _socialUrlFromJson(source, [
        'facebook_url',
        'facebook_link',
        'facebook',
      ]),
      imdbUrl: _socialUrlFromJson(source, [
        'imdb_url',
        'imdb_link',
        'imdb',
      ]),
      instagramFollowers: _countFromJson(source, [
        'instagram_followers',
        'instagramFollowers',
        'ig_followers',
      ]),
      youtubeSubscribers: _countFromJson(source, [
        'youtube_subscribers',
        'youtube_followers',
        'youtubeSubscribers',
      ]),
      twitterFollowers: _countFromJson(source, [
        'twitter_followers',
        'x_followers',
        'twitterFollowers',
      ]),
      facebookFollowers: _countFromJson(source, [
        'facebook_followers',
        'fb_followers',
        'facebookFollowers',
      ]),
    );
  }

  Map<String, dynamic> toProductJson() {
    final instagram = normalizeSocialUrl(instagramUrl);
    final youtube = normalizeSocialUrl(youtubeUrl);
    final twitter = normalizeSocialUrl(twitterUrl);
    final facebook = normalizeSocialUrl(facebookUrl);
    final imdb = normalizeSocialUrl(imdbUrl);

    return {
      'name': artistName.trim(),
      'gender': gender.trim(),
      'about': about.trim(),
      'industry_experiences': yearsOfExperience.toString(),
      'industry': industry.trim(),
      'date_of_birth': dateOfBirth.trim(),
      'category': List<String>.from(category),
      'notable_works': List<String>.from(notableWorks),
      'awards': List<String>.from(awards),
      'height': height.trim(),
      'weight_range': normalizeWeightRangeForPayload(weightRange),
      'eye_color': eyeColor.trim(),
      'tattoo': tattoo,
      'skin_tone': skinTone.trim(),
      'state': state.trim(),
      'city': city.trim(),
      'language_spoken': apiStringList(languageSpoken),
      'performance_language': apiStringList(performanceLanguage),
      'availabilities': Map<String, bool>.from(availabilities),
      'instagram_url': instagram,
      'youtube_url': youtube,
      'twitter_url': twitter,
      'facebook_url': facebook,
      'imdb_url': imdb,
      'instagram_followers': instagramFollowers,
      'youtube_subscribers': youtubeSubscribers,
      'twitter_followers': twitterFollowers,
      'facebook_followers': facebookFollowers,
      'social_media_links': {
        'instagram_url': instagram,
        'youtube_url': youtube,
        'twitter_url': twitter,
        'facebook_url': facebook,
        'imdb_url': imdb,
      },
    };
  }
}
