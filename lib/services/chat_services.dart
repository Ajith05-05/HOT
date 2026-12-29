import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';

class ChatServices {
  Future<http.Response> _sendChatMessage({
    required int orderId,
    required String senderKey,
    required int senderId,
    required String senderType, // 'talent', 'pr', or 'customer'
    required String senderName, // Name of the sender
    required String
        chatType, // 'customer_talent', 'customer_pr', or 'talent_pr'
    required bool isPrivateChat, // Whether this is a private PR-Talent chat
    String? message,
    String? imageUrl,
    String? senderImage,
    List<Map<String, dynamic>>? attachments,
  }) async {
    try {
      final checkUrl = "${PrimaryConfigData.domainName}:${ApiEndPoints.getAllChats}";
      final checkBody = {
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"order_id": orderId}
        }
      };

      debugPrint('========================================');
      debugPrint('🌐 [CHAT SERVICE] CHECK EXISTING CHATS - REQUEST:');
      debugPrint('URL: $checkUrl');
      debugPrint('Order ID: $orderId');
      debugPrint('Payload: ${jsonEncode(checkBody)}');
      debugPrint('========================================');

      final chatResponse = await http.post(
        Uri.parse(checkUrl),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(checkBody),
      );

      debugPrint('========================================');
      debugPrint('📥 [CHAT SERVICE] CHECK EXISTING CHATS - RESPONSE:');
      debugPrint('Status Code: ${chatResponse.statusCode}');
      debugPrint('Body: ${chatResponse.body}');
      debugPrint('========================================');

      List<dynamic> allExistingChats = [];
      List<dynamic> existingChatsOfType = [];
      bool chatExists = false;

      if (chatResponse.statusCode == 200 || chatResponse.statusCode == 201) {
        final data = jsonDecode(chatResponse.body)['result']['data'];
        if (data != null && data.isNotEmpty) {
          allExistingChats = data[0]['individual_chat'] ?? [];
          // Filter chats by chat_type to get only the relevant chat for message ID calculation
          existingChatsOfType = allExistingChats.where((chat) {
            return chat['chat_type'] == chatType;
          }).toList();
          chatExists = allExistingChats.isNotEmpty;
        }
      }

      int nextMessageId = 1;
      if (existingChatsOfType.isNotEmpty) {
        final ids = existingChatsOfType
            .map((chat) => chat['message_id'] as int)
            .toList();
        ids.sort();
        nextMessageId = ids.last + 1;
      }

      final bool hasAttachments =
          attachments != null && attachments.isNotEmpty;
      final newMessage = {
        "message_id": nextMessageId,
        senderKey: senderId,
        "sender_type": senderType, // 'talent', 'pr', or 'customer'
        "chat_type":
            chatType, // 'customer_talent', 'customer_pr', or 'talent_pr'
        "is_private_chat":
            isPrivateChat, // Boolean flag for private PR-Talent chat
        "message": message ?? "",
        "text": message ?? "",
        if (imageUrl != null) "image_url": imageUrl,
        if (hasAttachments) "attachments": attachments,
        "type": hasAttachments
            ? "attachment"
            : (imageUrl != null ? "image" : "text"),
        "timestamp": DateTime.now().toIso8601String(),
        "sender_name": senderName, // Name of the sender
        "sender_image": senderImage ?? "", // image of the sender
        "status": "sent",
        "seen": false,
        "is_seen": false,
      };

