import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/providers/selected_subscription_plan_provider.dart';
import 'package:house_of_talent/providers/pre_selected_talent_provider.dart';
import 'package:house_of_talent/screens/events/event_request_success_screen.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/event_services.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/services/user_services.dart';

class FilterTalentsResult {
  final bool success;
  final String? message;
  final List<Map<String, dynamic>> talents;
  final Map<String, dynamic> eventDetails;
  final String eventDate;
  final String eventName;
  final int eventCategoryId;
  final String eventCategoryName;

  const FilterTalentsResult({
    required this.success,
    this.message,
    this.talents = const [],
    this.eventDetails = const {},
    this.eventDate = '',
    this.eventName = '',
    this.eventCategoryId = -1,
    this.eventCategoryName = '',
  });
}

class EventFlowHelpers {
  static String formatEventDate(DateTime date) {
    return "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
  }

  static Future<FilterTalentsResult> filterTalents({
    required WidgetRef ref,
    required String eventName,
    required int eventCategoryId,
    required String eventCategoryName,
    required DateTime eventDate,
    required String eventTime,
    required String address,
    required String city,
    required String state,
    required String zip,
    double? latitude,
    double? longitude,
    required String aboutEvent,
    required List<String> selectedCategories,
    required int maximumPrice,
    List<String>? filterCategories,
    bool includePriceFilter = false,
    String? lockedBookNowCategory,
  }) async {
    final userEventDate = formatEventDate(eventDate);
    final preSelectedTalentId = ref.read(preSelectedTalentIdProvider);
    final bool fromBookNow = preSelectedTalentId != null;
    final additionalCategories = fromBookNow && lockedBookNowCategory != null
        ? selectedCategories
            .where((c) => c != lockedBookNowCategory)
            .toList(growable: false)
        : selectedCategories;

    final eventDetails = {
      'event_time': eventTime,
      'event_location': {
        'address': address,
        'city': city,
        'state': state,
        'zip': zip,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      },
      'talent_category': selectedCategories,
      'about_event': aboutEvent,
      'from_book_now': fromBookNow,
      'maximum_price': maximumPrice,
    };

    if (fromBookNow && additionalCategories.isEmpty) {
      final talentResponse =
          await TalentService.getTalentById(preSelectedTalentId);
      final talentParsed = jsonDecode(talentResponse.body);
      final data = talentParsed['result']?['data'];
      final selectedTalent = (data is List && data.isNotEmpty)
          ? Map<String, dynamic>.from(data.first as Map)
          : null;

      if (selectedTalent == null) {
        return FilterTalentsResult(
          success: false,
          message: 'Unable to load selected talent',
        );
      }

      return FilterTalentsResult(
        success: true,
        talents: [selectedTalent],
        eventDetails: eventDetails,
        eventDate: userEventDate,
        eventName: eventName,
        eventCategoryId: eventCategoryId,
        eventCategoryName: eventCategoryName,
      );
    }

    final initialLoad = filterCategories != null && filterCategories.isEmpty;
    final response = initialLoad
        ? await FilterService.getFilterProducts(isEvent: true)
        : await FilterService.getFilterProductsWithParams({
            'categories': filterCategories ?? selectedCategories,
          });
    final parsed = jsonDecode(response.body);

    if (parsed['success'] != 1 || parsed['status_code'] != 200) {
      return const FilterTalentsResult(
        success: false,
        message: 'Failed to filter talents',
      );
    }

    final List<Map<String, dynamic>> talents =
        (parsed['result']['data'] as List)
            .whereType<Map<String, dynamic>>()
            .map((talent) => Map<String, dynamic>.from(talent))
            .toList();

    if (fromBookNow) {
      final bool alreadyInList =
          talents.any((t) => t['id'] == preSelectedTalentId);
      if (!alreadyInList) {
        final talentResponse =
            await TalentService.getTalentById(preSelectedTalentId);
        final talentParsed = jsonDecode(talentResponse.body);
        final data = talentParsed['result']?['data'];
        if (data is List && data.isNotEmpty) {
          talents.insert(0, Map<String, dynamic>.from(data.first as Map));
        }
      }
    }

    return FilterTalentsResult(
      success: true,
      talents: talents,
      eventDetails: eventDetails,
      eventDate: userEventDate,
      eventName: eventName,
      eventCategoryId: eventCategoryId,
      eventCategoryName: eventCategoryName,
    );
  }

