class OrgEventModel {
  String? id;
  Organisation? organisation;
  EventBasics? eventBasics;
  VenueDetails? venueDetails;
  List<TalentDetails>? talentDetails;
  List<TicketCategory>? ticketCategories;
  List<Ticket>? tickets;
  TicketSelection? ticketSelection;
  List<Ticket>? newLayoutSeats;
  Cancellation? cancellation;
  PublishVisibility? publishVisibility;
  bool? isEvent;
  int? creatorId;

  OrgEventModel({
    this.id,
    this.organisation,
    this.eventBasics,
    this.venueDetails,
    this.talentDetails,
    this.ticketCategories,
    this.tickets,
    this.ticketSelection,
    this.newLayoutSeats,
    this.cancellation,
    this.publishVisibility,
    this.isEvent,
    this.creatorId,
  });

  String get displayTitle {
    final title = eventBasics?.title?.trim() ?? '';
    return title.isEmpty ? 'Untitled event' : title;
  }

  /// Multi-date option from create (`venue_details.is_multi_day`).
  bool get isMultiDayEvent {
    final flag = venueDetails?.isMultiDay;
    if (flag != null) return flag;
    return (venueDetails?.eventDates?.length ?? 0) > 1;
  }

  List<String> get eventDates => venueDetails?.eventDates ?? const <String>[];

  /// The `talent_details` entry for [talentId] (talent product id), if the
  /// organization assigned that talent to this event.
  TalentDetails? talentDetailFor(int talentId) {
    if (talentId <= 0) return null;
    for (final talent in talentDetails ?? const <TalentDetails>[]) {
      if (talent.id == talentId) return talent;
    }
    return null;
  }

  bool hasTalent(int talentId) => talentDetailFor(talentId) != null;

  factory OrgEventModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'] ?? json['_id'];
    return OrgEventModel(
      id: rawId?.toString(),
      organisation: json['organisation'] != null
          ? Organisation.fromJson(json['organisation'])
          : null,
      eventBasics: json['event_basics'] != null
          ? EventBasics.fromJson(json['event_basics'])
          : null,
      venueDetails: json['venue_details'] != null
          ? VenueDetails.fromJson(json['venue_details'])
          : null,
      talentDetails: (json['talent_details'] as List?)
          ?.map((e) => TalentDetails.fromJson(e))
          .toList(),
      ticketCategories: (json['ticket_categories'] as List?)
          ?.map((e) => TicketCategory.fromJson(e))
          .toList(),
      tickets:
          (json['tickets'] as List?)?.map((e) => Ticket.fromJson(e)).toList(),
      ticketSelection: json['ticket_selection'] != null
          ? TicketSelection.fromJson(json['ticket_selection'])
          : null,
      newLayoutSeats: (json['new_layout'] as List?)
          ?.map((e) => Ticket.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      cancellation: json['cancellation'] != null
          ? Cancellation.fromJson(json['cancellation'])
          : null,
      publishVisibility: json['publish_visibility'] != null
          ? PublishVisibility.fromJson(json['publish_visibility'])
          : null,
      isEvent: orgEventParseBool(json['is_event']),
      creatorId: json['creator_id'],
    );
  }

  Map<String, dynamic> toJson() {
    final data = <String, dynamic>{};

    data['_id'] = id;
    data['organisation'] = organisation?.toJson();
    data['event_basics'] = eventBasics?.toJson();
    data['venue_details'] = venueDetails?.toJson();
    data['talent_details'] = talentDetails?.map((e) => e.toJson()).toList();
    data['ticket_categories'] =
        ticketCategories?.map((e) => e.toJson()).toList();
    data['tickets'] = tickets?.map((e) => e.toJson()).toList();
    data['ticket_selection'] = ticketSelection?.toJson();
    data['new_layout'] = newLayoutSeats?.map((e) => e.toJson()).toList();
    data['cancellation'] = cancellation?.toJson();
    data['publish_visibility'] = publishVisibility?.toJson();
    data['is_event'] = isEvent;
    data['creator_id'] = creatorId;

    return data;
  }

