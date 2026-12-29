import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Captures the JSON body of every push request the service sends.
Future<List<Map<String, dynamic>>> _capture(Future<void> Function() send) async {
  final bodies = <Map<String, dynamic>>[];
  final client = MockClient((request) async {
    bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
    return http.Response('{"success":1}', 200);
  });
  await http.runWithClient(send, () => client);
  return bodies;
}

void main() {
  group('pushes to the audition creator (organization)', () {
    Future<void> talentResponse(String status) =>
        AuditionNotificationService.sendAuditionTalentResponseToCreator(
          creatorId: 42,
          status: status,
          talentName: 'Asha',
          talentProductId: 101,
          auditionId: 7,
          roleTitle: 'Lead Singer',
        );

    test('talent accepted: looks up the org as a customer and says accepted',
        () async {
      final sent = await _capture(() => talentResponse('accepted'));

      expect(sent, hasLength(1));
      final extras = sent.single['extras'] as Map<String, dynamic>;
      final payload = extras['payload'] as Map<String, dynamic>;

      expect(extras['find'], {'id': 42});
      // `talent` here made the backend resolve the wrong recipient.
      expect(payload['type'], 'customer');
      expect(payload['notification_type'], 'audition_talent_response');
      expect(payload['talent_response_status'], 'accepted');
      expect(payload['title'], 'Talent accepted audition');
      expect(payload['body'], contains('Asha has accepted your audition'));
      expect(payload['order_id'], '7');
      expect(payload['event_id'], '7');
      expect(payload['user_event_name'], 'Lead Singer');
    });

    test('talent denied: same recipient, declined wording', () async {
      final sent = await _capture(() => talentResponse('denied'));

      final payload = (sent.single['extras'] as Map)['payload'] as Map;
      expect(payload['type'], 'customer');
      expect(payload['talent_response_status'], 'denied');
      expect(payload['title'], 'Talent declined audition');
      expect(payload['body'], contains('has declined your audition'));
    });

    test('every creator-bound push targets a customer id', () async {
      final sent = await _capture(() async {
        await talentResponse('accepted');
        await AuditionNotificationService.sendAuditionSlotChosenToCreator(
          creatorId: 42,
          talentName: 'Asha',
          talentProductId: 101,
          auditionId: 7,
          roleTitle: 'Lead Singer',
          slotLabel: '12 Nov, 10 AM',
        );
      });

      expect(sent, hasLength(2));
      for (final body in sent) {
        final extras = body['extras'] as Map<String, dynamic>;
        expect(extras['find'], {'id': 42});
        expect((extras['payload'] as Map)['type'], 'customer');
      }
    });
  });
}
