import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Chat message deletion and UI tests', () {
    test('User can select both sent and received messages to delete on their own side', () {
      final messages = [
        {'id': 1, 'message': 'Hello from me (sent)', 'isSent': true},
        {'id': 2, 'message': 'Hello from other (received)', 'isSent': false},
        {'id': 3, 'message': 'How are you? (sent)', 'isSent': true},
      ];

      final selectedIndices = <int>{};
      void toggleSelection(int index) {
        if (selectedIndices.contains(index)) {
          selectedIndices.remove(index);
        } else {
          selectedIndices.add(index);
        }
      }

      // User selects both sent and received messages
      toggleSelection(0);
      toggleSelection(1);
      expect(selectedIndices, equals({0, 1}));
    });

    test('Sent messages are deleted from backend, received messages are hidden locally', () {
      final messages = [
        {'id': 101, 'message': 'My message', 'isSent': true, 'timestamp': '2026-09-07T10:00:00Z'},
        {'id': 102, 'message': 'Their message', 'isSent': false, 'timestamp': '2026-09-07T10:01:00Z'},
      ];

      final mySentToDeleteFromBackend = <int>[];
      final receivedToHideLocally = <int>[];

      for (final msg in messages) {
        if (msg['isSent'] == true) {
          mySentToDeleteFromBackend.add(msg['id'] as int);
        } else {
          receivedToHideLocally.add(msg['id'] as int);
        }
      }

      // 1. My message deleted from backend
      expect(mySentToDeleteFromBackend, contains(101));

      // 2. Their message is NOT deleted from backend, only hidden locally
      expect(mySentToDeleteFromBackend, isNot(contains(102)));
      expect(receivedToHideLocally, contains(102));

      // 3. Backend database simulation:
      final backendDatabase = [
        {'id': 101, 'message': 'My message'},
        {'id': 102, 'message': 'Their message'},
      ];

      final updatedBackend = backendDatabase
          .where((chat) => !mySentToDeleteFromBackend.contains(chat['id']))
          .toList();

      // On backend, their message (102) is still present!
      expect(updatedBackend.map((c) => c['id']), equals([102]));

      // On my device, both are filtered out:
      final myDeviceFiltered = updatedBackend
          .where((chat) => !receivedToHideLocally.contains(chat['id']))
          .toList();
      expect(myDeviceFiltered, isEmpty);

      // On other person device (where receivedToHideLocally does not apply):
      // Their message 102 is still visible!
      expect(updatedBackend, hasLength(1));
      expect(updatedBackend.first['id'], equals(102));
    });
  });
}
