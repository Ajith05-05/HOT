import 'dart:convert';
import 'package:flutter/foundation.dart';

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/models/talent_mini_model.dart';
import 'package:http/http.dart' as http;

import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/http_logger.dart';

class EventServices {
  ///
  /// Function to filter and return the talent available
  /// for the given parameters for the event
  ///
  /// [eventID] - integer that has the event id of the event being selected
  /// [eventName] - String that has the name of the event
  /// [forms] - a map of strings and booleans, the strings being the additional features of an event, boolean being true if event needs it
  /// [minimumPrice] - an integer that contains the minimum price range of the event
  /// [maximumPrice] - an integer that contains the maximum range of the price of the event
  ///
  static Future<http.Response> filterTalentsForEvent(
      int eventID,
      String eventName,
      Map<String, dynamic>? forms,
      int? minimumPrice,
      int? maximumPrice,
      {String? eventType}) async {
    // Forming the request payload to be sent
    Map filterData = {
      "event_id": eventID,
      "event_name": eventName.toLowerCase(),
    };

    // Include event_type when provided
    if (eventType != null && eventType.trim().isNotEmpty) {
      filterData.addAll({"event_type": eventType.toLowerCase()});
    }

    // Additional parameters
    // If the forms had been
    if (forms != null) {
      filterData.addAll({'forms': forms});
      if (minimumPrice != null && maximumPrice != null) {
        filterData.addAll({
          'price_range_start': minimumPrice,
          'price_range_end': maximumPrice
        });
      }
    }

    // Http request being made
    return http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.filterTalentsForEvent}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {"find": filterData}
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  ///
  /// Simplified function to filter talents for event based only on price range and category
  ///
  /// [priceRangeFrom] - minimum price
  /// [priceRangeTo] - maximum price
  /// [categories] - list of talent category names

