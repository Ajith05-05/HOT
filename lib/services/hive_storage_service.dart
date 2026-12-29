import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:house_of_talent/services/http_logger.dart';

/// Service for managing local storage using Hive
class HiveStorageService {
  static const String _boxName = 'houseOfTalentBox';
  static Box? _box;
  static final Map<dynamic, dynamic> _webStore = {};
  static final _WebBoxWrapper _webBox = _WebBoxWrapper(_webStore);

  /// Initialize Hive and open the box
  static Future<void> init() async {
    if (kIsWeb) {
      _box = null;
      _webStore.clear();
      return;
    }

    final appDocumentDir = await getApplicationDocumentsDirectory();
    Hive.init(appDocumentDir.path);
    _box = await Hive.openBox(_boxName);
  }

  /// Get the Hive box instance
  static dynamic get box {
    if (kIsWeb) {
      return _webBox;
    }
    if (_box == null) {
      throw Exception('HiveStorageService not initialized. Call init() first.');
    }
    return _box!;
  }

  // User Data Storage Methods
  static Future<void> saveUserId(int id) async {
    await box.put('user_id', id);
  }

  static int? getUserId() {
    return box.get('user_id');
  }

  static Future<void> saveBusinessType(String businessType) async {
    await box.put('business_type', businessType);
  }

  static String? getBusinessType() {
    return box.get('business_type');
  }

  static Future<void> saveProductId(int? productId) async {
    HttpLogger.logEvent(
      'HiveStorageService.saveProductId',
      productId != null
          ? 'Saving product_id: $productId'
          : 'Deleting product_id (null value provided)',
    );
    if (productId != null) {
      await box.put('product_id', productId);
    } else {
      await box.delete('product_id'); // Remove if null
    }
  }

  static int? getProductId() {
    return box.get('product_id');
  }

  static Future<void> savePRId(int? prId) async {
    if (prId != null) {
      await box.put('pr_id', prId);
    } else {
      await box.delete('pr_id'); // Remove if null
    }
  }

  static int? getPRId() {
    return box.get('pr_id');
  }

  /// Retrieves keys/timestamps of messages deleted on this user's side only.
  static List<String> getDeletedMessageKeys(int orderId, int? userId) {
    try {
      final key = 'hidden_chat_msgs_${orderId}_${userId ?? 0}';
      final list = box.get(key);
      if (list is List) {
        return list.map((e) => e.toString()).toList();
      }
    } catch (_) {}
    return [];
  }

  /// Persists keys/timestamps of messages deleted on this user's side only.
  static Future<void> addDeletedMessageKeys(
      int orderId, int? userId, List<String> newKeys) async {
    try {
      final key = 'hidden_chat_msgs_${orderId}_${userId ?? 0}';
      final existing = getDeletedMessageKeys(orderId, userId).toSet();
      existing.addAll(newKeys.where((k) => k.isNotEmpty));
      await box.put(key, existing.toList());
    } catch (_) {}
  }

