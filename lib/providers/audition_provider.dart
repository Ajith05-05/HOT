import 'dart:convert';
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/models/audition_model.dart';
import 'package:house_of_talent/services/audition_service.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/http_logger.dart';

class AuditionState {
  final List<Audition> auditions;
  final Audition? audition;
  final Audition? auditionDetail;
  final bool isLoading;
  final String? error;
  final Map<String, dynamic>? draftPayload;
  final Map<String, dynamic>? responseBody;

  const AuditionState({
    required this.auditions,
    required this.audition,
    required this.auditionDetail,
    required this.isLoading,
    required this.error,
    required this.draftPayload,
    required this.responseBody,
  });

  factory AuditionState.initial() {
    return const AuditionState(
      auditions: <Audition>[],
      audition: null,
      auditionDetail: null,
      isLoading: false,
      error: null,
      draftPayload: null,
      responseBody: null,
    );
  }

  AuditionState copyWith({
    List<Audition>? auditions,
    Audition? audition,
    bool clearAudition = false,
    Audition? auditionDetail,
    bool clearAuditionDetail = false,
    bool? isLoading,
    String? error,
    bool clearError = false,
    Map<String, dynamic>? draftPayload,
    bool clearDraftPayload = false,
    Map<String, dynamic>? responseBody,
    bool clearResponseBody = false,
  }) {
    return AuditionState(
      auditions: auditions ?? this.auditions,
      audition: clearAudition ? null : (audition ?? this.audition),
      auditionDetail:
          clearAuditionDetail ? null : (auditionDetail ?? this.auditionDetail),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      draftPayload:
          clearDraftPayload ? null : (draftPayload ?? this.draftPayload),
      responseBody:
          clearResponseBody ? null : (responseBody ?? this.responseBody),
    );
  }
}

class AuditionNotifier extends StateNotifier<AuditionState> {
  AuditionNotifier() : super(AuditionState.initial());

  void sendNotificationsForNewlyAddedTalentsInBackground({
    required List<Role> oldRoles,
    required List<Role> newRoles,
    required int auditionId,
  }) {
    unawaited(
      _sendNotificationsForNewlyAddedTalents(
        oldRoles: oldRoles,
        newRoles: newRoles,
        auditionId: auditionId,
      ),
    );
  }

  void setPayload(Map<String, dynamic> payload) {
    state = state.copyWith(draftPayload: Map<String, dynamic>.from(payload));
  }

  void clearPayload() {
    state = state.copyWith(clearDraftPayload: true);
  }