  static Future<http.Response> filterTalentsSimplified(
    int priceRangeFrom,
    int priceRangeTo,
    List<String> categories, {
    bool initialLoad = false,
    bool includePriceRange = false,
  }) async {
    final findPayload = <String, dynamic>{};
    if (!initialLoad) {
      if (includePriceRange) {
        findPayload["price_range_from"] = priceRangeFrom;
        findPayload["price_range_to"] = priceRangeTo;
      }
      if (categories.isNotEmpty) {
        findPayload["category"] = categories;
      }
    }
    return http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.filterTalentsForEvent}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": findPayload,
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  ///
  /// Function to get all the categories of events available
  ///
  static Future<http.Response> getEventCategories() async {
    return http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.getEventCategories}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {"find": {}}
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  ///
  /// Function to get event statuses for an event payload
  ///
  static Future<http.Response> getOrderStatusFlow() async {
    return http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.orderStatusFlow}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {"find": {}}
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  ///
  /// Function to get all customer orders/events
  ///
  static Future<http.Response> getAllCustomerOrders(int? customerId) async {
    final uri = Uri.parse(
        "${PrimaryConfigData.domainName}:${ApiEndPoints.getAllCustomerEvents}");
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final body = jsonEncode(<String, dynamic>{
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"customer_id": customerId}
      }
    });

    debugPrint('═══════════════════════════════════════════════════════════════');
    debugPrint('🚀 [CUSTOMER MY EVENTS] API REQUEST');
    debugPrint('📍 ENDPOINT: $uri');
    debugPrint('📦 PAYLOAD: $body');
    debugPrint('═══════════════════════════════════════════════════════════════');

    final response = await HttpLogger.logRequest(
      tag: 'EventServices.getAllCustomerOrders',
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
      send: () => http.post(uri, body: body, headers: headers),
    );

    debugPrint('═══════════════════════════════════════════════════════════════');
    debugPrint('📥 [CUSTOMER MY EVENTS] API RESPONSE (${response.statusCode})');
    debugPrint('📍 ENDPOINT: $uri');
    debugPrint('📦 PAYLOAD: $body');
    debugPrint('📄 RESPONSE: ${response.body}');
    debugPrint('═══════════════════════════════════════════════════════════════');

    return response;
  }

  static Future<http.Response> getCustomerOrder(
      int? customerId, int? eventId) async {
    final uri = Uri.parse(
        "${PrimaryConfigData.domainName}:${ApiEndPoints.getAllCustomerEvents}");
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final body = jsonEncode(<String, dynamic>{
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"customer_id": customerId, "event_id": eventId}
      }
    });

    debugPrint('═══════════════════════════════════════════════════════════════');
    debugPrint('🚀 [CUSTOMER EVENT CARD / DETAIL] API REQUEST');
    debugPrint('📍 ENDPOINT: $uri');
    debugPrint('📦 PAYLOAD: $body');
    debugPrint('═══════════════════════════════════════════════════════════════');

    final response = await HttpLogger.logRequest(
      tag: 'EventServices.getCustomerOrder',
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
      send: () => http.post(uri, body: body, headers: headers),
    );

    debugPrint('═══════════════════════════════════════════════════════════════');
    debugPrint('📥 [CUSTOMER EVENT CARD / DETAIL] API RESPONSE (${response.statusCode})');
    debugPrint('📍 ENDPOINT: $uri');
    debugPrint('📦 PAYLOAD: $body');
    debugPrint('📄 RESPONSE: ${response.body}');
    debugPrint('═══════════════════════════════════════════════════════════════');

    return response;
  }

  ///
  /// Function to submit an event, and create an order
  ///
  static Future<http.Response> submitEvent(
      String usersEventName,
      String eventCategoryName,
      int eventCategoryID,
      String eventDate,
      Map<String, dynamic> forms,
      dynamic celebrities,
      List<dynamic> statuses,
      int customerID,
      String customerName,
      String customerNumber,
      int inviteCount,
      int availableCount,
      String subscriptionPlan) async {
    List<Map<String, dynamic>> jsonListForTalents = [];
    final Set<int> seenTalentIds = <int>{};

    // Handle both List<MiniTalent> and List<dynamic> (raw talent data)
    if (celebrities is List) {
      for (var element in celebrities) {
        if (element is MiniTalent) {
          if (seenTalentIds.add(element.talentID)) {
            jsonListForTalents.add(element.toJSON());
          }
        } else if (element is Map<String, dynamic>) {
          final dynamic rawId = element['id'] ?? element['product_id'];
          final int? talentId =
              rawId is int ? rawId : int.tryParse(rawId?.toString().trim() ?? '');
          if (talentId != null && !seenTalentIds.add(talentId)) {
            continue;
          }

          // Convert raw talent data to the format expected by API
          final talentMap = {
            "id": talentId ?? element['id'],
            "name": element['name'],
            "email": element['email'] ?? '',
            "phone_number": element['phone_number'] ?? '',
          };

          // Add profile_image if available
          if (element['profile_image'] != null &&
              element['profile_image'] != '') {
            talentMap['profile_image'] = element['profile_image'];
          }

          // Add price if available
          if (element['price'] != null) {
            talentMap['price'] = element['price'];
          }

          jsonListForTalents.add(talentMap);
        }
      }
    }

    Map dataToSend = {
      "user_event_name": usersEventName,
      "event_categories_name": eventCategoryName,
      "event_categories_id": eventCategoryID,
      "event_location": forms['event_location'] ?? {},
      "event_date": eventDate,
      "forms": [forms],
      "talents": jsonListForTalents,
      "customer_id": customerID,
      "customer_name": customerName,
      "customer_number": customerNumber,
      "statuses": statuses,
      "status": "Requested",
      "system_label": "Requested",
      "notes": '',
      "status_id": 1,
      "invite_count": inviteCount,
      "available_count": availableCount,
      "subscription_plan": subscriptionPlan
    };
    final uri =
        Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.submitEvent}");
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final body = jsonEncode(<String, dynamic>{
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": {
        "event_creation": dataToSend,
        "new_value": {"status": "Requested", "system_label": "Requested"},
        "old_value": {"status": "", "system_label": ""},
      },
      "extras": {
        "find": {"id": ""}
      }
    });

    return HttpLogger.logRequest(
      tag: 'EventServices.submitEvent',
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
      send: () => http.post(uri, body: body, headers: headers),
    );
  }

  Future<void> eventGetById({required int eventId, required int customerId}) {
    return http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.getAllCustomerEvents}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"id": eventId, "customer_id": customerId}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  Future<void> eventEdit({required int eventId}) {
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.editEvent}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "payload": {
          "event_creation": '',
        },
        "extras": {
          "find": {"id": eventId}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  /// Appends and invites new talents to an existing event
  static Future<http.Response> inviteTalentsToExistingEvent({
    required int eventId,
    required List<Map<String, dynamic>> updatedTalentsList,
  }) async {
    final endpoint = ApiEndPoints.editEvent.startsWith(':')
        ? ApiEndPoints.editEvent.substring(1)
        : ApiEndPoints.editEvent;
    final uri = Uri.parse("${PrimaryConfigData.domainName}:$endpoint");

    final body = jsonEncode(<String, dynamic>{
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": {
        "event_creation": {
          "talents": updatedTalentsList,
          "invite_count": updatedTalentsList.length,
        },
      },
      "extras": {
        "find": {"id": eventId}
      }
    });

    final headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    };

    return HttpLogger.logRequest(
      tag: 'EventServices.inviteTalentsToExistingEvent',
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
      send: () => http.post(uri, headers: headers, body: body),
    );
  }
}