  /// Retrieves favorite talent snapshots saved for the given user.
  static List<Map<String, dynamic>> getFavoriteTalents(int? userId) {
    try {
      final key = 'favorite_talents_${userId ?? 0}';
      final raw = box.get(key);
      if (raw is List) {
        return raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return <Map<String, dynamic>>[];
  }

  /// Persists favorite talent snapshots for the given user.
  static Future<void> saveFavoriteTalents(
    int? userId,
    List<Map<String, dynamic>> talents,
  ) async {
    try {
      final key = 'favorite_talents_${userId ?? 0}';
      await box.put(key, talents);
    } catch (_) {}
  }

  static Future<void> saveUsername(String username) async {
    await box.put('username', username);
  }

  static String? getUsername() {
    return box.get('username');
  }

  // static Future<void> saveDomainName(String domainName) async {
  //   await box.put('domain_name', domainName);
  // }

  // static String? getDomainName() {
  //   return box.get('domain_name');
  // }

  static Future<void> saveLoginId(String loginId) async {
    await box.put('login_id', loginId);
  }

  static String? getLoginId() {
    return box.get('login_id');
  }

  // static Future<void> saveOutletId(String outletId) async {
  //   await box.put('outlet_id', outletId);
  // }

  // static String? getOutletId() {
  //   return box.get('outlet_id');
  // }

  static Future<void> saveCustomerType(String customerType) async {
    await box.put('customer_type', customerType);
  }

  static String? getCustomerType() {
    return box.get('customer_type');
  }

  static Future<void> savePhoneNumber(String phoneNumber) async {
    await box.put('phone_number', phoneNumber);
  }

  static String? getPhoneNumber() {
    return box.get('phone_number');
  }

  static Future<void> saveEmail(String email) async {
    await box.put('email', email);
  }

  static String? getEmail() {
    return box.get('email');
  }

  static Future<void> saveName(String name) async {
    await box.put('name', name);
  }

  static String? getName() {
    return box.get('name');
  }

  static Future<void> saveStatus(String? status) async {
    if (status != null) {
      await box.put('status', status.toLowerCase());
    }
  }

  static String? getStatus() {
    final stored = box.get('status');
    if (stored is String) {
      return stored.toLowerCase();
    }
    return null;
  }

  static Future<void> saveProfileImage(String? profileImage) async {
    if (profileImage != null && profileImage.isNotEmpty) {
      await box.put('profile_image', profileImage);
    }
  }

  static String? getProfileImage() {
    return box.get('profile_image');
  }

  static Future<void> saveAlias(String? alias) async {
    if (alias != null && alias.isNotEmpty) {
      await box.put('alias', alias);
    }
  }

  static String? getAlias() {
    return box.get('alias');
  }

  static Future<void> saveAboutMe(String? aboutMe) async {
    if (aboutMe != null && aboutMe.isNotEmpty) {
      await box.put('about_me', aboutMe);
    }
  }

  static String? getAboutMe() {
    return box.get('about_me');
  }

  static Future<void> saveHasSubscription(bool hasSubscription) async {
    await box.put('has_subscription', hasSubscription);
  }

  static bool getHasSubscription() {
    return box.get('has_subscription', defaultValue: false);
  }

  // Onboarding flag
  static Future<void> setHasSeenOnboarding(bool value) async {
    await box.put('has_seen_onboarding', value);
  }

  static bool getHasSeenOnboarding() {
    return box.get('has_seen_onboarding', defaultValue: false);
  }

  /// Save complete user data from login response
  static Future<void> saveUserData(Map<String, dynamic> userData) async {
    final rawProductId = userData['product_id'];
    final parsedProductId = rawProductId is int
        ? rawProductId
        : int.tryParse(rawProductId?.toString() ?? '');

    HttpLogger.logEvent(
      'HiveStorageService.saveUserData',
      'Saving complete user data to Hive',
      {
        'user_id': userData['id'],
        'login_id': userData['login_id'],
        'customer_type': userData['customer_type'],
        'business_type': userData['business_type'],
        'raw_product_id': rawProductId,
        'parsed_product_id': parsedProductId,
        'publicrelation_id': userData['publicrelation_id'],
        'status': userData['status'],
      },
    );

    // Required
    await saveUserId(userData['id'] ?? 0);
    await saveBusinessType(userData['business_type'] ?? 'customer');
    await saveLoginId(userData['login_id'] ?? '');

    await saveName(userData['name'] ?? '');
    await saveEmail(userData['email'] ?? '');
    await savePhoneNumber(userData['phone_number'] ?? '');
    await saveCustomerType(userData['customer_type'] ?? '');

    // Optional numeric fields
    await saveProductId(parsedProductId);

    final prId = userData['publicrelation_id'];
    await savePRId(prId is int ? prId : int.tryParse(prId?.toString() ?? ''));

    // Optional fields
    if (userData['status'] != null) {
      await saveStatus(userData['status']);
    }

    if (userData['profile_image'] != null) {
      await saveProfileImage(userData['profile_image']);
    }

    if (userData['alias'] != null) {
      await saveAlias(userData['alias']);
    }

    if (userData['about_me'] != null) {
      await saveAboutMe(userData['about_me']);
    }

    if (userData['access_token'] != null &&
        userData['access_token'].toString().isNotEmpty) {
      await saveAccessToken(userData['access_token'].toString());
    }

    if (userData['refresh_token'] != null &&
        userData['refresh_token'].toString().isNotEmpty) {
      await saveRefreshToken(userData['refresh_token'].toString());
    }
  }

  // Access Token Storage Methods
  static Future<void> saveAccessToken(String token) async {
    await box.put('access_token', token);
  }

  static String? getAccessToken() {
    final token = box.get('access_token');
    if (token is String && token.isNotEmpty) {
      return token;
    }
    return null;
  }

  static Future<void> saveRefreshToken(String token) async {
    await box.put('refresh_token', token);
  }

  static String? getRefreshToken() {
    final token = box.get('refresh_token');
    if (token is String && token.isNotEmpty) {
      return token;
    }
    return null;
  }

  /// Check if user is logged in
  static bool isLoggedIn() {
    final phone = getPhoneNumber();
    final loginId = getLoginId();
    return phone != null &&
        phone.isNotEmpty &&
        loginId != null &&
        loginId.isNotEmpty;
  }

  /// Clear all user data (logout)
  static Future<void> clearUserData() async {
    // Save onboarding flag before clearing
    if (kIsWeb) {
      final bool hasSeenOnboarding =
          _webStore['has_seen_onboarding'] as bool? ?? false;
      _webStore.clear();
      _webStore['has_seen_onboarding'] = hasSeenOnboarding;
      // Explicitly reset subscription flag on logout for web
      _webStore['has_subscription'] = false;
      return;
    }

    final bool hasSeenOnboarding =
        box.get('has_seen_onboarding', defaultValue: false);
    await box.clear();
    await box.put('has_seen_onboarding', hasSeenOnboarding);
    // Explicitly reset subscription flag on logout for mobile/desktop
    await box.put('has_subscription', false);
  }

  /// Get all user data as a map
  static Map<String, dynamic> getUserData() {
    return {
      'id': getUserId(),
      'business_type': getBusinessType(),
      'product_id': getProductId(),
      'username': getUsername(),
      // 'domain_name': getDomainName(),
      'login_id': getLoginId(),
      //'outlet_id': getOutletId(),
      'customer_type': getCustomerType(),
      'phone_number': getPhoneNumber(),
      'email': getEmail(),
      'name': getName(),
    };
  }
}

class _WebBoxWrapper {
  final Map<dynamic, dynamic> _store;

  _WebBoxWrapper(this._store);

  dynamic get(key, {defaultValue}) {
    return _store.containsKey(key) ? _store[key] : defaultValue;
  }

  Future<void> put(key, value) async {
    _store[key] = value;
  }

  Future<void> delete(key) async {
    _store.remove(key);
  }

  Future<int> clear() async {
    final count = _store.length;
    _store.clear();
    return count;
  }

  bool containsKey(key) => _store.containsKey(key);

  Iterable<dynamic> get keys => _store.keys;

  Iterable<dynamic> get values => _store.values;

  Future<void> deleteFromDisk() async {
    _store.clear();
  }

  Stream<BoxEvent> watch({key}) {
    return const Stream.empty();
  }

  bool get isOpen => true;

  Future<void> putAll(Map<dynamic, dynamic> entries) async {
    entries.forEach((key, value) {
      _store[key] = value;
    });
  }

  Future<void> compact() async {}

  Future<void> close() async {}

  String get name => 'web_box';

  bool get lazy => false;

  int get length => _store.length;

  Iterable<dynamic> get lazyKeys => _store.keys;

  Future<void> flush() async {}

  String toString() => '_WebBoxWrapper($_store)';
}

final profileImageProvider =
    StateNotifierProvider<ProfileImageNotifier, String?>(
  (ref) => ProfileImageNotifier(),
);

class ProfileImageNotifier extends StateNotifier<String?> {
  ProfileImageNotifier() : super(null);

  void setImage(String? imageUrl) {
    state = imageUrl;
  }

  void clear() {
    state = null;
  }
}
