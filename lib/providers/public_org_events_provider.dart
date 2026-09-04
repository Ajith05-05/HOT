import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/services/org_event_service.dart';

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
      if (parsed != null) return DateTime(parsed.year, parsed.month, parsed.day);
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
