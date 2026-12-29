import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/utils/pr_notification_utils.dart';

class TalentChatNotificationService {
  static Future<void> sendNotificationToPR({
    required int prId,
    required String message,
    required String timestamp,
    required int orderId,
    required String eventName,
    required String senderName,
    required String senderImage,
  }) async {
    final notificationPayload = {
      "title": senderName.isNotEmpty ? senderName : 'House of Talent',
      "body": message,
      "type": "pr",
      "message": message,
      "timestamp": timestamp,
      "order_id": orderId.toString(),
      "order_number": eventName,
      "chat_type": "talent_pr", // Private Talent<->PR chat
      "user_event_name": eventName,
      "notification_type": "chat",
      "sender_name": senderName,
      "sender_image": senderImage,
    };

    Future<http.Response> postWithFind(Map<String, dynamic> find) {
      final body = {
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": find,
          "payload": notificationPayload,
        },
      };
      print(body);
      return http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(body),
      );
    }

    try {
      var response = await postWithFind({"publicrelation_id": prId});
      bool delivered =
          response.statusCode == 200 || response.statusCode == 201;
      if (delivered) {
        try {
          final parsed = jsonDecode(response.body);
          if (parsed is Map && parsed['success'] != 1) {
            delivered = false;
          }
        } catch (_) {}
      }

      // Fallback when pr_details.id holds the PR's customer id instead of publicrelation_id
      if (!delivered) {
        response = await postWithFind({"id": prId, "business_type": "pr"});
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Talent notification sent to PR ID: $prId");
      } else {
        print("❌ Failed to send talent notification to PR: ${response.body}");
      }
    } catch (e) {
      print("🚨 Talent notification error: $e");
    }
  }

  static Future<void> sendGroupNotificationToPR({
    required int prId,
    required int customerId,
    required String message,
    required String timestamp,
    required int orderId,
    required String eventName,
    required String senderName,
    required String senderImage,
  }) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {},
        "payload": {
          "title": senderName.isNotEmpty ? senderName : 'House of Talent',
          "body": message,
          "publicrelation_id": prId,
          "id": customerId,
          "type": {"receiver1": "pr", "receiver2": "customer"},
          "message": message,
          "timestamp": timestamp,
          "order_id": orderId.toString(),
          "order_number": eventName,
          "chat_type": "group",
          "user_event_name": eventName,
          "notification_type": "chat",
          "sender_name": senderName,
          "sender_image": senderImage,
        }
      },
    };
    print(payload);
    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendGroupNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Group notification sent from talent to PR and customer.");
      } else {
        print("❌ Failed to send group notification: ${response.body}");
      }
    } catch (e) {
      print("🚨 Talent group notification error: $e");
    }
  }

  static Future<void> sendNotificationToCustomer({
    required int customerId,
    required String message,
    required String timestamp,
    required int orderId,
    required String eventName,
    required String senderName,
    required String senderImage,
  }) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"id": customerId},
        "payload": {
          "title": senderName.isNotEmpty ? senderName : 'House of Talent',
          "body": message,
          "type": "customer",
          "message": message,
          "timestamp": timestamp,
          "order_id": orderId.toString(),
          "order_number": eventName,
          "chat_type":
              "customer_talent", // Talent sending to Customer (public chat)
          "user_event_name": eventName,
          "notification_type": "chat",
          "sender_name": senderName,
          "sender_image": senderImage,
        }
      },
    };
    print(payload);
    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Individual notification sent from talent to customer.");
      } else {
        print("❌ Failed to send individual notification: ${response.body}");
      }
    } catch (e) {
      print("🚨 Talent individual to customer error: $e");
    }
  }
}

