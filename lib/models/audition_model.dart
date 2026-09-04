import 'package:house_of_talent/models/audition_availability.dart';
import 'package:house_of_talent/models/talent_audition_scheduling.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';

class Audition {
  final int? id;
  final bool? isActive;
  final DateTime? createdOn;
  final bool is_event;
  final int? creatorId;
  final String auditionStatus;
  final String type;
  final String? auditionTypeTitle;
  final int? auditionTypeIndex;
  final int? currentStep;
  final bool? isDraft;
  final List<int> assignedPrs;
  final String auditionMode;
  final bool detailsVisibleForPr;
  final bool prCanRequest;
  final ProjectModel project;
  final List<Role> roles;
  final Map<String, AuditionDateAvailability> availabilities;

  const Audition({
    required this.id,
    required this.isActive,
    required this.createdOn,
    required this.is_event,
    this.creatorId,
    this.auditionStatus = '',
    this.type = '',
    required this.auditionMode,
    required this.auditionTypeTitle,
    required this.auditionTypeIndex,
    required this.currentStep,
    required this.isDraft,
    required this.assignedPrs,
    required this.detailsVisibleForPr,
    required this.prCanRequest,
    required this.project,
    required this.roles,
    this.availabilities = const {},
  });

  factory Audition.fromJson(Map<String, dynamic> json) {
    final rawCreator = json['creator_id'] ?? json['customer_id'];
    final parsedCreator = int.tryParse('$rawCreator');
    return Audition(
      id: (json['id'] as num?)?.toInt(),
      isActive: json['is_active'] as bool?,
      createdOn: DateTime.tryParse((json['created_on'] ?? '').toString()),
      creatorId:
          (parsedCreator != null && parsedCreator > 0) ? parsedCreator : null,
      auditionStatus: (json['audition_status']).toString(),
      type: (json['type'] ?? '').toString(),
      auditionTypeTitle: json['audition_type_title'],
      auditionMode: json['audition_mode'] ?? '',
      auditionTypeIndex: (json['audition_type_index'] as num?)?.toInt(),
      currentStep: (json['current_step'] as num?)?.toInt(),
      isDraft: json['is_draft'],
      is_event: json['is_event'] ?? false,
      assignedPrs: (json['assigned_prs'] is List)
          ? List<int>.from(
              (json['assigned_prs'] as List)
                  .map((e) => int.tryParse('$e') ?? 0)
                  .where((id) => id > 0),
            )
          : const <int>[],
      detailsVisibleForPr: json['details_visible_for_pr'] ?? false,
      prCanRequest: json['pr_can_request'] ?? false,
      project: ProjectModel.fromJson(json['project'] ?? {}),
      roles:
          (json['roles'] as List?)?.map((e) => Role.fromJson(e)).toList() ?? [],
      availabilities: AuditionDateAvailability.mapFromJson(
        json['availabilities'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    final cid = creatorId;
    final typeIndex = auditionTypeIndex;
    final step = currentStep;
    final draft = isDraft;
    return {
      'id': id,
      'is_active': isActive,
      'created_on': createdOn?.toIso8601String(),
      if (cid != null && cid > 0) 'creator_id': cid,
      'audition_status': auditionStatus,
      'type': type,
      'audition_type_title': auditionTypeTitle,
      if (typeIndex != null) 'audition_type_index': typeIndex,
      if (step != null) 'current_step': step,
      if (draft != null) 'is_draft': draft,
      'assigned_prs': assignedPrs,
      'details_visible_for_pr': detailsVisibleForPr,
      'audition_mode': auditionMode,
      'pr_can_request': prCanRequest,
      'project': project.toJson(),
      'roles': roles.map((e) => e.toJson()).toList(),
      'availabilities': AuditionDateAvailability.mapToJson(availabilities),
    };
  }

  /// Roles on this audition that should be visible to [talentId].
  ///
  /// - `selection_folder: sent` → visible
  /// - Published audition (`is_draft: false`) with this talent on the role → visible
  ///   (recovers invites stuck on folder=draft)
  /// - Draft audition with engaged status / offered slots → visible
  List<Role> submittedRolesForTalent(int talentId) {
    if (talentId <= 0) return const [];
    final auditionPublished = isDraft == false;
    return roles.where((role) {
      if (!role.selectedTalents.any((t) => t.id == talentId)) return false;
      if (role.isSelectionSubmitted) return true;
      if (auditionPublished) return true;
      return role.isVisibleToTalent(talentId);
    }).toList();
  }

  bool hasSubmittedRoleForTalent(int talentId) =>
      submittedRolesForTalent(talentId).isNotEmpty;

  /// Slot key → talent who chose that calendar timing (for org lock UI).
  Map<String, AuditionSlotClaim> slotClaimsByKey() =>
      slotClaimsFromRoles(roles);
}

/// Collect chosen-slot claims across roles for org calendar / offer sheets.
Map<String, AuditionSlotClaim> slotClaimsFromRoles(Iterable<Role> roles) {
  final out = <String, AuditionSlotClaim>{};
  for (final role in roles) {
    final roleLabel = role.roleTitle.trim().isNotEmpty
        ? role.roleTitle.trim()
        : role.roleType.trim();
    for (final talent in role.selectedTalents) {
      if (talent.id <= 0) continue;
      final scheduling = role.talentScheduling[talent.id.toString()];
      final chosen = scheduling?.chosenSlot;
      if (chosen == null) continue;
      final image = talent.image.trim().isNotEmpty
          ? talent.image.trim()
          : talent.profileImage.trim();
      out[chosen.slotKey()] = AuditionSlotClaim(
        talentId: talent.id,
        name: talent.name.trim().isEmpty ? 'Talent' : talent.name.trim(),
        imageUrl: image,
        roleLabel: roleLabel,
      );
    }
  }
  return out;
}

class ProjectModel {
  final String title;
  final String description;
  final String location;
  final List<String> genres;
  final String platform;
  final List<String> languages;
  final String? shootStartDate;
  final String? shootWrapDate;
  final String? lastDateToRespond;
  final int? episodeCount;
  final String? frequency;
  final int? weeks;
  final int? months;
  final String? duration;
  final String? slot;
  final int? plannedRoleCount;

  const ProjectModel({
    required this.title,
    required this.description,
    required this.location,
    required this.genres,
    required this.platform,
    required this.languages,
    this.shootStartDate,
    this.shootWrapDate,
    this.lastDateToRespond,
    this.episodeCount,
    this.frequency,
    this.weeks,
    this.months,
    this.duration,
    this.slot,
    this.plannedRoleCount,
  });

  factory ProjectModel.fromJson(Map<String, dynamic> json) {
    return ProjectModel(
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      location: json['location'] ?? '',
      genres: List<String>.from(json['genres'] ?? []),
      platform: json['platform'] ?? '',
      languages: List<String>.from(json['languages'] ?? []),
      shootStartDate: json['shoot_start_date'],
      shootWrapDate: json['shoot_wrap_date'],
      lastDateToRespond: json['last_date_to_respond'],
      episodeCount: (json['episode_count'] as num?)?.toInt(),
      frequency: json['frequency']?.toString(),
      weeks: (json['weeks'] as num?)?.toInt(),
      months: (json['months'] as num?)?.toInt(),
      duration: json['duration']?.toString(),
      slot: json['slot']?.toString(),
      plannedRoleCount: (json['planned_role_count'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'location': location,
      'genres': genres,
      'platform': platform,
      'languages': languages,
      'shoot_start_date': shootStartDate,
      'shoot_wrap_date': shootWrapDate,
      'last_date_to_respond': lastDateToRespond,
      if (episodeCount != null) 'episode_count': episodeCount,
      if (frequency != null && frequency!.trim().isNotEmpty)
        'frequency': frequency,
      if (weeks != null) 'weeks': weeks,
      if (months != null) 'months': months,
      if (duration != null && duration!.trim().isNotEmpty) 'duration': duration,
      if (slot != null && slot!.trim().isNotEmpty) 'slot': slot,
      if (plannedRoleCount != null) 'planned_role_count': plannedRoleCount,
    };
  }
}

class Role {
  final int roleCount;
  final String roleType;
  final String roleTitle;
  final String roleStatus;
  final String characterBrief;
  final List<String> category;
  final String gender;
  final int ageMin;
  final int ageMax;
  final String city;
  final String state;
  final String experience;
  final List<String> languages;
  final String eyeColor;
  final String skinTone;
  final List<TalentModel> selectedTalents;
  final Map<String, String> selectedTalentStatus;
  final Map<String, TalentAuditionScheduling> talentScheduling;
  /// Openings needed for this named role (web series / serials casting).
  final int headcount;
  /// 1-based slot under the parent role listing (headcount profile index).
  final int slotIndex;
  /// UI/API folder: `draft` (not visible to talents) or `sent` (submitted/published).
  final String selectionFolder;

  /// True when this role's talent selection is published to talents.
  bool get isSelectionSubmitted {
    final folder = selectionFolder.trim().toLowerCase();
    if (folder == 'draft') return false;
    if (folder == 'sent') return true;
    // Legacy rows without an explicit folder stay visible to talents.
    return true;
  }

  /// True while org is still drafting this role (hidden from talent side).
  bool get isSelectionDraft => !isSelectionSubmitted;

  /// Whether this role should appear for [talentId] on talent screens.
  bool isVisibleToTalent(int talentId) {
    if (talentId <= 0) return false;
    if (!selectedTalents.any((t) => t.id == talentId)) return false;
    if (isSelectionSubmitted) return true;

    final status =
        (selectedTalentStatus[talentId.toString()] ?? '').trim().toLowerCase();
    const engaged = <String>{
      'accepted',
      'interested',
      'denied',
      'rejected',
      'finalized',
    };
    if (engaged.contains(status)) return true;

    final scheduling = talentScheduling[talentId.toString()];
    return scheduling != null && scheduling.hasOffers;
  }

  const Role({
    required this.roleCount,
    required this.roleType,
    required this.roleTitle,
    this.roleStatus = 'Open',
    required this.characterBrief,
    required this.category,
    required this.gender,
    required this.ageMin,
    required this.ageMax,
    required this.city,
    this.state = '',
    this.experience = '',
    this.languages = const <String>[],
    this.eyeColor = '',
    this.skinTone = '',
    required this.selectedTalents,
    required this.selectedTalentStatus,
    this.talentScheduling = const {},
    this.headcount = 1,
    this.slotIndex = 1,
    this.selectionFolder = '',
  });

  Role copyWith({
    int? roleCount,
    String? roleType,
    String? roleTitle,
    String? roleStatus,
    String? characterBrief,
    List<String>? category,
    String? gender,
    int? ageMin,
    int? ageMax,
    String? city,
    String? state,
    String? experience,
    List<String>? languages,
    String? eyeColor,
    String? skinTone,
    List<TalentModel>? selectedTalents,
    Map<String, String>? selectedTalentStatus,
    Map<String, TalentAuditionScheduling>? talentScheduling,
    int? headcount,
    int? slotIndex,
    String? selectionFolder,
  }) {
    return Role(
      roleCount: roleCount ?? this.roleCount,
      roleType: roleType ?? this.roleType,
      roleTitle: roleTitle ?? this.roleTitle,
      roleStatus: roleStatus ?? this.roleStatus,
      characterBrief: characterBrief ?? this.characterBrief,
      category: category ?? this.category,
      gender: gender ?? this.gender,
      ageMin: ageMin ?? this.ageMin,
      ageMax: ageMax ?? this.ageMax,
      city: city ?? this.city,
      state: state ?? this.state,
      experience: experience ?? this.experience,
      languages: languages ?? this.languages,
      eyeColor: eyeColor ?? this.eyeColor,
      skinTone: skinTone ?? this.skinTone,
      selectedTalents: selectedTalents ?? this.selectedTalents,
      selectedTalentStatus: selectedTalentStatus ?? this.selectedTalentStatus,
      talentScheduling: talentScheduling ?? this.talentScheduling,
      headcount: headcount ?? this.headcount,
      slotIndex: slotIndex ?? this.slotIndex,
      selectionFolder: selectionFolder ?? this.selectionFolder,
    );
  }

  factory Role.fromJson(Map<String, dynamic> json) {
    final statusRaw = json['talent_status'] ?? json['talent_status_map'];
    final status = <String, String>{};
    if (statusRaw is Map) {
      statusRaw.forEach((key, value) {
        status[key.toString()] = value.toString();
      });
    }
    final selectedTalentsRaw = json['talents'];
    final parsedTalents = <TalentModel>[];
    if (selectedTalentsRaw is List) {
      for (final item in selectedTalentsRaw) {
        final parsed = _toTalentModel(item);
        if (parsed != null) parsedTalents.add(parsed);
      }
    }

    return Role(
      roleCount: json['role_count'] ?? 0,
      roleType: json['role_type'] ?? '',
      roleTitle: json['role_title'] ?? '',
      roleStatus: (json['role_status'] ?? 'Open').toString(),
      characterBrief: json['character_brief'] ?? '',
      category: List<String>.from(json['category'] ?? []),
      gender: json['gender'] ?? '',
      ageMin: json['age_min'] ?? 0,
      ageMax: json['age_max'] ?? 0,
      city: json['city'] ?? '',
      state: json['state'] ?? '',
      experience:
          (json['experience'] ?? json['experience_level'] ?? '').toString(),
      languages: (json['languages'] is List)
          ? List<String>.from(json['languages'])
          : const <String>[],
      eyeColor: (json['eye_color'] ?? '').toString(),
      skinTone: (json['skin_tone'] ?? '').toString(),
      selectedTalents: parsedTalents,
      selectedTalentStatus: status,
      talentScheduling: TalentAuditionScheduling.mapFromJson(
        json['talent_scheduling'],
      ),
      headcount: (json['headcount'] as num?)?.toInt() ?? 1,
      slotIndex: (json['slot_index'] as num?)?.toInt() ?? 1,
      selectionFolder: (json['selection_folder'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'role_count': roleCount,
      'role_type': roleType,
      'role_title': roleTitle,
      'role_status': roleStatus,
      'character_brief': characterBrief,
      'category': category,
      'gender': gender,
      'age_min': ageMin,
      'age_max': ageMax,
      'city': city,
      'state': state,
      'experience': experience,
      'languages': languages,
      'eye_color': eyeColor,
      'skin_tone': skinTone,
      'talents':
          selectedTalents.map((e) => e.toAuditionSelectionSnapshot()).toList(),
      'talent_status': selectedTalentStatus,
      if (talentScheduling.isNotEmpty)
        'talent_scheduling':
            TalentAuditionScheduling.mapToJson(talentScheduling),
      'headcount': headcount,
      'slot_index': slotIndex,
      'selection_folder': selectionFolder,
    };
  }

  static TalentModel? _toTalentModel(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return TalentModel.fromSelectedTalentJson(raw);
    }
    if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      return TalentModel.fromSelectedTalentJson(map);
    }

    final id = int.tryParse('$raw');
    if (id == null || id <= 0) return null;
    // Fallback when API returns talents as list of ids.
    return TalentModel(
      id: id,
      customerId: 0,
      allowPr: false,
      industryExperience: 0,
      name: '',
      image: '',
      profileImage: '',
      categoryNames: const <String>[],
      assets: const [],
      categories: const [],
      age: 0,
      about: '',
      gender: '',
      likeCount: 0,
      events: const <EventModel>[],
    );
  }
}