      if (!chatExists) {
        final createPayload = {
          "chat_creation": {
            "order_id": orderId,
            "individual_chat": [newMessage],
          }
        };

        final requestBody = {
          "domain_name": PrimaryConfigData.domainName,
          "user_id": PrimaryConfigData.userId,
          "payload": createPayload
        };

        debugPrint('========================================');
        debugPrint('🌐 [CHAT SERVICE] CREATE INDIVIDUAL CHAT - REQUEST:');
        debugPrint(
            'URL: ${PrimaryConfigData.domainName}:${ApiEndPoints.createChat}');
        debugPrint('Order ID: $orderId');
        debugPrint('Message Payload: ${jsonEncode(newMessage)}');
        debugPrint('Sender Key: $senderKey, Sender ID: $senderId');
        debugPrint('Chat Type: $chatType');
        debugPrint('Is Private Chat: $isPrivateChat');
        debugPrint('Request Body: ${jsonEncode(requestBody)}');
        debugPrint('========================================');

        final response = await http.post(
          Uri.parse(
              "${PrimaryConfigData.domainName}:${ApiEndPoints.createChat}"),
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode(requestBody),
        );

        debugPrint('========================================');
        debugPrint('📥 [CHAT SERVICE] CREATE INDIVIDUAL CHAT - RESPONSE:');
        debugPrint('Status Code: ${response.statusCode}');
        debugPrint('Body: ${response.body}');
        debugPrint('========================================');

        return response;
      } else {
        // Append new message to ALL existing chats (preserve all chat types)
        final updatedChatList = [...allExistingChats, newMessage];

        final updatePayload = {
          "chat_creation": {
            "individual_chat": updatedChatList,
          }
        };

        final requestBody = {
          "domain_name": PrimaryConfigData.domainName,
          "user_id": PrimaryConfigData.userId,
          "payload": updatePayload,
          "extras": {
            "find": {"order_id": orderId}
          }
        };

        debugPrint('========================================');
        debugPrint('🌐 [CHAT SERVICE] UPDATE INDIVIDUAL CHAT - REQUEST:');
        debugPrint(
            'URL: ${PrimaryConfigData.domainName}:${ApiEndPoints.updateChat}');
        debugPrint('Order ID: $orderId');
        debugPrint('New Message Payload: ${jsonEncode(newMessage)}');
        debugPrint('Total Messages: ${updatedChatList.length}');
        debugPrint('Full Request: ${jsonEncode(requestBody)}');
        debugPrint('Sender Key: $senderKey, Sender ID: $senderId');
        debugPrint('Chat Type: $chatType');
        debugPrint('Is Private Chat: $isPrivateChat');
        debugPrint('========================================');

        final response = await http.post(
          Uri.parse(
              "${PrimaryConfigData.domainName}:${ApiEndPoints.updateChat}"),
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode(requestBody),
        );

        debugPrint('========================================');
        debugPrint('📥 [CHAT SERVICE] UPDATE INDIVIDUAL CHAT - RESPONSE:');
        debugPrint('Status Code: ${response.statusCode}');
        debugPrint('Body: ${response.body}');
        debugPrint('========================================');

        return response;
      }
    } catch (e) {
      print("Chat send error: $e");
      rethrow;
    }
  }

  Future<http.Response> sendTalentChatMessage({
    required int orderId,
    String? message,
    required int talentId,
    required String talentName,
    required String chatType, // 'customer_talent' or 'talent_pr'
    required bool isPrivateChat, // Whether this is a private PR-Talent chat
    String? senderImage,
    List<Map<String, dynamic>>? attachments,
  }) async {
    return _sendChatMessage(
      orderId: orderId,
      message: message,
      senderId: talentId,
      senderKey: "product_id",
      senderType: "talent",
      senderName: talentName,
      chatType: chatType,
      isPrivateChat: isPrivateChat,
      senderImage: senderImage,
      attachments: attachments,
    );
  }

  Future<http.Response> sendTalentChatImage({
    required int orderId,
    required String imageUrl,
    required int talentId,
    required String talentName,
    required String chatType, // 'customer_talent' or 'talent_pr'
    required bool isPrivateChat, // Whether this is a private PR-Talent chat
    String? senderImage,
  }) async {
    return _sendChatMessage(
      orderId: orderId,
      imageUrl: imageUrl,
      senderId: talentId,
      senderKey: "product_id",
      senderType: "talent",
      senderName: talentName,
      chatType: chatType,
      isPrivateChat: isPrivateChat,
      senderImage: senderImage,
    );
  }

  Future<http.Response> sendPRChatMessage({
    required int orderId,
    String? message,
    required int prId,
    required String prName,
    required String chatType, // 'customer_pr' or 'talent_pr'
    required bool isPrivateChat, // Whether this is a private PR-Talent chat
    String? senderImage,
    List<Map<String, dynamic>>? attachments,
  }) async {
    return _sendChatMessage(
      orderId: orderId,
      message: message,
      senderId: prId,
      senderKey: "publicrelation_id",
      senderType: "pr",
      senderName: prName,
      chatType: chatType,
      isPrivateChat: isPrivateChat,
      senderImage: senderImage,
      attachments: attachments,
    );
  }

  Future<http.Response> sendPRChatImage({
    required int orderId,
    required String imageUrl,
    required int prId,
    required String prName,
    required String chatType, // 'customer_pr' or 'talent_pr'
    required bool isPrivateChat, // Whether this is a private PR-Talent chat
    String? senderImage,
  }) async {
    return _sendChatMessage(
      orderId: orderId,
      imageUrl: imageUrl,
      senderId: prId,
      senderKey: "publicrelation_id",
      senderType: "pr",
      senderName: prName,
      chatType: chatType,
      isPrivateChat: isPrivateChat,
      senderImage: senderImage,
    );
  }

  Future<http.Response> sendCustomerChatMessage({
    required int orderId,
    String? message,
    required int customerId,
    required String customerName,
    required String chatType, // 'customer_talent' or 'customer_pr'
    bool isPrivateChat = false, // Customer messages are never private
    String? senderImage,
    List<Map<String, dynamic>>? attachments,
  }) async {
    return _sendChatMessage(
      orderId: orderId,
      message: message,
      senderId: customerId,
      senderKey: "id",
      senderType: "customer",
      senderName: customerName,
      chatType: chatType,
      isPrivateChat: isPrivateChat,
      senderImage: senderImage,
      attachments: attachments,
    );
  }

  Future<http.Response> sendCustomerChatImage({
    required int orderId,
    required String imageUrl,
    required int customerId,
    required String customerName,
    required String chatType, // 'customer_talent' or 'customer_pr'
    bool isPrivateChat = false, // Customer messages are never private
    String? senderImage,
  }) async {
    return _sendChatMessage(
      orderId: orderId,
      imageUrl: imageUrl,
      senderId: customerId,
      senderKey: "id",
      senderType: "customer",
      senderName: customerName,
      chatType: chatType,
      isPrivateChat: isPrivateChat,
      senderImage: senderImage,
    );
  }

  Future<http.Response> fetchChatByOrderId(int orderId,
      {String? chatType, bool? isPrivateChat}) async {
    final body = <String, dynamic>{
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": <String, dynamic>{"order_id": orderId}
      }
    };

    final url = "${PrimaryConfigData.domainName}:${ApiEndPoints.getAllChats}";
    debugPrint('========================================');
    debugPrint('🌐 [CHAT SERVICE] FETCH CHATS BY ORDER ID - REQUEST:');
    debugPrint('URL: $url');
    debugPrint('Order ID: $orderId');
    debugPrint('Chat Type Filter: $chatType, isPrivate: $isPrivateChat');
    debugPrint('Payload: ${jsonEncode(body)}');
    debugPrint('========================================');

    final response = await http.post(
      Uri.parse(url),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: jsonEncode(body),
    );

    debugPrint('========================================');
    debugPrint('📥 [CHAT SERVICE] FETCH CHATS BY ORDER ID - RESPONSE:');
    debugPrint('Order ID: $orderId');
    debugPrint('Status Code: ${response.statusCode}');
    debugPrint('Body: ${response.body}');
    debugPrint('========================================');

    return response;
  }

  /// Fetch all chat histories for a customer by customer ID
  Future<http.Response> fetchAllChatsByCustomerId(int customerId) async {
    final body = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"id": customerId}
      }
    };
    final url = "${PrimaryConfigData.domainName}:${ApiEndPoints.getAllChats}";

    debugPrint('========================================');
    debugPrint('🌐 [CHAT SERVICE] FETCH ALL CHATS BY CUSTOMER ID - REQUEST:');
    debugPrint('URL: $url');
    debugPrint('Customer ID: $customerId');
    debugPrint('Payload: ${jsonEncode(body)}');
    debugPrint('========================================');

    final response = await http.post(
      Uri.parse(url),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: jsonEncode(body),
    );

    debugPrint('========================================');
    debugPrint('📥 [CHAT SERVICE] FETCH ALL CHATS BY CUSTOMER ID - RESPONSE:');
    debugPrint('Customer ID: $customerId');
    debugPrint('Status Code: ${response.statusCode}');
    debugPrint('Body: ${response.body}');
    debugPrint('========================================');

    return response;
  }

  Future<http.Response> deleteIndividualChatMessages({
    required int orderId,
    List<Map<String, dynamic>> targetMessages = const [],
    List<dynamic> messageIdsToDelete = const [],
    List<String> timestampsToDelete = const [],
  }) async {
    try {
      final chatResponse = await fetchChatByOrderId(orderId);
      if (chatResponse.statusCode != 200 && chatResponse.statusCode != 201) {
        return chatResponse;
      }

      final dynamic decoded = jsonDecode(chatResponse.body);
      final result =
          decoded is Map<String, dynamic> ? decoded['result'] : null;
      final data = result is Map<String, dynamic> ? result['data'] : null;
      if (data == null || (data is List && data.isEmpty)) {
        return chatResponse;
      }

      final List<dynamic> allExistingChats =
          List<dynamic>.from(data[0]['individual_chat'] ?? []);

      final targetIdsSet = messageIdsToDelete
          .where((id) => id != null && id.toString().isNotEmpty)
          .map((id) => id.toString())
          .toSet();
      final targetTimestampsSet = timestampsToDelete.toSet();

      final updatedChatList = allExistingChats.where((chat) {
        if (chat is! Map) return true;

        // NOTE: Must check ONLY genuine message_id. DO NOT fallback to chat['id']
        // because chat['id'] is the customer ID (user ID), which would match and wipe
        // ALL messages sent by that customer.
        final chatMsgId = chat['message_id']?.toString();
        final chatTimestamp = chat['timestamp']?.toString();
        final chatMsg = (chat['message'] ?? chat['text'] ?? '').toString().trim();

        // 1. Direct check against genuine messageIdsToDelete
        if (chatMsgId != null && chatMsgId.isNotEmpty && targetIdsSet.contains(chatMsgId)) {
          return false;
        }

        // 2. Direct check against exact timestampsToDelete
        if (chatTimestamp != null && chatTimestamp.isNotEmpty && targetTimestampsSet.contains(chatTimestamp)) {
          return false;
        }

        // 3. Multi-tier check against rich targetMessages
        if (targetMessages.isNotEmpty) {
          for (final target in targetMessages) {
            final targetMsgId = target['messageId']?.toString();
            if (chatMsgId != null && targetMsgId != null && chatMsgId.isNotEmpty && targetMsgId.isNotEmpty) {
              if (chatMsgId == targetMsgId) return false;
            }

            final targetApiTimestamp = target['rawApiTimestamp']?.toString();
            if (chatTimestamp != null && targetApiTimestamp != null &&
                chatTimestamp.isNotEmpty && targetApiTimestamp.isNotEmpty) {
              if (chatTimestamp == targetApiTimestamp) return false;
            }

            final targetIso = target['rawTimestamp']?.toString();
            if (chatTimestamp != null && targetIso != null &&
                chatTimestamp.isNotEmpty && targetIso.isNotEmpty) {
              final parsedChat = DateTime.tryParse(chatTimestamp);
              final parsedTarget = DateTime.tryParse(targetIso);
              if (parsedChat != null && parsedTarget != null) {
                if (parsedChat.isAtSameMomentAs(parsedTarget) ||
                    (parsedChat.difference(parsedTarget).inSeconds.abs() <= 1)) {
                  final targetMsg = (target['message'] ?? '').toString().trim();
                  if (chatMsg.isNotEmpty && chatMsg == targetMsg) return false;
                }
              }
            }
          }
        }

        return true;
      }).toList();

      final updatePayload = {
        "chat_creation": {
          "individual_chat": updatedChatList,
        }
      };

      final requestBody = {
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "payload": updatePayload,
        "extras": {
          "find": {"order_id": orderId}
        }
      };

      final updateUrl = "${PrimaryConfigData.domainName}:${ApiEndPoints.updateChat}";
      debugPrint('========================================');
      debugPrint('🌐 [CHAT SERVICE] DELETE INDIVIDUAL CHAT MESSAGES - REQUEST:');
      debugPrint('URL: $updateUrl');
      debugPrint('Order ID: $orderId');
      debugPrint('Total Before: ${allExistingChats.length}, Total After: ${updatedChatList.length}');
      debugPrint('Deleted Count: ${allExistingChats.length - updatedChatList.length}');
      debugPrint('Payload: ${jsonEncode(requestBody)}');
      debugPrint('========================================');

      final updateResponse = await http.post(
        Uri.parse(updateUrl),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(requestBody),
      );

      debugPrint('========================================');
      debugPrint('📥 [CHAT SERVICE] DELETE INDIVIDUAL CHAT MESSAGES - RESPONSE:');
      debugPrint('Status Code: ${updateResponse.statusCode}');
      debugPrint('Body: ${updateResponse.body}');
      debugPrint('========================================');
      return updateResponse;
    } catch (e) {
      print("Error deleting chat messages: $e");
      rethrow;
    }
  }

  Future<http.Response?> markMessagesAsSeen({
    required int orderId,
    required List<dynamic> updatedChatList,
  }) async {
    try {
      final updatePayload = {
        "chat_creation": {
          "individual_chat": updatedChatList,
        }
      };

      final requestBody = {
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "payload": updatePayload,
        "extras": {
          "find": {"order_id": orderId}
        }
      };

      return await http.post(
        Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.updateChat}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(requestBody),
      );
    } catch (e) {
      debugPrint("Error marking messages as seen: $e");
      return null;
    }
  }
}

