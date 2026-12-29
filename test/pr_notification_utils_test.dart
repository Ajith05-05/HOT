import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/utils/pr_notification_utils.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('pr_notification_utils', () {
    test('isTalentLinkedToPr matches int, string, and map id formats', () {
      expect(
        isTalentLinkedToPr({
          'my_talents': [
            {'talent_id': 101},
          ],
        }, 101),
        isTrue,
      );
      expect(
        isTalentLinkedToPr({
          'my_talents': [
            {'product_id': '202'},
          ],
        }, 202),
        isTrue,
      );
      expect(
        isTalentLinkedToPr({
          'my_talents': [
            {'id': 303},
          ],
        }, 303),
        isTrue,
      );
      expect(
        isTalentLinkedToPr({
          'my_talents': [404, '505'],
        }, 505),
        isTrue,
      );
      expect(
        isTalentLinkedToPr({
          'my_talents': [
            {'talent_id': 999},
          ],
        }, 101),
        isFalse,
      );
    });

    test(
      'resolvePrTargetsForOrder finds talent-linked PRs even when order has no pr_details',
      () {
        final targets = resolvePrTargetsForOrder(
          {
            'id': 88,
            'talent_id': 101,
            'pr_details': [],
            'publicrelation_id': null,
          },
          allPrUsers: [
            {
              'id': 500,
              'publicrelation_id': 12,
              'my_talents': [
                {'talent_id': 101},
              ],
            },
            {
              'id': 501,
              'publicrelation_id': 13,
              'my_talents': [
                {'talent_id': 999},
              ],
            },
          ],
        );

        expect(targets, hasLength(1));
        expect(targets.single.publicRelationId, 12);
        expect(targets.single.customerId, 500);
      },
    );

    test(
      'resolvePrTargetsForOrder deduplicates PR present in both order and my_talents',
      () {
        final targets = resolvePrTargetsForOrder(
          {
            'id': 89,
            'talent_id': 101,
            'publicrelation_id': 12,
            'pr_details': [
              {'id': 12, 'status': 'accept'},
              {'id': 500, 'status': 'requested'},
            ],
          },
          allPrUsers: [
            {
              'id': 500,
              'publicrelation_id': 12,
              'my_talents': [
                {'talent_id': 101},
              ],
            },
          ],
        );

        expect(targets, hasLength(1));
        expect(targets.single.publicRelationId, 12);
        expect(targets.single.customerId, 500);
      },
    );

    test('resolveOrderStatusKey prefers system_label over status', () {
      expect(
        resolveOrderStatusKey({
          'system_label': ' Interested ',
          'status': 'Custom Label',
        }),
        'interested',
      );
      expect(
        resolveOrderStatusKey({
          'system_label': '',
          'status': 'Payment Requested',
        }),
        'payment requested',
      );
    });

    test('extractEventNotificationDetails and body include event details', () {
      final details = extractEventNotificationDetails({
        'event_date': '2026-12-30',
        'customer_name': 'Ravi',
        'forms': [
          {
            'event_time': '7:00 PM',
            'event_location': {
              'address': '12 Anna Salai',
              'city': 'Chennai',
              'state': 'TN',
            },
          },
        ],
      });

      expect(details.eventDate, '2026-12-30');
      expect(details.eventTime, '7:00 PM');
      expect(details.eventCity, 'Chennai');
      expect(details.customerName, 'Ravi');
      expect(details.eventAddress, '12 Anna Salai, Chennai, TN');

      final body = buildPrOrderStatusNotificationBody(
        actor: 'Asha',
        eventName: 'Launch Night',
        isAccepted: true,
        eventDate: details.eventDate,
        eventTime: details.eventTime,
        eventCity: details.eventCity,
        customerName: details.customerName,
      );
      expect(body, contains('Asha is interested in Launch Night'));
      expect(body, contains('2026-12-30'));
      expect(body, contains('7:00 PM'));
      expect(body, contains('Chennai'));
      expect(body, contains('Client: Ravi'));
    });

    test('isOrderAssignedToPr checks both prId and prUserId and ignores denied',
        () {
      expect(
        isOrderAssignedToPr(
          {
            'pr_details': [
              {'id': 500, 'status': 'accept'},
            ],
          },
          prId: 12,
          prUserId: 500,
        ),
        isTrue,
      );
      expect(
        isOrderAssignedToPr(
          {
            'pr_details': [
              {'id': 12, 'status': 'denied'},
            ],
          },
          prId: 12,
          prUserId: 500,
        ),
        isFalse,
      );
    });
  });

  group('EventNotificationService.notifyPrsForTalentOrderStatus', () {
    test(
      'notifies talent-linked PR with event details when order has no pr_details',
      () async {
        final sentNotifications = <Map<String, dynamic>>[];

        final client = MockClient((request) async {
          if (request.url.path.contains('customer/getall')) {
            return http.Response(
              jsonEncode({
                'success': 1,
                'result': {
                  'data': [
                    {
                      'id': 500,
                      'publicrelation_id': 12,
                      'business_type': 'pr',
                      'my_talents': [
                        {'talent_id': 101},
                      ],
                    },
                  ],
                },
              }),
              200,
            );
          }

          if (request.url.path.contains('notification/individualchat')) {
            sentNotifications.add(
              jsonDecode(request.body) as Map<String, dynamic>,
            );
            return http.Response('{"success":1}', 200);
          }

          return http.Response('{"success":0}', 404);
        });

        await http.runWithClient(
          () => EventNotificationService.notifyPrsForTalentOrderStatus(
            order: {
              'id': 88,
              'event_id': 42,
              'talent_id': 101,
              'user_event_name': 'Launch Night',
              'event_date': '2026-12-30',
              'customer_name': 'Ravi',
              'forms': [
                {
                  'event_time': '7:00 PM',
                  'event_location': {'city': 'Chennai', 'state': 'TN'},
                },
              ],
            },
            orderId: 88,
            eventId: 42,
            eventName: 'Launch Night',
            isAccepted: true,
            talentProductId: 101,
            senderName: 'Asha',
          ),
          () => client,
        );

        expect(sentNotifications, hasLength(1));
        final extras = sentNotifications.single['extras'] as Map<String, dynamic>;
        final find = extras['find'] as Map<String, dynamic>;
        final payload = extras['payload'] as Map<String, dynamic>;

        expect(find, {'id': 500});
        expect(payload['type'], 'pr');
        expect(payload['notification_type'], 'order_request_accepted');
        expect(payload['order_id'], '88');
        expect(payload['event_id'], '42');
        expect(payload['talent_product_id'], '101');
        expect(payload['event_date'], '2026-12-30');
        expect(payload['event_time'], '7:00 PM');
        expect(payload['event_city'], 'Chennai');
        expect(payload['customer_name'], 'Ravi');
        expect(payload['body'], contains('2026-12-30'));
        expect(payload['body'], contains('Chennai'));
      },
    );
  });
}
