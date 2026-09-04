import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';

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
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"publicrelation_id": prId},
        "payload": {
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

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"publicrelation_id": prId},
        "payload": {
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
        print("✅ PR-assigned notification sent to PR ID: $prId");
      } else {
        print(
            "❌ Failed to send PR-assigned notification to PR: ${response.body}");
      }
    } catch (e) {
      print("🚨 PR-assigned notification to PR error: $e");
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
    String title = 'New event created',
    String body = 'Tap to view event details',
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
    String title = 'New event created',
    String body = 'Tap to view event details',
  }) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        // Target the PR by their customer id so the device
        // tokens stored on the PR user document are used.
        "find": {"id": prId},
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

    try {
      final response = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.sendIndividualNotification}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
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
    required int eventId,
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
    final name =
        talentName.trim().isEmpty ? 'A talent' : talentName.trim();
    final role =
        roleTitle.trim().isEmpty ? 'audition' : roleTitle.trim();
    final slot =
        slotLabel.trim().isEmpty ? 'a timing' : slotLabel.trim();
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