  Map<String, dynamic> toUpdateJson() {
    final data = toJson();

    data
      ..remove('_id')
      ..remove('created_on')
      ..remove('modified_on')
      ..remove('created_by')
      ..remove('is_deleted')
      ..remove('is_active')
      ..remove('organization_id')
      ..remove('store_id')
      ..remove('modified_by');

    return data;
  }
}

class Organisation {
  int? orgId;
  String? organisationName;

  Organisation({
    this.orgId,
    this.organisationName,
  });

  factory Organisation.fromJson(Map<String, dynamic> json) {
    return Organisation(
      orgId: json['org_id'],
      organisationName: json['organisation_name'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'org_id': orgId,
      'organisation_name': organisationName,
    };
  }
}

class EventBasics {
  String? eventType;
  String? title;
  String? description;

  /// API `banner_image` — one URL or a list of same-size banner URLs.
  List<String>? bannerImages;

  EventBasics({
    this.eventType,
    this.title,
    this.description,
    this.bannerImages,
  });

  List<String> get resolvedBannerImages {
    return (bannerImages ?? const <String>[])
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  factory EventBasics.fromJson(Map<String, dynamic> json) {
    final images = _parseBannerImagesFromJson(json);
    return EventBasics(
      eventType: json['event_type'],
      title: json['title'],
      description: json['description'],
      bannerImages: images.isEmpty ? null : images,
    );
  }

  Map<String, dynamic> toJson() {
    final images = resolvedBannerImages;
    return {
      'event_type': eventType,
      'title': title,
      'description': description,
      'banner_image': images,
    };
  }
}

List<String> _parseBannerImageValue(dynamic raw) {
  if (raw is List) {
    return raw
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }
  if (raw is String) {
    final trimmed = raw.trim();
    if (trimmed.isNotEmpty) return [trimmed];
  }
  return const <String>[];
}

List<String> _parseBannerImagesFromJson(Map<String, dynamic> json) {
  final fromBannerImage = _parseBannerImageValue(json['banner_image']);
  if (fromBannerImage.isNotEmpty) return fromBannerImage;
  return _parseBannerImageValue(json['banner_images']);
}

class VenueDetails {
  String? venueName;
  String? venueAddress;
  String? city;

  /// Multi-date option from create event (`is_multi_day` in payload).
  bool? isMultiDay;
  List<String>? eventDates;
  String? timeApplyMode;
  bool? applySameTimesToAllDays;
  String? templateStartTime;
  String? templateEndTime;
  String? templateStartTimeDisplay;
  String? templateEndTimeDisplay;
  List<EventDay>? days;
  String? gatesOpenTime;
  String? gatesOpenTimeDisplay;
  String? showStartTime;
  String? showStartTimeDisplay;
  int? totalVenueCapacity;
  String? capacitySource;

  VenueDetails({
    this.venueName,
    this.venueAddress,
    this.city,
    this.isMultiDay,
    this.eventDates,
    this.timeApplyMode,
    this.applySameTimesToAllDays,
    this.templateStartTime,
    this.templateEndTime,
    this.templateStartTimeDisplay,
    this.templateEndTimeDisplay,
    this.days,
    this.gatesOpenTime,
    this.gatesOpenTimeDisplay,
    this.showStartTime,
    this.showStartTimeDisplay,
    this.totalVenueCapacity,
    this.capacitySource,
  });

