import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_talent/utils/event_dedupe_utils.dart';

void main() {
  group('dedupeTalentsById', () {
    test('removes duplicate talent entries across int and string ids', () {
      final result = dedupeTalentsById([
        {'id': 101, 'name': 'Asha'},
        {'id': '101', 'name': 'Asha duplicate'},
        {'id': 202, 'name': 'Vikram'},
        {'product_id': 202, 'name': 'Vikram duplicate'},
        {'id': 303, 'name': 'Meera'},
      ]);

      expect(result.length, 3);
      expect(result.map((t) => t['name']).toList(), ['Asha', 'Vikram', 'Meera']);
    });
  });

  group('dedupeOrderRows', () {
    test('collapses duplicate orders for the same event and talent to latest id',
        () {
      final result = dedupeOrderRows([
        {
          'id': 10,
          'event_id': 500,
          'talent_id': 77,
          'status': 'Requested',
        },
        {
          'id': '12',
          'event_id': '500',
          'talent_id': '77',
          'status': 'Interested',
        },
        {
          'id': 11,
          'event_id': 501,
          'talent_id': 77,
          'status': 'Requested',
        },
      ]);

      expect(result.length, 2);
      expect(result[0]['id'], '12');
      expect(result[0]['status'], 'Interested');
      expect(result[1]['event_id'], 501);
    });

    test('uses defaultTalentId when order rows omit talent_id', () {
      final result = dedupeOrderRows(
        [
          {'id': 1, 'event_id': 99, 'status': 'Requested'},
          {'id': 2, 'event_id': 99, 'status': 'Confirmed'},
        ],
        defaultTalentId: 42,
      );

      expect(result.length, 1);
      expect(result.single['id'], 2);
      expect(result.single['status'], 'Confirmed');
    });

    test('deduplicates by order id when event_id is missing', () {
      final result = dedupeOrderRows([
        {'id': 55, 'user_event_name': 'Show A'},
        {'id': 55, 'user_event_name': 'Show A'},
        {'id': 56, 'user_event_name': 'Show B'},
      ]);

      expect(result.length, 2);
      expect(result.map((o) => o['id']).toList(), [55, 56]);
    });
  });

  group('parseAndDedupeCustomerEvents', () {
    test('merges duplicate grouped event entries with matching event_id', () {
      final apiResult = {
        'events': [
          {
            'event_id': 100,
            'events': [
              {
                'id': 1,
                'event_id': 100,
                'talent_id': 10,
                'user_event_name': 'Launch Night',
                'status': 'Requested',
              },
            ],
          },
          {
            'event_id': '100',
            'events': [
              {
                'id': 2,
                'event_id': '100',
                'talent_id': 10,
                'user_event_name': 'Launch Night',
                'status': 'Interested',
              },
              {
                'id': 3,
                'event_id': 100,
                'talent_id': 20,
                'user_event_name': 'Launch Night',
                'status': 'Requested',
              },
            ],
          },
          {
            'event_id': 200,
            'events': [
              {
                'id': 4,
                'event_id': 200,
                'talent_id': 10,
                'user_event_name': 'Annual Gala',
                'status': 'Requested',
              },
            ],
          },
        ],
      };

      final events = parseAndDedupeCustomerEvents(apiResult);
      expect(events.length, 2);

      final launchNight = events.firstWhere(
        (e) => e['event_data']['user_event_name'] == 'Launch Night',
      );
      final talents =
          (launchNight['talents'] as List).cast<Map<String, dynamic>>();
      expect(talents.length, 2);
      expect(
        talents.firstWhere((t) => parseEventIntId(t['talent_id']) == 10)['id'],
        2,
      );
      expect(
        talents.firstWhere((t) => parseEventIntId(t['talent_id']) == 20)['id'],
        3,
      );
    });

    test('handles legacy flat list with string event_id and duplicates', () {
      final apiResult = {
        'data': [
          {
            'id': 10,
            'event_id': '77',
            'talent_id': 5,
            'user_event_name': 'Wedding Reception',
            'status': 'Requested',
          },
          {
            'id': 11,
            'event_id': 77,
            'talent_id': 5,
            'user_event_name': 'Wedding Reception',
            'status': 'Confirmed',
          },
          {
            'id': 12,
            'event_id': 77,
            'talent_id': 6,
            'user_event_name': 'Wedding Reception',
            'status': 'Requested',
          },
        ],
      };

      final events = parseAndDedupeCustomerEvents(apiResult);
      expect(events.length, 1);
      final talents =
          (events.single['talents'] as List).cast<Map<String, dynamic>>();
      expect(talents.length, 2);
      expect(talents.first['status'], 'Confirmed');
    });
  });
}