class PRNotificationService {
  static Future<void> sendNotificationToTalent({
    required int talentId,
    required String message,
    required String timestamp,
    required int orderId,
    required String eventName,
    required String senderName,
    required String senderImage,
  }) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"product_id": talentId},
        "payload": {
          "title": senderName.isNotEmpty ? senderName : 'House of Talent',
          "body": message,
          "type": "talent",
          "message": message,
          "timestamp": timestamp,
          "order_id": orderId.toString(),
          "order_number": eventName,
          "chat_type": "talent_pr", // Private PR<->Talent chat
          "user_event_name": eventName,
          "notification_type": "chat",
          "sender_name": senderName,
          "sender_image": senderImage,
        }
      },
    };
    print(payload);
    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ PR notification sent to Talent ID: $talentId");
      } else {
        print("❌ Failed to send PR-to-Talent notification: ${response.body}");
      }
    } catch (e) {
      print("🚨 PR-to-Talent notification error: $e");
    }
  }

  static Future<void> sendGroupNotificationToTalent(
      {required int talentId,
      required int customerId,
      required String message,
      required String timestamp,
      required int orderId,
      required String eventName,
      required String senderName,
      required String senderImage}) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {},
        "payload": {
          "title": senderName.isNotEmpty ? senderName : 'House of Talent',
          "body": message,
          "product_id": talentId,
          "id": customerId,
          "type": {
            "receiver1": "talent",
            "receiver2": "customer",
          },
          "message": message,
          "timestamp": timestamp,
          "order_id": orderId.toString(),
          "order_number": eventName,
          "chat_type": "group",
          "user_event_name": eventName,
          "notification_type": "chat",
          "sender_name": senderName,
          "sender_image": senderImage,
        }
      },
    };
    print(payload);
    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendGroupNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Group notification sent from PR to Talent and Customer.");
      } else {
        print("❌ Failed to send group notification from PR: ${response.body}");
      }
    } catch (e) {
      print("🚨 PR group notification error: $e");
    }
  }

  static Future<void> sendNotificationToCustomer({
    required int customerId,
    required String message,
    required String timestamp,
    required int orderId,
    required String eventName,
    required String senderName,
    required String senderImage,
  }) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"id": customerId},
        "payload": {
          "title": senderName.isNotEmpty ? senderName : 'House of Talent',
          "body": message,
          "type": "customer",
          "message": message,
          "timestamp": timestamp,
          "order_id": orderId.toString(),
          "order_number": eventName,
          "chat_type": "customer_pr", // PR sending to Customer (public chat)
          "user_event_name": eventName,
          "notification_type": "chat",
          "sender_name": senderName,
          "sender_image": senderImage,
        }
      },
    };
    print(payload);
    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Individual notification sent from PR to customer.");
      } else {
        print("❌ Failed to send individual notification: ${response.body}");
      }
    } catch (e) {
      print("🚨 PR individual to customer error: $e");
    }
  }
}

class CustomerNotificationService {
  static Future<void> sendNotificationToCustomer({
    required int talentID,
    required int prId,
    required String message,
    required String timestamp,
    required int orderId,
    required String eventName,
    required String senderName,
    required String senderImage,
  }) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {},
        "payload": {
          "title": senderName.isNotEmpty ? senderName : 'House of Talent',
          "body": message,
          "product_id": talentID,
          "publicrelation_id": prId,
          "type": {
            "receiver1": "talent",
            "receiver2": "pr",
          },
          "message": message,
          "timestamp": timestamp,
          "order_id": orderId.toString(),
          "order_number": eventName,
          "chat_type": "group",
          "user_event_name": eventName,
          "notification_type": "chat",
          "sender_name": senderName,
          "sender_image": senderImage,
        }
      },
    };
    print(payload);
    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendGroupNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Group notification sent from Customer to Talent and PR.");
      } else {
        print(
            "❌ Failed to send group notification from Customer: ${response.body}");
      }
    } catch (e) {
      print("🚨 Customer group notification error: $e");
    }
  }

  static Future<void> sendIndividualNotificationToTalent({
    required int talentID,
    required String message,
    required String timestamp,
    required int orderId,
    required String eventName,
    required String senderName,
    required String senderImage,
  }) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"product_id": talentID},
        "payload": {
          "title": senderName.isNotEmpty ? senderName : 'House of Talent',
          "body": message,
          "type": "talent",
          "message": message,
          "timestamp": timestamp,
          "order_id": orderId.toString(),
          "order_number": eventName,
          "chat_type":
              "customer_talent", // Customer sending to Talent (public chat)
          "user_event_name": eventName,
          "notification_type": "chat",
          "sender_name": senderName,
          "sender_image": senderImage,
        }
      },
    };
    print(payload);
    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Individual notification sent from Customer to Talent.");
      } else {
        print(
            "❌ Failed to send individual notification to Talent: ${response.body}");
      }
    } catch (e) {
      print("🚨 Customer individual notification error: $e");
    }
  }
}