  factory VenueDetails.fromJson(Map<String, dynamic> json) {
    return VenueDetails(
      venueName: json['venue_name'],
      venueAddress: json['venue_address'],
      city: json['city'],
      isMultiDay: orgEventParseBool(
        json['is_multi_day'] ?? json['is_multi_date'],
      ),
      eventDates:
          (json['event_dates'] as List?)?.map((e) => e.toString()).toList() ??
              const <String>[],
      timeApplyMode: json['time_apply_mode']?.toString(),
      applySameTimesToAllDays: orgEventParseBool(
        json['apply_same_times_to_all_days'],
      ),
      templateStartTime: json['template_start_time'],
      templateEndTime: json['template_end_time'],
      templateStartTimeDisplay: json['template_start_time_display'],
      templateEndTimeDisplay: json['template_end_time_display'],
      days: (json['days'] as List?)?.map((e) => EventDay.fromJson(e)).toList(),
      gatesOpenTime: json['gates_open_time'],
      gatesOpenTimeDisplay: json['gates_open_time_display'],
      showStartTime: json['show_start_time'],
      showStartTimeDisplay: json['show_start_time_display'],
      totalVenueCapacity: json['total_venue_capacity'],
      capacitySource: json['capacity_source'],
    );
  }

  Map<String, dynamic> toJson() {
    final data = <String, dynamic>{
      'venue_name': venueName,
      'venue_address': venueAddress,
      'city': city,
      'is_multi_day': isMultiDay,
      'event_dates': eventDates ?? <String>[],
      'total_venue_capacity': totalVenueCapacity,
      'capacity_source': capacitySource,
    };

    if (isMultiDay == true) {
      final sameForAll =
          applySameTimesToAllDays == true || timeApplyMode == 'same_for_all';
      if (timeApplyMode != null) {
        data['time_apply_mode'] = timeApplyMode;
      }
      if (applySameTimesToAllDays != null) {
        data['apply_same_times_to_all_days'] = applySameTimesToAllDays;
      }
      if (sameForAll) {
        data['template_start_time'] = templateStartTime;
        data['template_end_time'] = templateEndTime;
        data['template_start_time_display'] = templateStartTimeDisplay;
        data['template_end_time_display'] = templateEndTimeDisplay;
      }
      if (days != null && days!.isNotEmpty) {
        data['days'] = days!.map((e) => e.toJson()).toList();
      }
    } else {
      data['gates_open_time'] = gatesOpenTime;
      data['gates_open_time_display'] = gatesOpenTimeDisplay;
      data['show_start_time'] = showStartTime;
      data['show_start_time_display'] = showStartTimeDisplay;
    }

    return data;
  }

  /// Same schedule fields as create-event `_venueScheduleTimesPayload()`.
  bool get usesSameTimesForAllDays =>
      isMultiDay == true &&
      (applySameTimesToAllDays == true || timeApplyMode == 'same_for_all');
}

class EventDay {
  String? date;
  String? startTime;
  String? endTime;
  String? startTimeDisplay;
  String? endTimeDisplay;

  EventDay({
    this.date,
    this.startTime,
    this.endTime,
    this.startTimeDisplay,
    this.endTimeDisplay,
  });

  factory EventDay.fromJson(Map<String, dynamic> json) {
    return EventDay(
      date: json['date'],
      startTime: json['start_time'],
      endTime: json['end_time'],
      startTimeDisplay: json['start_time_display'],
      endTimeDisplay: json['end_time_display'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'date': date,
      'start_time': startTime,
      'end_time': endTime,
      'start_time_display': startTimeDisplay,
      'end_time_display': endTimeDisplay,
    };
  }
}

class TalentDetails {
  int? id;
  int? customerId;
  String? name;
  String? profileImage;
  List<AssetModel>? assets;
  List<CategoryModel>? categories;
  String? activityDescription;

  /// The talent's answer to the invite (`accepted` / `declined`); null until
  /// they respond. Kept as stored so a model round-trip never rewrites it.
  String? status;
  String? respondedAt;

  TalentDetails({
    this.id,
    this.customerId,
    this.name,
    this.profileImage,
    this.assets,
    this.categories,
    this.activityDescription,
    this.status,
    this.respondedAt,
  });

