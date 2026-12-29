import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';
import 'package:house_of_talent/models/audition_model.dart';
import 'package:house_of_talent/screens/chat/chat_screen.dart';
import 'package:house_of_talent/screens/events/event_detail_screen.dart';
import 'package:house_of_talent/screens/pr/my_talent_works.dart';
import 'package:house_of_talent/screens/pr/pr_events_list_screen.dart';
import 'package:house_of_talent/screens/pr/pr_work_detail_screen.dart';
import 'package:house_of_talent/screens/organization/org_audition_detail_screen.dart';
import 'package:house_of_talent/screens/organization/org_event_detail_screen.dart';
import 'package:house_of_talent/screens/talent/talent_auditions_screen.dart';
import 'package:house_of_talent/screens/talent/work_request_detail_screen.dart';
import 'package:house_of_talent/services/audition_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'notification_payload_model.dart';
import 'package:house_of_talent/global_variables.dart' as globals;
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/utils/pr_notification_utils.dart';

// Fade transition helper
PageRouteBuilder fadeRoute(Widget page) {
  return PageRouteBuilder(
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, animation, __, child) {
      return FadeTransition(
        opacity: animation,
        child: child,
      );
    },
    transitionDuration: const Duration(milliseconds: 300),
  );
}

class NotificationRouter {
  static Future<String> _resolveEffectiveUserTypeForOrder(
    int orderId,
    String currentUserType,
  ) async {
    final normalized = currentUserType.trim().toLowerCase();
    if (normalized != 'talent' && normalized != 'pr') return normalized;

    final currentUserId = HiveStorageService.getUserId();
    if (currentUserId == null) return normalized;

    try {
      final response = await OrderServices.getOrderById(orderId)
          .timeout(const Duration(seconds: 2));
      final parsed = jsonDecode(response.body);
      final data = parsed['result']?['data'];
      if (data is List && data.isNotEmpty && data.first is Map) {
        final order = Map<String, dynamic>.from(data.first as Map);
        final customerIdRaw = order['customer_id'];
        final int? customerId = customerIdRaw is int
            ? customerIdRaw
            : int.tryParse(customerIdRaw?.toString() ?? '');
        if (customerId != null && customerId == currentUserId) {
          print(
              "[NotificationRouter] Resolved role as customer for order=$orderId");
          return 'customer';
        }
      }
    } catch (e) {
      print(
          "[NotificationRouter] role resolution failed for order=$orderId: $e");
    }

    return normalized;
  }

  static Future<int?> _talentProductIdFromOrder(int orderId) async {
    try {
      final response = await OrderServices.getOrderById(orderId)
          .timeout(const Duration(seconds: 2));
      final parsed = jsonDecode(response.body);
      final data = parsed['result']?['data'];
      if (data is List && data.isNotEmpty && data.first is Map) {
        final order = Map<String, dynamic>.from(data.first as Map);
        final raw = order['talent_id'] ?? order['product_id'];
        if (raw is int) return raw;
        return int.tryParse(raw?.toString() ?? '');
      }
    } catch (e) {
      print("⚠️ Failed to read talent id from order=$orderId: $e");
    }
    return null;
  }

  static Future<Map<int, int>> _prTalentCustomerMap() async {
    final map = <int, int>{};
    final phone = HiveStorageService.getPhoneNumber();
    if (phone == null || phone.isEmpty) return map;

    try {
      final response = await UserServices.getUserDetailsByPhoneNumber(phone);
      final responseData = jsonDecode(response.body);
      if (responseData['success'] != 1 ||
          responseData['status_code'] != 200 ||
          responseData['result'] == null) {
        return map;
      }
      final data = responseData['result']['data'];
      if (data is! List || data.isEmpty) return map;
      final firstItem = data.first;
      if (firstItem is! Map<String, dynamic>) return map;
      final rawTalents = firstItem['my_talents'];
      if (rawTalents is! List) return map;
      for (final item in rawTalents) {
        if (item is Map<String, dynamic>) {
          final talentId = int.tryParse('${item['talent_id']}');
          final customerId = int.tryParse('${item['customer_id']}');
          if (talentId != null && customerId != null) {
            map[talentId] = customerId;
          }
        }
      }
    } catch (e) {
      print("⚠️ PR talent customer map failed: $e");
    }
    return map;
  }

