class NotificationPayload {
  final int? orderId;
  final int? eventId;
  final int? talentProductId;
  final int? creatorId;
  final String orderNumber;
  final String chatType;
  final String senderName;
  final String senderImage;
  final String receiverType;
  final String type;
  final String talentResponseStatus;

  NotificationPayload({
    required this.orderId,
    required this.eventId,
    required this.talentProductId,
    required this.creatorId,
    required this.orderNumber,
    required this.chatType,
    required this.receiverType,
    required this.type,
    required this.talentResponseStatus,
    required this.senderName,
    required this.senderImage,
  });

  factory NotificationPayload.fromMap(Map<String, dynamic> data) {
    final notificationType = data['notification_type']?.toString();
    final flowType = data['flow_type']?.toString();
    final action = data['action']?.toString();
    final resolvedType = notificationType ??
        flowType ??
        ((action == 'event_detail') ? 'event_created' : 'chat');

    final orderNumberRaw = data['order_number']?.toString() ?? '';
    final userEventName = data['user_event_name']?.toString() ?? '';
    final resolvedOrderNumber =
        orderNumberRaw.trim().isNotEmpty ? orderNumberRaw : userEventName;

    return NotificationPayload(
      orderId: int.tryParse(data['order_id']?.toString() ?? ''),
      eventId: int.tryParse(
          (data['event_id'] ?? data['order_id'])?.toString() ?? ''),
      talentProductId: int.tryParse(
          data['talent_product_id']?.toString() ?? ''),
      creatorId: int.tryParse(data['creator_id']?.toString() ?? ''),
      orderNumber: resolvedOrderNumber,
      chatType: data['chat_type']?.toString() ?? 'individual',
      receiverType: data['type']?.toString() ?? '',
      type: resolvedType,
      talentResponseStatus:
          data['talent_response_status']?.toString().toLowerCase() ?? '',
      senderName: data['sender_name']?.toString() ?? '',
      senderImage: data['sender_image']?.toString() ?? '',
    );
  }

  bool get isGroupChat => chatType == 'group';
  bool get isChat =>
      type.toLowerCase() == 'chat' ||
      type.toLowerCase().contains('chat') ||
      chatType == 'customer_talent' ||
      chatType == 'talent_pr' ||
      chatType == 'customer_pr' ||
      chatType == 'group';
  bool get isValid => (orderId != null && orderId! > 0) || (eventId != null && eventId! > 0);
}
