// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:house_of_talent/models/order_model.dart';

class EventModel {
  int eventId;
  List<OrderModel> events;

  EventModel({
    required this.eventId,
    required this.events,
  });

  factory EventModel.fromJson(Map<String, dynamic> json) {
    return EventModel(
      eventId: json['event_id'],
      events: List.from(json['events']
          .map((orderJson) => OrderModel.fromJson(orderJson))
          .toList()),
    );
  }
}