  bool get hasAccepted => _statusIs('accepted');
  bool get hasDeclined => _statusIs('declined');

  bool _statusIs(String value) =>
      (status ?? '').trim().toLowerCase() == value;

  factory TalentDetails.fromJson(Map<String, dynamic> json) {
    return TalentDetails(
      id: json['id'],
      customerId: json['customer_id'],
      name: json['name'],
      profileImage: json['profile_image'],
      assets: (json['assets'] as List?)
          ?.map((e) => AssetModel.fromJson(e))
          .toList(),
      categories: (json['categories'] as List?)
          ?.map((e) => CategoryModel.fromJson(e))
          .toList(),
      activityDescription: json['activity_description'],
      status: json['status']?.toString(),
      respondedAt: json['responded_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customer_id': customerId,
      'name': name,
      'profile_image': profileImage,
      'assets': assets?.map((e) => e.toJson()).toList(),
      'categories': categories?.map((e) => e.toJson()).toList(),
      'activity_description': activityDescription,
      if ((status ?? '').trim().isNotEmpty) 'status': status,
      if ((respondedAt ?? '').trim().isNotEmpty) 'responded_at': respondedAt,
    };
  }
}

class AssetModel {
  String? imageSource;
  int? imageWidth;
  int? imageHeight;

  AssetModel({
    this.imageSource,
    this.imageWidth,
    this.imageHeight,
  });

  factory AssetModel.fromJson(Map<String, dynamic> json) {
    return AssetModel(
      imageSource: json['image_source'],
      imageWidth: json['image_width'],
      imageHeight: json['image_height'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'image_source': imageSource,
      'image_width': imageWidth,
      'image_height': imageHeight,
    };
  }
}

class CategoryModel {
  int? id;
  String? categories;
  String? path;

  CategoryModel({
    this.id,
    this.categories,
    this.path,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id'],
      categories: json['categories'],
      path: json['path'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'categories': categories,
      'path': path,
    };
  }
}

class TicketCategory {
  String? categoryName;
  String? seatingType;
  int? totalTickets;
  num? basePriceInr;
  bool? gstEnabled;
  int? gstRatePercent;
  DateTime? saleStart;
  DateTime? saleEnd;
  int? maxTicketsPerBooking;
  String? description;
  String? visibility;
  int? tierIndex;

  TicketCategory({
    this.categoryName,
    this.seatingType,
    this.totalTickets,
    this.basePriceInr,
    this.gstEnabled,
    this.gstRatePercent,
    this.saleStart,
    this.saleEnd,
    this.maxTicketsPerBooking,
    this.description,
    this.visibility,
    this.tierIndex,
  });

  factory TicketCategory.fromJson(Map<String, dynamic> json) {
    return TicketCategory(
      categoryName: json['category_name'],
      seatingType: json['seating_type'],
      totalTickets: json['total_tickets'],
      basePriceInr: json['base_price_inr'],
      gstEnabled: json['gst_enabled'],
      gstRatePercent: json['gst_rate_percent'],
      saleStart: json["sale_start"] != null
          ? DateTime.parse(json["sale_start"])
          : null,
      saleEnd:
          json["sale_end"] != null ? DateTime.parse(json["sale_end"]) : null,
      maxTicketsPerBooking: json['max_tickets_per_booking'],
      description: json['description'],
      visibility: json['visibility'],
      tierIndex: json['tier_index'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'category_name': categoryName,
      'seating_type': seatingType,
      'total_tickets': totalTickets,
      'base_price_inr': basePriceInr,
      'gst_enabled': gstEnabled,
      'gst_rate_percent': gstRatePercent,
      'sale_start': saleStart,
      'sale_end': saleEnd,
      'max_tickets_per_booking': maxTicketsPerBooking,
      'description': description,
      'visibility': visibility,
      'tier_index': tierIndex,
    };
  }
}

class Ticket {
  int? id;
  int? customerId;
  int? blockedBy;
  int? seatNumber;
  String? seatId;
  int? row;
  int? col;
  int? ticketTierIndex;
  String? tierName;
  String? rowLabel;
  String? eventName;
  String? venueDetails;
  String? eventBanner;
  String? colLabel;

