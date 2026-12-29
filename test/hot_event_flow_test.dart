/// House of Talent — event flow test catalog.
///
/// Source of truth for what each role must do after an event is created.
/// Expected results are derived from the current Flutter app (not a live
/// backend E2E run). Run:
///
///   flutter test test/hot_event_flow_test.dart
///
/// Two products:
///   private_booking  — customer books talent(s) (orders / work requests)
///   org_public       — organization publishes a concert / ticketed event
library;

import 'package:flutter_test/flutter_test.dart';

enum HotFlow { privateBooking, orgPublic }

enum HotActor { customer, talent, pr, organization }

class HotEventFlowCase {
  const HotEventFlowCase({
    required this.id,
    required this.flow,
    required this.actor,
    required this.phase,
    required this.preconditions,
    required this.action,
    required this.expectedResult,
    required this.source,
  });

  final String id;
  final HotFlow flow;
  final HotActor actor;
  final String phase;
  final String preconditions;
  final String action;
  final String expectedResult;
  final String source;

  String get actorLabel => switch (actor) {
        HotActor.customer => 'Customer',
        HotActor.talent => 'Talent',
        HotActor.pr => 'PR',
        HotActor.organization => 'Organization',
      };

  String get flowLabel => switch (flow) {
        HotFlow.privateBooking => 'Private talent booking',
        HotFlow.orgPublic => 'Org public / ticketed event',
      };
}