  static bool _isSubmittingEventRequest = false;

  static Future<bool> submitEventRequest({
    required BuildContext context,
    required WidgetRef ref,
    required String eventName,
    required int eventCategoryId,
    required String eventCategoryName,
    required String eventDate,
    required Map<String, dynamic> eventDetails,
    required List<Map<String, dynamic>> selectedTalents,
  }) async {
    if (_isSubmittingEventRequest) return false;
    _isSubmittingEventRequest = true;
    try {
      final seenIds = <int>{};
      final uniqueSelectedTalents = <Map<String, dynamic>>[];
      for (final talent in selectedTalents) {
        final tid = _extractInt(talent['id'] ?? talent['product_id']);
        if (tid != null && !seenIds.add(tid)) continue;
        uniqueSelectedTalents.add(talent);
      }

      final userId = HiveStorageService.getUserId();
      final userName = HiveStorageService.getName();
      final phoneNumber = HiveStorageService.getPhoneNumber();

      if (userId == null || userName == null || phoneNumber == null) {
        throw Exception('User details not found. Please login again.');
      }

      final statusFlowResponse = await EventServices.getOrderStatusFlow();
      final parsedStatusFlowData = jsonDecode(statusFlowResponse.body);

      if (parsedStatusFlowData['success'] != 1 ||
          parsedStatusFlowData['result']['data'][0]['statuses'] == null) {
        throw Exception('Failed to get order status flow');
      }

      final statuses = parsedStatusFlowData['result']['data'][0]['statuses'];
      final bool alongMultipleCelebrity = uniqueSelectedTalents.length > 1;
      final eventLocation = eventDetails['event_location'] ?? {};
      final String fullAddress = [
        eventLocation['address'] ?? '',
        eventLocation['city'] ?? '',
        eventLocation['state'] ?? '',
        eventLocation['zip'] ?? '',
      ].where((s) => s.isNotEmpty).join(', ');

      final Map<String, dynamic> formsData = {
        'talent_category': eventDetails['talent_category'] ?? '',
        'along_multiple_celebrity': alongMultipleCelebrity,
        'event_time': eventDetails['event_time'] ?? '',
        'address': fullAddress,
        'event_location': eventLocation,
        'about_event': eventDetails['about_event'] ?? '',
        'selected_talent_prices': _buildSelectedTalentPrices(
          uniqueSelectedTalents,
          eventCategoryId,
          eventCategoryName,
        ),
      };

      final selectedPlan = ref.read(selectedSubscriptionPlanProvider);
      final String subscriptionPlanString = selectedPlan?.id.toString() ?? '';

      HttpLogger.logEvent('EventFlowHelpers.submitEventRequest', 'Submitting event request', {
        'domain_name': PrimaryConfigData.domainName,
        'user_id': userId,
        'user_name': userName,
        'phone_number': phoneNumber,
        'event_name': eventName,
        'event_category_name': eventCategoryName,
        'event_category_id': eventCategoryId,
        'event_date': eventDate,
        'selected_talents_count': uniqueSelectedTalents.length,
        'subscription_plan': subscriptionPlanString,
        'forms_data': formsData,
      });

      final createEventResponse = await EventServices.submitEvent(
        eventName,
        eventCategoryName,
        eventCategoryId,
        eventDate,
        formsData,
        uniqueSelectedTalents,
        statuses,
        userId,
        userName,
        phoneNumber,
        0,
        0,
        subscriptionPlanString,
      );

      final parseCreateEventResponse = jsonDecode(createEventResponse.body);
      HttpLogger.logEvent('EventFlowHelpers.submitEventRequest', 'Event create response parsed', {
        'domain_name': PrimaryConfigData.domainName,
        'status_code': createEventResponse.statusCode,
        'response': parseCreateEventResponse,
      });

      if (parseCreateEventResponse['success'] != 1) {
        HttpLogger.logEvent('EventFlowHelpers.submitEventRequest', 'Event creation unsuccessful', {
          'domain_name': PrimaryConfigData.domainName,
          'response': parseCreateEventResponse,
        });
        return false;
      }

      HttpLogger.logEvent('EventFlowHelpers.submitEventRequest', 'Event request created successfully', {
        'domain_name': PrimaryConfigData.domainName,
        'result': parseCreateEventResponse['result'],
      });

      final int? createdEventId =
          _extractCreatedEventId(parseCreateEventResponse);
      if (createdEventId != null) {
        await _sendEventCreatedNotifications(
          createdEventId: createdEventId,
          eventName: eventName,
          selectedTalents: uniqueSelectedTalents,
        );
      }

      if (!context.mounted) return true;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const EventRequestSuccessScreen(),
        ),
      );
      return true;
    } finally {
      _isSubmittingEventRequest = false;
    }
  }

  static List<Map<String, dynamic>> _buildSelectedTalentPrices(
    List<Map<String, dynamic>> selectedTalents,
    int eventCategoryId,
    String eventCategoryName,
  ) {
    final List<Map<String, dynamic>> prices = [];
    for (final talent in selectedTalents) {
      final t = Map<String, dynamic>.from(talent);
      final int? talentId = _extractInt(t['id']);
      if (talentId == null) continue;

      final int? chosenPrice = _extractChosenPriceForTalent(
        t,
        eventCategoryId,
        eventCategoryName,
      );
      if (chosenPrice == null || chosenPrice <= 0) continue;

      prices.add({
        'talent_id': talentId,
        'price': chosenPrice,
        'talent_image': _extractTalentImage(t),
      });
    }
    return prices;
  }

  static int? _extractChosenPriceForTalent(
    Map<String, dynamic> talent,
    int eventCategoryId,
    String eventCategoryName,
  ) {
    final available = talent['available_events'];
    if (available is! List) return null;
    final targetEventName = eventCategoryName.trim().toLowerCase();

    int? fallback;
    for (final item in available) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final int? eventId =
          _extractInt(map['id']) ?? _extractInt(map['event_id']);
      final String eventName =
          (map['name'] ?? '').toString().trim().toLowerCase();
      final details = map['details'];
      final int? price =
          _extractInt((details is Map) ? details['price'] : map['price']);
      fallback ??= price;
      if (price == null) continue;

      if ((eventId != null && eventId == eventCategoryId) ||
          (eventName.isNotEmpty && eventName == targetEventName)) {
        return price;
      }
    }
    return fallback;
  }

  static int? _extractInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) {
      final cleaned = value.replaceAll(',', '').replaceAll('₹', '').trim();
      if (cleaned.isEmpty) return null;
      final asInt = int.tryParse(cleaned);
      if (asInt != null) return asInt;
      final asDouble = double.tryParse(cleaned);
      if (asDouble != null) return asDouble.toInt();
    }
    return null;
  }

  static String _extractTalentImage(Map<String, dynamic> talent) {
    final direct = (talent['profile_image'] ?? '').toString().trim();
    if (direct.isNotEmpty) return direct;

    final assets = talent['assets'];
    if (assets is List && assets.isNotEmpty && assets.first is Map) {
      final first = Map<String, dynamic>.from(assets.first as Map);
      final fromAsset = (first['image_source'] ?? '').toString().trim();
      if (fromAsset.isNotEmpty) return fromAsset;
    }
    return '';
  }

  static int? _extractCreatedEventId(Map<String, dynamic> response) {
    final result = response['result'];
    dynamic data;
    if (result is Map<String, dynamic>) {
      data = result['data'];
    }

    int? parseDynamicId(dynamic value) {
      if (value is int) return value;
      if (value is String) return int.tryParse(value);
      return null;
    }

    if (data is Map<String, dynamic>) {
      return parseDynamicId(data['id'] ?? data['event_id'] ?? data['order_id']);
    }

    if (data is List && data.isNotEmpty && data.first is Map<String, dynamic>) {
      final first = data.first as Map<String, dynamic>;
      return parseDynamicId(
          first['id'] ?? first['event_id'] ?? first['order_id']);
    }

    return parseDynamicId(response['event_id'] ?? response['order_id']);
  }

  static int? _extractTalentId(dynamic talent) {
    if (talent is! Map) return null;
    final dynamic rawId = talent['id'] ?? talent['product_id'];
    if (rawId is int) return rawId;
    if (rawId is String) return int.tryParse(rawId);
    return null;
  }

  static Future<void> _sendEventCreatedNotifications({
    required int createdEventId,
    required String eventName,
    required List<Map<String, dynamic>> selectedTalents,
  }) async {
    final talentIds = <int>{};
    for (final talent in selectedTalents) {
      final talentId = _extractTalentId(talent);
      if (talentId != null && talentId > 0) {
        talentIds.add(talentId);
      }
    }

    for (final talentId in talentIds) {
      await EventNotificationService.sendEventCreatedNotificationToTalent(
        talentId: talentId,
        eventId: createdEventId,
        eventName: eventName,
        title: 'New Event Request',
        body: 'You have received a new event request for $eventName',
      );
    }

    final isPrUser =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim() ==
            'pr';
    final currentPrId = isPrUser
        ? (HiveStorageService.getPRId() ?? HiveStorageService.getUserId())
        : null;
    final currentUserId = HiveStorageService.getUserId();

    final prTalentPairs =
        await _resolvePrTalentPairsForEventNotifications(talentIds);
    for (final pair in prTalentPairs) {
      final bool isSamePr = isPrUser &&
          ((currentPrId != null && pair.prId == currentPrId) ||
              (currentUserId != null && pair.prId == currentUserId));
      if (isSamePr) {
        HttpLogger.logEvent(
          'EventFlowHelpers._sendEventCreatedNotifications',
          'Skipping PR notification: event creator PR ($currentPrId) is the same as talent PR (${pair.prId})',
        );
        continue;
      }

      await EventNotificationService.sendEventCreatedNotificationToPR(
        prId: pair.prId,
        talentProductId: pair.talentProductId,
        eventId: createdEventId,
        eventName: eventName,
        title: 'New Event Request',
        body: 'New event request received for $eventName',
      );
    }
  }

  static Future<List<({int prId, int talentProductId})>>
      _resolvePrTalentPairsForEventNotifications(
          Set<int> selectedTalentIds) async {
    final pairs = <({int prId, int talentProductId})>[];
    if (selectedTalentIds.isEmpty) return pairs;

    try {
      final response = await UserServices.getAllPrUsers();
      final decoded = jsonDecode(response.body);
      final rawList = decoded['result']?['data'];
      if (rawList is! List) return pairs;

      for (final item in rawList) {
        if (item is! Map) continue;
        final pr = Map<String, dynamic>.from(item);
        final prId =
            _extractInt(pr['id']) ?? _extractInt(pr['publicrelation_id']);
        if (prId == null || prId <= 0) continue;

        final myTalents = pr['my_talents'];
        if (myTalents is! List) continue;

        for (final talentProductId in selectedTalentIds) {
          final prHasTalent = myTalents.any((entry) {
            if (entry is Map) {
              final map = Map<String, dynamic>.from(entry);
              final tid = _extractInt(
                map['talent_id'] ?? map['product_id'] ?? map['id'],
              );
              return tid != null && tid == talentProductId;
            }
            if (entry is int) return entry == talentProductId;
            if (entry is String) {
              final parsed = int.tryParse(entry);
              return parsed != null && parsed == talentProductId;
            }
            return false;
          });

          if (prHasTalent) {
            pairs.add((prId: prId, talentProductId: talentProductId));
          }
        }
      }
    } catch (e) {
      print('Error resolving PR–talent pairs for event notifications: $e');
    }

    return pairs;
  }

  static String formatDisplayDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      const months = [
        'January',
        'February',
        'March',
        'April',
        'May',
        'June',
        'July',
        'August',
        'September',
        'October',
        'November',
        'December',
      ];
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (_) {
      return dateStr;
    }
  }

  static String formatLocation(Map<String, dynamic> eventDetails) {
    final eventLocation = eventDetails['event_location'] ?? {};
    final address = eventLocation['address'] ?? '';
    final city = eventLocation['city'] ?? '';
    final state = eventLocation['state'] ?? '';
    final parts =
        [address, city, state].where((s) => s.toString().isNotEmpty).join(', ');
    return parts.isEmpty ? 'Location not specified' : parts;
  }
}
