import 'dart:convert';

import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/services/order_service.dart';
import 'package:house_of_talent/utils/ticket_tier_utils.dart';
import 'package:house_of_talent/utils/user_org_event_display.dart';

/// Creates a payment order and returns the order id for PayU `txnid`.
class EventBookingPaymentService {
  static Map<String, dynamic> buildEventDetails({
    required OrgEventModel event,
    required double amount,
    required int ticketCount,
    String? bookingEventDate,
    int? lockedTierIndex,
    List<Map<String, dynamic>> seats = const <Map<String, dynamic>>[],
  }) {
    final basics = event.eventBasics;
    final venue = event.venueDetails;
    final org = event.organisation;
    final showDate = bookingEventDate ?? defaultBookingEventDate(event);
    final tier = lockedTierIndex == null
        ? null
        : tierCategoryForIndex(event, lockedTierIndex);

    return <String, dynamic>{
      'event_id': event.id,
      'event_title': event.displayTitle,
      'event_type': basics?.eventType,
      'description': basics?.description,
      'banner_images': basics?.resolvedBannerImages ?? const <String>[],
      'organisation': org?.toJson(),
      'venue_name': venue?.venueName,
      'venue_address': venue?.venueAddress,
      'city': venue?.city,
      'is_multi_day': venue?.isMultiDay ?? false,
      'event_dates': venue?.eventDates ?? const <String>[],
      'booking_event_date': showDate,
      'gates_open_time': venue?.gatesOpenTime,
      'show_start_time': venue?.showStartTime,
      'ticket_count': ticketCount,
      'ticket_tier_index': lockedTierIndex,
      'tier_name': lockedTierIndex == null
          ? null
          : tierCategoryNameForIndex(event, lockedTierIndex),
      'tier_base_price_inr': tier?.basePriceInr,
      'tier_gst_enabled': tier?.gstEnabled ?? false,
      'tier_gst_rate_percent': bookingGstRatePercent(tier),
      'order_subtotal_inr': bookingSubtotal(ticketCount, tier),
      'order_tax_inr': bookingTaxTotal(ticketCount, tier),
      'order_total_amount': amount,
      'seats': seats,
      'ticket_selection_type': event.ticketSelection?.type,
    };
  }

  static Map<String, dynamic> buildOrderPayload({
    required int customerId,
    required String customerName,
    required String email,
    required String phone,
    required String businessType,
    required double amount,
    required Map<String, dynamic> eventDetails,
  }) {
    return <String, dynamic>{
      'customer_id': customerId,
      'status': 'Awaiting Payment',
      'status_id': 1,
      'system_label': 'Pending',
      'orderConfirmDate': DateTime.now().toIso8601String(),
      'subscription_end_date': '',
      'customer': <String, dynamic>{
        'customer_id': customerId,
        'customer_name': customerName,
        'email': email,
        'customer_type': businessType,
        'phone_number': phone,
        'address': '',
        'property_size': '',
        'is_email_opt_in': false,
      },
      'shipping': _emptyShipping(customerId, customerName, email),
      'payment': _onlinePaymentBlock(),
      'delivery': <String, dynamic>{
        'outlet_id': '1',
        'outlet_name': 'HouseOfTalent',
        'email': email,
        'phone_number': phone,
        'address': '',
        'is_email_opt_in': false,
      },
      'payment_type': 'online',
      'payment_for': 'event_ticket_booking',
      'payment_split': <String, dynamic>{},
      'event_details': eventDetails,
      'order_review': <String, dynamic>{
        'order_summary': <String, dynamic>{
          'order_total_amount': amount,
        },
      },
    };
  }

  static Map<String, String> buildPaymentWebViewData({
    required int customerId,
    required String email,
    required String phone,
    required double amount,
    required int orderId,
    String? customerName,
    String productInfo = 'Event Ticket Booking',
  }) {
    return <String, String>{
      'name': customerId.toString(),
      'amount': amount.toStringAsFixed(2),
      'email': email.trim(),
      'phone': phone.trim(),
      'productinfo': productInfo,
      'txnid': orderId.toString(),
      'domain_name': PrimaryConfigData.domainNameForPayment,
    };
  }

  static Future<int?> createPaymentOrder(Map<String, dynamic> payload) async {
    try {
      final res = await OrderService.orderUpsert(payload: payload);
      final parsed = jsonDecode(res.body);
      if (parsed is! Map<String, dynamic>) return null;
      if (parsed['success'] != 1 || parsed['status_code'] != 200) return null;

      final result = parsed['result'];
      if (result is Map && result['data'] is List) {
        final data = result['data'] as List;
        if (data.isNotEmpty && data.first is Map) {
          final id = data.first['id'];
          if (id is int) return id;
          if (id is String) return int.tryParse(id);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _onlinePaymentBlock() {
    return <String, dynamic>{
      'status_flow': <String, dynamic>{
        'name': 'Online Payment',
        'title': 'Order - Online Payment',
        'statuses': <Map<String, dynamic>>[
          _status(1, 'Pending', 'Pending', 'Order Placed', 'Checkout'),
          _status(
            2,
            'Awaiting Payment',
            'Awaiting Payment',
            'Awaiting Payment',
            'Checkout',
          ),
          _status(3, 'Confirmed', 'Confirmed', 'Order Confirmed', 'Checkout'),
        ],
      },
      'payment_date': '',
      'payment_reference_no': '',
      'payment_status': '',
    };
  }

  static Map<String, dynamic> _status(
    int id,
    String name,
    String systemLabel,
    String customLabel,
    String process,
  ) {
    return <String, dynamic>{
      'name': '',
      'title': '',
      'status_id': id,
      'status_name': name,
      'status_system_label': systemLabel,
      'status_custom_label': customLabel,
      'process': process,
      'sequence': id,
      'sms_notification': false,
      'email_notification': false,
      'push_notification': false,
    };
  }

  static Map<String, dynamic> _emptyShipping(
    int customerId,
    String customerName,
    String email,
  ) {
    return <String, dynamic>{
      'shipping_address_count': '',
      'fixed_shippping_price': false,
      'pay_to_logistics': '',
      'free_shipping': false,
      'shipped_date': '',
      'items_total': '',
      'items_shipped': '',
      'items_total_quantity': '',
      'shipping_addresses': <Map<String, dynamic>>[
        <String, dynamic>{
          'customer_id': customerId,
          'alias': '',
          'first_name': customerName,
          'gst_number': '',
          'last_name': '',
          'company_name': '',
          'entire_location': email,
          'address1': '',
          'landmark': '',
          'city': '',
          'state': '',
          'country': 'India',
          'country_code': '104',
          'zipcode': '',
          'email': '',
          'phone_number': '',
          'is_preferred_address': false,
          'address_type': '',
          'latitude': '',
          'longitude': '',
        },
      ],
      'delivery_instructions': '',
      'shipping_method': <String, dynamic>{
        'name': '',
        'delivery_charge': 0,
        'pay_to_logistics': 0,
        'total_shipping_price': 0,
      },
      'shipping_carrier': <String, dynamic>{
        'shipping_carrier_id': '',
        'shipping_carrier_name': '',
        'api_integration_id': '',
        'api_integration_name': '',
      },
      'deliveries': <dynamic>[],
      'geo_info': <String, dynamic>{},
      'customer_comment': '',
      'notes': '',
    };
  }
}
