import 'dart:convert';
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

      final newMessage = {
        "message_id": nextMessageId,
        senderKey: senderId,
        "sender_type": senderType, // 'talent', 'pr', or 'customer'
        "chat_type":
            chatType, // 'customer_talent', 'customer_pr', or 'talent_pr'
        "is_private_chat":
            isPrivateChat, // Boolean flag for private PR-Talent chat
        if (message != null) "message": message,
        if (imageUrl != null) "image_url": imageUrl,
        "type": imageUrl != null ? "image" : "text",
        "timestamp": DateTime.now().toIso8601String(),
        "sender_name": senderName, // Name of the sender
        "sender_image": senderImage ?? "", // image of the sender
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

        print('========================================');
        print('CREATE INDIVIDUAL CHAT - REQUEST PAYLOAD:');
        print(
            'URL: ${PrimaryConfigData.domainName}:${ApiEndPoints.createChat}');
        print('Order ID: $orderId');
        print('Message Payload: ${jsonEncode(newMessage)}');
        print('Sender Key: $senderKey, Sender ID: $senderId');
        print('Chat Type: $chatType');
        print('Is Private Chat: $isPrivateChat');
        print('========================================');

        return await http.post(
          Uri.parse(
              "${PrimaryConfigData.domainName}:${ApiEndPoints.createChat}"),
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode(requestBody),
        );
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

        print('========================================');
        print('UPDATE INDIVIDUAL CHAT - REQUEST PAYLOAD:');
        print(
            'URL: ${PrimaryConfigData.domainName}:${ApiEndPoints.updateChat}');
        print('Order ID: $orderId');
        print('New Message Payload: ${jsonEncode(newMessage)}');
        print('Total Messages: ${updatedChatList.length}');
        print('Full Request: ${jsonEncode(requestBody)}');
        print('Sender Key: $senderKey, Sender ID: $senderId');
        print('Chat Type: $chatType');
        print('Is Private Chat: $isPrivateChat');
        print('========================================');

        return await http.post(
          Uri.parse(
              "${PrimaryConfigData.domainName}:${ApiEndPoints.updateChat}"),
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode(requestBody),
        );
      }
    } catch (e) {
      print("Chat send error: $e");
      rethrow;
    }
  }

  Future<http.Response> sendTalentChatMessage({
    required int orderId,
    required String message,
    required int talentId,
    required String talentName,
    required String chatType, // 'customer_talent' or 'talent_pr'
    required bool isPrivateChat, // Whether this is a private PR-Talent chat
    String? senderImage,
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
    required String message,
    required int prId,
    required String prName,
    required String chatType, // 'customer_pr' or 'talent_pr'
    required bool isPrivateChat, // Whether this is a private PR-Talent chat
    String? senderImage,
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
    required String message,
    required int customerId,
    required String customerName,
    required String chatType, // 'customer_talent' or 'customer_pr'
    bool isPrivateChat = false, // Customer messages are never private
    String? senderImage,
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
    // Note: chatType and isPrivateChat are used for client-side filtering
    // The API returns all chats for the order_id, we filter by chat_type and is_private_chat on client side
    final body = <String, dynamic>{
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": <String, dynamic>{"order_id": orderId}
      }
    };

    return await http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.getAllChats}"),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: jsonEncode(body),
    );
  }

  /// Fetch all chat histories for a customer by customer ID
  Future<http.Response> fetchAllChatsByCustomerId(int customerId) async {
    return await http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.getAllChats}"),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: jsonEncode({
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"id": customerId}
        }
      }),
    );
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

  Future<http.Response> fetchChatByOrderId(int orderId) async {
    return await http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.getAllChats}"),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: jsonEncode({
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"order_id": orderId}
        }
      }),
    );
  }
}