  /// `open` | `blocked` | `booked` — sole booking state on API rows.
  String? status;
  String? blockedTime;
  String? bookedTime;
  String? type;
  String? eventId;
  String? eventDate;
  num? price;
  num? tax;
  num? platformFee;
  num? totalAmount;
  double? xPos;
  double? yPos;
  double? rotationDeg;

  Ticket({
    this.id,
    this.customerId,
    this.blockedBy,
    this.seatNumber,
    this.seatId,
    this.row,
    this.col,
    this.ticketTierIndex,
    this.tierName,
    this.rowLabel,
    this.colLabel,
    this.status,
    this.eventName,
    this.venueDetails,
    this.eventBanner,
    this.blockedTime,
    this.bookedTime,
    this.type,
    this.eventId,
    this.eventDate,
    this.price,
    this.tax,
    this.platformFee,
    this.totalAmount,
    this.xPos,
    this.yPos,
    this.rotationDeg,
  });

  factory Ticket.fromJson(Map<String, dynamic> json) {
    return Ticket(
      id: _parseInt(json['id']) ?? _parseInt(json['_id']),
      customerId: _parseInt(json['customer_id']),
      blockedBy: _parseInt(json['blocked_by']),
      seatNumber: _parseInt(json['seat_number']),
      seatId: json['seat_id']?.toString(),
      row: _parseInt(json['row']),
      col: _parseInt(json['col']),
      ticketTierIndex: _parseInt(json['ticket_tier_index']),
      tierName:
          json['tier_name']?.toString() ?? json['category_name']?.toString(),
      rowLabel: json['row_label'],
      colLabel: json['col_label'],
      status: _ticketStatusFromJson(json),
      blockedTime: json['blocked_time']?.toString(),
      type: json['type']?.toString(),
      eventId: json['event_id']?.toString(),
      eventName: json['event_name']?.toString(),
      venueDetails: json['venue_details']?.toString(),
      eventBanner: json['event_banner']?.toString(),
      eventDate: json['event_date']?.toString(),
      bookedTime: json['booked_time']?.toString(),
      price: _parseNum(json['price']),
      tax: _parseNum(json['tax']),
      platformFee: _parseNum(json['platform_fee']),
      totalAmount: _parseNum(json['total_amount']),
      xPos: _parseDouble(json['x_pos']),
      yPos: _parseDouble(json['y_pos']),
      rotationDeg: _parseDouble(json['rotation_deg']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      if (customerId != null) 'customer_id': customerId,
      if (blockedBy != null) 'blocked_by': blockedBy,
      'seat_number': seatNumber,
      'seat_id': seatId,
      'row': row,
      'col': col,
      'ticket_tier_index': ticketTierIndex,
      if (tierName != null && tierName!.isNotEmpty) 'tier_name': tierName,
      'row_label': rowLabel,
      'col_label': colLabel,
      'status': status ?? 'open',
      'blocked_time': blockedTime,
      if (status == 'booked' &&
          bookedTime != null &&
          bookedTime!.trim().isNotEmpty)
        'booked_time': bookedTime,
      'type': type,
      if (eventId != null) 'event_id': eventId,
      if (eventName != null) 'event_name': eventName,
      if (venueDetails != null && venueDetails!.trim().isNotEmpty)
        'venue_details': venueDetails,
      if (eventBanner != null && eventBanner!.trim().isNotEmpty)
        'event_banner': eventBanner,
      if (eventDate != null && eventDate!.isNotEmpty) 'event_date': eventDate,
      if (price != null) 'price': price,
      if (tax != null) 'tax': tax,
      if (platformFee != null) 'platform_fee': platformFee,
      if (totalAmount != null) 'total_amount': totalAmount,
      if (xPos != null) 'x_pos': xPos,
      if (yPos != null) 'y_pos': yPos,
      if (rotationDeg != null) 'rotation_deg': rotationDeg,
    };
  }
}

String _ticketStatusFromJson(Map<String, dynamic> json) {
  final statusRaw = json['status'];
  if (statusRaw != null) {
    final raw = statusRaw.toString().trim().toLowerCase();
    if (raw == 'open' || raw == 'blocked' || raw == 'booked') return raw;
  }
  return 'open';
}

num? _parseNum(dynamic value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value.trim());
  return null;
}

double? _parseDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

int? _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is String) return int.tryParse(value.trim());
  return null;
}

class TicketSelection {
  String? type;
  String? layoutImage;
  SeatStructure? seatStructure;

