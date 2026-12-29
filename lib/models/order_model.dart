import 'dart:convert';

// ignore_for_file: public_member_api_docs, sort_constructors_first
class OrderModel {
  int orderId;
  String orderNumber;

  String talentName;
  int talentId;

  String customerName;
  int customerId;
  String customerNumber;

  int eventId;
  String name;
  String category;
  int categoryId;
  String eventDate;
  dynamic forms;
  int price;
  int prId;
  String status;
  String statusSystemLabel;
  int statusId;
  OrderModel({
    required this.orderId,
    required this.orderNumber,
    required this.talentName,
    required this.talentId,
    required this.customerName,
    required this.customerId,
    required this.customerNumber,
    required this.eventId,
    required this.name,
    required this.category,
    required this.categoryId,
    required this.eventDate,
    required this.forms,
    required this.status,
    required this.statusSystemLabel,
    required this.statusId,
    required this.price,
    required this.prId,
    this.prDetails = const [],
  });

  List<Map<String, dynamic>> prDetails;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': orderId,
      'order_number': orderNumber,
      'talent_name': talentName,
      'talent_id': talentId,
      'customer_name': customerName,
      'customer_id': customerId,
      'customer_number': customerNumber,
      'event_id': eventId,
      'user_event_name': name,
      'event_categories_name': category,
      'event_categories_id': categoryId,
      'event_date': eventDate,
      'forms': [forms],
      'status': status,
      'system_label': statusSystemLabel,
      'status_id': statusId,
      'talent_price': price, // Add price to the map
      'publicrelation_id': prId,
      'pr_details': prDetails,
    };
  }

  factory OrderModel.fromJson(Map<String, dynamic> map) {
    return OrderModel(
      orderId: map['id'] ?? 0,
      orderNumber: map['order_number'] ?? 'No Order Number',
      talentName: map['talent_name'] ?? 'Unknown Talent',
      talentId: map['talent_id'] ?? 0,
      customerName: map['customer_name'] ?? 'Unknown Customer',
      customerId: map['customer_id'] ?? 0,
      customerNumber: map['customer_number'] ?? 'Unknown Number',
      eventId: map['event_id'] is int
          ? map['event_id']
          : int.tryParse(map['event_id']?.toString() ?? '0') ?? 0,
      name: map['user_event_name'] ?? 'Untitled Event',
      category: map['event_categories_name'] ?? 'Unknown',
      categoryId: map['event_categories_id'] ?? 0,
      eventDate: map['event_date'] ?? 'No Date',
      forms: (map['forms'] is List && map['forms'].isNotEmpty)
          ? map['forms'][0]
          : {},
      status: map['status'] ?? 'Unknown',
      statusSystemLabel: map['system_label'] ?? '',
      statusId: map['status_id'] ?? 0,
      price: map['talent_price'] ?? 0,
      prId: map['publicrelation_id'] ?? 0,
      prDetails: map['pr_details'] is List
          ? (map['pr_details'] as List)
              .whereType<Map>()
              .map((entry) => Map<String, dynamic>.from(entry))
              .toList()
          : map['pr_details'] is Map
              ? [Map<String, dynamic>.from(map['pr_details'])]
              : <Map<String, dynamic>>[],
    );
  }

  String toJson() => json.encode(toMap());
}