class GroupChatServices {
  Future<http.Response> _sendGroupChatMessage({
    required int orderId,
    required Map<String, dynamic> messagePayload,
  }) async {
    try {
      final chatResponse = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.getAllChats}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          "domain_name": PrimaryConfigData.domainName,
          "user_id": PrimaryConfigData.userId,
          "extras": {
            "find": {"order_id": orderId}
          }
        }),
      );

      List<dynamic> existingChats = [];
      bool chatExists = false;

      if (chatResponse.statusCode == 200 || chatResponse.statusCode == 201) {
        final data = jsonDecode(chatResponse.body)['result']['data'];
        if (data != null && data.isNotEmpty) {
          chatExists = true;
          existingChats = data[0]['group_chat'] ?? [];
        }
      }

      int nextMessageId = 1;
      if (existingChats.isNotEmpty) {
        final ids =
            existingChats.map((chat) => chat['message_id'] as int).toList();
        ids.sort();
        nextMessageId = ids.last + 1;
      }

      messagePayload['message_id'] = nextMessageId;
      messagePayload['timestamp'] = DateTime.now().toIso8601String();

      if (!chatExists) {
        final createPayload = {
          "chat_creation": {
            "order_id": orderId,
            "group_chat": [messagePayload],
          }
        };

        return await http.post(
          Uri.parse(
              "${PrimaryConfigData.domainName}:${ApiEndPoints.createChat}"),
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode({
            "domain_name": PrimaryConfigData.domainName,
            "user_id": PrimaryConfigData.userId,
            "payload": createPayload
          }),
        );
      } else {
        final updatedChatList = [...existingChats, messagePayload];

        final updatePayload = {
          "chat_creation": {
            "group_chat": updatedChatList,
          }
        };

        return await http.post(
          Uri.parse(
              "${PrimaryConfigData.domainName}:${ApiEndPoints.updateChat}"),
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode({
            "domain_name": PrimaryConfigData.domainName,
            "user_id": PrimaryConfigData.userId,
            "payload": updatePayload,
            "extras": {
              "find": {"order_id": orderId}
            }
          }),
        );
      }
    } catch (e) {
      print("Group chat send error: $e");
      rethrow;
    }
  }

  Future<http.Response> sendTalentGroupMessage({
    required int orderId,
    required String message,
    required int talentId,
    required String talentName,
    String? senderImage,
  }) async {
    final payload = {
      "sender_name": talentName,
      "sender_image": senderImage ?? "",
      "product_id": talentId,
      "message": message,
      "type": "text",
    };
    return _sendGroupChatMessage(orderId: orderId, messagePayload: payload);
  }

  Future<http.Response> sendTalentGroupImage({
    required int orderId,
    required String imageUrl,
    required int talentId,
    required String talentName,
    String? senderImage,
  }) async {
    final payload = {
      "sender_name": talentName,
      "sender_image": senderImage ?? "",
      "product_id": talentId,
      "image_url": imageUrl,
      "type": "image",
    };
    return _sendGroupChatMessage(orderId: orderId, messagePayload: payload);
  }

  Future<http.Response> sendPRGroupMessage({
    required int orderId,
    required String message,
    required int prId,
    required String prName,
    String? senderImage,
  }) async {
    final payload = {
      "sender_name": prName,
      "sender_image": senderImage ?? "",
      "publicrelation_id": prId,
      "message": message,
      "type": "text",
    };
    return _sendGroupChatMessage(orderId: orderId, messagePayload: payload);
  }

  Future<http.Response> sendPRGroupImage({
    required int orderId,
    required String imageUrl,
    required int prId,
    required String prName,
    String? senderImage,
  }) async {
    final payload = {
      "sender_name": prName,
      "sender_image": senderImage ?? "",
      "publicrelation_id": prId,
      "image_url": imageUrl,
      "type": "image",
    };
    return _sendGroupChatMessage(orderId: orderId, messagePayload: payload);
  }

  Future<http.Response> sendCustomerGroupMessage({
    required int orderId,
    required String message,
    required int customerId,
    required String customerName,
  }) async {
    final payload = {
      "sender_name": customerName,
      "id": customerId,
      "type": "text",
      "message": message,
      //Multi Text and Image
      // "image_url": "",
    };
    return _sendGroupChatMessage(orderId: orderId, messagePayload: payload);
  }

  Future<http.Response> sendCustomerGroupImageMessage({
    required int orderId,
    required String imageUrl,
    required int customerId,
    required String customerName,
  }) async {
    final payload = {
      "sender_name": customerName,
      "id": customerId,
      "type": "image",
      //Multi Text and Image
      //"message": "",
      "image_url": imageUrl,
    };
    return _sendGroupChatMessage(orderId: orderId, messagePayload: payload);
  }
}
