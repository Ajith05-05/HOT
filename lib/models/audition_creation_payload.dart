import 'dart:convert';

import 'package:house_of_talent/services/hive_storage_service.dart';

const String kCreateAuditionDraftPayloadKey = 'create_audition_payload_v1';
const String kCreateAuditionDraftStepKey = 'create_audition_step_v1';
const String kCreateAuditionDraftApiIdKey = 'create_audition_api_id_v1';

const int kAuditionCreationPayloadVersion = 1;

String? auditionDateToIso(DateTime? d) {
  if (d == null) return null;
  return '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

DateTime? auditionDateFromIso(String? s) {
  if (s == null || s.trim().isEmpty) return null;
  final t = DateTime.tryParse(s.length == 10 ? '${s}T00:00:00' : s);
  return t == null ? null : DateTime(t.year, t.month, t.day);
}

Map<String, dynamic> buildCreateAuditionPayload({
  required bool isDraft,
  bool includeDraftMetadata = true,
  required int currentStep,
  String auditionStatus = 'Upcoming',
  String? type,
  int? auditionTypeIndex,
  String? auditionTypeTitle,
  required String projectTitle,
  required String description,
  required String location,
  required List<String> genres,
  required String platform,
  required List<String> languages,
  required String auditionMode,
  DateTime? shootStartDate,
  DateTime? wrapDate,
  DateTime? lastDateToRespond,
  int? episodeCount,
  String? frequency,
  int? plannedRoleCount,
  int? weeks,
  int? months,
  String? duration,
  String? slot,
  bool detailsVisibleForPr = false,
  bool prCanRequest = false,
  required List<Map<String, dynamic>> roles,
  int? creatorId,
}) {
  return {
    if (includeDraftMetadata) 'payload_version': kAuditionCreationPayloadVersion,
    if (includeDraftMetadata) 'is_draft': isDraft,
    'audition_status': auditionStatus,
    if (type != null && type.isNotEmpty) 'type': type,
    if (includeDraftMetadata) 'current_step': currentStep,
    if (includeDraftMetadata) 'audition_type_index': auditionTypeIndex,
    if (auditionTypeTitle != null && auditionTypeTitle.isNotEmpty)
      'audition_type_title': auditionTypeTitle,
    'details_visible_for_pr': detailsVisibleForPr,
    'pr_can_request': prCanRequest,
    'audition_mode': auditionMode,
    if (creatorId != null && creatorId > 0) 'creator_id': creatorId,
    'project': {
      'title': projectTitle,
      'description': description,
      'location': location,
      'genres': List<String>.from(genres),
      'platform': platform,
      'languages': List<String>.from(languages),
      'shoot_start_date': auditionDateToIso(shootStartDate),
      'shoot_wrap_date': auditionDateToIso(wrapDate),
      'last_date_to_respond': auditionDateToIso(lastDateToRespond),
      if (episodeCount != null) 'episode_count': episodeCount,
      if (frequency != null && frequency.trim().isNotEmpty)
        'frequency': frequency,
      if (plannedRoleCount != null) 'planned_role_count': plannedRoleCount,
      if (weeks != null) 'weeks': weeks,
      if (months != null) 'months': months,
      if (duration != null && duration.trim().isNotEmpty) 'duration': duration,
      if (slot != null && slot.trim().isNotEmpty) 'slot': slot,
    },
    'roles': roles,
  };
}

Future<void> persistCreateAuditionDraft({
  required Map<String, dynamic> payload,
  required int currentStep,
  int? apiDraftAuditionId,
}) async {
  await HiveStorageService.box.put(
    kCreateAuditionDraftPayloadKey,
    jsonEncode(payload),
  );
  await HiveStorageService.box.put(
    kCreateAuditionDraftStepKey,
    currentStep,
  );
  if (apiDraftAuditionId != null && apiDraftAuditionId > 0) {
    await HiveStorageService.box.put(
      kCreateAuditionDraftApiIdKey,
      apiDraftAuditionId,
    );
  }
}

Future<void> clearCreateAuditionDraft() async {
  await HiveStorageService.box.delete(kCreateAuditionDraftPayloadKey);
  await HiveStorageService.box.delete(kCreateAuditionDraftStepKey);
  await HiveStorageService.box.delete(kCreateAuditionDraftApiIdKey);
}

int? readCreateAuditionDraftApiId() {
  final raw = HiveStorageService.box.get(kCreateAuditionDraftApiIdKey);
  if (raw is int) return raw > 0 ? raw : null;
  final parsed = int.tryParse('$raw');
  return (parsed != null && parsed > 0) ? parsed : null;
}
