import 'package:flutter_test/flutter_test.dart';

// Test the logic of grouping chat notifications for a single user/conversation into a single banner.
void main() {
  group('Chat notification grouping and ID stability tests', () {
    String getChatConversationKey(Map<String, dynamic>? data, String fallbackTitle) {
      final senderName =
          (data?['sender_name'] ?? data?['title'] ?? fallbackTitle).toString().trim();
      final orderId = (data?['order_id'] ?? '').toString().trim();
      final chatType = (data?['chat_type'] ?? '').toString().trim();

      if (orderId.isNotEmpty && senderName.isNotEmpty) {
        return 'chat_${orderId}_${chatType.isNotEmpty ? chatType : 'chat'}_$senderName';
      } else if (orderId.isNotEmpty) {
        return 'chat_$orderId';
      } else if (senderName.isNotEmpty) {
        return 'chat_$senderName';
      }
      return 'chat_general';
    }

    int getChatNotificationId(String conversationKey) {
      return conversationKey.hashCode.abs() % 1000000;
    }

    test('Multiple messages from one user in an order generate the same notification ID for a single banner', () {
      final message1 = {
        'notification_type': 'chat',
        'order_id': '101',
        'chat_type': 'talent_pr',
        'sender_name': 'John Doe',
        'message': 'Hello there',
      };

      final message2 = {
        'notification_type': 'chat',
        'order_id': '101',
        'chat_type': 'talent_pr',
        'sender_name': 'John Doe',
        'message': 'Are you free for a call?',
      };

      final message3 = {
        'notification_type': 'chat',
        'order_id': '101',
        'chat_type': 'talent_pr',
        'sender_name': 'John Doe',
        'message': 'Please respond ASAP',
      };

      final key1 = getChatConversationKey(message1, 'John Doe');
      final key2 = getChatConversationKey(message2, 'John Doe');
      final key3 = getChatConversationKey(message3, 'John Doe');

      expect(key1, equals(key2));
      expect(key2, equals(key3));

      final id1 = getChatNotificationId(key1);
      final id2 = getChatNotificationId(key2);
      final id3 = getChatNotificationId(key3);

      expect(id1, equals(id2));
      expect(id2, equals(id3));
    });

    test('Messages from different users generate distinct conversation keys and notification IDs', () {
      final userA = {
        'notification_type': 'chat',
        'order_id': '101',
        'chat_type': 'group',
        'sender_name': 'Alice',
        'message': 'Hi everyone',
      };

      final userB = {
        'notification_type': 'chat',
        'order_id': '101',
        'chat_type': 'group',
        'sender_name': 'Bob',
        'message': 'Hey Alice!',
      };

      final keyA = getChatConversationKey(userA, 'Alice');
      final keyB = getChatConversationKey(userB, 'Bob');

      expect(keyA, isNot(equals(keyB)));

      final idA = getChatNotificationId(keyA);
      final idB = getChatNotificationId(keyB);

      expect(idA, isNot(equals(idB)));
    });

    test('Message history buffer limits to 20 messages per conversation', () {
      final buffer = <String>[];
      for (int i = 0; i < 25; i++) {
        buffer.add('Message $i');
        if (buffer.length > 20) {
          buffer.removeRange(0, buffer.length - 20);
        }
      }

      expect(buffer.length, equals(20));
      expect(buffer.first, equals('Message 5'));
      expect(buffer.last, equals('Message 24'));
    });
  });
}