  TicketSelection({
    this.type,
    this.layoutImage,
    this.seatStructure,
  });

  factory TicketSelection.fromJson(Map<String, dynamic> json) {
    return TicketSelection(
      type: json['type'],
      layoutImage: json['layout_image']?.toString(),
      seatStructure: json['seat_structure'] != null
          ? SeatStructure.fromJson(json['seat_structure'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type,
      if (layoutImage != null) 'layout_image': layoutImage,
      'seat_structure': seatStructure?.toJson(),
    };
  }
}

class SeatStructure {
  int? gridRows;
  int? gridCols;
  String? stageSide;
  int? totalSeats;
  List<Ticket>? seats;

  SeatStructure({
    this.gridRows,
    this.gridCols,
    this.stageSide,
    this.totalSeats,
    this.seats,
  });

  factory SeatStructure.fromJson(Map<String, dynamic> json) {
    return SeatStructure(
      gridRows: json['grid_rows'],
      gridCols: json['grid_cols'],
      stageSide: json['stage_side'],
      totalSeats: json['total_seats'],
      seats: (json['seats'] as List?)?.map((e) => Ticket.fromJson(e)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'grid_rows': gridRows,
      'grid_cols': gridCols,
      'stage_side': stageSide,
      'total_seats': totalSeats,
      'seats': seats?.map((e) => e.toJson()).toList(),
    };
  }
}

class Cancellation {
  String? cancellationCutoffDate;

  Cancellation({
    this.cancellationCutoffDate,
  });

  factory Cancellation.fromJson(Map<String, dynamic> json) {
    return Cancellation(
      cancellationCutoffDate: json['cancellation_cutoff_date'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'cancellation_cutoff_date': cancellationCutoffDate,
    };
  }
}

class PublishVisibility {
  String? eventVisibility;
  String? salesGoLive;
  dynamic scheduledSalesDatetime;
  bool? autoClose;

  PublishVisibility({
    this.eventVisibility,
    this.salesGoLive,
    this.scheduledSalesDatetime,
    this.autoClose,
  });

  factory PublishVisibility.fromJson(Map<String, dynamic> json) {
    return PublishVisibility(
      eventVisibility: json['event_visibility'],
      salesGoLive: json['sales_go_live'],
      scheduledSalesDatetime: json['scheduled_sales_datetime'],
      autoClose: json['auto_close'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'event_visibility': eventVisibility,
      'sales_go_live': salesGoLive,
      'scheduled_sales_datetime': scheduledSalesDatetime,
      'auto_close': autoClose,
    };
  }
}

/// Parses booleans from API JSON (`true`, `1`, `"true"`, etc.).
bool? orgEventParseBool(dynamic value) {
  if (value == null) return null;
  if (value is bool) return value;
  if (value is int) return value != 0;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true' || normalized == '1' || normalized == 'yes') {
      return true;
    }
    if (normalized == 'false' || normalized == '0' || normalized == 'no') {
      return false;
    }
  }
  return null;
}
