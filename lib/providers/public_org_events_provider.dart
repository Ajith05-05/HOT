import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/org_event_service.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';

/// Outcome of a talent answering an organization's event invite.
enum TalentResponseResult { saved, unchanged, failed }

int? _talentEntryIndex(dynamic rawTalentDetails, int talentId) {
  if (rawTalentDetails is! List) return null;
  final index = rawTalentDetails
      .indexWhere((e) => e is Map && int.tryParse('${e['id']}') == talentId);
  return index < 0 ? null : index;
}

/// The `status` already stored for [talentId] in a raw `talent_details` list.
String? talentResponseStatus(dynamic rawTalentDetails, int talentId) {
  final index = _talentEntryIndex(rawTalentDetails, talentId);
  if (index == null) return null;
  final status = (rawTalentDetails as List)[index]['status']?.toString().trim();
  return (status == null || status.isEmpty) ? null : status.toLowerCase();
}

/// Copy of a raw `talent_details` list with [status] (and when it was set) on
/// the entry for [talentId]; every other entry and field is left as it was.
/// Null when that talent is not on the event.
List<dynamic>? applyTalentResponse(
  dynamic rawTalentDetails,
  int talentId,
  String status, {
  required String respondedAt,
}) {
  final index = _talentEntryIndex(rawTalentDetails, talentId);
  if (index == null) return null;
  final updated = List<dynamic>.of(rawTalentDetails as List);
  updated[index] = <String, dynamic>{
    ...Map<String, dynamic>.from(updated[index] as Map),
    'status': status,
    'responded_at': respondedAt,
  };
  return updated;
}

class PublicOrgEventsState {
  final List<OrgEventModel> events;
  final OrgEventModel? eventDetail;
  final bool isLoading;
  final String? error;

  const PublicOrgEventsState({
    required this.events,
    required this.eventDetail,
    required this.isLoading,
    required this.error,
  });

  factory PublicOrgEventsState.initial() {
    return const PublicOrgEventsState(
      events: <OrgEventModel>[],
      eventDetail: null,
      isLoading: false,
      error: null,
    );
  }

  PublicOrgEventsState copyWith({
    List<OrgEventModel>? events,
    OrgEventModel? eventDetail,
    bool clearEventDetail = false,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return PublicOrgEventsState(
      events: events ?? this.events,
      eventDetail:
          clearEventDetail ? null : (eventDetail ?? this.eventDetail),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Public org/concert events — `audition/getall` with `is_event: true` only (no creator_id).
class PublicOrgEventsNotifier extends StateNotifier<PublicOrgEventsState> {
  PublicOrgEventsNotifier() : super(PublicOrgEventsState.initial());

  Future<void> fetchEvents() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await OrgEventService.getAll();
      final body = _parseBody(res.body);
      final ok = _isSuccess(body);
      final list = _extractRows(body)
          .map((row) => OrgEventModel.fromJson(row))
          .toList();

      list.sort(_compareByNearestEventDate);

      state = state.copyWith(
        isLoading: false,
        error: ok ? null : 'Failed to load events',
        events: list,
      );
    } catch (e) {
      _setError(e.toString());
    }
  }

  Future<void> fetchEventById(dynamic eventId) async {
    state = state.copyWith(isLoading: true, clearError: true, clearEventDetail: true);
    try {
      final res = await OrgEventService.getAll(
        find: <String, dynamic>{'id': eventId},
      );
      final body = _parseBody(res.body);
      final ok = _isSuccess(body);
      final single = _extractSingle(body);

      state = state.copyWith(
        isLoading: false,
        error: ok ? null : 'Failed to load event',
        eventDetail:
            single == null ? null : OrgEventModel.fromJson(single),
      );
    } catch (e) {
      _setError(e.toString());
    }
  }

  Future<void> refresh() => fetchEvents();

  /// Records [status] (`accepted` / `declined`) for [talentId] on the event and
  /// tells the organization with a push.
  ///
  /// Works on a freshly fetched copy of the event so a stale list can never
  /// overwrite newer data, and does nothing — no second push — when the talent
  /// already has that status.
  Future<TalentResponseResult> respondToAssignment({
    required dynamic eventId,
    required int talentId,
    required String status,
  }) async {
    final id = parseOrgEventId(eventId);
    if (id == null || talentId <= 0) return TalentResponseResult.failed;
    final normalized = status.trim().toLowerCase();

    try {
      final fetched = await OrgEventService.getAll(find: {'id': id});
      final row = _extractSingle(_parseBody(fetched.body));
      if (row == null) return TalentResponseResult.failed;
      final current = Map<String, dynamic>.from(row);

      if (talentResponseStatus(current['talent_details'], talentId) ==
          normalized) {
        return TalentResponseResult.unchanged;
      }
      final talents = applyTalentResponse(
        current['talent_details'],
        talentId,
        normalized,
        respondedAt: DateTime.now().toUtc().toIso8601String(),
      );
      if (talents == null) return TalentResponseResult.failed;

      // The whole record is written back (minus its ids), like audition
      // updates, so the result is the same whether the API merges or replaces.
      final payload = Map<String, dynamic>.from(current)
        ..remove('id')
        ..remove('_id')
        ..['talent_details'] = talents;
      final res = await OrgEventService.update(eventId: id, payload: payload);
      if (!_isSuccess(_parseBody(res.body))) return TalentResponseResult.failed;

      final updatedEvent = OrgEventModel.fromJson(
          <String, dynamic>{...current, 'talent_details': talents});
      state = state.copyWith(
        events: [
          for (final e in state.events)
            e.id == updatedEvent.id ? updatedEvent : e,
        ],
      );

      final creatorId = int.tryParse('${current['creator_id']}');
      if (creatorId != null && creatorId > 0) {
        final entry = talents[_talentEntryIndex(talents, talentId)!] as Map;
        final entryName = (entry['name'] ?? '').toString().trim();
        final entryImage = (entry['profile_image'] ?? '').toString().trim();
        unawaited(
          OrgEventNotificationService.sendOrgEventTalentResponseToCreator(
            creatorId: creatorId,
            status: normalized,
            talentName: entryName.isNotEmpty
                ? entryName
                : (HiveStorageService.getName() ?? '').trim(),
            talentProductId: talentId,
            eventId: id,
            eventName: (updatedEvent.eventBasics?.title ?? '').trim(),
            senderImage: entryImage.isNotEmpty
                ? entryImage
                : (HiveStorageService.getProfileImage() ?? '').trim(),
          ),
        );
      }
      return TalentResponseResult.saved;
    } catch (_) {
      return TalentResponseResult.failed;
    }
  }

  void _setError([String message = 'Something went wrong']) {
    state = state.copyWith(isLoading: false, error: message);
  }

  int _compareByNearestEventDate(OrgEventModel a, OrgEventModel b) {
    final da = _firstEventDate(a);
    final db = _firstEventDate(b);
    if (da == null && db == null) return 0;
    if (da == null) return 1;
    if (db == null) return -1;
    return da.compareTo(db);
  }

  DateTime? _firstEventDate(OrgEventModel event) {
    final dates = event.venueDetails?.eventDates ?? const <String>[];
    for (final raw in dates) {
      final parsed = DateTime.tryParse(raw.trim());
      if (parsed != null)
        return DateTime(parsed.year, parsed.month, parsed.day);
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

final publicOrgEventsProvider =
    StateNotifierProvider<PublicOrgEventsNotifier, PublicOrgEventsState>(
  (ref) => PublicOrgEventsNotifier(),
);