class EventNotificationService {
  static Future<void> sendPRAssignedNotificationToCustomer({
    required int customerId,
    required int orderId,
    int? eventId,
    required String eventName,
    String? prName,
    String? prImage,
  }) async {
    final assignedPrName =
        (prName ?? '').trim().isEmpty ? 'PR' : prName!.trim();

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"id": customerId},
        "payload": {
          "type": "customer",
          "notification_type": "pr_assigned",
          "title": 'PR assigned!',
          "body": '$assignedPrName has been assigned to your event $eventName',
          "event_id": (eventId ?? orderId).toString(),
          "order_id": orderId.toString(),
          "user_event_name": eventName,
          "timestamp": DateTime.now().toIso8601String(),
          "sender_name": assignedPrName,
          "sender_image": (prImage ?? '').trim(),
        }
      },
    };

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print(
            "✅ PR-assigned notification sent to customer ID: $customerId (pr=$assignedPrName)");
      } else {
        print("❌ Failed to send PR-assigned notification: ${response.body}");
      }
    } catch (e) {
      print("🚨 PR-assigned notification error: $e");
    }
  }

  static Future<void> sendPRAssignedNotificationToPR({
    required int prId,
    required int orderId,
    int? eventId,
    required String eventName,
    int? talentProductId,
    String? senderName,
    String? senderImage,
  }) async {
    final assignedBy = (senderName ?? '').trim().isEmpty
        ? 'House Of Talent'
        : senderName!.trim();

    final notificationPayload = {
      "type": "pr",
      "notification_type": "pr_assigned",
      "title": 'New Event Assigned!',
      "body": 'You have been assigned to $eventName',
      "event_id": (eventId ?? orderId).toString(),
      "order_id": orderId.toString(),
      "user_event_name": eventName,
      if (talentProductId != null)
        "talent_product_id": talentProductId.toString(),
      "timestamp": DateTime.now().toIso8601String(),
      "sender_name": assignedBy,
      "sender_image": (senderImage ?? '').trim(),
    };

    Future<http.Response> postWithFind(Map<String, dynamic> find) {
      final body = {
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": find,
          "payload": notificationPayload,
        },
      };
      return http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(body),
      );
    }

    try {
      var response = await postWithFind({"publicrelation_id": prId});
      bool delivered =
          response.statusCode == 200 || response.statusCode == 201;
      if (delivered) {
        try {
          final parsed = jsonDecode(response.body);
          if (parsed is Map && parsed['success'] != 1) {
            delivered = false;
          }
        } catch (_) {}
      }

      if (!delivered) {
        response = await postWithFind({"id": prId, "business_type": "pr"});
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ PR-assigned notification sent to PR ID: $prId");
      } else {
        print(
            "❌ Failed to send PR-assigned notification to PR: ${response.body}");
      }
    } catch (e) {
      print("🚨 PR-assigned notification to PR error: $e");
    }
  }

  static Future<void> sendPRStatusResponseNotificationToTalent({
    required int talentId,
    required int orderId,
    int? eventId,
    required String eventName,
    required bool isAccepted,
    String? prName,
    String? senderImage,
  }) async {
    final actor =
        (prName ?? '').trim().isEmpty ? 'PR Manager' : prName!.trim();
    final title = isAccepted ? 'PR Request Accepted' : 'PR Request Declined';
    final body = isAccepted
        ? '$actor accepted your PR request for $eventName'
        : '$actor declined your PR request for $eventName';

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"product_id": talentId},
        "payload": {
          "type": "talent",
          "notification_type":
              isAccepted ? "pr_request_accepted" : "pr_request_declined",
          "title": title,
          "body": body,
          "order_id": orderId.toString(),
          if (eventId != null && eventId > 0) "event_id": eventId.toString(),
          "user_event_name": eventName,
          "timestamp": DateTime.now().toIso8601String(),
          "sender_name": actor,
          "sender_image": (senderImage ?? '').trim(),
        }
      },
    };

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print(
            "✅ PR status notification (${isAccepted ? 'accepted' : 'declined'}) sent to talent ID: $talentId");
      } else {
        print(
            "❌ Failed to send PR status notification to talent: ${response.body}");
      }
    } catch (e) {
      print("🚨 PR status notification to talent error: $e");
    }
  }

  static Future<void> sendOrderStatusNotificationToPR({
    required int prId,
    int? prCustomerId,
    int? talentProductId,
    required int orderId,
    int? eventId,
    required String eventName,
    required bool isAccepted,
    String? senderName,
    String? senderImage,
    String? eventDate,
    String? eventTime,
    String? eventCity,
    String? eventAddress,
    String? customerName,
  }) async {
    final actor =
        (senderName ?? '').trim().isEmpty ? 'Talent' : senderName!.trim();
    final title = isAccepted
        ? '$actor marked event as Interested'
        : '$actor declined the event';
    final body = buildPrOrderStatusNotificationBody(
      actor: actor,
      eventName: eventName,
      isAccepted: isAccepted,
      eventDate: eventDate,
      eventTime: eventTime,
      eventCity: eventCity,
      customerName: customerName,
    );

    final notificationPayload = {
      "type": "pr",
      "notification_type":
          isAccepted ? "order_request_accepted" : "order_request_declined",
      "title": title,
      "body": body,
      "order_id": orderId.toString(),
      if (eventId != null && eventId > 0) "event_id": eventId.toString(),
      if (talentProductId != null && talentProductId > 0)
        "talent_product_id": talentProductId.toString(),
      if ((eventDate ?? '').trim().isNotEmpty) "event_date": eventDate!.trim(),
      if ((eventTime ?? '').trim().isNotEmpty) "event_time": eventTime!.trim(),
      if ((eventCity ?? '').trim().isNotEmpty) "event_city": eventCity!.trim(),
      if ((eventAddress ?? '').trim().isNotEmpty)
        "event_address": eventAddress!.trim(),
      if ((customerName ?? '').trim().isNotEmpty)
        "customer_name": customerName!.trim(),
      "user_event_name": eventName,
      "timestamp": DateTime.now().toIso8601String(),
      "sender_name": actor,
      "sender_image": (senderImage ?? '').trim(),
    };

    Future<http.Response> postWithFind(Map<String, dynamic> find) {
      return http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          "domain_name": PrimaryConfigData.domainName,
          "user_id": PrimaryConfigData.userId,
          "extras": {
            "find": find,
            "payload": notificationPayload,
          },
        }),
      );
    }

    bool wasDelivered(http.Response response) {
      if (response.statusCode != 200 && response.statusCode != 201) {
        return false;
      }
      try {
        final parsed = jsonDecode(response.body);
        if (parsed is Map && parsed['success'] != 1) return false;
      } catch (_) {}
      return true;
    }

    try {
      final candidateFinds = <Map<String, dynamic>>[];
      if (prCustomerId != null && prCustomerId > 0) {
        candidateFinds.add({"id": prCustomerId});
      }
      if (prId > 0) {
        candidateFinds.add({"publicrelation_id": prId});
        if (prCustomerId != prId) {
          candidateFinds.add({"id": prId, "business_type": "pr"});
        }
      }

      http.Response? lastResponse;
      bool delivered = false;
      for (final find in candidateFinds) {
        final response = await postWithFind(find);
        lastResponse = response;
        if (wasDelivered(response)) {
          delivered = true;
          break;
        }
      }

      if (delivered) {
        print(
            "✅ Order status notification sent to PR (prId: $prId, customerId: $prCustomerId)");
      } else {
        print(
            "❌ Failed to send order status notification to PR: ${lastResponse?.body}");
      }
    } catch (e) {
      print("🚨 Order status notification to PR error: $e");
    }
  }

  /// Resolves both order-assigned PRs (`pr_details` / `publicrelation_id`) and
  /// talent-linked PRs (`my_talents`) and notifies each once with full event
  /// details when the talent marks an event Interested or Declined.
  static Future<void> notifyPrsForTalentOrderStatus({
    required Map<String, dynamic> order,
    required int orderId,
    int? eventId,
    required String eventName,
    required bool isAccepted,
    int? talentProductId,
    String? senderName,
    String? senderImage,
  }) async {
    List<dynamic> allPrUsers = const [];
    try {
      final response = await UserServices.getAllPrUsers();
      final decoded = jsonDecode(response.body);
      final rawList = decoded['result']?['data'];
      if (rawList is List) {
        allPrUsers = rawList;
      }
    } catch (e) {
      print("⚠️ Could not fetch PR users for order status notification: $e");
    }

    final targets = resolvePrTargetsForOrder(
      order,
      allPrUsers: allPrUsers,
      talentProductId: talentProductId,
    );
    if (targets.isEmpty) return;

    final details = extractEventNotificationDetails(order);
    for (final target in targets) {
      final primaryId = target.primaryId;
      if (primaryId == null) continue;
      await sendOrderStatusNotificationToPR(
        prId: target.publicRelationId ?? primaryId,
        prCustomerId: target.customerId,
        talentProductId: talentProductId,
        orderId: orderId,
        eventId: eventId,
        eventName: eventName,
        isAccepted: isAccepted,
        senderName: senderName,
        senderImage: senderImage,
        eventDate: details.eventDate,
        eventTime: details.eventTime,
        eventCity: details.eventCity,
        eventAddress: details.eventAddress,
        customerName: details.customerName,
      );
    }
  }

  static Future<void> sendPRChatPermissionNotificationToPR({
    required int prId,
    required int orderId,
    int? eventId,
    required String eventName,
    required bool isEnabled,
    String? senderName,
    String? senderImage,
  }) async {
    final actor =
        (senderName ?? '').trim().isEmpty ? 'Talent' : senderName!.trim();
    final title = isEnabled
        ? 'Added to Customer Chat'
        : 'Removed from Customer Chat';
    final body = isEnabled
        ? '$actor enabled customer chat access for $eventName'
        : '$actor disabled customer chat access for $eventName';

    final notificationPayload = {
      "type": "pr",
      "notification_type": "order_status_update",
      "title": title,
      "body": body,
      "order_id": orderId.toString(),
      if (eventId != null && eventId > 0) "event_id": eventId.toString(),
      "user_event_name": eventName,
      "allow_pr_chat": isEnabled.toString(),
      "timestamp": DateTime.now().toIso8601String(),
      "sender_name": actor,
      "sender_image": (senderImage ?? '').trim(),
    };

    Future<http.Response> postWithFind(Map<String, dynamic> find) {
      return http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          "domain_name": PrimaryConfigData.domainName,
          "user_id": PrimaryConfigData.userId,
          "extras": {
            "find": find,
            "payload": notificationPayload,
          },
        }),
      );
    }

    try {
      var response = await postWithFind({"publicrelation_id": prId});
      bool delivered =
          response.statusCode == 200 || response.statusCode == 201;
      if (delivered) {
        try {
          final parsed = jsonDecode(response.body);
          if (parsed is Map && parsed['success'] != 1) delivered = false;
        } catch (_) {}
      }
      if (!delivered) {
        response = await postWithFind({"id": prId, "business_type": "pr"});
      }
      if (response.statusCode == 200 || response.statusCode == 201) {
        print(
            "✅ PR chat permission notification (enabled=$isEnabled) sent to PR ID: $prId");
      } else {
        print(
            "❌ Failed to send PR chat permission notification: ${response.body}");
      }
    } catch (e) {
      print("🚨 PR chat permission notification error: $e");
    }
  }

  static Future<void> sendOrderStatusNotificationToCustomer({
    required int customerId,
    required int orderId,
    int? eventId,
    required String eventName,
    required bool isAccepted,
    String? senderName,
    String? senderImage,
  }) async {
    final actor =
        (senderName ?? '').trim().isEmpty ? 'Talent' : senderName!.trim();
    final title = isAccepted
        ? 'Event request accepted by $actor'
        : 'Event request declined by $actor';
    final body = isAccepted
        ? '$actor marked your request as interested'
        : '$actor declined your event request';

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"id": customerId},
        "payload": {
          "type": "customer",
          "notification_type":
              isAccepted ? "order_request_accepted" : "order_request_declined",
          "title": title,
          "body": body,
          "event_id": (eventId ?? orderId).toString(),
          "order_id": orderId.toString(),
          "user_event_name": eventName,
          "timestamp": DateTime.now().toIso8601String(),
          "sender_name": actor,
          "sender_image": (senderImage ?? '').trim(),
        }
      },
    };

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print(
            "✅ Order-status notification sent to customer ID: $customerId (accepted=$isAccepted)");
      } else {
        print("❌ Failed to send order-status notification: ${response.body}");
      }
    } catch (e) {
      print("🚨 Order-status notification error: $e");
    }
  }

  static Future<void> sendEventCreatedNotificationToTalent({
    required int talentId,
    required int eventId,
    required String eventName,
    String title = 'New Event Request',
    String body = 'You have received a new event request. Tap to view details.',
  }) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"product_id": talentId},
        "payload": {
          "type": "talent",
          "notification_type": "event_created",
          "title": title,
          "body": body,
          "event_id": eventId.toString(),
          "order_id": eventId.toString(),
          "user_event_name": eventName,
          "timestamp": DateTime.now().toIso8601String(),
          "sender_name": "House Of Talent",
        }
      },
    };

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Event-created notification sent to talent ID: $talentId");
      } else {
        print(
            "❌ Failed to send event-created notification to talent: ${response.body}");
      }
    } catch (e) {
      print("🚨 Event-created notification to talent error: $e");
    }
  }

  static Future<void> sendEventCreatedNotificationToPR({
    required int prId,
    required int eventId,
    required String eventName,
    required int talentProductId,
    String title = 'New Event Request',
    String body = 'New event request received. Tap to view details.',
  }) async {
    Future<http.Response> postWithFind(Map<String, dynamic> find) {
      final payload = {
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": find,
          "payload": {
            "type": "pr",
            "notification_type": "event_created",
            "title": title,
            "body": body,
            "event_id": eventId.toString(),
            "order_id": eventId.toString(),
            "user_event_name": eventName,
            "talent_product_id": talentProductId.toString(),
            "timestamp": DateTime.now().toIso8601String(),
            "sender_name": "House Of Talent",
          }
        },
      };
      return http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );
    }

    bool wasDelivered(http.Response response) {
      if (response.statusCode != 200 && response.statusCode != 201) {
        return false;
      }
      try {
        final parsed = jsonDecode(response.body);
        if (parsed is Map && parsed['success'] != 1) return false;
      } catch (_) {}
      return true;
    }

    try {
      // Target the PR by their customer id first so device tokens stored on
      // the PR user document are used, then fall back to publicrelation_id.
      var response = await postWithFind({"id": prId});
      if (!wasDelivered(response)) {
        response = await postWithFind({"publicrelation_id": prId});
      }

      if (wasDelivered(response)) {
        print("✅ Event-created notification sent to PR ID: $prId");
      } else {
        print(
            "❌ Failed to send event-created notification to PR: ${response.body}");
      }
    } catch (e) {
      print("🚨 Event-created notification to PR error: $e");
    }
  }

  static Future<int?> resolveCustomerIdByTalentProductId(
      int talentProductId) async {
    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.customerDetails}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          "domain_name": PrimaryConfigData.domainName,
          "user_id": PrimaryConfigData.userId,
          "extras": {
            "find": {"product_id": talentProductId}
          }
        }),
      );
      final data = jsonDecode(response.body);
      final list = data['result']?['data'];
      if (list is List && list.isNotEmpty) {
        final first = list.first;
        if (first is Map && first['id'] != null) {
          final rawId = first['id'];
          if (rawId is int) return rawId;
          if (rawId is String) return int.tryParse(rawId);
        }
      }
    } catch (e) {
      print("🚨 Resolve customer id by product_id failed: $e");
    }
    return null;
  }
}