/// Full catalog. Result column = expected app behavior from current code.
const List<HotEventFlowCase> hotEventFlowCatalog = [
  // ---------------------------------------------------------------------------
  // PRIVATE BOOKING — Customer creates the event
  // ---------------------------------------------------------------------------
  HotEventFlowCase(
    id: 'HOT-C-01',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'Gate',
    preconditions: 'Logged in as customer; subscription missing or expired.',
    action: 'Open Create Event (FAB / Events).',
    expectedResult:
        'SnackBar "Please upgrade to create events"; navigates to ChoosePlanScreen. Event is not created.',
    source: 'create_event_step1_screen.dart, events_screen.dart',
  ),
  HotEventFlowCase(
    id: 'HOT-C-02',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'Gate',
    preconditions: 'Active subscription plan.',
    action: 'Review event guidelines and tap Agree, then Create Event.',
    expectedResult:
        'CreateEventStep1Screen opens. Customer can start the 3-step form.',
    source: 'events_screen.dart',

    /// pass
  ),
  HotEventFlowCase(
    id: 'HOT-C-03',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'Create Step 1',
    preconditions: 'On CreateEventStep1Screen with valid plan.',
    action:
        'Choose event type/category, event name, date, time slot (Morning/Afternoon/Evening/Night). Continue.',
    expectedResult:
        'Step 2 opens with eventType, eventID, name, date, time. Date is required (no default).',
    source: 'create_event_step1_screen.dart',

    /// pass
  ),
  HotEventFlowCase(
    id: 'HOT-C-04',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'Create Step 2',
    preconditions: 'Step 1 completed.',
    action: 'Enter address, city, state, zip, about the event. Continue.',
    expectedResult: 'Step 3 opens (talent category + budget filter).',
    source: 'create_event_step2_screen.dart',

    /// pass
  ),
  HotEventFlowCase(
    id: 'HOT-C-05',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'Create Step 3',
    preconditions: 'Step 2 completed; not Book Now from a talent profile.',
    action: 'Pick talent categories and max price. Continue.',
    expectedResult:
        'EventServices.filterTalentsSimplified runs; TalentSelectionScreen lists matching talents.',
    source: 'event_flow_helpers.dart filterTalents',
    // Need to whether the talent is listed
  ),
  HotEventFlowCase(
    id: 'HOT-C-06',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'Create (Book Now)',
    preconditions:
        'preSelectedTalentIdProvider set from talent profile Book Now.',
    action: 'Complete steps 1–3 with that talent pre-selected.',
    expectedResult:
        'If no extra categories, only that talent is listed. If extra categories, filter list plus pre-selected talent inserted at top if missing.',
    source: 'event_flow_helpers.dart filterTalents fromBookNow',
  ),
  HotEventFlowCase(
    id: 'HOT-C-07',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'Talent selection',
    preconditions: 'TalentSelectionScreen with one or more talents.',
    action: 'Select one or more talents and continue to review.',
    expectedResult:
        'ReviewEventDetailsScreen. Multiple talents set along_multiple_celebrity = true on submit.',
    source: 'talent_selection_screen.dart, event_flow_helpers.dart',
    // Need to check whether the crt talent is listed
  ),
  HotEventFlowCase(
    id: 'HOT-C-08',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'Submit',
    preconditions: 'Review screen; user logged in (id, name, phone in Hive).',
    action: 'Submit event request.',
    expectedResult:
        'Order status flow loaded; EventServices.submitEvent succeeds; EventRequestSuccessScreen. Each selected talent gets an order at status Requested with selected_talent_prices.',
    source: 'event_flow_helpers.dart submitEventRequest',
    //pass
  ),
  HotEventFlowCase(
    id: 'HOT-C-09',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'After create — notify',
    preconditions: 'submitEvent returned created event id.',
    action: 'System sends notifications (automatic).',
    expectedResult:
        'Each selected talent: "New Event Request" / "You have received a new event request for {eventName}".',
    source: 'event_flow_helpers.dart _sendEventCreatedNotifications',
    // need to check notification
  ),
  HotEventFlowCase(
    id: 'HOT-C-10',
    flow: HotFlow.privateBooking,
    actor: HotActor.pr,
    phase: 'After create — notify',
    preconditions: 'A PR user has the selected talent in my_talents.',
    action: 'System resolves PR–talent pairs and notifies (automatic).',
    expectedResult:
        'Matching PRs receive the same "New event request" notification even before they are assigned on the order.',
    source:
        'event_flow_helpers.dart _resolvePrTalentPairsForEventNotifications',
    // need to check pr side  notification
  ),
  HotEventFlowCase(
    id: 'HOT-C-11',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'List / detail',
    preconditions: 'Event created.',
    action: 'Open Events list and event detail.',
    expectedResult:
        'Event visible. Detail tabs: Interested, Pending, Rejected. Talents start in Pending until they respond.',
    source: 'events_screen.dart, event_detail_screen.dart',
    // pass
  ),
  HotEventFlowCase(
    id: 'HOT-C-12',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'Chat / pay (before initiate)',
    preconditions: 'Talent has not initiated payment; status not Confirmed.',
    action: 'Open chat with talent.',
    expectedResult:
        'Pay Now is not shown. Customer sees "Payment Not Yet Initiated" (disabled).',
    source: 'chat_screen.dart _buildPaymentButton',
    //pass
  ),
  HotEventFlowCase(
    id: 'HOT-C-13',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'Pay',
    preconditions:
        'Talent set payment_initiated and status Payment Requested; payNeed true.',
    action: 'Tap Pay Now and complete payment web flow.',
    expectedResult:
        'Customer pays 10% platform fee now (GST 18% on final amount, exclusive of base). On success: status Confirmed; paid chat message; then event location message.',
    source: 'chat_screen.dart Pay Now, _sendEventLocationMessage',
    //pass
  ),
  HotEventFlowCase(
    id: 'HOT-C-14',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'Reschedule',
    preconditions: 'Talent submitted rescheduled_event with status pending.',
    action: 'On event detail, Accept or Decline the new date.',
    expectedResult:
        'Accept/Decline updates rescheduled_event. Interested orders move to Requested (Pending tab). Confirmed orders stay Confirmed. Accepted date is written to event_date.',
    source: 'event_detail_screen.dart, event_date_utils.dart',
    //Need some calrification
  ),
  HotEventFlowCase(
    id: 'HOT-C-15',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'After event',
    preconditions: 'Event day has ended; talent was confirmed/interested.',
    action: 'Tap Review on talent card (Review Talent). Optional camera photo.',
    expectedResult:
        'customer_review saved. Photo is camera-only, stamped (time + HOT logo), optional — Submit is not blocked without photo.',
    source: 'review_talent_screen.dart, review_photo_stamp.dart',
    //pass
  ),

  // ---------------------------------------------------------------------------
  // PRIVATE BOOKING — Talent duties after the event exists
  // ---------------------------------------------------------------------------
  HotEventFlowCase(
    id: 'HOT-T-01',
    flow: HotFlow.privateBooking,
    actor: HotActor.talent,
    phase: 'Receive request',
    preconditions: 'Customer submitted event including this talent.',
    action: 'Open Work requests / work request detail.',
    expectedResult:
        'Order appears with system_label Requested. Notification "New event request" received.',
    source: 'talent_work_screen.dart, work_request_detail_screen.dart',
    // need to check notification
  ),
  HotEventFlowCase(
    id: 'HOT-T-02',
    flow: HotFlow.privateBooking,
    actor: HotActor.talent,
    phase: 'Accept',
    preconditions: 'Status is Requested.',
    action: 'Tap Interested.',
    expectedResult:
        'Order status becomes Interested. Customer sees this talent under Interested tab. Chat / Find PR become available per status rules.',
    source: 'work_request_detail_screen.dart _updateOrderStatus(true)',
    //pass
  ),
  HotEventFlowCase(
    id: 'HOT-T-03',
    flow: HotFlow.privateBooking,
    actor: HotActor.talent,
    phase: 'Reject',
    preconditions: 'Status is Requested.',
    action:
        'Tap Not Interested; pick reason (date_not_suitable, location_far, or other).',
    expectedResult:
        'Status becomes Not Interested. Customer sees talent under Rejected. Find PR is hidden.',
    source: 'work_request_detail_screen.dart _showRejectReasonSheet',
    //pass
  ),
  HotEventFlowCase(
    id: 'HOT-T-04',
    flow: HotFlow.privateBooking,
    actor: HotActor.talent,
    phase: 'Chat',
    preconditions: 'Status Interested or later (not Requested-only reject).',
    action: 'Open chat with customer.',
    expectedResult:
        'customer_talent chat. Talent can message; can Initiate Payment until Payment Requested/Confirmed.',
    source: 'chat_screen.dart',
    // pass
  ),
  HotEventFlowCase(
    id: 'HOT-T-05',
    flow: HotFlow.privateBooking,
    actor: HotActor.talent,
    phase: 'Find PR',
    preconditions:
        'Logged in as talent; status not Not Interested / Event Completed; publicrelation_id empty.',
    action: 'Tap Find a New PR and assign a PR.',
    expectedResult:
        'Order gets publicrelation_id. Find PR UI hides. Assigned PR can open this work.',
    source:
        'work_request_detail_screen.dart _shouldShowFindPR, TalentFindNewPrScreen',
    //pending
  ),
  HotEventFlowCase(
    id: 'HOT-T-06',
    flow: HotFlow.privateBooking,
    actor: HotActor.talent,
    phase: 'Initiate payment',
    preconditions: 'Status Interested (not Payment Requested / Confirmed).',
    action:
        'Tap Initiate Payment → Confirm & Request Advance (optional discount).',
    expectedResult:
        'Does not charge the card. Sets payment_initiated=true, updates talent_price, status Payment Requested. Customer then sees Pay Now.',
    source: 'chat_screen.dart, order_services.dart',
    //pass
  ),
  HotEventFlowCase(
    id: 'HOT-T-07',
    flow: HotFlow.privateBooking,
    actor: HotActor.talent,
    phase: 'After payment request',
    preconditions: 'Status Payment Requested.',
    action: 'Open chat payment control.',
    expectedResult:
        'Button is read-only "Payment Initiated". Talent cannot initiate again.',
    source: 'chat_screen.dart talent payment requested branch',
    //pass
  ),
  HotEventFlowCase(
    id: 'HOT-T-08',
    flow: HotFlow.privateBooking,
    actor: HotActor.talent,
    phase: 'After customer pays',
    preconditions: 'Status Confirmed.',
    action: 'Open chat.',
    expectedResult:
        'Shows Paid (read-only). Location already posted to chat after customer pay.',
    source: 'chat_screen.dart',
    // need to check UI
  ),
  HotEventFlowCase(
    id: 'HOT-T-09',
    flow: HotFlow.privateBooking,
    actor: HotActor.talent,
    phase: 'Reschedule',
    preconditions:
        'Event has not ended; rescheduled_event missing, empty, or status pending.',
    action: 'Request a new date.',
    expectedResult:
        'rescheduled_event saved pending. Customer must Accept/Decline. Hidden once event day ended.',
    source:
        'work_request_detail_screen.dart _canShowRescheduleButton, order_services.dart',
  ),
  HotEventFlowCase(
    id: 'HOT-T-10',
    flow: HotFlow.privateBooking,
    actor: HotActor.talent,
    phase: 'After event',
    preconditions: 'Event ended; review_customer_talet not yet submitted.',
    action:
        'Review Customer; camera photo required; optional Upload image shortcut.',
    expectedResult:
        'review_customer_talet saved. Photo camera-only, stamped. After submit, Upload image is hidden.',
    source: 'review_customer_screen.dart, work_request_detail_screen.dart',
  ),

  // ---------------------------------------------------------------------------
  // PRIVATE BOOKING — PR duties
  // ---------------------------------------------------------------------------
  HotEventFlowCase(
    id: 'HOT-P-01',
    flow: HotFlow.privateBooking,
    actor: HotActor.pr,
    phase: 'Awareness',
    preconditions: 'Talent is listed in PR my_talents; customer created event.',
    action: 'Receive push / check notifications.',
    expectedResult:
        'PR is notified of the new event request (even if not yet assigned on the order).',
    source: 'event_flow_helpers.dart PR notification',
    // need to check notification
  ),
  HotEventFlowCase(
    id: 'HOT-P-02',
    flow: HotFlow.privateBooking,
    actor: HotActor.pr,
    phase: 'Work list',
    preconditions: 'Order.publicrelation_id equals this PR.',
    action: 'Open PR Work.',
    expectedResult:
        'Order listed (filters All / upcoming). Detail: PRWorkDetailScreen. Talent must have assigned the PR (HOT-T-05) for the order to attach.',
    source: 'pr_work_screen.dart',
    // pending
  ),
  HotEventFlowCase(
    id: 'HOT-P-03',
    flow: HotFlow.privateBooking,
    actor: HotActor.pr,
    phase: 'Cannot accept/reject',
    preconditions: 'Order still Requested.',
    action: 'PR tries to mark Interested / Not Interested.',
    expectedResult:
        'Accept/Reject is talent-only on WorkRequestDetailScreen. PR does not change Requested → Interested.',
    source: 'work_request_detail_screen.dart vs pr_work_detail_screen.dart',
    // pending
  ),
  HotEventFlowCase(
    id: 'HOT-P-04',
    flow: HotFlow.privateBooking,
    actor: HotActor.pr,
    phase: 'Private talent chat',
    preconditions: 'Assigned on order; open private PR–talent chat.',
    action: 'Message talent; view payment control.',
    expectedResult:
        'isPrivateChat talent_pr thread. PR cannot Initiate Payment. Sees Payment Not Yet Initiated, Payment Initiated, or Paid only.',
    source: 'chat_screen.dart isPrPrivate branch',
    // pass
  ),
  HotEventFlowCase(
    id: 'HOT-P-05',
    flow: HotFlow.privateBooking,
    actor: HotActor.pr,
    phase: 'Customer chat',
    preconditions: 'allow_pr_chat true (default true if field missing).',
    action: 'Chat with customer (customer_pr).',
    expectedResult:
        'PR can message customer. If allow_pr_chat is false, PR chat with customer is blocked.',
    source: 'pr_work_detail_screen.dart, chat_screen.dart',
// pass
  ),
  HotEventFlowCase(
    id: 'HOT-P-06',
    flow: HotFlow.privateBooking,
    actor: HotActor.customer,
    phase: 'Customer sees PR',
    preconditions: 'PR assigned; customer opens talent chat.',
    action: 'View messages.',
    expectedResult:
        'Customer customer_talent window shows both talent and PR messages in one thread.',
    source: 'chat_screen.dart chatType customer_talent',
    // pass
  ),

  // ---------------------------------------------------------------------------
  // PRIVATE BOOKING — Organization does not own this product
  // ---------------------------------------------------------------------------
  HotEventFlowCase(
    id: 'HOT-ORG-00',
    flow: HotFlow.privateBooking,
    actor: HotActor.organization,
    phase: 'Out of scope',
    preconditions: 'Customer private booking created.',
    action: 'Organization user looks for this order in Org Events.',
    expectedResult:
        'Private booking orders do not appear in OrgEventsScreen (that list is creator_id org events). Org has no required action on this flow.',
    source: 'org_events_screen.dart getAllEvents creator_id',
  ),

  // ---------------------------------------------------------------------------
  // ORG PUBLIC / TICKETED EVENT — Organization creates
  // ---------------------------------------------------------------------------
  HotEventFlowCase(
    id: 'HOT-O-01',
    flow: HotFlow.orgPublic,
    actor: HotActor.organization,
    phase: 'Create',
    preconditions: 'Logged in as organization.',
    action:
        'Create event: 8 steps — basics, venue/schedule, talents & activity, ticket categories, seat/zone map, cancellation, publish, review.',
    expectedResult:
        'orgEventProvider.createEvent persists OrgEvent. Success screen. Event listed under Org Events (All / Upcoming / Completed).',
    source: 'create_event_screen.dart, org_events_screen.dart',
  ),
  HotEventFlowCase(
    id: 'HOT-O-02',
    flow: HotFlow.orgPublic,
    actor: HotActor.organization,
    phase: 'After create — notify talents',
    preconditions: 'Event includes talent_details with talent ids.',
    action: 'System notifies tagged talents (automatic).',
    expectedResult:
        'Each tagged talent gets org-event-created notification (org name, event name, activity description). Failures on one talent do not stop others.',
    source: 'org_event_provider.dart sendOrgEventCreatedNotificationToTalent',
  ),
  HotEventFlowCase(
    id: 'HOT-O-03',
    flow: HotFlow.orgPublic,
    actor: HotActor.organization,
    phase: 'Managers',
    preconditions: 'Org event exists.',
    action: 'Assign managers (OrgAssignManagers / My Managers).',
    expectedResult:
        'Managers linked to the org/event so they can operate on behalf of the organization.',
    source: 'org_assign_managers_screen.dart, my_managers.dart',
  ),
  HotEventFlowCase(
    id: 'HOT-O-04',
    flow: HotFlow.orgPublic,
    actor: HotActor.organization,
    phase: 'Auditions (optional sibling)',
    preconditions: 'Org wants talent applications for a role/show.',
    action: 'Create audition from org auditions flow.',
    expectedResult:
        'Audition published. Talents see it on TalentAuditionsScreen and can mark Interested.',
    source: 'create_audition_screen.dart, talent_auditions_screen.dart',
  ),
  HotEventFlowCase(
    id: 'HOT-O-05',
    flow: HotFlow.orgPublic,
    actor: HotActor.organization,
    phase: 'Tickets / seats',
    preconditions:
        'Ticket categories and seat/zone map configured and published.',
    action: 'Leave event visible for customers.',
    expectedResult:
        'Public listing appears on UserOrgEventsScreen for customers to book.',
    source: 'user_org_events_screen.dart, public_org_events_provider.dart',
  ),

  // ---------------------------------------------------------------------------
  // ORG PUBLIC — Customer (ticket buyer) duties
  // ---------------------------------------------------------------------------
  HotEventFlowCase(
    id: 'HOT-OC-01',
    flow: HotFlow.orgPublic,
    actor: HotActor.customer,
    phase: 'Discover',
    preconditions: 'Org published a public event.',
    action: 'Open public org events, search, open detail.',
    expectedResult: 'Event card/detail with venue, dates, talents, tickets.',
    source: 'user_org_events_screen.dart, user_org_event_detail_screen.dart',
  ),
  HotEventFlowCase(
    id: 'HOT-OC-02',
    flow: HotFlow.orgPublic,
    actor: HotActor.customer,
    phase: 'Book tickets',
    preconditions: 'Seats/tickets available for a show date.',
    action: 'Select date, seats/tier, pay via booking payment web view.',
    expectedResult:
        'TicketService / EventBookingPaymentService creates tickets. Customer sees them on UserEventTicketsScreen (QR / status).',
    source: 'user_event_booking_screen.dart, user_event_tickets_screen.dart',
  ),
  HotEventFlowCase(


    
    id: 'HOT-OC-03',
    flow: HotFlow.orgPublic,
    actor: HotActor.customer,
    phase: 'Not a private order',
    preconditions: 'Customer bought tickets to an org event.',
    action: 'Look for Interested/Pay Now talent order UI.',
    expectedResult:
        'Ticket purchase does not create a talent work request. No Interested / Initiate Payment / Review Talent on this path.',
    source: 'user_event_booking_screen.dart vs EventServices.submitEvent',
  ),

  // ---------------------------------------------------------------------------
  // ORG PUBLIC — Talent duties
  // ---------------------------------------------------------------------------
  HotEventFlowCase(
    id: 'HOT-OT-01',
    flow: HotFlow.orgPublic,
    actor: HotActor.talent,
    phase: 'Tagged on event',
    preconditions: 'Org included this talent in talent_details at create.',
    action:
        'Receive org event notification; open My Events > Assigned; appear on public event page.',
    expectedResult:
        'Event is listed on the Assigned tab (upcoming first, then completed) with the talent\'s own activity description; tapping opens the event detail. Talent is also listed on the public event page. No Requested/Interested order unless org also uses private booking.',
    source:
        'org_event_provider.dart, create_event_screen.dart Talents & Activity, talent_assigned_events_tab.dart',
  ),
  HotEventFlowCase(
    id: 'HOT-OT-02',
    flow: HotFlow.orgPublic,
    actor: HotActor.talent,
    phase: 'Audition',
    preconditions: 'Org created an audition.',
    action: 'Open Talent Auditions and mark Interested.',
    expectedResult: 'Interest recorded for the org to review applicants.',
    source: 'talent_auditions_screen.dart',
  ),

  // ---------------------------------------------------------------------------
  // ORG PUBLIC — PR
  // ---------------------------------------------------------------------------
  HotEventFlowCase(
    id: 'HOT-OP-01',
    flow: HotFlow.orgPublic,
    actor: HotActor.pr,
    phase: 'Default',
    preconditions:
        'Org public event created; PR not assigned via private order.',
    action: 'Open PR Work expecting this concert.',
    expectedResult:
        'PR Work is driven by orders.publicrelation_id, not org events. PR has no required action unless the same talent later assigns them on a private booking.',
    source: 'pr_work_screen.dart vs org_events_screen.dart',
  ),
];