  static Future<TalentModel?> _loadTalentModelForPr(int talentProductId) async {
    try {
      final customerMap = await _prTalentCustomerMap();
      final response = await TalentService.getTalentById(talentProductId);
      final parsed = jsonDecode(response.body);
      if (parsed['success'] != 1 || parsed['result']?['data'] == null) {
        return null;
      }
      final data = parsed['result']?['data'];
      if (data is! List || data.isEmpty || data.first is! Map) {
        return null;
      }
      final json = Map<String, dynamic>.from(data.first as Map);
      final customerId = customerMap[talentProductId] ?? 0;
      return TalentModel.fromJson(json, customerId);
    } catch (e) {
      print("⚠️ Failed to load TalentModel for PR notification tap: $e");
      return null;
    }
  }

  static Future<void> routeToChat(
    NotificationPayload payload,
    GlobalKey<NavigatorState> navigatorKey,
    String currentUserType,
  ) async {
    print(
      "[NotificationRouter] orderId=${payload.orderId} "
      "chatType=${payload.chatType} "
      "receiver=${payload.receiverType} "
      "type=${payload.type}",
    );

    if (payload.isChat) {
      await _routeToChat(payload, navigatorKey, currentUserType);
    } else if (payload.type == 'audition_request' ||
        payload.type == 'audition_finalized' ||
        payload.type == 'audition_response_update' ||
        payload.type == 'audition_timings_offered') {
      await _routeToAuditionRequest(payload, navigatorKey, currentUserType);
    } else if (payload.type == 'audition_talent_response' ||
        payload.type == 'audition_slot_chosen') {
      await _routeToAuditionResponse(payload, navigatorKey, currentUserType);
    } else if (payload.type == 'org_event_created') {
      await _routeToOrgEventCreated(payload, navigatorKey, currentUserType);
    } else if (payload.type == 'org_event_talent_response') {
      await _routeToOrgEventTalentResponse(payload, navigatorKey);
    } else if (payload.type == 'event_created' ||
        payload.type == 'order_status_update' ||
        payload.type == 'order_request_accepted' ||
        payload.type == 'order_request_declined' ||
        payload.type == 'pr_assigned' ||
        payload.type == 'pr_request_accepted' ||
        payload.type == 'pr_request_declined') {
      await _routeToEventDetail(payload, navigatorKey, currentUserType);
    } else {
      print("⚠️ Unknown notification type: ${payload.type}");
    }
  }

  /// A talent accepted/declined the organization's event invite — open the
  /// event, whose line-up shows each talent's answer.
  static Future<void> _routeToOrgEventTalentResponse(
    NotificationPayload payload,
    GlobalKey<NavigatorState> navigatorKey,
  ) async {
    final eventId = payload.eventId ?? payload.orderId;
    if (eventId == null || eventId <= 0) return;

    while (navigatorKey.currentState == null) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    await Future.delayed(const Duration(milliseconds: 300));
    navigatorKey.currentState?.push(
      fadeRoute(OrgEventDetailScreen(eventId: eventId)),
    );
  }