  Future<void> getAllAuditions({
    Map<String, dynamic>? find,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    HttpLogger.logEvent('AuditionNotifier.getAllAuditions', 'Fetching auditions', {
      'domain_name': PrimaryConfigData.domainName,
      'find': find,
    });
    try {
      final res = await AuditionService.getAuditions(
        find: find,
      );
      final body = _parseBody(res.body);
      final ok = _isSuccess(body);
      final list = _extractRows(body).map(Audition.fromJson).toList();
      list.removeWhere((a) => a.is_event);
      AuditionService.logTraffic(
        tag: 'AuditionNotifier',
        action: 'FETCH AUDITIONS LIST (PARSED)',
        endpoint: "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionGetall}",
        payload: {"find": find},
        statusCode: res.statusCode,
        response: {
          'count': list.length,
          'is_success': ok,
          'result': body,
        },
      );
      HttpLogger.logEvent('AuditionNotifier.getAllAuditions', 'Auditions fetched', {
        'status_code': res.statusCode,
        'count': list.length,
        'is_success': ok,
      });
      state = state.copyWith(
        isLoading: false,
        error: ok ? null : 'Failed to fetch auditions',
        responseBody: body,
        auditions: list,
      );
    } catch (e, st) {
      HttpLogger.logEvent('AuditionNotifier.getAllAuditions', 'Fetch auditions failed: $e\n$st');
      setError(e.toString());
    }
  }

  Future<void> getAuditionById(int auditionId) async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearAuditionDetail: true,
    );
    HttpLogger.logEvent('AuditionNotifier.getAuditionById', 'Fetching audition details', {
      'domain_name': PrimaryConfigData.domainName,
      'audition_id': auditionId,
    });
    try {
      final res = await AuditionService.getAuditions(find: {"id": auditionId});
      final body = _parseBody(res.body);
      final ok = _isSuccess(body);
      final single = _extractSingle(body);

      AuditionService.logTraffic(
        tag: 'AuditionNotifier',
        action: 'FETCH AUDITION DETAIL (PARSED ID: $auditionId)',
        endpoint: "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionGetall}",
        payload: {"find": {"id": auditionId}},
        statusCode: res.statusCode,
        response: {
          'audition_id': auditionId,
          'is_success': ok,
          'has_data': single != null,
          'result': body,
        },
      );

      HttpLogger.logEvent('AuditionNotifier.getAuditionById', 'Audition details fetched', {
        'audition_id': auditionId,
        'status_code': res.statusCode,
        'is_success': ok,
        'has_data': single != null,
      });

      state = state.copyWith(
        isLoading: false,
        error: ok ? null : 'Failed to fetch audition',
        responseBody: body,
        auditionDetail: single == null
            ? null
            : Audition.fromJson(Map<String, dynamic>.from(single)),
      );
    } catch (e, st) {
      HttpLogger.logEvent('AuditionNotifier.getAuditionById', 'Fetch audition detail failed: $e\n$st');
      setError(e.toString());
    }
  }

  Future<bool> createAudition({Audition? model, bool isEvent = false}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final Map<String, dynamic>? payload =
          model != null ? model.toJson() : state.draftPayload;
      if (payload == null || payload.isEmpty) {
        HttpLogger.logEvent('AuditionNotifier.createAudition', 'Creation aborted: empty payload');
        setError('Failed to create audition');
        return false;
      }

      HttpLogger.logEvent('AuditionNotifier.createAudition', 'Initiating audition creation', {
        'domain_name': PrimaryConfigData.domainName,
        'is_event': isEvent,
        'payload': payload,
      });

      final res = await AuditionService.createAudition(
        payload: payload,
        isEvent: isEvent,
      );
      final body = _parseBody(res.body);
      final ok = _isSuccess(body);
      final created = _extractSingle(body);

      final createdAudition =
          created == null ? state.audition : Audition.fromJson(created);

      AuditionService.logTraffic(
        tag: 'AuditionNotifier',
        action: 'CREATE AUDITION (PARSED)',
        endpoint: "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionCreate}",
        payload: payload,
        statusCode: res.statusCode,
        response: {
          'created_id': createdAudition?.id,
          'is_success': ok,
          'result': body,
        },
      );

      HttpLogger.logEvent('AuditionNotifier.createAudition', 'Audition creation parsed', {
        'domain_name': PrimaryConfigData.domainName,
        'status_code': res.statusCode,
        'is_success': ok,
        'created_id': createdAudition?.id,
        'response': body,
      });

      state = state.copyWith(
        isLoading: false,
        error: ok ? null : 'Failed to create audition',
        responseBody: body,
        audition: createdAudition,
      );
      return ok;
    } catch (e, st) {
      HttpLogger.logEvent('AuditionNotifier.createAudition', 'createAudition error: $e\n$st');
      final errStr = e.toString();
      if (errStr.contains('SocketException') ||
          errStr.contains('Connection refused') ||
          errStr.contains('ClientException')) {
        setError(
            'Unable to connect to audition server (port 7891). The service may be temporarily down.');
      } else {
        setError(e.toString());
      }
      return false;
    }
  }

  Future<bool> updateAudition({
    required Audition model,
    required int auditionId,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final payloadData = model.toJson();
      payloadData.remove('id');
      HttpLogger.logEvent('AuditionNotifier.updateAudition', 'Initiating audition update', {
        'domain_name': PrimaryConfigData.domainName,
        'audition_id': auditionId,
        'payload': payloadData,
      });

      final res = await AuditionService.updateAudition(
        payload: payloadData,
        auditionId: auditionId,
      );
      final body = _parseBody(res.body);
      final ok = _isSuccess(body);
      final updated = _extractSingle(body);

      final updatedAudition =
          updated == null ? state.audition : Audition.fromJson(updated);

      AuditionService.logTraffic(
        tag: 'AuditionNotifier',
        action: 'UPDATE AUDITION (PARSED ID: $auditionId)',
        endpoint: "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionEdit}",
        payload: payloadData,
        statusCode: res.statusCode,
        response: {
          'audition_id': auditionId,
          'is_success': ok,
          'result': body,
        },
      );

      HttpLogger.logEvent('AuditionNotifier.updateAudition', 'Audition update parsed', {
        'domain_name': PrimaryConfigData.domainName,
        'audition_id': auditionId,
        'status_code': res.statusCode,
        'is_success': ok,
        'response': body,
      });

      state = state.copyWith(
        isLoading: false,
        error: ok ? null : 'Failed to update audition',
        responseBody: body,
        audition: updatedAudition,
      );
      return ok;
    } catch (e, st) {
      HttpLogger.logEvent('AuditionNotifier.updateAudition', 'updateAudition error: $e\n$st');
      final errStr = e.toString();
      if (errStr.contains('SocketException') ||
          errStr.contains('Connection refused') ||
          errStr.contains('ClientException')) {
        setError(
            'Unable to connect to audition server (port 7891). The service may be temporarily down.');
      } else {
        setError(e.toString());
      }
      return false;
    }
  }

  void setError([String message = 'Something Went Wrong!']) {
    state = state.copyWith(
      isLoading: false,
      error: message,
    );
  }

  Future<void> _sendNotificationsForNewlyAddedTalents({
    required List<Role> oldRoles,
    required List<Role> newRoles,
    required int auditionId,
  }) async {
    final oldPairs = _buildRoleTalentPairs(oldRoles);
    final newPairs = _buildRoleTalentPairs(newRoles);
    final orgName = (HiveStorageService.getName() ?? '').trim().isNotEmpty
        ? HiveStorageService.getName()!.trim()
        : 'Organization';
    final orgLogo = (HiveStorageService.getProfileImage() ?? '').trim();
    final creatorId = HiveStorageService.getUserId() ?? 0;

    for (final pair in newPairs.entries) {
      if (oldPairs.containsKey(pair.key)) continue;
      final info = pair.value;
      try {
        await AuditionNotificationService
            .sendAuditionRequestNotificationToTalent(
          talentId: info.talentId,
          roleType: info.roleType,
          orgName: orgName,
          creatorId: creatorId,
          senderImage: orgLogo,
          auditionId: auditionId,
        );
      } catch (_) {
        // Ignore per-talent failures so remaining notifications continue.
      }
    }
  }

  Map<String, _RoleTalentInfo> _buildRoleTalentPairs(List<Role> roles) {
    final out = <String, _RoleTalentInfo>{};
    for (final role in roles) {
      if (!role.isSelectionSubmitted) continue;
      final roleType = role.roleType.trim().isNotEmpty
          ? role.roleType.trim()
          : (role.roleTitle.trim().isNotEmpty ? role.roleTitle.trim() : 'role');
      for (final talent in role.selectedTalents) {
        if (talent.id <= 0) continue;
        out['${talent.id}|$roleType'] =
            _RoleTalentInfo(talentId: talent.id, roleType: roleType);
      }
    }
    return out;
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

final auditionProvider = StateNotifierProvider<AuditionNotifier, AuditionState>(
  (ref) => AuditionNotifier(),
);

class _RoleTalentInfo {
  final int talentId;
  final String roleType;
  const _RoleTalentInfo({
    required this.talentId,
    required this.roleType,
  });
}