void main() {
  group('HOT event flow catalog integrity', () {
    test('every case has id, phase, action, and expected result', () {
      expect(hotEventFlowCatalog, isNotEmpty);
      for (final c in hotEventFlowCatalog) {
        expect(c.id, matches(RegExp(r'^HOT-[A-Z]+-\d+$')));
        expect(c.phase, isNotEmpty, reason: c.id);
        expect(c.preconditions, isNotEmpty, reason: c.id);
        expect(c.action, isNotEmpty, reason: c.id);
        expect(c.expectedResult, isNotEmpty, reason: c.id);
        expect(c.source, isNotEmpty, reason: c.id);
      }
    });

    test('case ids are unique', () {
      final ids = hotEventFlowCatalog.map((c) => c.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'duplicate HOT ids');
    });

    test('covers customer, talent, PR, and organization', () {
      final actors = hotEventFlowCatalog.map((c) => c.actor).toSet();
      expect(
        actors,
        containsAll({
          HotActor.customer,
          HotActor.talent,
          HotActor.pr,
          HotActor.organization,
        }),
      );
    });

    test('covers both private booking and org public products', () {
      final flows = hotEventFlowCatalog.map((c) => c.flow).toSet();
      expect(flows, containsAll({HotFlow.privateBooking, HotFlow.orgPublic}));
    });

    test('prints executable checklist (expected results from code)', () {
      final buf = StringBuffer()
        ..writeln('')
        ..writeln('HOT EVENT FLOW — ${hotEventFlowCatalog.length} cases')
        ..writeln(
          'Execution result: catalog PASS (static). Live UI/API not executed.',
        )
        ..writeln('');

      for (final actor in HotActor.values) {
        final cases =
            hotEventFlowCatalog.where((c) => c.actor == actor).toList();
        buf.writeln('=== ${cases.first.actorLabel} (${cases.length}) ===');
        for (final c in cases) {
          buf.writeln(
            '${c.id} [${c.flowLabel} / ${c.phase}] ${c.action} => ${c.expectedResult}',
          );
        }
        buf.writeln('');
      }
      // ignore: avoid_print
      print(buf.toString());
      expect(true, isTrue);
    });
  });

  group('Private booking — after one event is created', () {
    test('customer must have submitted; remaining work is respond/pay/review',
        () {
      final customerAfterCreate = hotEventFlowCatalog.where(
        (c) =>
            c.flow == HotFlow.privateBooking &&
            c.actor == HotActor.customer &&
            (c.id == 'HOT-C-11' ||
                c.id == 'HOT-C-12' ||
                c.id == 'HOT-C-13' ||
                c.id == 'HOT-C-14' ||
                c.id == 'HOT-C-15'),
      );
      expect(customerAfterCreate.length, 5);
    });

    test('talent must Accept or Reject before payment can start', () {
      final accept = hotEventFlowCatalog.firstWhere((c) => c.id == 'HOT-T-02');
      final pay = hotEventFlowCatalog.firstWhere((c) => c.id == 'HOT-T-06');
      expect(accept.expectedResult, contains('Interested'));
      expect(pay.expectedResult, contains('Payment Requested'));
    });

    test('PR cannot initiate payment', () {
      final prPay = hotEventFlowCatalog.firstWhere((c) => c.id == 'HOT-P-04');
      expect(prPay.expectedResult, contains('cannot Initiate Payment'));
    });

    test('organization has no required action on private bookings', () {
      final org = hotEventFlowCatalog.firstWhere((c) => c.id == 'HOT-ORG-00');
      expect(org.expectedResult, contains('no required action'));
    });
  });
  group('Org public event — after one event is created', () {
    test('org must notify tagged talents and can assign managers', () {
      expect(
        hotEventFlowCatalog.any((c) => c.id == 'HOT-O-02'),
        isTrue,
      );
      expect(
        hotEventFlowCatalog.any((c) => c.id == 'HOT-O-03'),
        isTrue,
      );
    });

    test('customer duty is ticket booking, not talent Interested', () {
      final notOrder =
          hotEventFlowCatalog.firstWhere((c) => c.id == 'HOT-OC-03');
      expect(notOrder.expectedResult,
          contains('does not create a talent work request'));
    });

    test(
        'PR has no required org-event action unless later assigned on an order',
        () {
      final pr = hotEventFlowCatalog.firstWhere((c) => c.id == 'HOT-OP-01');
      expect(pr.expectedResult, contains('no required action'));
    });
  });

  group('Per-case expected result present', () {
    for (final c in hotEventFlowCatalog) {
      test('${c.id} ${c.actorLabel}: ${c.phase}', () {
        expect(c.expectedResult.length, greaterThan(20), reason: c.id);
      });
    }
  });
}