  /// Organization concert/event invite — deep link screen wired later.
  static Future<void> _routeToOrgEventCreated(
    NotificationPayload payload,
    GlobalKey<NavigatorState> navigatorKey,
    String currentUserType,
  ) async {
    while (navigatorKey.currentState == null) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    await Future.delayed(const Duration(milliseconds: 300));

    final eventId = payload.eventId ?? payload.orderId;
    print(
      'ℹ️ org_event_created tap (eventId=$eventId) — navigation to be added',
    );

    final context = navigatorKey.currentContext;
    if (context == null) return;
    AppMessenger.showSnackBar(context, 
      SnackBar(
        content: Text(
          eventId != null
              ? 'Event invitation ( #$eventId ) — details screen coming soon'
              : 'Event invitation — details screen coming soon',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  static Future<void> _routeToAuditionRequest(
    NotificationPayload payload,
    GlobalKey<NavigatorState> navigatorKey,
    String currentUserType,
  ) async {
    final auditionId = payload.orderId ?? payload.eventId;
    final normalizedUserType = currentUserType.trim().toLowerCase();
    final receiverType = payload.receiverType.trim().toLowerCase();
    final canOpenTalentAudition =
        normalizedUserType == 'talent' || receiverType == 'talent';

    if (canOpenTalentAudition && auditionId != null) {
      try {
        final talentId = HiveStorageService.getProductId();
        final findMap = <String, dynamic>{
          "id": auditionId,
          if (talentId != null) "roles.talents.id": talentId,
        };
        final res = await AuditionService.getAuditions(find: findMap);
        final body = jsonDecode(res.body);
        final auditionRow = _extractAuditionRow(body);
        Audition? audition;
        if (auditionRow != null) {
          audition = Audition.fromJson(auditionRow);
        }
        while (navigatorKey.currentState == null) {
          await Future.delayed(const Duration(milliseconds: 100));
        }
        await Future.delayed(const Duration(milliseconds: 300));
        navigatorKey.currentState?.push(
          fadeRoute(
            TalentAuditionRoleDetailsScreen(audition: audition),
          ),
        );
        return;
      } catch (e) {
        print("⚠️ Failed to open audition request detail: $e");
      }
    }

    final context = navigatorKey.currentContext;
    if (context != null) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Audition request opened'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  static Map<String, dynamic>? _extractAuditionRow(dynamic body) {
    if (body is! Map) return null;
    final result = body['result'];
    if (result is List && result.isNotEmpty && result.first is Map) {
      return Map<String, dynamic>.from(result.first as Map);
    }
    if (result is Map) {
      final data = result['data'];
      if (data is List && data.isNotEmpty && data.first is Map) {
        return Map<String, dynamic>.from(data.first as Map);
      }
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
    }
    return null;
  }

  static Future<void> _routeToAuditionResponse(
    NotificationPayload payload,
    GlobalKey<NavigatorState> navigatorKey,
    String currentUserType,
  ) async {
    final auditionId = payload.orderId ?? payload.eventId;
    final normalizedUserType = currentUserType.trim().toLowerCase();
    final receiverType = payload.receiverType.trim().toLowerCase();
    final currentUserId = HiveStorageService.getUserId();
    final isCreatorTarget = currentUserId != null &&
        payload.creatorId != null &&
        currentUserId == payload.creatorId;
    final canOpenOrgAudition = normalizedUserType == 'customer' ||
        receiverType == 'customer' ||
        isCreatorTarget;

    if (canOpenOrgAudition && auditionId != null && auditionId > 0) {
      while (navigatorKey.currentState == null) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
      await Future.delayed(const Duration(milliseconds: 300));
      final status = payload.talentResponseStatus.trim().toLowerCase();
      final responseTab = (status == 'denied' || status == 'rejected')
          ? 'rejected'
          : (status == 'slot_chosen')
              ? 'finalized'
              : (status == 'interested' || status == 'interest')
                  ? 'interested'
                  : 'accepted'; // accepted / default
      navigatorKey.currentState?.push(
        fadeRoute(
          OrganizationAuditionDetailScreen(
            auditionId: auditionId,
            initialRoleName: payload.orderNumber,
            initialRoleResponseFilter: responseTab,
          ),
        ),
      );
      return;
    }

    final context = navigatorKey.currentContext;
    if (context != null) {
      // AppMessenger.showSnackBar(context, 
      //   const SnackBar(
      //     content: Text('Audition response opened'),
      //     duration: Duration(seconds: 1),
      //   ),
      // );
    }
  }

  static Future<void> _routeToChat(
    NotificationPayload payload,
    GlobalKey<NavigatorState> navigatorKey,
    String currentUserType,
  ) async {
    final orderId = payload.orderId ?? payload.eventId;
    if (orderId == null || orderId <= 0) {
      print("⚠️ Notification missing valid orderId or eventId");
      return;
    }

    // Wait until navigator exists (Cold-start safety)
    int waitCount = 0;
    while (navigatorKey.currentState == null && waitCount < 50) {
      await Future.delayed(const Duration(milliseconds: 100));
      waitCount++;
    }
    if (navigatorKey.currentState == null) {
      print("⚠️ Navigator currentState is null. Routing aborted.");
      return;
    }
    await Future.delayed(const Duration(milliseconds: 250));

    String roleToUse = currentUserType.trim().toLowerCase();
    if (roleToUse.isEmpty || roleToUse == 'null') {
      roleToUse =
          (HiveStorageService.getBusinessType() ?? '').trim().toLowerCase();
    }
    if (roleToUse.isEmpty || roleToUse == 'null') {
      if (HiveStorageService.getProductId() != null) {
        roleToUse = 'talent';
      } else if (HiveStorageService.getPRId() != null) {
        roleToUse = 'pr';
      } else {
        roleToUse = 'customer';
      }
    }

    final effectiveUserType = await _resolveEffectiveUserTypeForOrder(
      orderId,
      roleToUse,
    );

    // Determine if this is a private (Talent<->PR) chat.
    bool isPrivateChat = false;
    if (effectiveUserType == 'customer') {
      isPrivateChat = false;
    } else {
      isPrivateChat = payload.chatType == 'talent_pr';
    }

    globals.currentlyOpenOrderId = orderId;
    globals.currentlyIsPrivate = isPrivateChat;

    String screenChatType = 'customer_talent';
    if (effectiveUserType == 'talent') {
      screenChatType = isPrivateChat ? 'talent_pr' : 'customer_talent';
    } else if (effectiveUserType == 'pr') {
      screenChatType = isPrivateChat ? 'talent_pr' : 'customer_pr';
    } else if (effectiveUserType == 'customer') {
      screenChatType = 'customer_talent';
    }

    String contactName = 'Chat';
    if (payload.senderName.isNotEmpty) {
      contactName = payload.senderName;
    } else if (payload.orderNumber.isNotEmpty) {
      contactName = payload.orderNumber;
    } else {
      if (effectiveUserType == 'customer') {
        contactName = 'Talent / PR';
      } else {
        contactName = isPrivateChat
            ? (effectiveUserType == 'pr' ? 'Talent' : 'PR')
            : 'Customer';
      }
    }

    navigatorKey.currentState?.push(
      fadeRoute(
        ChatScreen(
          orderId: orderId,
          contactName: contactName,
          senderType: effectiveUserType,
          chatType: screenChatType,
          isPrivateChat: isPrivateChat,
        ),
      ),
    );
  }

  static Future<void> _routeToEventDetail(
    NotificationPayload payload,
    GlobalKey<NavigatorState> navigatorKey,
    String currentUserType,
  ) async {
    final routeEventId = payload.eventId ?? payload.orderId;
    final routeOrderId = payload.orderId ?? payload.eventId;
    if (routeEventId == null && routeOrderId == null) {
      print("⚠️ Event notification missing event/order id");
      return;
    }

    while (navigatorKey.currentState == null) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    await Future.delayed(const Duration(milliseconds: 300));

    final normalizedCurrentUserType = currentUserType.trim().toLowerCase();
    final receiverType = payload.receiverType.trim().toLowerCase();
    var routeUserType = (normalizedCurrentUserType == 'customer' ||
            normalizedCurrentUserType == 'talent' ||
            normalizedCurrentUserType == 'pr')
        ? normalizedCurrentUserType
        : ((receiverType == 'customer' ||
                receiverType == 'talent' ||
                receiverType == 'pr')
            ? receiverType
            : normalizedCurrentUserType);

    if (routeOrderId != null) {
      routeUserType =
          await _resolveEffectiveUserTypeForOrder(routeOrderId, routeUserType);
    }

    if (routeUserType == 'talent') {
      int? talentOrderId = routeOrderId;

      // For event-created notifications, payload may carry event id in order_id.
      // Resolve the actual talent order id so WorkRequestDetailScreen can show
      // correct status/actions (Accept/Decline).
      final productId = HiveStorageService.getProductId();
      final bool needsOrderIdResolution = talentOrderId == null ||
          payload.type == 'event_created' ||
          (routeEventId != null && talentOrderId == routeEventId);
      if (needsOrderIdResolution && productId != null && routeEventId != null) {
        try {
          final ordersResponse =
              await OrderServices.getAllTalentOrders(productId, '');
          final parsed = jsonDecode(ordersResponse.body);
          final data = parsed['result']?['data'];
          if (data is List) {
            Map<String, dynamic>? match;
            for (final item in data) {
              if (item is! Map) continue;
              final map = Map<String, dynamic>.from(item);
              final eventIdRaw = map['event_id'];
              final int? eventId = eventIdRaw is int
                  ? eventIdRaw
                  : int.tryParse(eventIdRaw?.toString() ?? '');
              if (eventId != routeEventId) continue;

              final status =
                  (map['system_label'] ?? map['status'] ?? '').toString();
              if (status.toLowerCase() == 'requested') {
                match = map;
                break;
              }
              match ??= map;
            }

            if (match != null) {
              final idRaw = match['id'];
              final int? resolvedId =
                  idRaw is int ? idRaw : int.tryParse(idRaw?.toString() ?? '');
              if (resolvedId != null) {
                talentOrderId = resolvedId;
              }
            }
          }
        } catch (e) {
          print("⚠️ Failed to resolve talent order id from event id: $e");
        }
      }

      if (talentOrderId == null) {
        print("⚠️ Talent notification missing order id after resolution.");
        return;
      }

      navigatorKey.currentState?.push(
        fadeRoute(
          WorkRequestDetailScreen(orderId: talentOrderId),
        ),
      );
      return;
    }

    if (routeUserType == 'pr') {
      int? talentProductId = payload.talentProductId;
      final bool isOrderResponseType =
          payload.type == 'order_request_accepted' ||
              payload.type == 'order_request_declined';

      if (talentProductId == null &&
          (payload.type == 'pr_assigned' || isOrderResponseType) &&
          routeOrderId != null) {
        talentProductId = await _talentProductIdFromOrder(routeOrderId);
      }

      if (isOrderResponseType && routeOrderId != null) {
        Map<String, dynamic>? orderData;
        try {
          final response = await OrderServices.getOrderById(routeOrderId);
          final parsed = jsonDecode(response.body);
          final data = parsed['result']?['data'];
          if (data is List && data.isNotEmpty && data.first is Map) {
            orderData = Map<String, dynamic>.from(data.first as Map);
          }
        } catch (e) {
          print("⚠️ Failed to fetch PR order data for notification tap: $e");
        }

        final bool assignedToThisPr = orderData != null &&
            isOrderAssignedToPr(
              orderData,
              prId: HiveStorageService.getPRId(),
              prUserId: HiveStorageService.getUserId(),
            );

        if (orderData != null && assignedToThisPr) {
          navigatorKey.currentState?.push(
            fadeRoute(
              PRWorkDetailScreen(orderData: orderData),
            ),
          );
          return;
        }

        // If the talent's linked PR is not assigned on the order yet, open
        // MyTalentWorkScreen so they can inspect details and Move to My Work.
        final tid = talentProductId ??
            int.tryParse(orderData?['talent_id']?.toString() ?? '') ??
            int.tryParse(orderData?['product_id']?.toString() ?? '');
        if (tid != null) {
          final talent = await _loadTalentModelForPr(tid);
          if (talent != null) {
            if (!talent.allowPr) {
              final talentName = talent.name;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                final ctx = navigatorKey.currentContext;
                if (ctx == null) return;
                AppMessenger.showSnackBar(
                  ctx,
                  SnackBar(
                    backgroundColor: Colors.black,
                    duration: const Duration(seconds: 1),
                    content: Text(
                      'You Need Permission to handle $talentName events.',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                );
              });
              return;
            }
            navigatorKey.currentState?.push(
              fadeRoute(
                MyTalentWorkScreen(talent: talent),
              ),
            );
            return;
          }
        }

        if (orderData != null) {
          navigatorKey.currentState?.push(
            fadeRoute(
              PRWorkDetailScreen(orderData: orderData),
            ),
          );
          return;
        }

        navigatorKey.currentState?.push(
          fadeRoute(
            const PREventsListScreen(),
          ),
        );
        return;
      }

      final tid = talentProductId;
      if ((payload.type == 'event_created' || payload.type == 'pr_assigned') &&
          tid != null) {
        final talent = await _loadTalentModelForPr(tid);
        if (talent != null) {
          if (!talent.allowPr) {
            final talentName = talent.name;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final ctx = navigatorKey.currentContext;
              if (ctx == null) return;
              AppMessenger.showSnackBar(ctx, 
                SnackBar(
                  backgroundColor: Colors.black,
                  duration: const Duration(seconds: 1),
                  content: Text(
                    'You Need Permission to handle $talentName events.',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              );
            });
            return;
          }
          navigatorKey.currentState?.push(
            fadeRoute(
              MyTalentWorkScreen(talent: talent),
            ),
          );
          return;
        }
      }

      if (payload.type == 'event_created' && routeEventId != null) {
        navigatorKey.currentState?.push(
          fadeRoute(
            EventDetailScreen(eventId: routeEventId),
          ),
        );
        return;
      }

      if (routeOrderId == null) {
        print("⚠️ PR notification missing order id");
        navigatorKey.currentState?.push(
          fadeRoute(
            const PREventsListScreen(),
          ),
        );
        return;
      }

      try {
        final response = await OrderServices.getOrderById(routeOrderId);
        final parsed = jsonDecode(response.body);
        final data = parsed['result']?['data'];
        Map<String, dynamic>? orderData;
        if (data is List && data.isNotEmpty && data.first is Map) {
          orderData = Map<String, dynamic>.from(data.first as Map);
        }

        navigatorKey.currentState?.push(
          fadeRoute(
            PRWorkDetailScreen(orderData: orderData),
          ),
        );
      } catch (e) {
        print("⚠️ Failed to fetch PR order data for notification tap: $e");
        navigatorKey.currentState?.push(
          fadeRoute(
            const PREventsListScreen(),
          ),
        );
      }
      return;
    }

    navigatorKey.currentState?.push(
      fadeRoute(
        EventDetailScreen(eventId: routeEventId!),
      ),
    );
  }
}