/// Push notifications when an organization publishes a concert/event
/// (`is_event: true` via org event create). Tap routing is handled separately.
class OrgEventNotificationService {
  static Future<void> sendOrgEventCreatedNotificationToTalent({
    required int talentId,
    required dynamic eventId,
    required String eventName,
    required String orgName,
    required int creatorId,
    String? senderImage,
    String? activityDescription,
  }) async {
    final cleanedEventName =
        eventName.trim().isEmpty ? 'Event' : eventName.trim();
    final cleanedOrgName =
        orgName.trim().isEmpty ? 'Organization' : orgName.trim();
    final activity = (activityDescription ?? '').trim();
    final body = activity.isNotEmpty
        ? '$cleanedOrgName invited you to $cleanedEventName — $activity'
        : '$cleanedOrgName invited you to perform at $cleanedEventName';

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"product_id": talentId},
        "payload": {
          "type": "talent",
          "notification_type": "org_event_created",
          "is_org_event": "true",
          "title": "New event invitation",
          "body": body,
          "event_id": eventId.toString(),
          "order_id": eventId.toString(),
          "user_event_name": cleanedEventName,
          "creator_id": creatorId.toString(),
          "timestamp": DateTime.now().toIso8601String(),
          "sender_name": cleanedOrgName,
          "sender_image": (senderImage ?? '').trim(),
        }
      },
    };

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Org event-created notification sent to talent ID: $talentId");
      } else {
        print(
            "❌ Failed to send org event-created notification: ${response.body}");
      }
    } catch (e) {
      print("🚨 Org event-created notification error: $e");
    }
  }

  /// Tells the event creator (organization) that a talent answered the invite.
  /// [status] is `accepted` or `declined`; the title and body follow it.
  static Future<void> sendOrgEventTalentResponseToCreator({
    required int creatorId,
    required String status,
    required String talentName,
    required int talentProductId,
    required dynamic eventId,
    required String eventName,
    String senderImage = '',
  }) async {
    final normalized = status.trim().toLowerCase();
    final isAccepted = normalized == 'accepted';
    final isDeclined = normalized == 'declined';
    final name = talentName.trim().isEmpty ? 'A talent' : talentName.trim();
    final event = eventName.trim().isEmpty ? 'your event' : eventName.trim();
    final title = isAccepted
        ? 'Talent accepted event'
        : isDeclined
            ? 'Talent declined event'
            : 'Talent event response';
    final action = isAccepted
        ? 'accepted'
        : isDeclined
            ? 'declined'
            : normalized;
    final body = '$name has $action the invitation to $event.';

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"id": creatorId},
        "payload": {
          "type": "customer",
          "notification_type": "org_event_talent_response",
          "talent_response_status": normalized,
          "title": title,
          "body": body,
          "creator_id": creatorId.toString(),
          "product_id": talentProductId.toString(),
          "order_id": eventId.toString(),
          "event_id": eventId.toString(),
          "user_event_name": event,
          "timestamp": DateTime.now().toIso8601String(),
          "sender_name": talentName.trim(),
          "sender_image": senderImage.trim(),
        }
      },
    };

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print(
            "✅ Org event $normalized notification sent to creator id: $creatorId");
      } else {
        print(
            "❌ Failed to send org event response to creator: ${response.body}");
      }
    } catch (e) {
      print("🚨 Org event response to creator error: $e");
    }
  }
}

