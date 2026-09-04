import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/org_event_service.dart';

class OrgEventState {
  final List<OrgEventModel> events;
  final OrgEventModel? createdEvent;
  final OrgEventModel? eventDetail;
  final bool isLoading;
  final String? error;
  final Map<String, dynamic>? draftPayload;

  const OrgEventState({
    required this.events,
    required this.createdEvent,
    required this.eventDetail,
    required this.isLoading,
    required this.error,
    required this.draftPayload,
  });

  factory OrgEventState.initial() {
    return const OrgEventState(
      events: <OrgEventModel>[],
      createdEvent: null,
      eventDetail: null,
      isLoading: false,
      error: null,
      draftPayload: null,
    );
  }

  OrgEventState copyWith({
    List<OrgEventModel>? events,
    OrgEventModel? createdEvent,
    bool clearCreatedEvent = false,
    OrgEventModel? eventDetail,
    bool clearEventDetail = false,
    bool? isLoading,
    String? error,
    bool clearError = false,
    Map<String, dynamic>? draftPayload,
    bool clearDraftPayload = false,
  }) {
    return OrgEventState(
      events: events ?? this.events,
      createdEvent:
          clearCreatedEvent ? null : (createdEvent ?? this.createdEvent),
      eventDetail: clearEventDetail ? null : (eventDetail ?? this.eventDetail),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      draftPayload:
          clearDraftPayload ? null : (draftPayload ?? this.draftPayload),
    );
  }
}

class OrgEventNotifier extends StateNotifier<OrgEventState> {
  OrgEventNotifier() : super(OrgEventState.initial());

  void setPayload(Map<String, dynamic> payload) {
    state = state.copyWith(
      draftPayload: Map<String, dynamic>.from(payload),
      clearError: true,
    );
  }

  void clearPayload() {
    state = state.copyWith(clearDraftPayload: true);
  }