class AuditionNotificationService {
  static Future<void> sendAuditionRequestNotificationToTalent({
    required int talentId,
    required String roleType,
    required String orgName,
    required int creatorId,
    String? senderImage,
    int? auditionId,
  }) async {
    final cleanedRoleType = roleType.trim().isEmpty ? 'role' : roleType.trim();
    final cleanedOrgName =
        orgName.trim().isEmpty ? 'Organization' : orgName.trim();
    final label = 'Audition request for $cleanedRoleType in $cleanedOrgName.';

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"product_id": talentId},
        "payload": {
          "type": "talent",
          "notification_type": "audition_request",
          "title": "Audition Request",
          "body": label,
          "creator_id": creatorId.toString(),
          if (auditionId != null) "order_id": auditionId.toString(),
          if (auditionId != null) "event_id": auditionId.toString(),
          "user_event_name": cleanedRoleType,
          "timestamp": DateTime.now().toIso8601String(),
          "sender_name": cleanedOrgName,
          "sender_image": (senderImage ?? '').trim(),
        }
      },
    };

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Audition request notification sent to talent ID: $talentId");
      } else {
        print(
            "❌ Failed to send audition request notification: ${response.body}");
      }
    } catch (e) {
      print("🚨 Audition request notification error: $e");
    }
  }

  static Future<void> sendAuditionFinalizedNotificationToTalent({
    required int talentId,
    required String roleName,
    required String auditionName,
    required int creatorId,
    String? senderImage,
    int? auditionId,
    String? senderName,
    int? slotCount,
  }) async {
    final cleanedRoleName = roleName.trim().isEmpty ? 'role' : roleName.trim();
    final cleanedAuditionName =
        auditionName.trim().isEmpty ? 'Audition' : auditionName.trim();
    final cleanedSenderName =
        (senderName ?? '').trim().isEmpty ? 'Organization' : senderName!.trim();
    final hasSlots = slotCount != null && slotCount > 0;
    final bodyText = hasSlots
        ? 'You\'re finalized for $cleanedRoleName in $cleanedAuditionName. Tap to choose your audition slot.'
        : 'You\'re finalized for $cleanedRoleName role in $cleanedAuditionName.';

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"product_id": talentId},
        "payload": {
          "type": "talent",
          "notification_type": "audition_finalized",
          "title": "You're Finalized",
          "body": bodyText,
          "creator_id": creatorId.toString(),
          if (auditionId != null) "order_id": auditionId.toString(),
          if (auditionId != null) "event_id": auditionId.toString(),
          "user_event_name": cleanedAuditionName,
          "timestamp": DateTime.now().toIso8601String(),
          "sender_name": cleanedSenderName,
          "sender_image": (senderImage ?? '').trim(),
          if (hasSlots) "slot_count": slotCount.toString(),
        }
      },
    };

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Audition finalized notification sent to talent ID: $talentId");
      } else {
        print(
            "❌ Failed to send audition finalized notification: ${response.body}");
      }
    } catch (e) {
      print("🚨 Audition finalized notification error: $e");
    }
  }

  static Future<void> sendAuditionRejectedNotificationToTalent({
    required int talentId,
    required String roleName,
    required String auditionName,
    required int creatorId,
    String? senderImage,
    int? auditionId,
    String? senderName,
  }) async {
    final cleanedRoleName = roleName.trim().isEmpty ? 'role' : roleName.trim();
    final cleanedAuditionName =
        auditionName.trim().isEmpty ? 'Audition' : auditionName.trim();
    final cleanedSenderName =
        (senderName ?? '').trim().isEmpty ? 'Organization' : senderName!.trim();
    final bodyText =
        'Your response was not selected for role $cleanedRoleName in $cleanedAuditionName.';

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"product_id": talentId},
        "payload": {
          "type": "talent",
          "notification_type": "audition_response_update",
          "title": "Audition Update",
          "body": bodyText,
          "creator_id": creatorId.toString(),
          if (auditionId != null) "order_id": auditionId.toString(),
          if (auditionId != null) "event_id": auditionId.toString(),
          "user_event_name": cleanedRoleName,
          "timestamp": DateTime.now().toIso8601String(),
          "sender_name": cleanedSenderName,
          "sender_image": (senderImage ?? '').trim(),
        }
      },
    };

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Audition rejected notification sent to talent ID: $talentId");
      } else {
        print(
            "❌ Failed to send audition rejected notification: ${response.body}");
      }
    } catch (e) {
      print("🚨 Audition rejected notification error: $e");
    }
  }

  /// Notifies the audition creator (customer id) when a talent accepts or rejects.
  static Future<void> sendAuditionTalentResponseToCreator({
    required int creatorId,
    required String status,
    required String talentName,
    required int talentProductId,
    required int auditionId,
    required String roleTitle,
    String senderImage = '',
  }) async {
    final normalized = status.trim().toLowerCase();
    final isInterested = normalized == 'interested' || normalized == 'interest';
    final isAccepted = normalized == 'accepted';
    final isDenied = normalized == 'denied' || normalized == 'rejected';
    final action = isInterested
        ? 'interested'
        : isAccepted
            ? 'accepted'
            : isDenied
                ? 'declined'
                : normalized;
    final title = isInterested
        ? 'Talent interested in audition'
        : isAccepted
            ? 'Talent accepted audition'
            : isDenied
                ? 'Talent declined audition'
                : 'Talent audition response';
    final body =
        '${talentName.trim().isEmpty ? 'A talent' : talentName.trim()} has '
        '$action your audition'
        '${roleTitle.trim().isNotEmpty ? ' in $roleTitle Role' : ''}.';

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"id": creatorId},
        "payload": {
          "type": "talent",
          "notification_type": "audition_talent_response",
          "talent_response_status": normalized,
          "title": title,
          "body": body,
          "creator_id": creatorId.toString(),
          "product_id": talentProductId.toString(),
          "order_id": auditionId.toString(),
          "event_id": auditionId.toString(),
          "user_event_name": roleTitle.trim().isEmpty ? 'Audition' : roleTitle,
          "timestamp": DateTime.now().toIso8601String(),
          "sender_name": talentName.trim(),
          "sender_image": senderImage.trim(),
        }
      },
    };

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print(
            "✅ Audition response notification sent to creator id: $creatorId");
      } else {
        print(
            "❌ Failed to send audition response to creator: ${response.body}");
      }
    } catch (e) {
      print("🚨 Audition response to creator error: $e");
    }
  }

  /// Org offered calendar timings to an accepted talent.
  static Future<void> sendAuditionTimingsOfferedToTalent({
    required int talentId,
    required String roleName,
    required String auditionName,
    required int creatorId,
    required int auditionId,
    required int slotCount,
    String? senderImage,
    String? senderName,
  }) async {
    final cleanedRoleName = roleName.trim().isEmpty ? 'role' : roleName.trim();
    final cleanedAuditionName =
        auditionName.trim().isEmpty ? 'Audition' : auditionName.trim();
    final cleanedSenderName =
        (senderName ?? '').trim().isEmpty ? 'Organization' : senderName!.trim();
    final slotLabel = slotCount == 1 ? '1 timing' : '$slotCount timings';
    final bodyText =
        '$cleanedSenderName sent $slotLabel for $cleanedRoleName in $cleanedAuditionName. Tap to choose a slot.';

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"product_id": talentId},
        "payload": {
          "type": "talent",
          "notification_type": "audition_timings_offered",
          "title": "Audition timings",
          "body": bodyText,
          "creator_id": creatorId.toString(),
          "order_id": auditionId.toString(),
          "event_id": auditionId.toString(),
          "user_event_name": cleanedRoleName,
          "timestamp": DateTime.now().toIso8601String(),
          "sender_name": cleanedSenderName,
          "sender_image": (senderImage ?? '').trim(),
        }
      },
    };

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ Audition timings notification sent to talent ID: $talentId");
      } else {
        print(
            "❌ Failed to send audition timings notification: ${response.body}");
      }
    } catch (e) {
      print("🚨 Audition timings notification error: $e");
    }
  }

  /// Talent confirmed an audition calendar slot — notify the org creator.
  static Future<void> sendAuditionSlotChosenToCreator({
    required int creatorId,
    required String talentName,
    required int talentProductId,
    required int auditionId,
    required String roleTitle,
    required String slotLabel,
    String senderImage = '',
  }) async {
    final name = talentName.trim().isEmpty ? 'A talent' : talentName.trim();
    final role = roleTitle.trim().isEmpty ? 'audition' : roleTitle.trim();
    final slot = slotLabel.trim().isEmpty ? 'a timing' : slotLabel.trim();
    final body = '$name chose $slot for $role.';

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"id": creatorId},
        "payload": {
          "type": "customer",
          "notification_type": "audition_slot_chosen",
          "talent_response_status": "slot_chosen",
          "title": "Audition timing confirmed",
          "body": body,
          "creator_id": creatorId.toString(),
          "product_id": talentProductId.toString(),
          "order_id": auditionId.toString(),
          "event_id": auditionId.toString(),
          "user_event_name": role,
          "timestamp": DateTime.now().toIso8601String(),
          "sender_name": name,
          "sender_image": senderImage.trim(),
        }
      },
    };

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print(
            "✅ Audition slot-chosen notification sent to creator id: $creatorId");
      } else {
        print(
            "❌ Failed to send audition slot-chosen to creator: ${response.body}");
      }
    } catch (e) {
      print("🚨 Audition slot-chosen to creator error: $e");
    }
  }
}