  Future<void> getAllEvents({Map<String, dynamic>? find}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await OrgEventService.getAll(find: find);
      final body = _parseBody(res.body);
      final ok = _isSuccess(body);
      final list = _extractRows(body)
          .map((row) => OrgEventModel.fromJson(row))
          .toList();

      state = state.copyWith(
        isLoading: false,
        error: ok ? null : 'Failed to fetch events',
        events: list,
      );
    } catch (e) {
      _setError(e.toString());
    }
  }

  Future<void> getEventById(dynamic eventId) async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearEventDetail: true,
    );
    try {
      final creatorId = HiveStorageService.getUserId();
      final find = <String, dynamic>{
        'id': eventId,
        if (creatorId != null && creatorId > 0) 'creator_id': creatorId,
      };
      final res = await OrgEventService.getAll(find: find);
      final body = _parseBody(res.body);
      final ok = _isSuccess(body);
      final single = _extractSingle(body);

      state = state.copyWith(
        isLoading: false,
        error: ok ? null : 'Failed to fetch event',
        eventDetail:
            single == null ? null : OrgEventModel.fromJson(single),
      );
    } catch (e) {
      _setError(e.toString());
    }
  }

  Future<bool> createEvent({OrgEventModel? model}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final Map<String, dynamic>? payload = model != null
          ? model.toJson()
          : state.draftPayload;
      if (payload == null || payload.isEmpty) {
        _setError('Failed to create event');
        return false;
      }

      payload.remove('_id');

      final res = await OrgEventService.create(payload: payload);
      final body = _parseBody(res.body);
      final ok = _isSuccess(body);
      final created = _extractSingle(body);

      final createdEvent =
          created == null ? null : OrgEventModel.fromJson(created);

      state = state.copyWith(
        isLoading: false,
        error: ok ? null : 'Failed to create event',
        createdEvent: createdEvent,
        clearDraftPayload: ok,
      );

      if (ok && createdEvent != null) {
        unawaited(
          _sendOrgEventCreatedNotificationsToTalents(
            event: createdEvent,
            draftPayload: payload,
          ),
        );
      }

      return ok;
    } catch (e) {
      _setError(e.toString());
      return false;
    }
  }

  void _setError([String message = 'Something went wrong']) {
    state = state.copyWith(isLoading: false, error: message);
  }

  Future<void> _sendOrgEventCreatedNotificationsToTalents({
    required OrgEventModel event,
    required Map<String, dynamic> draftPayload,
  }) async {
    final eventId = _parseEventId(event.id);
    if (eventId == null) {
      print(
          '⚠️ Org event created but event id missing — skipping talent notifications');
      return;
    }

    final eventName = event.displayTitle;
    final orgName = (event.organisation?.organisationName ?? '').trim().isNotEmpty
        ? event.organisation!.organisationName!.trim()
        : ((HiveStorageService.getName() ?? '').trim().isNotEmpty
            ? HiveStorageService.getName()!.trim()
            : 'Organization');
    final creatorId = event.creatorId ?? HiveStorageService.getUserId() ?? 0;
    final orgLogo = (HiveStorageService.getProfileImage() ?? '').trim();

    final sentIds = <int>{};
    final modelTalents = event.talentDetails ?? const <TalentDetails>[];
    for (final talent in modelTalents) {
      final talentId = talent.id;
      if (talentId == null || talentId <= 0 || !sentIds.add(talentId)) {
        continue;
      }
      try {
        await OrgEventNotificationService.sendOrgEventCreatedNotificationToTalent(
          talentId: talentId,
          eventId: eventId,
          eventName: eventName,
          orgName: orgName,
          creatorId: creatorId,
          senderImage: orgLogo,
          activityDescription: talent.activityDescription,
        );
      } catch (_) {
        // Continue notifying remaining talents.
      }
    }

    if (sentIds.isNotEmpty) return;

    final rawList = draftPayload['talent_details'];
    if (rawList is! List) return;

    for (final item in rawList) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final talentId = _parseTalentId(map['id']);
      if (talentId == null || !sentIds.add(talentId)) continue;
      try {
        await OrgEventNotificationService.sendOrgEventCreatedNotificationToTalent(
          talentId: talentId,
          eventId: eventId,
          eventName: eventName,
          orgName: orgName,
          creatorId: creatorId,
          senderImage: orgLogo,
          activityDescription: map['activity_description']?.toString(),
        );
      } catch (_) {
        // Continue notifying remaining talents.
      }
    }
  }

  int? _parseEventId(dynamic raw) {
    if (raw is int) return raw;
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  int? _parseTalentId(dynamic raw) {
    if (raw is int && raw > 0) return raw;
    if (raw is String) {
      final parsed = int.tryParse(raw.trim());
      if (parsed != null && parsed > 0) return parsed;
    }
    return null;
  }

  Map<String, dynamic> _parseBody(String rawBody) {
    final decoded = jsonDecode(rawBody);
    return decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{'raw': decoded};
  }

  bool _isSuccess(Map<String, dynamic> body) {
    return body['success'] == 1 &&
        (body['status_code'] == 200 || body['status_code'] == 201);
  }

  List<Map<String, dynamic>> _extractRows(Map<String, dynamic> body) {
    if (body['result'] is List) {
      return List<Map<String, dynamic>>.from(body['result']);
    }
    if (body['result'] is Map && body['result']['data'] is List) {
      return List<Map<String, dynamic>>.from(body['result']['data']);
    }
    return const <Map<String, dynamic>>[];
  }

  Map<String, dynamic>? _extractSingle(Map<String, dynamic> body) {
    final rows = _extractRows(body);
    if (rows.isNotEmpty) return rows.first;
    if (body['result'] is Map && body['result']['data'] is Map) {
      return Map<String, dynamic>.from(body['result']['data']);
    }
    return null;
  }
}

final orgEventProvider =
    StateNotifierProvider<OrgEventNotifier, OrgEventState>(
  (ref) => OrgEventNotifier(),
);
