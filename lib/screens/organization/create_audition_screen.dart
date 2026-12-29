import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/models/audition_creation_payload.dart';
import 'package:house_of_talent/models/audition_availability.dart';
import 'package:house_of_talent/models/audition_model.dart';
import 'package:house_of_talent/models/talent_audition_scheduling.dart';
import 'package:house_of_talent/providers/audition_provider.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';
import 'package:house_of_talent/providers/org_user_provider.dart';
import 'package:house_of_talent/screens/feed/feed_screen.dart';
import 'package:house_of_talent/screens/shared/success_screen.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/services/audition_service.dart';
import 'package:house_of_talent/services/category_service.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/data/india_locations.dart';
import 'package:house_of_talent/widgets/india_city_picker.dart';
import 'package:house_of_talent/widgets/audition_timing_offer_sheet.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:intl/intl.dart';

class CreateAuditionScreen extends ConsumerStatefulWidget {
  const CreateAuditionScreen({super.key});

  @override
  ConsumerState<CreateAuditionScreen> createState() =>
      _CreateAuditionScreenState();
}

/// One role on casting step (name, description, gender + talent picks).
class _RoleShell {
  int roleNumber;
  final TextEditingController titleController;
  final TextEditingController descriptionController;
  String gender;
  bool isConfigured;
  Role? character;

  _RoleShell({
    required this.roleNumber,
    String? title,
    String? description,
    this.gender = '',
    this.isConfigured = false,
    Role? initialCharacter,
  })  : titleController = TextEditingController(
          text: (title ?? '').trim(),
        ),
        descriptionController = TextEditingController(
          text: (description ?? '').trim(),
        ),
        character = initialCharacter {
    if (initialCharacter != null) {
      gender = initialCharacter.gender.trim().isNotEmpty
          ? initialCharacter.gender.trim()
          : gender;
      isConfigured = gender.isNotEmpty &&
          (titleController.text.trim().isNotEmpty ||
              initialCharacter.roleTitle.trim().isNotEmpty);
    }
  }

  String get title {
    final t = titleController.text.trim();
    return t.isEmpty ? 'Role - $roleNumber' : t;
  }

  bool get hasName => titleController.text.trim().isNotEmpty;

  bool get hasSelectedTalents =>
      character != null && character!.selectedTalents.isNotEmpty;

  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
  }
}

class _CreateAuditionScreenState extends ConsumerState<CreateAuditionScreen> {
  static const int totalSteps = 4;
  int currentStep = 0;
  final Map<String, String> _errors = {};
  bool _hasSubmittedStep = false;

  final List<AuditionTypeOption> _auditionTypes = const [
    AuditionTypeOption(
      icon: '🎬',
      title: 'Movie',
      subtitle: 'Feature film casting',
    ),
    AuditionTypeOption(
      icon: '📺',
      title: 'TV Shows',
      subtitle: 'Reality, talk, game shows',
    ),
    AuditionTypeOption(
      icon: '📹',
      title: 'Short Films',
      subtitle: 'Indie & concept-based films',
    ),
    AuditionTypeOption(
      icon: '🎞️',
      title: 'Web Series',
      subtitle: 'OTT & digital series',
    ),
    AuditionTypeOption(
      icon: '📡',
      title: 'Serials',
      subtitle: 'Daily / weekly TV serials',
    ),
    AuditionTypeOption(
      icon: '📢',
      title: 'Commercials',
      subtitle: 'Brand ads',
    ),
    AuditionTypeOption(
      icon: '🎸',
      title: 'Concert',
      subtitle: 'Live music event',
    ),
    AuditionTypeOption(
      icon: '📲',
      title: 'Photoshoot',
      subtitle: 'Photo sessions',
    ),
    AuditionTypeOption(
      icon: '✅',
      title: 'Promotions',
      subtitle: 'Brand endorsements',
    ),
  ];

  int? _selectedAuditionType;
  final TextEditingController _projectTitleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final List<String> _genreOptions = [
    'Rom-Com',
    'Comedy',
    'Reality Show',
    'Game Show',
    'Action',
    'Drama',
    'Thriller',
    'Horror',
    'Romance',
    'Fantasy',
    'Sci-Fi',
    'Mystery',
    'Crime',
    'Adventure',
    'Musical',
    'Family',
    'Kids',
    'Sports',
    'Psychological',
  ];
  final List<String> _platformOptions = [
    'TV Show',
    'Netflix',
    'Prime Video',
    'JioHotstar',
    'ZEE5',
    'Sony LIV',
    'Sun NXT',
    'Aha',
    'ManoramaMAX',
    'Hoichoi',
    'Chaupal',
    'ShemarooMe',
    'Ultra Play',
    'Stage',
    'ETV Win',
  ];
  static const String _tvShowPlatform = 'TV Show';
  static const List<String> _movieReleaseOptions = ['OTT', 'Theatre'];
  String _selectedMovieReleaseType = '';
  final List<String> _languageOptions = [
    'Tamil',
    'English',
    'Telugu',
    'Hindi',
    'Malayalam',
    'Kannada',
  ];
  final Set<String> _selectedGenres = {};
  String _selectedPlatform = '';
  final Set<String> _selectedLanguages = {};
  DateTime? _shootStartDate;
  DateTime? _wrapDate;
  DateTime? _lastDateToRespondDate;
  final List<Role> _roles = [];
  final List<_RoleShell> _roleShells = [];
  final TextEditingController _episodeCountController = TextEditingController();
  final TextEditingController _roleCountController = TextEditingController();
  final TextEditingController _weeksController = TextEditingController();
  final TextEditingController _slotController = TextEditingController();
  String _selectedFrequency = '';
  String _selectedSlot = '';
  final List<String> _frequencyOptions = const [
    'Weekly',
    'Bi-Weekly',
    'Monthly',
  ];
  static const List<String> _slotTimeOptions = [
    '12 AM',
    '1 AM',
    '2 AM',
    '3 AM',
    '4 AM',
    '5 AM',
    '6 AM',
    '7 AM',
    '8 AM',
    '9 AM',
    '10 AM',
    '11 AM',
    '12 PM',
    '1 PM',
    '2 PM',
    '3 PM',
    '4 PM',
    '5 PM',
    '6 PM',
    '7 PM',
    '8 PM',
    '9 PM',
    '10 PM',
    '11 PM',
  ];
  int? _apiDraftAuditionId;
  int _selectedRoleShellIndex = 0;
  bool _castingOverviewExpanded = false;
  bool _inlineTalentSearchActive = false;
  bool _inlineTalentSearchFocused = false;
  String _inlineTalentSearchQuery = '';
  final TextEditingController _inlineTalentSearchController =
      TextEditingController();
  final FocusNode _inlineTalentSearchFocus = FocusNode();

  bool get _isSeriesStyleAudition {
    if (_selectedAuditionType == null) return false;
    final title = _auditionTypes[_selectedAuditionType!].title.toLowerCase();
    return title == 'web series' || title == 'tv shows' || title == 'serials';
  }

  String? get _selectedAuditionTypeTitle {
    if (_selectedAuditionType == null) return null;
    return _auditionTypes[_selectedAuditionType!].title;
  }

  bool get _isTvShowsAudition =>
      _selectedAuditionTypeTitle?.toLowerCase() == 'tv shows';

  bool get _isWebSeriesAudition =>
      _selectedAuditionTypeTitle?.toLowerCase() == 'web series';

  bool get _isSerialsAudition =>
      _selectedAuditionTypeTitle?.toLowerCase() == 'serials';

  bool get _isMovieAudition =>
      _selectedAuditionTypeTitle?.toLowerCase() == 'movie';

  bool get _needsStreamingPlatformPicker =>
      _isWebSeriesAudition || _isSerialsAudition;

  List<String> get _streamingPlatformOptions => _platformOptions
      .where((platform) => platform != _tvShowPlatform)
      .toList(growable: false);

  List<String> _platformPickerOptions() {
    if (_isWebSeriesAudition) return _streamingPlatformOptions;
    if (_isSerialsAudition) return _platformOptions;
    return _platformOptions;
  }

  void _restoreMoviePlatformFromDraft(String platform) {
    final value = platform.trim();
    if (value == 'Theatre') {
      _selectedMovieReleaseType = 'Theatre';
      _selectedPlatform = 'Theatre';
      return;
    }
    if (_streamingPlatformOptions.contains(value)) {
      _selectedMovieReleaseType = 'OTT';
      _selectedPlatform = value;
      return;
    }
    if (value == 'OTT') {
      _selectedMovieReleaseType = 'OTT';
      _selectedPlatform = '';
      return;
    }
    _selectedMovieReleaseType = '';
    _selectedPlatform = value;
  }

  bool get _isMoviePlatformComplete {
    if (!_isMovieAudition) return _selectedPlatform.trim().isNotEmpty;
    if (_selectedMovieReleaseType == 'Theatre') {
      return _selectedPlatform == 'Theatre';
    }
    if (_selectedMovieReleaseType == 'OTT') {
      return _streamingPlatformOptions.contains(_selectedPlatform);
    }
    return false;
  }

  void _applyDefaultPlatformForAuditionType() {
    if (_isTvShowsAudition) {
      _selectedPlatform = _tvShowPlatform;
      return;
    }
    final options = _platformPickerOptions();
    if (_isMovieAudition) {
      _selectedMovieReleaseType = '';
      _selectedPlatform = '';
      return;
    }
    if (_needsStreamingPlatformPicker) {
      if (_selectedPlatform.isEmpty || !options.contains(_selectedPlatform)) {
        _selectedPlatform = '';
      }
      return;
    }
    if (_selectedPlatform == _tvShowPlatform ||
        !options.contains(_selectedPlatform)) {
      _selectedPlatform = '';
    }
  }

  Future<bool> handleBackNavigation() async {
    _dismissKeyboard();
    if (currentStep > 0) {
      setState(() {
        currentStep--;
        _hasSubmittedStep = false;
        _errors.clear();
      });
      return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _inlineTalentSearchFocus.addListener(_onInlineTalentSearchFocusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDraftFromStorage();
    });
  }

  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void _onInlineTalentSearchFocusChanged() {
    if (!mounted) return;
    final focused = _inlineTalentSearchFocus.hasFocus;
    if (focused == _inlineTalentSearchFocused) return;
    setState(() => _inlineTalentSearchFocused = focused);
  }

  bool _shouldHideBottomChrome(BuildContext context) {
    if (MediaQuery.viewInsetsOf(context).bottom > 0) return true;
    return currentStep == 2 &&
        _inlineTalentSearchActive &&
        _inlineTalentSearchFocused;
  }

  bool _shouldHideCastingSearchChrome(BuildContext context) {
    if (!_inlineTalentSearchActive) return false;
    return _inlineTalentSearchFocused ||
        MediaQuery.viewInsetsOf(context).bottom > 0;
  }

  @override
  void dispose() {
    _projectTitleController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    _episodeCountController.dispose();
    _roleCountController.dispose();
    _weeksController.dispose();
    _slotController.dispose();
    for (final shell in _roleShells) {
      shell.dispose();
    }
    _inlineTalentSearchFocus.removeListener(_onInlineTalentSearchFocusChanged);
    _inlineTalentSearchController.dispose();
    _inlineTalentSearchFocus.dispose();
    super.dispose();
  }

  void _resetInlineTalentSearch() {
    _inlineTalentSearchActive = false;
    _inlineTalentSearchFocused = false;
    _inlineTalentSearchQuery = '';
    _inlineTalentSearchController.clear();
    _inlineTalentSearchFocus.unfocus();
  }

  Map<String, dynamic> _buildAuditionPayload({
    required bool isDraft,
    bool includeDraftMetadata = true,
  }) {
    _syncRolesFromShells();
    final selectedType = _selectedAuditionType != null
        ? _auditionTypes[_selectedAuditionType!].title
        : null;
    final episodeCount = int.tryParse(_episodeCountController.text.trim());
    final plannedRoleCount = int.tryParse(_roleCountController.text.trim());
    final periodCount = int.tryParse(_weeksController.text.trim());
    final frequencyKey = _selectedFrequency.trim().toLowerCase();
    final isWeeklyStyle = frequencyKey == 'weekly' ||
        frequencyKey == 'bi-weekly' ||
        frequencyKey == 'biweekly';
    final isMonthly = frequencyKey == 'monthly';
    return buildCreateAuditionPayload(
      isDraft: isDraft,
      includeDraftMetadata: includeDraftMetadata,
      auditionStatus: 'upcoming',
      type: selectedType,
      currentStep: currentStep,
      auditionTypeIndex: _selectedAuditionType,
      auditionTypeTitle: selectedType,
      projectTitle: _projectTitleController.text.trim(),
      description: _descriptionController.text.trim(),
      location: _locationController.text.trim(),
      genres: _selectedGenres.toList(),
      platform: _selectedPlatform,
      languages: _selectedLanguages.toList(),
      auditionMode: 'Closed Audition',
      shootStartDate: _shootStartDate,
      wrapDate: _wrapDate,
      lastDateToRespond: _effectiveLastDateToRespondDate(),
      episodeCount: _isSeriesStyleAudition ? episodeCount : null,
      frequency: _isSeriesStyleAudition ? _selectedFrequency : null,
      plannedRoleCount: plannedRoleCount,
      weeks: _isSeriesStyleAudition && isWeeklyStyle ? periodCount : null,
      months: _isSeriesStyleAudition && isMonthly ? periodCount : null,
      duration: null,
      slot: _isSeriesStyleAudition
          ? (_selectedSlot.trim().isNotEmpty
              ? _selectedSlot.trim()
              : _slotController.text.trim())
          : null,
      roles: _roles
          .map(
            (role) => _roleToMap(
              role,
              forceSentIfHasTalents: !isDraft,
            ),
          )
          .toList(),
      creatorId: HiveStorageService.getUserId(),
    );
  }

  void _syncRolesFromShells() {
    final flattened = <Role>[];
    for (final shell in _roleShells) {
      if (!shell.isConfigured && shell.character == null) continue;
      final base = shell.character ??
          Role(
            roleCount: shell.roleNumber,
            roleType: '',
            roleTitle: shell.title,
            characterBrief: shell.descriptionController.text.trim(),
            gender: shell.gender,
            ageMin: 0,
            ageMax: 0,
            city: '',
            category: const [],
            selectedTalents: const [],
            selectedTalentStatus: const {},
            headcount: 1,
            slotIndex: 1,
            selectionFolder: 'draft',
          );
      flattened.add(
        base.copyWith(
          roleCount: shell.roleNumber,
          roleTitle: shell.title,
          characterBrief: shell.descriptionController.text.trim(),
          gender: shell.gender,
          headcount: 1,
          slotIndex: 1,
        ),
      );
    }
    _roles
      ..clear()
      ..addAll(flattened);
  }

  void _seedRoleShells(int count) {
    final n = count.clamp(1, 50);
    final previous = Map<int, _RoleShell>.fromEntries(
      _roleShells.map((s) => MapEntry(s.roleNumber, s)),
    );
    for (final shell in _roleShells) {
      if (!previous.containsKey(shell.roleNumber)) shell.dispose();
    }
    _roleShells.clear();
    for (var i = 1; i <= n; i++) {
      final existing = previous.remove(i);
      if (existing != null) {
        existing.roleNumber = i;
        _roleShells.add(existing);
      } else {
        _roleShells.add(_RoleShell(roleNumber: i));
      }
    }
    for (final leftover in previous.values) {
      leftover.dispose();
    }
  }

  Future<bool> _confirmDestructiveAction({
    required String title,
    required String message,
  }) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              decoration: BoxDecoration(
                color: const Color(0xFF1C1E24),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    message,
                    style: const TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2F3135),
                              foregroundColor: Colors.white70,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.redAccent,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Remove'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    return confirmed == true;
  }

  Future<void> _confirmAndRemoveRoleShell(int index) async {
    if (index < 0 || index >= _roleShells.length) return;
    final shell = _roleShells[index];
    final roleLabel = shell.title.trim();

    final ok = await _confirmDestructiveAction(
      title: 'Remove $roleLabel?',
      message:
          'If deleted, any character and talents you chose for this role will be removed.',
    );
    if (ok && mounted) {
      await _removeRoleShellAt(index);
    }
  }

  Future<void> _removeRoleShellAt(int index) async {
    if (index < 0 || index >= _roleShells.length) return;
    setState(() {
      final removed = _roleShells.removeAt(index);
      removed.dispose();
      // Keep remaining roleNumbers stable so sibling drafts are not collapsed.
      _roleCountController.text = '${_roleShells.length}';
      _selectedRoleShellIndex = _roleShells.isEmpty
          ? 0
          : (index > 0 ? index - 1 : 0).clamp(0, _roleShells.length - 1);
      _syncRolesFromShells();
      _updateFieldError('roles');
    });
    await _persistApiDraft(showFeedback: false);
  }

  void _rebuildShellsFromRoles(List<Role> roles) {
    for (final shell in _roleShells) {
      shell.dispose();
    }
    _roleShells.clear();
    if (roles.isEmpty) return;

    final byRole = <int, List<Role>>{};
    for (final role in roles) {
      byRole.putIfAbsent(role.roleCount, () => []).add(role);
    }
    final keys = byRole.keys.toList()..sort();
    for (final key in keys) {
      final group = byRole[key]!;
      group.sort((a, b) => a.slotIndex.compareTo(b.slotIndex));
      _roleShells.add(
        _RoleShell(
          roleNumber: key,
          title: group.first.roleTitle,
          description: group.first.characterBrief,
          gender: group.first.gender,
          isConfigured: group.first.gender.trim().isNotEmpty &&
              group.first.roleTitle.trim().isNotEmpty,
          initialCharacter: group.first,
        ),
      );
    }
  }

  Map<String, dynamic> _roleToMap(Role r,
      {bool forceSentIfHasTalents = false}) {
    final folder = (forceSentIfHasTalents &&
            r.selectedTalents.isNotEmpty &&
            r.selectionFolder.trim().toLowerCase() != 'sent')
        ? 'sent'
        : r.selectionFolder;
    return {
      'role_count': r.roleCount,
      'role_type': r.roleType,
      'role_title': r.roleTitle,
      'role_status': r.roleStatus,
      'character_brief': r.characterBrief,
      'category': List<String>.from(r.category),
      'gender': r.gender,
      'age_min': r.ageMin.toInt(),
      'age_max': r.ageMax.toInt(),
      'city': r.city,
      'state': r.state,
      'experience': r.experience,
      'languages': List<String>.from(r.languages),
      'eye_color': r.eyeColor,
      'skin_tone': r.skinTone,
      'talents': r.selectedTalents
          .map((t) => t.toAuditionSelectionSnapshot())
          .toList(),
      'talent_status': Map<String, String>.from(r.selectedTalentStatus),
      if (r.talentScheduling.isNotEmpty)
        'talent_scheduling':
            TalentAuditionScheduling.mapToJson(r.talentScheduling),
      'headcount': r.headcount,
      'slot_index': r.slotIndex,
      'selection_folder': folder.isEmpty ? 'draft' : folder,
    };
  }

  Role _roleFromMap(Map<String, dynamic> m) {
    final talents = <TalentModel>[];
    final raw = m['talents'];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          talents.add(
            TalentModel.fromSelectedTalentJson(Map<String, dynamic>.from(e)),
          );
        }
      }
    }
    return Role(
      roleCount: (m['role_count'] as num?)?.toInt() ?? 1,
      roleType: m['role_type']?.toString() ?? '',
      roleTitle: m['role_title']?.toString() ?? '',
      roleStatus: (m['role_status'] ?? 'open').toString(),
      characterBrief: m['character_brief']?.toString() ?? '',
      category: (m['category'] is List)
          ? (m['category'] as List).map((e) => e.toString()).toList()
          : <String>[],
      gender: m['gender']?.toString() ?? '',
      ageMin: (m['age_min'] as num?)?.toInt() ?? 0,
      ageMax: (m['age_max'] as num?)?.toInt() ?? 0,
      city: m['city']?.toString() ?? '',
      state: m['state']?.toString() ?? '',
      experience: (m['experience'] ?? m['experience_level'] ?? '').toString(),
      languages: (m['languages'] is List)
          ? (m['languages'] as List).map((e) => e.toString()).toList()
          : <String>[],
      eyeColor: (m['eye_color'] ?? '').toString(),
      skinTone: (m['skin_tone'] ?? '').toString(),
      selectedTalents: talents,
      selectedTalentStatus: (m['talent_status'] is Map)
          ? (m['talent_status'] as Map).map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            )
          : (m['talent_status_map'] is Map)
              ? (m['talent_status_map'] as Map).map(
                  (key, value) => MapEntry(key.toString(), value.toString()),
                )
              : {
                  for (final t in talents) t.id.toString(): 'pending',
                },
      talentScheduling: TalentAuditionScheduling.mapFromJson(
        m['talent_scheduling'],
      ),
      headcount: (m['headcount'] as num?)?.toInt() ?? 1,
      slotIndex: (m['slot_index'] as num?)?.toInt() ?? 1,
      selectionFolder: (m['selection_folder'] ?? '').toString(),
    );
  }

  Future<void> _clearDraftFromStorage() async {
    await clearCreateAuditionDraft();
    _apiDraftAuditionId = null;
  }

  Future<void> _loadDraftFromStorage() async {
    try {
      _apiDraftAuditionId = readCreateAuditionDraftApiId();
      final raw = HiveStorageService.box.get(kCreateAuditionDraftPayloadKey);
      if (raw == null || raw is! String || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final map = Map<String, dynamic>.from(decoded);
      if ((map['payload_version'] as num?)?.toInt() !=
          kAuditionCreationPayloadVersion) {
        return;
      }
      final project = Map<String, dynamic>.from(map['project'] ?? {});
      final stepFromHive =
          HiveStorageService.box.get(kCreateAuditionDraftStepKey);
      final savedStep = stepFromHive is int
          ? stepFromHive
          : (map['current_step'] as num?)?.toInt() ?? 0;
      final rolesRaw = map['roles'];
      final roles = <Role>[];
      if (rolesRaw is List) {
        for (final e in rolesRaw) {
          if (e is Map) {
            roles.add(_roleFromMap(Map<String, dynamic>.from(e)));
          }
        }
      }
      if (!mounted) return;
      setState(() {
        currentStep = savedStep.clamp(0, totalSteps - 1);
        final idx = (map['audition_type_index'] as num?)?.toInt();
        _selectedAuditionType =
            idx != null && idx >= 0 && idx < _auditionTypes.length ? idx : null;
        _projectTitleController.text = project['title']?.toString() ?? '';
        _descriptionController.text = project['description']?.toString() ?? '';
        _locationController.text = project['location']?.toString() ?? '';
        _selectedGenres
          ..clear()
          ..addAll((project['genres'] is List)
              ? (project['genres'] as List).map((e) => e.toString()).toSet()
              : <String>{});
        _selectedPlatform = project['platform']?.toString() ?? '';
        if (_selectedAuditionType != null &&
            _auditionTypes[_selectedAuditionType!].title.toLowerCase() ==
                'movie') {
          _restoreMoviePlatformFromDraft(_selectedPlatform);
        }
        _selectedLanguages
          ..clear()
          ..addAll((project['languages'] is List)
              ? (project['languages'] as List).map((e) => e.toString()).toSet()
              : <String>{});
        _shootStartDate =
            auditionDateFromIso(project['shoot_start_date']?.toString());
        _wrapDate = auditionDateFromIso(project['shoot_wrap_date']?.toString());
        _lastDateToRespondDate =
            auditionDateFromIso(project['last_date_to_respond']?.toString());
        _episodeCountController.text =
            (project['episode_count'] ?? '').toString();
        _selectedFrequency = project['frequency']?.toString() ?? '';
        final restoredWeeks = project['weeks'];
        final restoredMonths = project['months'];
        if (_selectedFrequency.toLowerCase() == 'monthly') {
          _weeksController.text =
              (restoredMonths ?? restoredWeeks ?? '').toString();
        } else {
          _weeksController.text =
              (restoredWeeks ?? restoredMonths ?? '').toString();
        }
        _slotController.text = project['slot']?.toString() ?? '';
        _selectedSlot = _slotController.text.trim();
        _roleCountController.text =
            (project['planned_role_count'] ?? '').toString();
        _roles
          ..clear()
          ..addAll(roles);
        _rebuildShellsFromRoles(roles);
        if (_roleShells.isEmpty) {
          final planned =
              int.tryParse(_roleCountController.text.trim()) ?? roles.length;
          if (planned > 0) _seedRoleShells(planned);
        } else if (_roleCountController.text.trim().isEmpty) {
          _roleCountController.text = '${_roleShells.length}';
        }
        _selectedRoleShellIndex = 0;
        _applyDefaultPlatformForAuditionType();
      });
      // ref.read(auditionProvider.notifier).setPayload(map);
      if (!mounted) return;
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 1),
          content: Text(
            'Draft restored',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Color(0xFFFF7A1A),
        ),
      );
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('Load audition draft failed: $e\n$st');
      }
    }
  }

  Future<bool> _saveDraft({bool showFeedback = true}) async {
    return _persistApiDraft(showFeedback: showFeedback);
  }

  bool _isPublishing = false;

  /// Publish is not disabled while in flight, so a double tap would publish
  /// twice and send every talent the request push twice.
  Future<void> _handlePublishCreation() async {
    if (_isPublishing) return;
    _isPublishing = true;
    try {
      await _publishAudition();
    } finally {
      _isPublishing = false;
    }
  }

  Future<void> _publishAudition() async {
    // Publishing sends requests to selected talents — roles must be `sent`.
    _syncRolesFromShells();
    for (var i = 0; i < _roles.length; i++) {
      final role = _roles[i];
      if (role.selectedTalents.isEmpty) continue;
      _roles[i] = role.copyWith(selectionFolder: 'sent');
    }
    for (final shell in _roleShells) {
      if (shell.character == null) continue;
      if (shell.character!.selectedTalents.isEmpty) continue;
      shell.character = shell.character!.copyWith(selectionFolder: 'sent');
    }

    final payload = _buildAuditionPayload(
      isDraft: false,
      includeDraftMetadata: false,
    );
    // Hard-enforce create/publish payload contract.
    payload.remove('payload_version');
    payload.remove('current_step');
    payload.remove('audition_type_index');
    // Publish must clear draft flag on the same API record when one exists.
    payload['is_draft'] = false;

    final publishEndpoint = _apiDraftAuditionId != null && _apiDraftAuditionId! > 0
        ? "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionEdit}"
        : "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionCreate}";

    AuditionService.logTraffic(
      tag: 'CreateAuditionScreen',
      action: _apiDraftAuditionId != null && _apiDraftAuditionId! > 0
          ? 'PUBLISH AUDITION (UPDATE ID: $_apiDraftAuditionId)'
          : 'PUBLISH AUDITION (CREATE)',
      endpoint: publishEndpoint,
      payload: payload,
    );

    HttpLogger.logEvent('CreateAuditionScreen.publish', 'Publishing audition', {
      'domain_name': PrimaryConfigData.domainName,
      'is_update': _apiDraftAuditionId != null && _apiDraftAuditionId! > 0,
      'audition_id': _apiDraftAuditionId,
      'project_title': _projectTitleController.text.trim(),
      'payload': payload,
    });

    var ok = false;
    if (_apiDraftAuditionId != null && _apiDraftAuditionId! > 0) {
      try {
        final res = await AuditionService.updateAudition(
          payload: payload,
          auditionId: _apiDraftAuditionId!,
        );
        final body = jsonDecode(res.body);
        ok = body is Map &&
            body['success'] == 1 &&
            (body['status_code'] == 200 || body['status_code'] == 201);
        if (ok) {
          ref.read(auditionProvider.notifier).setPayload(payload);
          HttpLogger.logEvent('CreateAuditionScreen.publish', 'Audition published via update', {
            'audition_id': _apiDraftAuditionId,
            'response': body,
          });
        } else {
          final err = body is Map ? body['message']?.toString() : null;
          HttpLogger.logEvent('CreateAuditionScreen.publish', 'Publish failed via update', {
            'error': err,
            'response': body,
          });
          if (!mounted) return;
          _showError(err ?? 'Failed to publish audition');
          return;
        }
      } catch (e, st) {
        HttpLogger.logEvent('CreateAuditionScreen.publish', 'Publish update exception: $e\n$st');
        if (!mounted) return;
        _showError('Failed to publish audition: $e');
        return;
      }
    } else {
      ref.read(auditionProvider.notifier).setPayload(payload);
      ok = await ref.read(auditionProvider.notifier).createAudition();
      HttpLogger.logEvent('CreateAuditionScreen.publish', 'Audition creation result', {
        'ok': ok,
        'created_id': ref.read(auditionProvider).audition?.id,
      });
      if (!ok) {
        if (!mounted) return;
        final err = ref.read(auditionProvider).error;
        _showError(err ?? 'Failed to create audition');
        return;
      }
    }

    await _sendAuditionRequestNotifications();
    await _clearDraftFromStorage();
    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => SuccessScreen(
          isAuditionSuccess: true,
          requestCount: _selectedTalentCount(),
          projectName: _projectTitleController.text.trim(),
        ),
      ),
    );
  }

  int _selectedTalentCount() {
    final ids = <int>{};
    for (final role in _roles) {
      for (final talent in role.selectedTalents) {
        if (talent.id > 0) ids.add(talent.id);
      }
    }
    return ids.length;
  }

  Future<void> _sendAuditionRequestNotifications() async {
    final orgUser = ref.read(orgUserProvider).user;
    final creatorId = HiveStorageService.getUserId() ?? 0;
    final orgName = (HiveStorageService.getName() ?? '').trim().isNotEmpty
        ? HiveStorageService.getName()!.trim()
        : 'Organization';
    final orgLogo = orgUser?.organizationLogo.trim().isNotEmpty == true
        ? orgUser!.organizationLogo.trim()
        : (HiveStorageService.getProfileImage() ?? '').trim();
    // Publishing a saved draft goes through AuditionService.updateAudition, which
    // leaves `auditionProvider.audition` unset (or stale from an earlier
    // publish) — the push would then open nothing, or the wrong audition.
    final draftId = _apiDraftAuditionId;
    final createdAuditionId = draftId != null && draftId > 0
        ? draftId
        : ref.read(auditionProvider).audition?.id;

    final sentKeys = <String>{};
    for (final role in _roles) {
      final roleType = role.roleType.trim().isNotEmpty
          ? role.roleType.trim()
          : (role.roleTitle.trim().isNotEmpty ? role.roleTitle.trim() : 'role');

      for (final talent in role.selectedTalents) {
        if (talent.id <= 0) continue;
        final dedupeKey = '${talent.id}|$roleType';
        if (!sentKeys.add(dedupeKey)) continue;

        await AuditionNotificationService
            .sendAuditionRequestNotificationToTalent(
          talentId: talent.id,
          roleType: roleType,
          orgName: orgName,
          creatorId: creatorId,
          senderImage: orgLogo,
          auditionId: createdAuditionId,
        );
      }
    }
  }

  String? _getFieldError(String fieldKey) {
    switch (fieldKey) {
      case 'auditionType':
        if (_selectedAuditionType == null) {
          return 'Please select an audition type';
        }
        return null;

      case 'projectTitle':
        if (_projectTitleController.text.trim().isEmpty) {
          return 'Please enter project title';
        }
        return null;

      case 'description':
        if (_descriptionController.text.trim().isEmpty) {
          return 'Please enter project description';
        }
        return null;

      case 'genres':
        if (_selectedGenres.isEmpty) {
          return 'Please select at least one genre';
        }
        return null;

      case 'movieReleaseType':
        if (_isMovieAudition && _selectedMovieReleaseType.trim().isEmpty) {
          return 'Please select release type';
        }
        return null;

      case 'platform':
        if (_isMovieAudition) {
          if (_selectedMovieReleaseType == 'OTT' &&
              _selectedPlatform.trim().isEmpty) {
            return 'Please select streaming platform';
          }
        } else if (_needsStreamingPlatformPicker) {
          if (_selectedPlatform.trim().isEmpty) {
            return 'Please select streaming platform';
          }
        } else if (!_isTvShowsAudition && !_isSeriesStyleAudition) {
          if (_selectedPlatform.trim().isEmpty) {
            return 'Please select platform';
          }
        }
        return null;

      case 'languages':
        if (!_isSeriesStyleAudition && _selectedLanguages.isEmpty) {
          return 'Please select at least one language';
        }
        return null;

      case 'location':
        if (!_isSeriesStyleAudition &&
            _locationController.text.trim().isEmpty) {
          return 'Please enter location';
        }
        return null;

      case 'roleCount':
        final count = int.tryParse(_roleCountController.text.trim());
        if (count == null || count <= 0) {
          return 'Please enter role count';
        }
        return null;

      case 'frequency':
        if (_isSeriesStyleAudition && _selectedFrequency.trim().isEmpty) {
          return 'Please select episode frequency';
        }
        return null;

      case 'weeks':
        if (_isSeriesStyleAudition) {
          final count = int.tryParse(_weeksController.text.trim());
          if (count == null || count <= 0) {
            return _selectedFrequency.toLowerCase() == 'monthly'
                ? 'Please enter number of months'
                : 'Please enter number of weeks';
          }
        }
        return null;

      case 'episodes':
        if (_isSeriesStyleAudition) {
          final count = int.tryParse(_episodeCountController.text.trim());
          if (count == null || count <= 0) {
            return 'Please enter number of episodes';
          }
        }
        return null;

      case 'slot':
        if (_isSeriesStyleAudition) {
          if (_selectedSlot.trim().isEmpty &&
              _slotController.text.trim().isEmpty) {
            return 'Please select slot';
          }
        }
        return null;

      case 'shootStartDate':
        if (_shootStartDate == null) {
          return 'Please select from date';
        }
        if (_isPastDate(_shootStartDate!)) {
          return 'From date cannot be in the past';
        }
        return null;

      case 'wrapDate':
        if (_wrapDate == null) {
          return 'Please select to date';
        }
        if (_isPastDate(_wrapDate!)) {
          return 'To date cannot be in the past';
        }
        if (_shootStartDate != null &&
            !_dateOnly(_wrapDate!).isAfter(_dateOnly(_shootStartDate!))) {
          return 'To date must be after from date';
        }
        return null;

      case 'roles':
        if (_roleShells.isEmpty) {
          return 'Please set role count in details';
        }
        for (final shell in _roleShells) {
          if (!shell.isConfigured || shell.titleController.text.trim().isEmpty) {
            return 'Please define name and gender for all roles';
          }
          if (!shell.hasSelectedTalents) {
            return 'Please select talents for all roles';
          }
        }
        return null;

      default:
        return null;
    }
  }

  void _updateFieldError(String fieldKey) {
    if (!_hasSubmittedStep) return;
    setState(() {
      final err = _getFieldError(fieldKey);
      if (err == null) {
        _errors.remove(fieldKey);
      } else {
        _errors[fieldKey] = err;
      }

      if (fieldKey == 'shootStartDate') {
        final toErr = _getFieldError('wrapDate');
        if (toErr == null) {
          _errors.remove('wrapDate');
        } else if (_errors.containsKey('wrapDate')) {
          _errors['wrapDate'] = toErr;
        }
      }
      if (fieldKey == 'movieReleaseType') {
        if (_selectedMovieReleaseType != 'OTT') {
          _errors.remove('platform');
        }
      }
      if (fieldKey == 'frequency') {
        final wErr = _getFieldError('weeks');
        if (wErr == null) {
          _errors.remove('weeks');
        } else if (_errors.containsKey('weeks')) {
          _errors['weeks'] = wErr;
        }
      }
    });
  }

  bool _validateCurrentStep() {
    _errors.clear();

    if (currentStep == 0) {
      final err = _getFieldError('auditionType');
      if (err != null) _errors['auditionType'] = err;
    } else if (currentStep == 1) {
      final titleErr = _getFieldError('projectTitle');
      if (titleErr != null) _errors['projectTitle'] = titleErr;

      final descErr = _getFieldError('description');
      if (descErr != null) _errors['description'] = descErr;

      final genreErr = _getFieldError('genres');
      if (genreErr != null) _errors['genres'] = genreErr;

      if (!_isSeriesStyleAudition) {
        if (_isMovieAudition) {
          final relErr = _getFieldError('movieReleaseType');
          if (relErr != null) _errors['movieReleaseType'] = relErr;

          if (_selectedMovieReleaseType == 'OTT') {
            final platErr = _getFieldError('platform');
            if (platErr != null) _errors['platform'] = platErr;
          }
        } else {
          final platErr = _getFieldError('platform');
          if (platErr != null) _errors['platform'] = platErr;
        }

        final langErr = _getFieldError('languages');
        if (langErr != null) _errors['languages'] = langErr;

        final locErr = _getFieldError('location');
        if (locErr != null) _errors['location'] = locErr;

        final roleErr = _getFieldError('roleCount');
        if (roleErr != null) _errors['roleCount'] = roleErr;

        final fromErr = _getFieldError('shootStartDate');
        if (fromErr != null) _errors['shootStartDate'] = fromErr;

        final toErr = _getFieldError('wrapDate');
        if (toErr != null) _errors['wrapDate'] = toErr;
      } else {
        final freqErr = _getFieldError('frequency');
        if (freqErr != null) _errors['frequency'] = freqErr;

        final weeksErr = _getFieldError('weeks');
        if (weeksErr != null) _errors['weeks'] = weeksErr;

        final epErr = _getFieldError('episodes');
        if (epErr != null) _errors['episodes'] = epErr;

        if (_needsStreamingPlatformPicker) {
          final platErr = _getFieldError('platform');
          if (platErr != null) _errors['platform'] = platErr;
        }

        final slotErr = _getFieldError('slot');
        if (slotErr != null) _errors['slot'] = slotErr;

        final roleErr = _getFieldError('roleCount');
        if (roleErr != null) _errors['roleCount'] = roleErr;

        final fromErr = _getFieldError('shootStartDate');
        if (fromErr != null) _errors['shootStartDate'] = fromErr;

        final toErr = _getFieldError('wrapDate');
        if (toErr != null) _errors['wrapDate'] = toErr;
      }
    } else if (currentStep == 2) {
      final rolesErr = _getFieldError('roles');
      if (rolesErr != null) _errors['roles'] = rolesErr;
    }

    setState(() {});
    return _errors.isEmpty;
  }

  void _onContinue() {
    _dismissKeyboard();
    _hasSubmittedStep = true;
    if (!_validateCurrentStep()) {
      return;
    }

    if (currentStep == 1) {
      final roleCount = int.tryParse(_roleCountController.text.trim()) ?? 0;
      if (roleCount > 0) {
        _seedRoleShells(roleCount);
        _selectedRoleShellIndex = 0;
      }
    }
    if (currentStep == 2) {
      _syncRolesFromShells();
    }

    if (currentStep < totalSteps - 1) {
      setState(() {
        if (currentStep == 0) {
          _applyDefaultPlatformForAuditionType();
        }
        currentStep++;
        _hasSubmittedStep = false;
        _errors.clear();
      });
      return;
    }

    _handlePublishCreation();
  }

  void _showError(String message) {
    AppMessenger.showSnackBar(
      context,
      SnackBar(
        content: Text(
          message,
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.redAccent,
        duration: Duration(milliseconds: 1500),
      ),
    );
  }

  Widget _buildStepContent(double screenWidth, double screenHeight) {
    switch (currentStep) {
      case 0:
        return _buildTypeSelectionStep(screenWidth, screenHeight);
      case 1:
        return _buildAuditionDetailsStep(screenWidth, screenHeight);
      case 2:
        return _buildRolesStep(screenWidth, screenHeight);
      default:
        return _buildReviewStep(screenWidth, screenHeight);
    }
  }

  Widget _buildMainStepBody(double screenWidth, double screenHeight) {
    if (currentStep == 2) {
      return _buildSeriesCastingStepBody(screenWidth, screenHeight);
    }
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: _buildStepContent(screenWidth, screenHeight),
    );
  }

  Role _roleSeedFromShell(_RoleShell shell) {
    return (shell.character ??
            Role(
              roleCount: shell.roleNumber,
              roleType: '',
              roleTitle: shell.title,
              characterBrief: shell.descriptionController.text.trim(),
              gender: shell.gender,
              ageMin: 0,
              ageMax: 0,
              city: '',
              category: const [],
              selectedTalents: const [],
              selectedTalentStatus: const {},
              headcount: 1,
              slotIndex: 1,
              selectionFolder: 'draft',
            ))
        .copyWith(
      roleCount: shell.roleNumber,
      roleTitle: shell.title,
      characterBrief: shell.descriptionController.text.trim(),
      gender: shell.gender,
      headcount: 1,
      slotIndex: 1,
    );
  }

  Widget _buildSeriesCastingStepBody(double screenWidth, double screenHeight) {
    if (_roleShells.isEmpty) {
      final planned = int.tryParse(_roleCountController.text.trim()) ?? 0;
      if (planned > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() {
            _seedRoleShells(planned);
            _selectedRoleShellIndex = 0;
          });
        });
      }
    }

    final safeIndex = _roleShells.isEmpty
        ? 0
        : _selectedRoleShellIndex.clamp(0, _roleShells.length - 1);
    final shell = _roleShells.isEmpty ? null : _roleShells[safeIndex];
    final showTalentPanel = shell != null && shell.isConfigured;
    final hideCastingSearchChrome = _shouldHideCastingSearchChrome(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCollapsibleCastingOverview(screenWidth, screenHeight),
        SizedBox(height: screenHeight * 0.01),
        _buildRolesProfile(screenWidth, safeIndex),
        if (showTalentPanel) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _inlineTalentSearchActive
                    ? TextField(
                        controller: _inlineTalentSearchController,
                        focusNode: _inlineTalentSearchFocus,
                        onChanged: (value) {
                          setState(
                            () => _inlineTalentSearchQuery = value.trim(),
                          );
                        },
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.036,
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: InputDecoration(
                          hintText: '.',
                          hintStyle: TextStyle(
                            color: Colors.white38,
                            fontSize: screenWidth * 0.036,
                          ),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          filled: true,
                          fillColor: const Color(0xff1A1A1A),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      )
                    : Row(
                        children: [
                          Flexible(
                            child: TextField(
                              readOnly: true,
                              controller: _inlineTalentSearchController,
                              focusNode: _inlineTalentSearchFocus,
                              onChanged: (value) {},
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenWidth * 0.036,
                                fontWeight: FontWeight.w500,
                              ),
                              decoration: InputDecoration(
                                hintText: '${shell.title} (${shell.gender})',
                                hintStyle: TextStyle(
                                  color: Colors.white,
                                  fontSize: screenWidth * 0.036,
                                  fontWeight: FontWeight.w700,
                                ),
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                filled: true,
                                fillColor: Colors.transparent,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          if (_roleSeedFromShell(shell).isSelectionDraft) ...[
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              child: Text(
                                'Draft',
                                style: TextStyle(
                                  color: const Color(0xFFFFB37A),
                                  fontSize: screenWidth * 0.028,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
              if (!_inlineTalentSearchActive) ...[
                InkWell(
                  onTap: () => _showRoleDefinitionSheet(shellIndex: safeIndex),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.edit_outlined,
                      size: screenWidth * 0.042,
                      color: AppColors.notice,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
              ],
              InkWell(
                onTap: () {
                  setState(() {
                    if (_inlineTalentSearchActive) {
                      _resetInlineTalentSearch();
                    } else {
                      _inlineTalentSearchActive = true;
                    }
                  });
                  if (_inlineTalentSearchActive) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _inlineTalentSearchFocus.requestFocus();
                    });
                  }
                },
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    _inlineTalentSearchActive ? Icons.close : Icons.search,
                    size: screenWidth * 0.042,
                    color: _inlineTalentSearchActive
                        ? Colors.white54
                        : AppColors.notice,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: TalentSelectScreen(
              key: ValueKey(
                'inline-talent-${shell.roleNumber}-'
                '${_roleTalentFilterKey(_roleSeedFromShell(shell))}-'
                '${shell.title}-'
                '${shell.character?.selectedTalents.length ?? 0}',
              ),
              embedded: true,
              hideInlineNavigation: true,
              hideSearchField: true,
              hidePipelineActions: hideCastingSearchChrome,
              externalSearchQuery: _inlineTalentSearchQuery,
              useShortlistPipeline: true,
              role: _roleSeedFromShell(shell),
              onRoleFiltersUpdated: (role) {
                setState(() {
                  shell.character = role.copyWith(
                    roleCount: shell.roleNumber,
                    roleTitle: shell.title,
                    characterBrief: shell.descriptionController.text.trim(),
                    gender: shell.gender,
                    headcount: 1,
                    slotIndex: 1,
                    selectedTalents:
                        shell.character?.selectedTalents ?? const [],
                    selectedTalentStatus:
                        shell.character?.selectedTalentStatus ?? const {},
                    selectionFolder: role.selectionFolder.isEmpty
                        ? 'draft'
                        : role.selectionFolder,
                  );
                  _syncRolesFromShells();
                  _updateFieldError('roles');
                });
                _persistApiDraft(
                  showFeedback: false,
                  characterOverride: MapEntry(safeIndex, shell.character!),
                );
              },
              onPersistDraftSelection: (role) async {
                setState(() {
                  shell.character = role.copyWith(
                    roleCount: shell.roleNumber,
                    roleTitle: shell.title,
                    characterBrief: shell.descriptionController.text.trim(),
                    gender: shell.gender,
                    headcount: 1,
                    slotIndex: 1,
                    selectionFolder: role.selectionFolder.isEmpty
                        ? 'draft'
                        : role.selectionFolder,
                  );
                  _syncRolesFromShells();
                  _updateFieldError('roles');
                });
                return _persistApiDraft(
                  showFeedback: false,
                  characterOverride: MapEntry(safeIndex, role),
                );
              },
              onEmbeddedComplete: (role) {
                setState(() {
                  shell.character = role.copyWith(
                    roleCount: shell.roleNumber,
                    roleTitle: shell.title,
                    characterBrief: shell.descriptionController.text.trim(),
                    gender: shell.gender,
                    headcount: 1,
                    slotIndex: 1,
                    selectionFolder: role.selectionFolder.isEmpty
                        ? 'draft'
                        : role.selectionFolder,
                  );
                  _syncRolesFromShells();
                  _updateFieldError('roles');
                });
              },
            ),
          ),
        ] else ...[
          const SizedBox(height: 16),
          Expanded(
            child: Center(
              child: Text(
                _roleShells.isEmpty
                    ? 'Set role count in step 1'
                    : 'Tap a role to add name & gender,\nthen pick talents below',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white38,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTypeSelectionStep(double screenWidth, double screenHeight) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HeaderText(text: 'What are you creating'),
        SizedBox(height: screenHeight * 0.018),
        GridView.builder(
          itemCount: _auditionTypes.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.5,
          ),
          itemBuilder: (context, index) {
            final option = _auditionTypes[index];
            return CardForType(
              option: option,
              isSelected: _selectedAuditionType == index,
              onTap: () {
                setState(() {
                  _selectedAuditionType = index;
                  _applyDefaultPlatformForAuditionType();
                  _updateFieldError('auditionType');
                });
              },
            );
          },
        ),
        if (_errors.containsKey('auditionType')) ...[
          const SizedBox(height: 8),
          Text(
            _errors['auditionType']!,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        SizedBox(height: screenHeight * 0.025),
        HeaderText(text: 'Multiple event ?'),
        SizedBox(height: screenHeight * 0.012),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF242116),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF3A382D)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lightbulb_outline, color: Color(0xFFE5C458)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'You can run multiple event types at once from your dashboard. '
                  'Each event is independent with its own roles, deadlines & talent pipeline.',
                  style: TextStyle(
                    color: const Color(0xFFF7E79D),
                    fontSize: screenWidth * 0.034,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAuditionDetailsStep(double screenWidth, double screenHeight) {
    if (_isSeriesStyleAudition) {
      return _buildSeriesDetailsStep(screenWidth, screenHeight);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_selectedAuditionType != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF3A2A1D),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFF7A1A)),
            ),
            child: Text(
              '${_auditionTypes[_selectedAuditionType!].title} - ${_auditionTypes[_selectedAuditionType!].subtitle} selected',
              style: TextStyle(
                color: const Color(0xFFFFB37A),
                fontSize: screenWidth * 0.03,
              ),
            ),
          ),
        SizedBox(height: screenHeight * 0.01),
        _buildLabel('Event / Project Title', screenWidth),
        _buildInputField(
          controller: _projectTitleController,
          hintText: 'Enter name',
          errorKey: 'projectTitle',
        ),
        SizedBox(height: screenHeight * 0.015),
        _buildLabel('Project Description', screenWidth),
        _buildInputField(
          controller: _descriptionController,
          hintText: 'Enter project description',
          maxLines: 5,
          errorKey: 'description',
        ),
        SizedBox(height: screenHeight * 0.015),
        _buildLabel('Genre', screenWidth),
        _buildDropdownTile(
          value: _selectedGenres.join(', '),
          hintText: 'Select one or more genres',
          errorKey: 'genres',
          onTap: _showGenrePicker,
        ),
        SizedBox(height: screenHeight * 0.015),
        if (_isMovieAudition) ...[
          _buildLabel('Release Type', screenWidth),
          _buildDropdownTile(
            value: _selectedMovieReleaseType,
            hintText: 'Select OTT or Theatre',
            errorKey: 'movieReleaseType',
            onTap: () => _showSelectionSheet(
              title: 'Select Release Type',
              options: _movieReleaseOptions,
              selectedValue: _selectedMovieReleaseType,
              onSelected: (value) => setState(() {
                _selectedMovieReleaseType = value;
                if (value == 'Theatre') {
                  _selectedPlatform = 'Theatre';
                } else {
                  _selectedPlatform = '';
                }
                _updateFieldError('movieReleaseType');
                _updateFieldError('platform');
              }),
            ),
          ),
          if (_selectedMovieReleaseType == 'OTT') ...[
            SizedBox(height: screenHeight * 0.015),
            _buildLabel('Streaming Platform', screenWidth),
            _buildDropdownTile(
              value: _selectedPlatform,
              hintText: 'Select streaming platform',
              errorKey: 'platform',
              onTap: () => _showSelectionSheet(
                title: 'Select Streaming Platform',
                options: _streamingPlatformOptions,
                selectedValue: _selectedPlatform,
                onSelected: (value) => setState(() {
                  _selectedPlatform = value;
                  _updateFieldError('platform');
                }),
              ),
            ),
          ],
        ] else ...[
          _buildLabel('Platform', screenWidth),
          _buildDropdownTile(
            value: _selectedPlatform,
            hintText: 'Select platform',
            errorKey: 'platform',
            onTap: () => _showSelectionSheet(
              title: 'Select Platform',
              options: _platformPickerOptions(),
              selectedValue: _selectedPlatform,
              onSelected: (value) => setState(() {
                _selectedPlatform = value;
                _updateFieldError('platform');
              }),
            ),
          ),
        ],
        SizedBox(height: screenHeight * 0.015),
        _buildLabel('Project Language(s)', screenWidth),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ..._languageOptions.map((language) {
              final isSelected = _selectedLanguages.contains(language);
              return SelectableChip(
                label: language,
                isSelected: isSelected,
                onTap: () {
                  setState(() {
                    if (isSelected) {
                      _selectedLanguages.remove(language);
                    } else {
                      _selectedLanguages.add(language);
                    }
                    _updateFieldError('languages');
                  });
                },
              );
            }),
          ],
        ),
        if (_errors.containsKey('languages')) ...[
          const SizedBox(height: 4),
          Text(
            _errors['languages']!,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
        SizedBox(height: screenHeight * 0.015),
        _buildFromToDateFields(screenWidth),
        SizedBox(height: screenHeight * 0.015),
        _buildLabel('Location / Address', screenWidth),
        _buildInputField(
          controller: _locationController,
          hintText: 'Enter location',
          maxLines: 3,
          errorKey: 'location',
        ),
        SizedBox(height: screenHeight * 0.015),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildDateField(
                label: 'Last Date to Respond',
                value: _lastDateToRespondDate == null
                    ? 'Select date'
                    : _formatDate(_lastDateToRespondDate!),
                onTap: () {
                  if (_shootStartDate == null) {
                    setState(() {
                      _hasSubmittedStep = true;
                      _errors['shootStartDate'] = 'Please select from date first';
                    });
                    return;
                  }
                  final today = _todayDate();
                  final start = _dateOnly(_shootStartDate!);
                  _pickDate(
                    initialDate: _lastDateToRespondDate,
                    firstDate: today,
                    lastDate: start,
                    onSelected: (date) => setState(
                        () => _lastDateToRespondDate = _dateOnly(date)),
                  );
                },
              ),
            ),
            SizedBox(width: screenWidth * 0.03),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Role Count', screenWidth),
                  _buildInputField(
                    controller: _roleCountController,
                    hintText: '0',
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    errorKey: 'roleCount',
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFromToDateFields(double screenWidth) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _buildDateField(
            label: 'From Date',
            value: _shootStartDate == null
                ? 'Select date'
                : _formatDate(_shootStartDate!),
            errorKey: 'shootStartDate',
            onTap: () => _pickDate(
              initialDate: _shootStartDate,
              firstDate: _todayDate(),
              onSelected: (date) => setState(() {
                _shootStartDate = date;
                _lastDateToRespondDate = _dateOnly(date);
                if (_wrapDate != null &&
                    !_dateOnly(_wrapDate!).isAfter(_dateOnly(date))) {
                  _wrapDate = null;
                }
                _syncLastDateToRespondWithShootWindow();
                _updateFieldError('shootStartDate');
                _updateFieldError('wrapDate');
              }),
            ),
          ),
        ),
        SizedBox(width: screenWidth * 0.03),
        Expanded(
          child: _buildDateField(
            label: 'To Date',
            value: _wrapDate == null ? 'Select date' : _formatDate(_wrapDate!),
            errorKey: 'wrapDate',
            onTap: () => _pickDate(
              initialDate: _wrapDate,
              firstDate: _minimumWrapDate(),
              onSelected: (date) => setState(() {
                _wrapDate = date;
                _syncLastDateToRespondWithShootWindow();
                _updateFieldError('wrapDate');
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSeriesDetailsStep(double screenWidth, double screenHeight) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_selectedAuditionType != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF3A2A1D),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFF7A1A)),
            ),
            child: Text(
              '${_auditionTypes[_selectedAuditionType!].title} - ${_auditionTypes[_selectedAuditionType!].subtitle} selected',
              style: TextStyle(
                color: const Color(0xFFFFB37A),
                fontSize: screenWidth * 0.03,
              ),
            ),
          ),
        SizedBox(height: screenHeight * 0.018),
        _buildLabel('Event / Project Title', screenWidth),
        _buildInputField(
          controller: _projectTitleController,
          hintText: 'Enter name',
          errorKey: 'projectTitle',
        ),
        SizedBox(height: screenHeight * 0.015),
        _buildLabel('Project Description', screenWidth),
        _buildInputField(
          controller: _descriptionController,
          hintText: 'Enter project description',
          maxLines: 4,
          errorKey: 'description',
        ),
        SizedBox(height: screenHeight * 0.015),
        _buildLabel('Episode Frequency', screenWidth),
        _buildDropdownTile(
          value: _selectedFrequency,
          hintText: 'Weekly / Bi-Weekly / Monthly',
          errorKey: 'frequency',
          onTap: () => _showSelectionSheet(
            title: 'Select Frequency',
            options: _frequencyOptions,
            selectedValue: _selectedFrequency,
            onSelected: (value) => setState(() {
              if (_selectedFrequency != value) {
                _weeksController.clear();
              }
              _selectedFrequency = value;
              _updateFieldError('frequency');
              _updateFieldError('weeks');
            }),
          ),
        ),
        if (_selectedFrequency.trim().isNotEmpty) ...[
          SizedBox(height: screenHeight * 0.015),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel(
                      _selectedFrequency.toLowerCase() == 'monthly'
                          ? 'No of Months'
                          : 'No of Weeks',
                      screenWidth,
                    ),
                    _buildInputField(
                      controller: _weeksController,
                      hintText: _selectedFrequency.toLowerCase() == 'monthly'
                          ? 'Enter no of months'
                          : 'Enter no of weeks',
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      errorKey: 'weeks',
                    ),
                  ],
                ),
              ),
              SizedBox(width: screenWidth * 0.03),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel('No of Episodes', screenWidth),
                    _buildInputField(
                      controller: _episodeCountController,
                      hintText: 'Enter no of episodes',
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      errorKey: 'episodes',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
        SizedBox(height: screenHeight * 0.015),
        _buildLabel('Genre', screenWidth),
        _buildDropdownTile(
          value: _selectedGenres.join(', '),
          hintText: 'Select one or more genres',
          errorKey: 'genres',
          onTap: _showGenrePicker,
        ),
        SizedBox(height: screenHeight * 0.015),
        if (_isTvShowsAudition) ...[
          _buildLabel('Platform', screenWidth),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF2F3135),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF3F4248)),
            ),
            child: Text(
              _tvShowPlatform,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ] else if (_needsStreamingPlatformPicker) ...[
          _buildLabel('Streaming Platform', screenWidth),
          _buildDropdownTile(
            value: _selectedPlatform,
            hintText: 'Select streaming platform',
            errorKey: 'platform',
            onTap: () => _showSelectionSheet(
              title: 'Select Streaming Platform',
              options: _platformPickerOptions(),
              selectedValue: _selectedPlatform,
              onSelected: (value) => setState(() {
                _selectedPlatform = value;
                _updateFieldError('platform');
              }),
            ),
          ),
        ],
        SizedBox(height: screenHeight * 0.015),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Slot', screenWidth),
                  _buildDropdownTile(
                    value: _selectedSlot,
                    hintText: 'Select time',
                    errorKey: 'slot',
                    onTap: () => _showSelectionSheet(
                      title: 'Select Slot',
                      options: _slotTimeOptions,
                      selectedValue: _selectedSlot,
                      onSelected: (value) => setState(() {
                        _selectedSlot = value;
                        _slotController.text = value;
                        _updateFieldError('slot');
                      }),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: screenWidth * 0.03),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Role Count', screenWidth),
                  _buildInputField(
                    controller: _roleCountController,
                    hintText: '0',
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    errorKey: 'roleCount',
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: screenHeight * 0.015),
        _buildFromToDateFields(screenWidth),
      ],
    );
  }

  Widget _buildStep1Overview(double screenWidth, double screenHeight) {
    final title = _projectTitleController.text.trim();
    final description = _descriptionController.text.trim();
    final weeks = _weeksController.text.trim();
    final episodes = _episodeCountController.text.trim();
    final frequency = _selectedFrequency.trim();
    final slot = _selectedSlot.trim().isNotEmpty
        ? _selectedSlot.trim()
        : _slotController.text.trim();

    final rows = <MapEntry<String, String>>[
      if (_isSeriesStyleAudition) ...[
        MapEntry(
          'FREQUENCY',
          frequency.isEmpty ? '-' : frequency,
        ),
        if (frequency.toLowerCase() == 'monthly')
          MapEntry(
            'MONTHS',
            weeks.isEmpty ? '-' : '$weeks Months',
          )
        else
          MapEntry(
            'WEEKS',
            weeks.isEmpty ? '-' : '$weeks Weeks',
          ),
        MapEntry(
          'EPISODES',
          episodes.isEmpty ? '-' : '$episodes Episodes',
        ),
        MapEntry(
          'PLATFORM',
          _selectedPlatform.trim().isEmpty ? '-' : _selectedPlatform,
        ),
        MapEntry(
          'SLOT',
          slot.isEmpty ? '-' : slot,
        ),
        MapEntry(
          'FROM – TO',
          _shootStartDate == null
              ? '-'
              : '${_formatDate(_shootStartDate!)}'
                  '${_wrapDate != null ? ' – ${_formatDate(_wrapDate!)}' : ''}',
        ),
        MapEntry(
          'ROLE COUNT',
          _roleCountController.text.trim().isEmpty
              ? '-'
              : _roleCountController.text.trim(),
        ),
      ] else ...[
        MapEntry(
          'GENRE',
          _selectedGenres.isEmpty ? '-' : _selectedGenres.join(', '),
        ),
        MapEntry(
          'PLATFORM',
          _selectedPlatform.trim().isEmpty ? '-' : _selectedPlatform,
        ),
        MapEntry(
          'TYPE',
          _selectedAuditionType == null
              ? '-'
              : _auditionTypes[_selectedAuditionType!].title,
        ),
        MapEntry(
          'FROM – TO',
          _shootStartDate == null
              ? '-'
              : '${_formatDate(_shootStartDate!)}'
                  '${_wrapDate != null ? ' – ${_formatDate(_wrapDate!)}' : ''}',
        ),
        MapEntry(
          'ROLE COUNT',
          _roleCountController.text.trim().isEmpty
              ? '-'
              : _roleCountController.text.trim(),
        ),
      ],
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 2),
      decoration: BoxDecoration(
        gradient: AppColors.rainbowGradient103,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF171717),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title.isEmpty ? '-' : title,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.034,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            description.isEmpty ? '-' : description,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: screenWidth * 0.028,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => setState(() => currentStep = 1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.notice.withOpacity(0.55),
                            ),
                          ),
                          child: Text(
                            'Edit',
                            style: TextStyle(
                              color: AppColors.notice,
                              fontSize: screenWidth * 0.03,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...rows.map(
                    (row) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              row.key,
                              style: TextStyle(
                                color: AppColors.notice,
                                fontSize: screenWidth * 0.026,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              row.value,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenWidth * 0.034,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRolesProfile(double screenWidth, int safeIndex) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: const Color(0xFF181818),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2A2A2A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Roles Profile',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: screenWidth * 0.042,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF2A2A2A),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.people_alt_outlined,
                      size: 14,
                      color: Colors.white54,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${_roleShells.length}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ...List.generate(_roleShells.length, (index) {
                  final roleShell = _roleShells[index];
                  final selected = index == safeIndex;
                  final hasRoleError = _errors.containsKey('roles') &&
                      (!roleShell.isConfigured ||
                          roleShell.titleController.text.trim().isEmpty ||
                          !roleShell.hasSelectedTalents);
                  return Padding(
                    padding: const EdgeInsets.only(right: 12, top: 14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        InkWell(
                          onLongPress: () => _confirmAndRemoveRoleShell(index),
                          onTap: () => _onRoleProfileTap(index),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.notice
                                        : hasRoleError
                                            ? Colors.redAccent
                                            : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                                child: ClipOval(
                                  child: Image.asset(
                                    roleShell.isConfigured
                                        ? _roleProfileAsset(roleShell.gender)
                                        : 'assets/images/placeholder.png',
                                    width: 52,
                                    height: 52,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Image.asset(
                                      'assets/images/placeholder.png',
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ),
                              if (selected) ...[
                                Positioned.fill(
                                  child: ClipOval(
                                    child: Container(
                                      color: AppColors.notice.withOpacity(0.2),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: -4,
                                  right: -4,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () =>
                                        _confirmAndRemoveRoleShell(index),
                                    child: Image.asset(
                                      'assets/images/role_cancel_icon.png',
                                      width: 16,
                                      height: 16,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          width: 52,
                          child: Text(
                            _roleProfileListLabel(roleShell),
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                Padding(
                  padding: const EdgeInsets.only(right: 12, top: 14),
                  child: Stack(children: [
                    Column(
                      children: [
                        Stack(children: [
                          GestureDetector(
                            onTap: () {
                              final next = _roleShells.length + 1;
                              setState(() {
                                _roleCountController.text = '$next';
                                _seedRoleShells(next);
                                _selectedRoleShellIndex = next - 1;
                                _updateFieldError('roles');
                              });
                              _onRoleProfileTap(_selectedRoleShellIndex);
                            },
                            child: Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.notice,
                                  width: 1.4,
                                ),
                                color: Colors.transparent,
                              ),
                              child: const Icon(Icons.add,
                                  color: AppColors.notice),
                            ),
                          ),
                          Positioned(
                            top: -4,
                            right: -4,
                            child: Image.asset(
                              'assets/images/role_cancel_icon.png',
                              width: 16,
                              color: Colors.transparent,
                              height: 16,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ]),
                        const SizedBox(height: 4),
                        Text(
                          '',
                          style: const TextStyle(
                            color: Colors.transparent,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ]),
                ),
              ],
            ),
          ),
          if (_errors.containsKey('roles')) ...[
            const SizedBox(height: 10),
            Text(
              _errors['roles']!,
              style: const TextStyle(
                color: Colors.redAccent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCollapsibleCastingOverview(
    double screenWidth,
    double screenHeight,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(
              () => _castingOverviewExpanded = !_castingOverviewExpanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Text(
                  'Overview',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: screenWidth * 0.032,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Icon(
                  _castingOverviewExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: Colors.white54,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
        if (_castingOverviewExpanded) ...[
          const SizedBox(height: 8),
          _buildStep1Overview(screenWidth, screenHeight),
        ],
      ],
    );
  }

  Widget _buildRolesStep(double screenWidth, double screenHeight) {
    return _buildSeriesCastingStepBody(screenWidth, screenHeight);
  }

  String _roleProfileAsset(String gender) {
    return _headcountPlaceholderAsset(gender);
  }

  String _roleProfileListLabel(_RoleShell roleShell, {int maxChars = 14}) {
    final label = roleShell.hasName
        ? roleShell.titleController.text.trim()
        : 'Role - ${roleShell.roleNumber}';
    if (label.length <= maxChars) return label;
    return label.substring(0, maxChars);
  }

  void _onRoleProfileTap(int index) {
    if (index < 0 || index >= _roleShells.length) return;
    final shell = _roleShells[index];
    setState(() {
      if (index != _selectedRoleShellIndex) _resetInlineTalentSearch();
      _selectedRoleShellIndex = index;
    });
    if (!shell.isConfigured) {
      _showRoleDefinitionSheet(shellIndex: index);
    }
  }

  Future<void> _showRoleDefinitionSheet({required int shellIndex}) async {
    if (shellIndex < 0 || shellIndex >= _roleShells.length) return;
    final shell = _roleShells[shellIndex];
    var pickedGender = shell.gender.trim();
    String? nameError;
    String? genderError;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1C1E24),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              decoration: BoxDecoration(
                color: const Color(0xFF1C1E24),
                borderRadius: BorderRadius.circular(16),
              ),
              child: StatefulBuilder(
                builder: (context, setSheetState) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Role ${shell.roleNumber}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: shell.titleController,
                        style: const TextStyle(color: Colors.white),
                        onChanged: (_) {
                          if (nameError != null) {
                            setSheetState(() => nameError = null);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: 'Role name',
                          hintStyle: const TextStyle(color: Colors.white38),
                          filled: true,
                          fillColor: const Color(0xFF2F3135),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      if (nameError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          nameError!,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      TextField(
                        controller: shell.descriptionController,
                        maxLines: 3,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'Description',
                          hintStyle: const TextStyle(color: Colors.white38),
                          filled: true,
                          fillColor: const Color(0xFF2F3135),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Gender',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: ['Male', 'Female', 'Others'].map((g) {
                          final selected =
                              pickedGender.toLowerCase() == g.toLowerCase();
                          return SelectableChip(
                            label: g,
                            isSelected: selected,
                            onTap: () => setSheetState(() {
                              pickedGender = g;
                              genderError = null;
                            }),
                          );
                        }).toList(),
                      ),
                      if (genderError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          genderError!,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () {
                            final name = shell.titleController.text.trim();
                            final gender = pickedGender.trim();
                            final nextNameError =
                                name.isEmpty ? 'Please enter role name' : null;
                            final nextGenderError =
                                gender.isEmpty ? 'Please select gender' : null;

                            if (nextNameError != null ||
                                nextGenderError != null) {
                              setSheetState(() {
                                nameError = nextNameError;
                                genderError = nextGenderError;
                              });
                              return;
                            }
                            Navigator.pop(ctx, true);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.notice,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Save',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );

    if (saved != true || !mounted) return;

    setState(() {
      _selectedRoleShellIndex = shellIndex;
      shell.gender = pickedGender.trim();
      shell.isConfigured = true;
      shell.character = (shell.character ??
              Role(
                roleCount: shell.roleNumber,
                roleType: '',
                roleTitle: shell.title,
                characterBrief: shell.descriptionController.text.trim(),
                gender: shell.gender,
                ageMin: 0,
                ageMax: 0,
                city: '',
                category: const [],
                selectedTalents: const [],
                selectedTalentStatus: const {},
                headcount: 1,
                slotIndex: 1,
                selectionFolder: 'draft',
              ))
          .copyWith(
        roleCount: shell.roleNumber,
        roleTitle: shell.title,
        characterBrief: shell.descriptionController.text.trim(),
        gender: shell.gender,
        headcount: 1,
        slotIndex: 1,
      );
      _syncRolesFromShells();
      _updateFieldError('roles');
    });
  }

  Future<void> _showEditRoleNameSheet({required int shellIndex}) async {
    if (shellIndex < 0 || shellIndex >= _roleShells.length) return;
    final shell = _roleShells[shellIndex];
    String? nameError;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1C1E24),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: StatefulBuilder(
                builder: (context, setSheetState) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Edit role name',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: shell.titleController,
                        autofocus: true,
                        style: const TextStyle(color: Colors.white),
                        onChanged: (_) {
                          if (nameError != null) {
                            setSheetState(() => nameError = null);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: 'Role name',
                          hintStyle: const TextStyle(color: Colors.white38),
                          filled: true,
                          fillColor: const Color(0xFF2F3135),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      if (nameError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          nameError!,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () {
                            final name = shell.titleController.text.trim();
                            if (name.isEmpty) {
                              setSheetState(
                                () => nameError = 'Please enter role name',
                              );
                              return;
                            }
                            Navigator.pop(ctx, true);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.notice,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Save',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );

    if (saved != true || !mounted) return;

    setState(() {
      if (shell.character != null) {
        shell.character = shell.character!.copyWith(
          roleTitle: shell.title,
          roleCount: shell.roleNumber,
        );
      }
      _syncRolesFromShells();
      _updateFieldError('roles');
    });
    await _persistApiDraft(showFeedback: false);
  }

  String _headcountPlaceholderAsset(String? gender) {
    final g = (gender ?? '').trim().toLowerCase();
    if (g == 'male') {
      return 'assets/images/placeholders/headcount_male.png';
    }
    if (g == 'female') {
      return 'assets/images/placeholders/headcount_female.png';
    }
    if (g == 'others' ||
        g == 'other' ||
        g == 'non-binary' ||
        g == 'nonbinary' ||
        g == 'any') {
      return 'assets/images/placeholders/headcount_others.png';
    }
    return 'assets/images/placeholders/headcount_placeholder.png';
  }

  Future<bool> _persistApiDraft({
    bool showFeedback = true,
    MapEntry<int, Role>? characterOverride,
  }) async {
    if (characterOverride != null) {
      final shellIndex = characterOverride.key;
      final role = characterOverride.value;
      if (shellIndex >= 0 && shellIndex < _roleShells.length) {
        _roleShells[shellIndex].character = role;
      }
    }
    _syncRolesFromShells();
    try {
      final payload = _buildAuditionPayload(isDraft: true);
      final draftEndpoint = _apiDraftAuditionId == null
          ? "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionCreate}"
          : "${PrimaryConfigData.domainName}:${ApiEndPoints.auditionEdit}";

      AuditionService.logTraffic(
        tag: 'CreateAuditionScreen',
        action: _apiDraftAuditionId == null
            ? 'SAVE DRAFT AUDITION (CREATE)'
            : 'SAVE DRAFT AUDITION (UPDATE ID: $_apiDraftAuditionId)',
        endpoint: draftEndpoint,
        payload: payload,
      );

      ref.read(auditionProvider.notifier).setPayload(payload);
      await persistCreateAuditionDraft(
        payload: payload,
        currentStep: currentStep,
        apiDraftAuditionId: _apiDraftAuditionId,
      );

      if (_apiDraftAuditionId == null) {
        final ok = await ref.read(auditionProvider.notifier).createAudition();
        if (ok) {
          _apiDraftAuditionId = ref.read(auditionProvider).audition?.id;
          if (_apiDraftAuditionId != null && _apiDraftAuditionId! > 0) {
            await persistCreateAuditionDraft(
              payload: payload,
              currentStep: currentStep,
              apiDraftAuditionId: _apiDraftAuditionId,
            );
          }
        }
      } else {
        final updateBody = Map<String, dynamic>.from(payload)
          ..['is_draft'] = true
          ..remove('payload_version')
          ..remove('current_step')
          ..remove('audition_type_index');
        await AuditionService.updateAudition(
          payload: updateBody,
          auditionId: _apiDraftAuditionId!,
        );
      }

      if (showFeedback && mounted) {
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            duration: Duration(seconds: 1),
            content: Text('Draft saved'),
            backgroundColor: Color(0xFFFF7A1A),
          ),
        );
      }
      return true;
    } catch (e) {
      if (showFeedback && mounted) {
        AppMessenger.showSnackBar(
          context,
          SnackBar(
            content: Text('Could not save draft: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return false;
    }
  }

  Widget _buildReviewStep(double screenWidth, double screenHeight) {
    final selectedType = _selectedAuditionType == null
        ? 'Not selected'
        : _auditionTypes[_selectedAuditionType!].title;
    final orgState = ref.watch(orgUserProvider);
    final orgName = orgState.user?.organizationName.isNotEmpty == true
        ? orgState.user!.organizationName
        : (HiveStorageService.getName()?.trim().isNotEmpty == true
            ? HiveStorageService.getName()!.trim()
            : 'Organization');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HeaderText(text: 'Review details'),
        SizedBox(height: screenHeight * 0.02),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Color(0xff2C2C2C),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EditSection(
                  onTap: () {
                    if (mounted) {
                      setState(() {
                        currentStep -= 2;
                      });
                    }
                  },
                  label: '$orgName - Audition',
                  keys: 'Edit'),
              _summaryRow('Title', _projectTitleController.text.trim()),
              CustomDivider(),
              _summaryRow('Type', selectedType),
              CustomDivider(),
              _summaryRow('Genre', _selectedGenres.join(', ')),
              CustomDivider(),
              _summaryRow('Languages', _selectedLanguages.join(', ')),
              CustomDivider(),
              _summaryRow('Platform', _selectedPlatform),
              if (_isSeriesStyleAudition) ...[
                CustomDivider(),
                _summaryRow('Frequency', _selectedFrequency),
                CustomDivider(),
                _summaryRow(
                  _selectedFrequency.toLowerCase() == 'monthly'
                      ? 'Months'
                      : 'Weeks',
                  _weeksController.text.trim(),
                ),
                CustomDivider(),
                _summaryRow('Episodes', _episodeCountController.text.trim()),
                CustomDivider(),
                _summaryRow(
                  'Slot',
                  _selectedSlot.trim().isNotEmpty
                      ? _selectedSlot.trim()
                      : _slotController.text.trim(),
                ),
              ],
              CustomDivider(),
              _summaryRow('Planned Roles', _roleCountController.text.trim()),
              CustomDivider(),
              _summaryRow(
                'From – To',
                _shootStartDate == null
                    ? ''
                    : '${_formatDate(_shootStartDate!)}'
                        '${_wrapDate != null ? ' - ${_formatDate(_wrapDate!)}' : ''}',
              ),
              CustomDivider(),
              _summaryRow('Location', _locationController.text.trim()),
              CustomDivider(),
              _summaryRow(
                'Filled Characters',
                _roles.length.toString(),
              ),
              CustomDivider(),
              if (_roleShells.isNotEmpty)
                _summaryRow(
                  'Role Titles',
                  _roleShells.map((s) => s.title).join(', '),
                )
              else if (_roles.isNotEmpty)
                _summaryRow(
                  'Role Titles',
                  _roles.map((role) => role.roleTitle).join(', '),
                ),
            ],
          ),
        ),
        SizedBox(height: screenHeight * 0.02),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Color(0xff2C2C2C),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(
                  _roles.length,
                  (index) => Column(
                        children: [
                          EditSection(
                              onTap: () {
                                if (mounted) {
                                  setState(() {
                                    currentStep--;
                                  });
                                }
                              },
                              label: 'Roles & Talents',
                              keys: 'Edit'),
                          _summaryRow(_roles[index].roleTitle,
                              '${_roles[index].selectedTalents.length} Talents'),
                          if (index != _roles.length - 1) CustomDivider(),
                        ],
                      ))),
        ),
        SizedBox(height: screenHeight * 0.02),
      ],
    );
  }

  Future<void> _openRoleDetails() async {
    final role = await Navigator.push<Role>(
      context,
      MaterialPageRoute(
        builder: (context) => RoleDetailsScreen(
          roleNumber: _roles.length + 1,
          onSaveDraft: () => _saveDraft(showFeedback: false),
        ),
      ),
    );

    if (role == null || !mounted) return;

    // Step 2: Role review before saving back to roles list
    final reviewed = await Navigator.push<Role>(
      context,
      MaterialPageRoute(
        builder: (context) => RoleReviewScreen(
          role: role,
          projectTitle: _projectTitleController.text.trim(),
          shootDate: _shootStartDate,
          onSaveDraft: () => _saveDraft(showFeedback: false),
        ),
      ),
    );

    if (reviewed != null && mounted) {
      setState(() {
        _roles.add(reviewed);
      });
    }
  }

  Future<void> _editRoleAt(int index) async {
    if (index < 0 || index >= _roles.length) return;
    final existing = _roles[index];
    final edited = await Navigator.push<Role>(
      context,
      MaterialPageRoute(
        builder: (context) => RoleDetailsScreen(
          roleNumber: existing.roleCount,
          initialRole: existing,
          onSaveDraft: () => _saveDraft(showFeedback: false),
        ),
      ),
    );
    if (edited == null || !mounted) return;

    final reviewed = await Navigator.push<Role>(
      context,
      MaterialPageRoute(
        builder: (context) => RoleReviewScreen(
          role: edited,
          projectTitle: _projectTitleController.text.trim(),
          shootDate: _shootStartDate,
          onSaveDraft: () => _saveDraft(showFeedback: false),
        ),
      ),
    );
    if (reviewed == null || !mounted) return;

    setState(() {
      _roles[index] = reviewed;
    });
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 1,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white54, fontSize: 14),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 1,
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.right,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    int maxLines = 1,
    TextInputType? keyboardType,
    TextAlign textAlign = TextAlign.start,
    List<TextInputFormatter>? inputFormatters,
    String? errorKey,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    final effectiveError =
        errorText ?? (errorKey != null ? _errors[errorKey] : null);
    final hasError = effectiveError != null && effectiveError.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          textAlign: textAlign,
          inputFormatters: inputFormatters,
          onChanged: (val) {
            onChanged?.call(val);
            if (errorKey != null) {
              _updateFieldError(errorKey);
            }
          },
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: Colors.grey),
            filled: true,
            fillColor: const Color(0xFF2F3135),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: hasError ? Colors.redAccent : const Color(0xFF3F4248),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: hasError ? Colors.redAccent : const Color(0xFF3F4248),
              ),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Text(
            effectiveError,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLabel(String text, double screenWidth) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: Colors.white70,
          fontSize: screenWidth * 0.038,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildDropdownTile({
    required String value,
    required String hintText,
    required VoidCallback onTap,
    String? errorKey,
    String? errorText,
  }) {
    final hasValue = value.trim().isNotEmpty;
    final effectiveError =
        errorText ?? (errorKey != null ? _errors[errorKey] : null);
    final hasError = effectiveError != null && effectiveError.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF2F3135),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasError ? Colors.redAccent : const Color(0xFF3F4248),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    hasValue ? value : hintText,
                    style: TextStyle(
                      color: hasValue ? Colors.white : Colors.white54,
                    ),
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down, color: Colors.white70),
              ],
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Text(
            effectiveError,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDateField({
    required String label,
    required String value,
    required VoidCallback onTap,
    String? errorKey,
    String? errorText,
  }) {
    final effectiveError =
        errorText ?? (errorKey != null ? _errors[errorKey] : null);
    final hasError = effectiveError != null && effectiveError.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        SectionGap(),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFF2F3135),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasError ? Colors.redAccent : const Color(0xFF3F4248),
              ),
            ),
            child: Text(
              value,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Text(
            effectiveError,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAddChip({required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF2F3135),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: const Color(0xFF2F3135),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.add, size: 16, color: Colors.white54),
            SizedBox(width: 4),
            Text(
              'Add',
              style: TextStyle(
                color: Colors.white54,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate({
    required DateTime? initialDate,
    required DateTime firstDate,
    DateTime? lastDate,
    required ValueChanged<DateTime> onSelected,
  }) async {
    final normalizedFirstDate = _dateOnly(firstDate);
    final normalizedLastDate = lastDate == null
        ? DateTime(normalizedFirstDate.year + 10)
        : _dateOnly(lastDate);
    DateTime normalizedInitialDate =
        initialDate == null ? normalizedFirstDate : _dateOnly(initialDate);
    if (normalizedInitialDate.isBefore(normalizedFirstDate)) {
      normalizedInitialDate = normalizedFirstDate;
    }
    if (normalizedInitialDate.isAfter(normalizedLastDate)) {
      normalizedInitialDate = normalizedLastDate;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: normalizedInitialDate,
      firstDate: normalizedFirstDate,
      lastDate: normalizedLastDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFFFF7A1A),
              onPrimary: Colors.white,
              surface: Color(0xFF202020),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      onSelected(picked);
    }
  }

  DateTime _todayDate() => _dateOnly(DateTime.now());

  DateTime _minimumWrapDate() {
    final today = _todayDate();
    if (_shootStartDate == null) return today;
    final nextDayAfterStart = _dateOnly(_shootStartDate!).add(
      const Duration(days: 1),
    );
    return nextDayAfterStart.isAfter(today) ? nextDayAfterStart : today;
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  bool _isPastDate(DateTime date) => _dateOnly(date).isBefore(_todayDate());

  DateTime? _effectiveLastDateToRespondDate() {
    return _lastDateToRespondDate;
  }

  void _syncLastDateToRespondWithShootWindow() {
    if (_shootStartDate == null) {
      _lastDateToRespondDate = null;
      return;
    }
    if (_lastDateToRespondDate == null) return;
    final today = _todayDate();
    final start = _dateOnly(_shootStartDate!);
    final selected = _dateOnly(_lastDateToRespondDate!);
    if (selected.isBefore(today) || selected.isAfter(start)) {
      _lastDateToRespondDate = null;
    }
  }

  void _showGenrePicker() {
    final tempSelection = Set<String>.from(_selectedGenres);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1D1D1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setLocalState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select Genres',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _genreOptions.map((genre) {
                        final isSelected = tempSelection.contains(genre);
                        return SelectableChip(
                            label: genre,
                            isSelected: isSelected,
                            onTap: () {
                              setLocalState(() {
                                if (isSelected) {
                                  tempSelection.remove(genre);
                                } else {
                                  tempSelection.add(genre);
                                }
                              });
                            });
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _selectedGenres
                              ..clear()
                              ..addAll(tempSelection);
                            _updateFieldError('genres');
                          });
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.notice,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        child: const Text(
                          'Apply',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showSelectionSheet({
    required String title,
    required List<String> options,
    required String selectedValue,
    required ValueChanged<String> onSelected,
  }) {
    final sheetHeight = MediaQuery.of(context).size.height * 0.5;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1D1D1D),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
        maxHeight: sheetHeight,
      ),
      builder: (context) {
        return SafeArea(
          child: SizedBox(
            height: sheetHeight,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.builder(
                    itemCount: options.length,
                    itemBuilder: (context, index) {
                      final option = options[index];
                      final isActive = option == selectedValue;
                      return ListTile(
                        title: Text(
                          option,
                          style: TextStyle(
                            color: isActive
                                ? const Color(0xFFFF7A1A)
                                : Colors.white,
                            fontWeight:
                                isActive ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                        trailing: isActive
                            ? const Icon(Icons.check, color: Color(0xFFFF7A1A))
                            : null,
                        onTap: () {
                          Navigator.pop(context);
                          onSelected(option);
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showLanguagePicker(double screenWidth) {
    final tempSelection = Set<String>.from(_selectedLanguages);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1D1D1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setLocalState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select Languages',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _languageOptions.map((language) {
                        final selected = tempSelection.contains(language);
                        return SelectableChip(
                            label: language,
                            isSelected: selected,
                            onTap: () {
                              setLocalState(() {
                                if (selected) {
                                  tempSelection.remove(language);
                                } else {
                                  tempSelection.add(language);
                                }
                              });
                            });
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _selectedLanguages
                              ..clear()
                              ..addAll(tempSelection);
                          });
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.notice,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        child: const Text(
                          'Apply',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _formatDate(DateTime date) {
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final yyyy = date.year.toString();
    return '$dd/$mm/$yyyy';
  }

  String get _stepTitle {
    switch (currentStep) {
      case 0:
        return 'Set up your production profile';
      case 1:
        return 'Set up your production profile';
      case 2:
        return 'Set up your production profile';
      case 3:
        return 'Set up your production profile';
      case 4:
        return 'Set up your production profile';
      default:
        return 'Set up your production profile';
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenHeight = size.height;
    final screenWidth = size.width;
    final hideBottomChrome = _shouldHideBottomChrome(context);
    return WillPopScope(
      onWillPop: () => handleBackNavigation(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppColors.screenScaffoldGradient,
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    StepProgressBar(
                      totalSteps: totalSteps,
                      currentStep: currentStep,
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: _dismissKeyboard,
                        behavior: HitTestBehavior.translucent,
                        child: _buildMainStepBody(screenWidth, screenHeight),
                      ),
                    ),
                    if (_errors.containsKey('roles') && currentStep == 2)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          _errors['roles']!,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    if (!hideBottomChrome)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8, top: 6),
                        child: currentStep == totalSteps - 1
                            ? Column(
                                spacing: 6,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: SizedBox(
                                          height: 44,
                                          child: ElevatedButton.icon(
                                            onPressed: () =>
                                                handleBackNavigation(),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  const Color(0xFF1C1E24),
                                              foregroundColor: Colors.white70,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(22),
                                              ),
                                              textStyle: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            icon: const Icon(
                                              Icons.arrow_back_ios_new,
                                              size: 14,
                                            ),
                                            label: const Text('Back'),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        flex: 2,
                                        child: SizedBox(
                                          height: 44,
                                          child: ElevatedButton(
                                            onPressed: _onContinue,
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppColors.notice,
                                              foregroundColor: Colors.white,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(22),
                                              ),
                                              textStyle: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            child: const Text(
                                              'Send Request & Complete',
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(
                                    height: 44,
                                    width: double.infinity,
                                    child: OutlinedButton(
                                      onPressed: _saveDraft,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white70,
                                        side: const BorderSide(
                                          color: Color(0xFF3A3A3A),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(22),
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      child: const Text('Save Draft'),
                                    ),
                                  ),
                                ],
                              )
                            : Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 44,
                                      child: ElevatedButton.icon(
                                        onPressed: () async {
                                          final shouldPop =
                                              await handleBackNavigation();
                                          if (!mounted || !shouldPop) return;
                                          Navigator.pop(context);
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              const Color(0xFF1C1E24),
                                          foregroundColor: Colors.white70,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(22),
                                          ),
                                          textStyle: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.arrow_back_ios_new,
                                          size: 14,
                                        ),
                                        label: const Text('Back'),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 2,
                                    child: SizedBox(
                                      height: 44,
                                      child: ElevatedButton(
                                        onPressed: _onContinue,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.notice,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(22),
                                          ),
                                          textStyle: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text('Continue'),
                                            SizedBox(width: 6),
                                            Icon(Icons.arrow_forward_ios,
                                                size: 14),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HeaderText extends StatelessWidget {
  final String text;

  const HeaderText({
    super.key,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;

    return Text(
      text,
      style: TextStyle(
        color: Colors.white,
        fontSize: width * 0.045,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

class StepProgressBar extends StatelessWidget {
  final int totalSteps;
  final int currentStep;

  const StepProgressBar({
    super.key,
    required this.totalSteps,
    required this.currentStep,
  });

  @override
  Widget build(BuildContext context) {
    final safeCurrent = currentStep.clamp(0, totalSteps - 1);

    return Row(
      children: List.generate(totalSteps, (index) {
        final isCompleted = index < safeCurrent;
        final isCurrent = index == safeCurrent;

        return Expanded(
          child: Container(
            height: 3,
            margin: EdgeInsets.only(
              right: index == totalSteps - 1 ? 0 : 5,
            ),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(99),
                color: isCurrent
                    ? AppColors.rainbowAccent.withOpacity(.4)
                    : isCompleted
                        ? AppColors.rainbowAccent
                        : const Color(0xff454545)),
          ),
        );
      }),
    );
  }
}

class EditSection extends StatelessWidget {
  final VoidCallback onTap;
  final String label;
  final String keys;

  const EditSection({
    super.key,
    required this.onTap,
    required this.keys,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Flexible(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    keys,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: AppColors.notice,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CustomDivider extends StatelessWidget {
  const CustomDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Divider(
      color: Colors.white12,
      thickness: .5,
    );
  }
}

class CardForType extends StatelessWidget {
  final AuditionTypeOption option;
  final bool isSelected;
  final VoidCallback onTap;

  const CardForType({
    super.key,
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final baseColor = AppColors.notice;
    final borderColor = isSelected ? baseColor : const Color(0xFF454545);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: isSelected
              ? baseColor.withOpacity(0.25)
              : const Color(0xFF161616),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(width: isSelected ? 2 : 1, color: borderColor),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: _CardContent(option: option),
        ),
      ),
    );
  }
}

class _CardContent extends StatelessWidget {
  final AuditionTypeOption option;

  const _CardContent({required this.option});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          option.icon,
          style: TextStyle(
            fontSize: screenWidth * 0.045,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          option.title,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: screenWidth * 0.04,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          option.subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white60,
            fontSize: screenWidth * 0.025,
          ),
        ),
      ],
    );
  }
}

/// Positive talent responses that can be finalized / offered slots.
bool _isFinalizableTalentStatus(String statusKey) {
  return statusKey == 'accepted' || statusKey == 'interested';
}

String _formatOrgSchedulingDate(String isoDate) {
  final parsed = DateTime.tryParse(isoDate);
  if (parsed == null || isoDate.trim().isEmpty) return isoDate;
  return DateFormat('EEE, d MMM yyyy').format(parsed);
}

/// Normalized keys: pending, accepted, denied, rejected, finalized.
String _auditionTalentStatusKey(Role role, int talentId) {
  final raw = (role.selectedTalentStatus[talentId.toString()] ?? 'pending')
      .trim()
      .toLowerCase();
  if (raw == 'denied') return 'denied';
  if (raw == 'rejected') return 'rejected';
  if (raw == 'interested' || raw == 'interest') return 'interested';
  if (raw == 'accepted') return 'accepted';
  if (raw == 'finalized') return 'finalized';
  return 'pending';
}

const List<(String, String)> _detailStatusPipelineTabs = [
  ('All', 'all'),
  ('Pending', 'pending'),
  ('Accepted', 'accepted'),
  ('Rejected', 'rejected'),
  ('Denied', 'denied'),
  ('Finalized', 'finalized'),
];

bool _talentMatchesRoleGender(TalentModel talent, String roleGender) {
  final roleG = roleGender.trim().toLowerCase();
  if (roleG.isEmpty) return true;
  final talentG = talent.gender.trim().toLowerCase();
  if (talentG.isEmpty) return false;

  const otherGenders = {'others', 'other', 'non-binary', 'nonbinary', 'any'};
  if (otherGenders.contains(roleG)) {
    return otherGenders.contains(talentG);
  }
  return talentG == roleG;
}

const _pipelineExperienceOptions = [
  'Fresher',
  '0-1 yrs',
  '1-3 yrs',
  '3-7 yrs',
  '7+ yrs',
];
const _pipelineLanguageOptions = [
  'Tamil',
  'English',
  'Hindi',
  'Telugu',
  'Malayalam',
  'Kannadam',
  'Any',
];
const _pipelineEyeColorOptions = ['Brown', 'Black', 'Green'];
const _pipelineSkinToneOptions = ['Very Fair', 'Fair', 'Wheatish', 'Dark'];
bool _hasActiveRoleFilters(Role role) {
  return role.category.isNotEmpty ||
      role.state.trim().isNotEmpty ||
      role.city.trim().isNotEmpty ||
      role.experience.trim().isNotEmpty ||
      role.languages.isNotEmpty ||
      role.eyeColor.trim().isNotEmpty ||
      role.skinTone.trim().isNotEmpty ||
      (role.ageMax > 0 && (role.ageMin > 0 || role.ageMax < 120));
}

String _roleTalentFilterKey(Role role) {
  return [
    role.category.join(','),
    role.gender,
    role.ageMin,
    role.ageMax,
    role.state,
    role.city,
    role.experience,
    role.languages.join(','),
    role.eyeColor,
    role.skinTone,
  ].join('|');
}

Map<String, dynamic> _buildTalentFindFromRole(Role role) {
  int? ageMin;
  int? ageMax;
  if (role.ageMax > 0 && (role.ageMin > 0 || role.ageMax < 120)) {
    ageMin = role.ageMin;
    ageMax = role.ageMax;
  }
  return TalentService.buildFindFromRoleFields(
    category: role.category,
    gender: role.gender,
    ageMin: ageMin,
    ageMax: ageMax,
    city: role.city,
    state: role.state,
    experience: role.experience,
    languages: role.languages,
    eyeColor: role.eyeColor,
    skinTone: role.skinTone,
  );
}

/// Grid of talents for roles casting pipeline (3 columns, square tiles).
class _SelectableTalentGrid extends StatelessWidget {
  final List<TalentModel> talents;
  final Set<int> pickedIds;
  final ValueChanged<TalentModel> onToggle;
  final bool viewOnly;

  const _SelectableTalentGrid({
    required this.talents,
    required this.pickedIds,
    required this.onToggle,
    this.viewOnly = false,
  });

  void _openTalentDetailModal(BuildContext context, int talentId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.9,
          minChildSize: 0.5,
          maxChildSize: 0.96,
          builder: (_, __) {
            return ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              child: TalentDetailScreen(
                talentId: talentId,
                hideBookNow: true,
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const crossAxisCount = 4;
        const crossSpacing = 8.0;
        const mainSpacing = 8.0;
        const nameBlockHeight = 34.0;
        const iconBlockHeight = 18.0;

        final gridWidth = constraints.maxWidth;
        final itemWidth = (gridWidth - ((crossAxisCount - 1) * crossSpacing)) /
            crossAxisCount;
        final itemHeight =
            itemWidth + 6 + nameBlockHeight + 4 + iconBlockHeight;
        final nameFontSize = (itemWidth * 0.1).clamp(11.0, 13.0);

        return GridView.builder(
          padding: EdgeInsets.zero,
          itemCount: talents.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: mainSpacing,
            crossAxisSpacing: crossSpacing,
            childAspectRatio: .65,
          ),
          itemBuilder: (context, index) {
            final talent = talents[index];
            final picked = pickedIds.contains(talent.id);

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: viewOnly ? null : () => onToggle(talent),
                  child: SizedBox(
                    width: itemWidth,
                    height: itemWidth,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: itemWidth,
                            height: itemWidth,
                            color: Colors.grey[800],
                            child: talent.image.isNotEmpty
                                ? Image.network(
                                    talent.image,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.person,
                                      color: Colors.white54,
                                      size: 32,
                                    ),
                                  )
                                : const Icon(
                                    Icons.person,
                                    color: Colors.white54,
                                    size: 32,
                                  ),
                          ),
                        ),
                        if (picked)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: itemWidth,
                              height: itemWidth,
                              color: AppColors.notice.withOpacity(0.18),
                            ),
                          ),
                        // if (picked)
                        // Positioned(
                        //   top: 4,
                        //   right: 4,
                        //   child: Container(
                        //     padding: const EdgeInsets.all(3),
                        //     decoration: BoxDecoration(
                        //       color: AppColors.notice,
                        //       borderRadius: BorderRadius.circular(6),
                        //     ),
                        //     child: const Icon(
                        //       Icons.check,
                        //       color: Colors.white,
                        //       size: 12,
                        //     ),
                        //   ),
                        // ),
                        if (picked)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.notice,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  talent.name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: picked ? AppColors.notice : Colors.white,
                    fontSize: nameFontSize,
                    fontWeight: picked ? FontWeight.w600 : FontWeight.w500,
                    // height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: () => _openTalentDetailModal(context, talent.id),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: double.infinity,
                    color: Colors.transparent,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      child: Icon(
                        Icons.arrow_forward_ios,
                        size: 14,
                        color: picked ? AppColors.notice : Colors.white54,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class TalentSelectScreen extends ConsumerStatefulWidget {
  final Role role;
  final Future<bool> Function()? onSaveDraft;

  /// Persists current talent picks as draft (selection_folder: draft) before API draft save.
  final Future<bool> Function(Role role)? onPersistDraftSelection;
  final Future<bool> Function(Role role)? onSaveRole;
  final bool saveInPlace;
  final bool useInterestedResponses;
  final bool useShortlistPipeline;

  /// Detail audition: status tabs (Pending, Accepted, Rejected, Denied, Finalized).
  final bool useDetailStatusPipeline;

  /// Second pipeline tab label when [useShortlistPipeline] is true (default Selected).
  final String pipelineSecondaryTabLabel;

  /// View-only: cannot change talent selection or Continue; search/filters still work.
  final bool viewOnly;
  final String? initialRoleResponseFilter;

  /// When true, renders list body only (no Scaffold/AppBar) for tab embedding.
  final bool embedded;

  /// Hides Back/Draft/Continue row when embedded in create-audition casting step.
  final bool hideInlineNavigation;

  /// When true, search is rendered by the parent (e.g. role name row).
  final bool hideSearchField;
  final String? externalSearchQuery;

  /// Hides Select/Remove actions while parent search keyboard is open.
  final bool hidePipelineActions;
  final VoidCallback? onEmbeddedBack;
  final ValueChanged<Role>? onEmbeddedComplete;
  final ValueChanged<Role>? onRoleFiltersUpdated;

  /// Audition-level availability slots (for sending timings to accepted talents).
  final Map<String, AuditionDateAvailability> auditionAvailabilities;

  /// Chosen slots locked by talents (slotKey → claim) for org lock UI.
  final Map<String, AuditionSlotClaim> slotClaims;

  /// Used when notifying talents about offered timings.
  final int? auditionId;
  final String auditionTitle;

  const TalentSelectScreen({
    super.key,
    required this.role,
    this.onSaveDraft,
    this.onPersistDraftSelection,
    this.onSaveRole,
    this.saveInPlace = false,
    this.useInterestedResponses = false,
    this.useShortlistPipeline = false,
    this.useDetailStatusPipeline = false,
    this.pipelineSecondaryTabLabel = 'Selected',
    this.viewOnly = false,
    this.initialRoleResponseFilter,
    this.embedded = false,
    this.hideInlineNavigation = false,
    this.hideSearchField = false,
    this.externalSearchQuery,
    this.hidePipelineActions = false,
    this.onEmbeddedBack,
    this.onEmbeddedComplete,
    this.onRoleFiltersUpdated,
    this.auditionAvailabilities = const {},
    this.slotClaims = const {},
    this.auditionId,
    this.auditionTitle = '',
  });

  @override
  ConsumerState<TalentSelectScreen> createState() => _TalentSelectScreenState();
}

class _TalentSelectScreenState extends ConsumerState<TalentSelectScreen> {
  final Set<int> _selectedTalentIds = {};
  final Set<int> _lockedTalentIds = {};
  final Set<int> _rejectedTalentIds = {};
  final Set<int> _pipelinePickIds = {};
  final Map<String, String> _detailStatusOverrides = {};
  final Map<String, TalentAuditionScheduling> _schedulingOverrides = {};
  String? _selectionFolderOverride;
  String _selectedCategoryFilter = 'All';

  String _roleResponseFilter = 'all';

  String _searchQuery = '';

  bool _isLoadingRoleTalents = true;
  bool _roleTalentsError = false;
  List<TalentModel> _roleMatchedTalents = const [];
  List<String> _categoryOptions = [];
  bool _isLoadingCategories = false;

  @override
  void initState() {
    super.initState();
    // Always load talent categories for the filter sheet Category pane.
    _fetchCategoryOptions();
    if (widget.useShortlistPipeline) {
      final initial =
          (widget.initialRoleResponseFilter ?? '').trim().toLowerCase();
      _roleResponseFilter = initial == 'sent' || initial == 'selected'
          ? 'selected'
          : (initial.isEmpty ? 'all' : initial);
      for (final t in widget.role.selectedTalents) {
        if (t.id <= 0) continue;
        _selectedTalentIds.add(t.id);
      }
    } else if (widget.useDetailStatusPipeline) {
      final initial =
          (widget.initialRoleResponseFilter ?? '').trim().toLowerCase();
      _roleResponseFilter = initial == 'sent' || initial == 'selected'
          ? 'pending'
          : (initial.isEmpty ? 'all' : initial);
      final existingTalentIds = widget.role.selectedTalents
          .map((t) => t.id)
          .where((id) => id > 0)
          .toSet();
      _selectedTalentIds.addAll(existingTalentIds);
      _lockedTalentIds.addAll(existingTalentIds);
    } else if ((widget.initialRoleResponseFilter ?? '').trim().isNotEmpty) {
      _roleResponseFilter =
          widget.initialRoleResponseFilter!.trim().toLowerCase();
    } else if (widget.role.roleStatus.trim().toLowerCase() == 'closed') {
      _roleResponseFilter = 'finalized';
    }
    if (!widget.useShortlistPipeline &&
        !widget.useDetailStatusPipeline &&
        widget.useInterestedResponses) {
      if (_roleResponseFilter == 'accepted') {
        _roleResponseFilter = 'interested';
      } else if (_roleResponseFilter == 'pending') {
        _roleResponseFilter = 'all';
      }
    }
    if (!widget.useShortlistPipeline && !widget.useDetailStatusPipeline) {
      final existingTalentIds = widget.role.selectedTalents
          .map((t) => t.id)
          .where((id) => id > 0)
          .toSet();
      _selectedTalentIds.addAll(existingTalentIds);
      _lockedTalentIds.addAll(existingTalentIds);
    }
    Future.microtask(_fetchTalentsForRole);
  }

  @override
  void didUpdateWidget(TalentSelectScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.useShortlistPipeline || widget.useDetailStatusPipeline) &&
        (_roleTalentFilterKey(oldWidget.role) !=
                _roleTalentFilterKey(widget.role) ||
            oldWidget.role.gender.trim().toLowerCase() !=
                widget.role.gender.trim().toLowerCase())) {
      _fetchTalentsForRole();
    }
    if (widget.useDetailStatusPipeline &&
        oldWidget.role.selectedTalentStatus !=
            widget.role.selectedTalentStatus) {
      _detailStatusOverrides.clear();
    }
    if (widget.useDetailStatusPipeline &&
        oldWidget.role.talentScheduling != widget.role.talentScheduling) {
      _schedulingOverrides.clear();
    }
    if (widget.useDetailStatusPipeline &&
        oldWidget.role.selectionFolder != widget.role.selectionFolder) {
      _selectionFolderOverride = null;
    }
  }

  String _effectiveSelectionFolder() {
    final override = _selectionFolderOverride?.trim().toLowerCase();
    if (override == 'sent' || override == 'draft') return override!;
    final fromRole = widget.role.selectionFolder.trim().toLowerCase();
    if (fromRole == 'sent') return 'sent';
    // Never hide a role from talents after live statuses / slots exist.
    if (widget.useDetailStatusPipeline && _roleHasLiveTalentVisibility()) {
      return 'sent';
    }
    if (fromRole == 'draft') return 'draft';
    return widget.useDetailStatusPipeline ? 'draft' : 'sent';
  }

  bool _roleHasLiveTalentVisibility() {
    bool isLive(String raw) {
      final v = raw.trim().toLowerCase();
      return v == 'pending' ||
          v == 'accepted' ||
          v == 'interested' ||
          v == 'denied' ||
          v == 'rejected' ||
          v == 'finalized';
    }

    for (final entry in widget.role.selectedTalentStatus.entries) {
      if (isLive(entry.value)) return true;
    }
    for (final entry in _detailStatusOverrides.entries) {
      if (isLive(entry.value)) return true;
    }
    if (widget.role.talentScheduling.isNotEmpty) return true;
    if (_schedulingOverrides.isNotEmpty) return true;
    return false;
  }

  String _effectiveTalentStatusKey(Role role, int talentId) {
    final override = _detailStatusOverrides[talentId.toString()];
    if (override != null && override.trim().isNotEmpty) {
      return override.trim().toLowerCase();
    }
    return _auditionTalentStatusKey(role, talentId);
  }

  bool _isTalentOnRole(int talentId) {
    return widget.role.selectedTalents.any((t) => t.id == talentId);
  }

  void _syncDetailPipelineRole() {
    if (!widget.hideInlineNavigation) return;
    final nextRole = _buildRoleFromSelection(
      talentsList: _roleMatchedTalents,
      selectionFolder: _effectiveSelectionFolder(),
    );
    widget.onEmbeddedComplete?.call(nextRole);
    widget.onPersistDraftSelection?.call(nextRole);
  }

  Map<String, TalentAuditionScheduling> _mergedTalentScheduling() {
    final merged = Map<String, TalentAuditionScheduling>.from(
      widget.role.talentScheduling,
    );
    merged.addAll(_schedulingOverrides);
    return merged;
  }

  Future<void> _finalizeAndShareSlotToPickedAccepted() async {
    if (_pipelinePickIds.isEmpty) return;
    final canFinalize = _pipelinePickIds.every((id) {
      if (id <= 0 || !_isTalentOnRole(id)) return false;
      return _isFinalizableTalentStatus(
        _effectiveTalentStatusKey(widget.role, id),
      );
    });
    if (!canFinalize) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text(
            'Only accepted / interested talents can be finalized',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    if (widget.auditionAvailabilities.isEmpty) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text(
            'Add audition availability from the calendar first.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final slots = await showAuditionTimingOfferSheet(
      context: context,
      availabilities: widget.auditionAvailabilities,
      slotClaims: {
        ...widget.slotClaims,
        ...slotClaimsFromRoles([
          _buildRoleFromSelection(
            talentsList: _roleMatchedTalents,
            selectionFolder: _effectiveSelectionFolder(),
          ),
        ]),
      },
    );
    if (!mounted || slots == null || slots.isEmpty) return;

    final liveClaims = {
      ...widget.slotClaims,
      ...slotClaimsFromRoles([
        _buildRoleFromSelection(
          talentsList: _roleMatchedTalents,
          selectionFolder: _effectiveSelectionFolder(),
        ),
      ]),
    };
    final openSlots = slots
        .where((s) => !liveClaims.containsKey(s.slotKey()))
        .toList(growable: false);
    if (openSlots.isEmpty) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text(
            'Selected slots are already locked by talent. Pick open slots.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    if (openSlots.length < slots.length && mounted) {
      AppMessenger.showSnackBar(
        context,
        SnackBar(
          content: Text(
            'Skipped ${slots.length - openSlots.length} locked slot(s).',
          ),
          backgroundColor: Colors.orange,
        ),
      );
    }

    final recipientIds =
        _pipelinePickIds.where((id) => id > 0).toList(growable: false);

    setState(() {
      _selectionFolderOverride = 'sent';
      for (final id in recipientIds) {
        final key = id.toString();
        final existing = _mergedTalentScheduling()[key];
        // Status must flip to finalized when calendar slots are shared.
        _detailStatusOverrides[key] = 'finalized';
        _schedulingOverrides[key] = TalentAuditionScheduling(
          offeredSlots: openSlots,
          chosenSlot: existing?.chosenSlot,
          chosenAt: existing?.chosenAt,
        );
      }
      _pipelinePickIds.clear();
      _roleResponseFilter = 'finalized';
    });

    final nextRole = _buildRoleFromSelection(
      talentsList: _roleMatchedTalents,
      selectionFolder: 'sent',
    );
    // Ensure status is finalized on the payload even if overrides were cleared.
    final status = Map<String, String>.from(nextRole.selectedTalentStatus);
    for (final id in recipientIds) {
      status[id.toString()] = 'finalized';
    }
    final roleToSave = nextRole.copyWith(
      selectedTalentStatus: status,
      selectionFolder: 'sent',
      talentScheduling: _mergedTalentScheduling(),
    );

    // Persist only via awaited callback so finalized status is saved before
    // notifications fire (avoid racing a fire-and-forget embedded complete).
    if (widget.onPersistDraftSelection != null) {
      final ok = await widget.onPersistDraftSelection!(roleToSave);
      if (!mounted) return;
      if (!ok) {
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Could not save finalized status'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
    }

    if (!mounted) return;
    AppMessenger.showSnackBar(
      context,
      const SnackBar(
        content: Text('Talents finalized'),
        backgroundColor: Colors.green,
      ),
    );

    final auditionId = widget.auditionId;
    if (auditionId != null && auditionId > 0 && recipientIds.isNotEmpty) {
      final creatorId = HiveStorageService.getUserId() ?? 0;
      final orgName = (HiveStorageService.getName() ?? '').trim().isNotEmpty
          ? HiveStorageService.getName()!.trim()
          : 'Organization';
      final senderImage = (HiveStorageService.getProfileImage() ?? '').trim();
      final roleLabel = widget.role.roleTitle.trim().isNotEmpty
          ? widget.role.roleTitle.trim()
          : (widget.role.roleType.trim().isNotEmpty
              ? widget.role.roleType.trim()
              : 'role');
      final auditionName = widget.auditionTitle.trim().isNotEmpty
          ? widget.auditionTitle.trim()
          : 'Audition';
      for (final talentId in recipientIds) {
        // Only "you're finalized" notification (includes tap-to-choose-slot).
        await AuditionNotificationService
            .sendAuditionFinalizedNotificationToTalent(
          talentId: talentId,
          roleName: roleLabel,
          auditionName: auditionName,
          creatorId: creatorId,
          auditionId: auditionId,
          senderImage: senderImage,
          senderName: orgName,
          slotCount: openSlots.length,
        );
      }
    }
  }

  void _addPickedToPendingOnRole() {
    if (_pipelinePickIds.isEmpty) return;
    setState(() {
      _selectionFolderOverride = 'sent';
      for (final id in _pipelinePickIds) {
        if (id <= 0) continue;
        _selectedTalentIds.add(id);
        _detailStatusOverrides[id.toString()] = 'pending';
      }
      _pipelinePickIds.clear();
      _roleResponseFilter = 'pending';
    });
    _syncDetailPipelineRole();
  }

  void _rejectPickedOnRole() {
    if (_pipelinePickIds.isEmpty) return;
    setState(() {
      for (final id in _pipelinePickIds) {
        if (id <= 0 || !_isTalentOnRole(id)) continue;
        _detailStatusOverrides[id.toString()] = 'rejected';
      }
      _pipelinePickIds.clear();
    });
    _syncDetailPipelineRole();
  }

  void _finalizeAcceptedPicked() {
    if (_pipelinePickIds.isEmpty) return;
    final canFinalize = _pipelinePickIds.every((id) {
      if (id <= 0 || !_isTalentOnRole(id)) return false;
      return _isFinalizableTalentStatus(
        _effectiveTalentStatusKey(widget.role, id),
      );
    });
    if (!canFinalize) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text(
            'Only accepted / interested talents can be finalized',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    setState(() {
      _selectionFolderOverride = 'sent';
      for (final id in _pipelinePickIds) {
        _detailStatusOverrides[id.toString()] = 'finalized';
      }
      _pipelinePickIds.clear();
      _roleResponseFilter = 'finalized';
    });
    _syncDetailPipelineRole();
  }

  Widget _buildDetailPipelineActionBar() {
    if (widget.viewOnly) return const SizedBox.shrink();
    final hasPicks = _pipelinePickIds.isNotEmpty;
    final countLabel = hasPicks ? ' (${_pipelinePickIds.length})' : '';

    if (_roleResponseFilter == 'all') {
      return SizedBox(
        width: double.infinity,
        height: 46,
        child: ElevatedButton(
          onPressed: hasPicks ? _addPickedToPendingOnRole : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.notice,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            'Send Request$countLabel',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    final canFinalize = hasPicks &&
        _pipelinePickIds.every((id) {
          if (id <= 0 || !_isTalentOnRole(id)) return false;
          return _isFinalizableTalentStatus(
            _effectiveTalentStatusKey(widget.role, id),
          );
        });
    final canReject =
        hasPicks && _pipelinePickIds.any((id) => id > 0 && _isTalentOnRole(id));

    if (_roleResponseFilter == 'accepted' ||
        _roleResponseFilter == 'interested') {
      final canFinalizeAndShare = hasPicks &&
          _pipelinePickIds.every((id) {
            if (id <= 0 || !_isTalentOnRole(id)) return false;
            return _isFinalizableTalentStatus(
              _effectiveTalentStatusKey(widget.role, id),
            );
          });
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: canFinalizeAndShare
                  ? _finalizeAndShareSlotToPickedAccepted
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.notice,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFF222428),
                disabledForegroundColor: Colors.white38,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.event_available, size: 18),
              label: Text(
                'Finalize and share slot$countLabel',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton(
              onPressed: canReject ? _rejectPickedOnRole : null,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side: const BorderSide(color: Colors.redAccent),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Reject$countLabel',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 46,
            child: OutlinedButton(
              onPressed: canReject ? _rejectPickedOnRole : null,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side: const BorderSide(color: Colors.redAccent),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Reject$countLabel',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 46,
            child: ElevatedButton(
              onPressed: canFinalize ? _finalizeAcceptedPicked : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.notice,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Finalize$countLabel',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _fetchCategoryOptions() async {
    if (!mounted) return;
    setState(() => _isLoadingCategories = true);
    try {
      final options = await CategoryService.fetchCategoryNames();
      if (!mounted) return;
      setState(() {
        _categoryOptions = options;
        _isLoadingCategories = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingCategories = false);
    }
  }

  Future<void> _fetchTalentsForRole() async {
    if (!mounted) return;
    setState(() {
      _isLoadingRoleTalents = true;
      _roleTalentsError = false;
    });

    try {
      final find = widget.useShortlistPipeline || widget.useDetailStatusPipeline
          ? _buildTalentFindFromRole(widget.role)
          : TalentService.buildFindFromRoleFields(
              category: widget.role.category,
              gender: widget.role.gender,
              ageMin: widget.role.ageMin,
              ageMax: widget.role.ageMax,
              city: widget.role.city,
              experience: widget.role.experience,
              languages: widget.role.languages,
              eyeColor: widget.role.eyeColor,
              skinTone: widget.role.skinTone,
            );

      final response = await TalentService.getTalents(find: find);
      final parsed = jsonDecode(response.body);
      final raw = parsed['result']?['data'];
      final list = <TalentModel>[];

      if (parsed['success'] == 1 && raw is List) {
        for (final item in raw) {
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          final status = (map['status'] ?? '').toString().toLowerCase();
          if (status.isNotEmpty && status != 'approved') continue;
          final customerId = int.tryParse('${map['customer_id'] ?? ''}') ?? 0;
          list.add(TalentModel.fromJson(map, customerId));
        }
      }

      // Keep already-selected talents visible even if filter excludes them.
      final byId = {for (final t in list) t.id: t};
      for (final t in widget.role.selectedTalents) {
        if (t.id > 0) byId.putIfAbsent(t.id, () => t);
      }

      if (!mounted) return;
      setState(() {
        _roleMatchedTalents = byId.values.toList(growable: false);
        _isLoadingRoleTalents = false;
        _roleTalentsError = parsed['success'] != 1;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingRoleTalents = false;
        _roleTalentsError = true;
        _roleMatchedTalents =
            List<TalentModel>.from(widget.role.selectedTalents);
      });
    }
  }

  void _handleBack() {
    if (widget.embedded) {
      widget.onEmbeddedBack?.call();
      return;
    }
    Navigator.pop(context);
  }

  Future<void> _showPipelineFilterSheet() async {
    if (widget.viewOnly) return;

    // Ensure Category options are ready before the sheet opens.
    if (_categoryOptions.isEmpty) {
      await _fetchCategoryOptions();
    }

    final base = widget.role;
    final categories = Set<String>.from(base.category);
    var ageRange = RangeValues(
      base.ageMin.toDouble().clamp(0, 120),
      (base.ageMax > 0 ? base.ageMax : 120).toDouble().clamp(0, 120),
    );
    var experience = base.experience;
    final languages = Set<String>.from(base.languages);
    var eyeColor = base.eyeColor;
    var skinTone = base.skinTone;
    var city = base.city;
    var state = base.state.trim().isNotEmpty
        ? base.state
        : (IndiaLocations.stateForCity(city) ?? '');
    var selectedSection = 0;

    const sections = <String>[
      'Category',
      'Age',
      'Experience',
      'Language',
      'Eye Colour',
      'Skin Tone',
      'Location',
    ];

    bool sectionHasValue(int index) {
      switch (index) {
        case 0:
          return categories.isNotEmpty;
        case 1:
          return ageRange.start.round() > 0 || ageRange.end.round() < 120;
        case 2:
          return experience.trim().isNotEmpty;
        case 3:
          return languages.isNotEmpty;
        case 4:
          return eyeColor.trim().isNotEmpty;
        case 5:
          return skinTone.trim().isNotEmpty;
        case 6:
          return state.trim().isNotEmpty || city.trim().isNotEmpty;
        default:
          return false;
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1C1E24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            top: 10,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: SafeArea(
            child: StatefulBuilder(
              builder: (context, setSheetState) {
                Widget buildRightPane() {
                  switch (selectedSection) {
                    case 0:
                      if (_isLoadingCategories) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: GradientCircularProgressIndicator(),
                          ),
                        );
                      }
                      if (_categoryOptions.isEmpty) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'No categories available.',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: () async {
                                await _fetchCategoryOptions();
                                if (context.mounted) setSheetState(() {});
                              },
                              child: const Text('Retry'),
                            ),
                          ],
                        );
                      }
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _categoryOptions.map((value) {
                          final selected = categories.contains(value);
                          return SelectableChip(
                            label: value,
                            isSelected: selected,
                            onTap: () => setSheetState(() {
                              if (selected) {
                                categories.remove(value);
                              } else {
                                categories.add(value);
                              }
                            }),
                          );
                        }).toList(),
                      );
                    case 1:
                      final ageActive = sectionHasValue(1);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Age rangess',
                                style: TextStyle(
                                  color: ageActive
                                      ? AppColors.notice
                                      : Colors.white54,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${ageRange.start.round()}-${ageRange.end.round()} yrs',
                                style: TextStyle(
                                  color: ageActive
                                      ? AppColors.notice
                                      : Colors.white70,
                                  fontSize: 13,
                                  fontWeight: ageActive
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          RangeSlider(
                            values: ageRange,
                            min: 0,
                            max: 120,
                            activeColor: AppColors.notice,
                            inactiveColor: Colors.white24,
                            onChanged: (value) =>
                                setSheetState(() => ageRange = value),
                          ),
                        ],
                      );
                    case 2:
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _pipelineExperienceOptions.map((value) {
                          return SelectableChip(
                            label: value,
                            isSelected: experience == value,
                            onTap: () => setSheetState(
                              () =>
                                  experience = experience == value ? '' : value,
                            ),
                          );
                        }).toList(),
                      );
                    case 3:
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _pipelineLanguageOptions.map((value) {
                          final selected = languages.contains(value);
                          return SelectableChip(
                            label: value,
                            isSelected: selected,
                            onTap: () => setSheetState(() {
                              if (selected) {
                                languages.remove(value);
                              } else {
                                languages.add(value);
                              }
                            }),
                          );
                        }).toList(),
                      );
                    case 4:
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _pipelineEyeColorOptions.map((value) {
                          return SelectableChip(
                            label: value,
                            isSelected: eyeColor == value,
                            onTap: () => setSheetState(
                              () => eyeColor = eyeColor == value ? '' : value,
                            ),
                          );
                        }).toList(),
                      );
                    case 5:
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _pipelineSkinToneOptions.map((value) {
                          return SelectableChip(
                            label: value,
                            isSelected: skinTone == value,
                            onTap: () => setSheetState(
                              () => skinTone = skinTone == value ? '' : value,
                            ),
                          );
                        }).toList(),
                      );
                    case 6:
                    default:
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () async {
                              final picked = await showIndiaStatePicker(
                                ctx,
                                selected: state,
                              );
                              if (picked != null) {
                                setSheetState(() {
                                  state = picked;
                                  city = resolveCityForState(
                                    state: state,
                                    city: city,
                                  );
                                });
                              }
                            },
                            child: _pipelineFilterFieldTile(
                              state.isEmpty ? 'State' : state,
                            ),
                          ),
                          const SizedBox(height: 12),
                          InkWell(
                            onTap: state.isEmpty
                                ? null
                                : () async {
                                    final picked =
                                        await showIndiaCityPickerForState(
                                      ctx,
                                      state: state,
                                      selected: city,
                                    );
                                    if (picked != null) {
                                      setSheetState(() => city = picked);
                                    }
                                  },
                            child: _pipelineFilterFieldTile(
                              state.isEmpty
                                  ? 'Select state first'
                                  : (city.isEmpty ? 'City' : city),
                            ),
                          ),
                        ],
                      );
                  }
                }

                return DraggableScrollableSheet(
                  expand: false,
                  initialChildSize: 0.72,
                  minChildSize: 0.45,
                  maxChildSize: 0.95,
                  builder: (_, scrollController) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Container(
                              width: 42,
                              height: 4,
                              decoration: BoxDecoration(
                                color: Colors.white24,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Center(
                            child: Text(
                              'Filter',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(
                                  width: 118,
                                  child: ListView.builder(
                                    itemCount: sections.length,
                                    itemBuilder: (_, index) {
                                      final selected = selectedSection == index;
                                      final hasValue = sectionHasValue(index);
                                      final accent = selected || hasValue;
                                      return InkWell(
                                        onTap: () => setSheetState(
                                          () => selectedSection = index,
                                        ),
                                        child: Container(
                                          margin:
                                              const EdgeInsets.only(bottom: 2),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 14,
                                          ),
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? AppColors.notice
                                                    .withOpacity(0.18)
                                                : hasValue
                                                    ? AppColors.notice
                                                        .withOpacity(0.08)
                                                    : Colors.transparent,
                                            borderRadius:
                                                const BorderRadius.horizontal(
                                              left: Radius.circular(8),
                                            ),
                                            border: Border(
                                              left: BorderSide(
                                                color: accent
                                                    ? AppColors.notice
                                                    : Colors.transparent,
                                                width: selected ? 3 : 2,
                                              ),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  sections[index],
                                                  style: TextStyle(
                                                    color: accent
                                                        ? (selected
                                                            ? Colors.white
                                                            : AppColors.notice)
                                                        : Colors.white54,
                                                    fontSize: 13,
                                                    fontWeight: accent
                                                        ? FontWeight.w700
                                                        : FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                              if (hasValue)
                                                Container(
                                                  width: 6,
                                                  height: 6,
                                                  margin: const EdgeInsets.only(
                                                    right: 4,
                                                  ),
                                                  decoration:
                                                      const BoxDecoration(
                                                    color: AppColors.notice,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                              Icon(
                                                Icons.chevron_right,
                                                size: 16,
                                                color: accent
                                                    ? Colors.white70
                                                    : Colors.white38,
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  color: Colors.white12,
                                ),
                                Expanded(
                                  child: SingleChildScrollView(
                                    controller: scrollController,
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      4,
                                      4,
                                      8,
                                    ),
                                    child: buildRightPane(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () {
                                    setSheetState(() {
                                      categories.clear();
                                      ageRange = const RangeValues(0, 120);
                                      experience = '';
                                      languages.clear();
                                      eyeColor = '';
                                      skinTone = '';
                                      state = '';
                                      city = '';
                                    });
                                  },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white54,
                                    side: const BorderSide(
                                      color: Color(0xFF3A3A3A),
                                    ),
                                  ),
                                  child: const Text('Clear'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton(
                                  onPressed: () {
                                    final ageMin = ageRange.start.round();
                                    final ageMax = ageRange.end.round();
                                    final useAge = ageMin > 0 || ageMax < 120;
                                    final updated = base.copyWith(
                                      category: categories.toList(),
                                      ageMin: useAge ? ageMin : 0,
                                      ageMax: useAge ? ageMax : 0,
                                      experience: experience,
                                      languages: languages.toList(),
                                      eyeColor: eyeColor,
                                      skinTone: skinTone,
                                      state: state,
                                      city: city,
                                    );
                                    widget.onRoleFiltersUpdated?.call(updated);
                                    Navigator.pop(ctx);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.notice,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text(
                                    'Apply',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _pipelineFilterFieldTile(String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF2F3135),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        value,
        style: TextStyle(
          color: value.startsWith('Select') ? Colors.white38 : Colors.white,
          fontSize: 14,
        ),
      ),
    );
  }

  void _togglePipelinePick(TalentModel talent) {
    if (talent.id <= 0) return;
    setState(() {
      if (_pipelinePickIds.contains(talent.id)) {
        _pipelinePickIds.remove(talent.id);
      } else {
        _pipelinePickIds.add(talent.id);
      }
    });
  }

  void _movePickedToSelected({String? switchToTab}) {
    if (_pipelinePickIds.isEmpty) return;
    setState(() {
      _selectedTalentIds.addAll(_pipelinePickIds);
      _pipelinePickIds.clear();
      if (switchToTab != null) {
        _roleResponseFilter = switchToTab;
      }
    });
    _syncEmbeddedSelection();
  }

  void _removePickedFromSelected({String? switchToTab}) {
    if (_pipelinePickIds.isEmpty) return;
    setState(() {
      for (final id in _pipelinePickIds) {
        _selectedTalentIds.remove(id);
      }
      _pipelinePickIds.clear();
      if (switchToTab != null) {
        _roleResponseFilter = switchToTab;
      }
    });
    _syncEmbeddedSelection();
  }

  void _syncEmbeddedSelection() {
    if (!widget.hideInlineNavigation) return;
    final nextRole = _buildRoleFromSelection(
      talentsList: _roleMatchedTalents,
      selectionFolder: widget.role.selectionFolder.isEmpty
          ? 'draft'
          : widget.role.selectionFolder,
    );
    widget.onEmbeddedComplete?.call(nextRole);
    widget.onPersistDraftSelection?.call(nextRole);
  }

  Widget _buildPipelineActionBar() {
    if (widget.viewOnly) return const SizedBox.shrink();

    final hasPicks = _pipelinePickIds.isNotEmpty;
    final count = _pipelinePickIds.length;
    final countLabel = hasPicks ? ' ($count)' : '';

    switch (_roleResponseFilter) {
      case 'all':
        return SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton(
            onPressed: hasPicks
                ? () => _movePickedToSelected(switchToTab: 'selected')
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.notice,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Select$countLabel',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        );
      case 'selected':
        return SizedBox(
          width: double.infinity,
          height: 46,
          child: OutlinedButton(
            onPressed: hasPicks
                ? () => _removePickedFromSelected(switchToTab: 'all')
                : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.notice,
              side: const BorderSide(color: AppColors.notice),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Remove$countLabel',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  void _completeWithRole(Role nextRole) {
    if (widget.embedded) {
      widget.onEmbeddedComplete?.call(nextRole);
      return;
    }
    Navigator.pop(context, nextRole);
  }

  Role _buildRoleFromSelection({
    required List<TalentModel> talentsList,
    String selectionFolder = 'draft',
  }) {
    if (widget.useShortlistPipeline) {
      final selectedTalents =
          talentsList.where((t) => _selectedTalentIds.contains(t.id)).toList();
      return Role(
        roleCount: widget.role.roleCount,
        roleType: widget.role.roleType,
        roleTitle: widget.role.roleTitle,
        roleStatus: widget.role.roleStatus,
        characterBrief: widget.role.characterBrief,
        category: widget.role.category,
        gender: widget.role.gender,
        ageMin: widget.role.ageMin,
        ageMax: widget.role.ageMax,
        city: widget.role.city,
        experience: widget.role.experience,
        languages: widget.role.languages,
        eyeColor: widget.role.eyeColor,
        skinTone: widget.role.skinTone,
        selectedTalents: selectedTalents,
        selectedTalentStatus: {
          for (final t in selectedTalents) t.id.toString(): 'pending',
        },
        headcount: widget.role.headcount,
        slotIndex: widget.role.slotIndex,
        selectionFolder: selectionFolder,
      );
    }

    if (widget.useDetailStatusPipeline) {
      final mergedById = <int, TalentModel>{
        for (final t in widget.role.selectedTalents) t.id: t,
      };
      final updatedStatus = Map<String, String>.from(
        widget.role.selectedTalentStatus,
      );

      for (final t in talentsList) {
        if (t.id <= 0 || !_selectedTalentIds.contains(t.id)) continue;
        mergedById[t.id] = t;
        updatedStatus.putIfAbsent(t.id.toString(), () => 'pending');
      }

      for (final entry in _detailStatusOverrides.entries) {
        updatedStatus[entry.key] = entry.value;
      }

      return Role(
        roleCount: widget.role.roleCount,
        roleType: widget.role.roleType,
        roleTitle: widget.role.roleTitle,
        roleStatus: widget.role.roleStatus,
        characterBrief: widget.role.characterBrief,
        category: widget.role.category,
        gender: widget.role.gender,
        ageMin: widget.role.ageMin,
        ageMax: widget.role.ageMax,
        city: widget.role.city,
        state: widget.role.state,
        experience: widget.role.experience,
        languages: widget.role.languages,
        eyeColor: widget.role.eyeColor,
        skinTone: widget.role.skinTone,
        selectedTalents: mergedById.values.toList(),
        selectedTalentStatus: updatedStatus,
        talentScheduling: _mergedTalentScheduling(),
        headcount: widget.role.headcount,
        slotIndex: widget.role.slotIndex,
        selectionFolder: selectionFolder,
      );
    }

    final hasRejectionChanges =
        widget.useInterestedResponses && _rejectedTalentIds.isNotEmpty;
    final selectedTalents =
        talentsList.where((t) => _selectedTalentIds.contains(t.id)).toList();
    List<TalentModel> roleTalentsForPayload = selectedTalents;
    Map<String, String> roleStatusForPayload = {
      for (final t in selectedTalents)
        t.id.toString():
            widget.role.selectedTalentStatus[t.id.toString()] ?? 'pending',
    };

    if (widget.useInterestedResponses) {
      final existingTalentsById = {
        for (final t in widget.role.selectedTalents) t.id: t,
      };
      final mergedById = <int, TalentModel>{
        for (final t in widget.role.selectedTalents) t.id: t,
      };
      final updatedStatus = Map<String, String>.from(
        widget.role.selectedTalentStatus,
      );

      if (!hasRejectionChanges) {
        for (final t in selectedTalents) {
          if (t.id <= 0) continue;
          mergedById[t.id] = t;
          updatedStatus[t.id.toString()] =
              updatedStatus[t.id.toString()] ?? 'pending';
        }
      }

      for (final id in _rejectedTalentIds) {
        if (id <= 0) continue;
        updatedStatus[id.toString()] = 'rejected';
        final existing = existingTalentsById[id];
        if (existing != null) {
          mergedById[id] = existing;
        }
      }

      roleTalentsForPayload = mergedById.values.toList();
      roleStatusForPayload = updatedStatus;
    }

    return Role(
      roleCount: widget.role.roleCount,
      roleType: widget.role.roleType,
      roleTitle: widget.role.roleTitle,
      roleStatus: widget.role.roleStatus,
      characterBrief: widget.role.characterBrief,
      category: widget.role.category,
      gender: widget.role.gender,
      ageMin: widget.role.ageMin,
      ageMax: widget.role.ageMax,
      city: widget.role.city,
      experience: widget.role.experience,
      languages: widget.role.languages,
      eyeColor: widget.role.eyeColor,
      skinTone: widget.role.skinTone,
      selectedTalents: roleTalentsForPayload,
      selectedTalentStatus: roleStatusForPayload,
      headcount: widget.role.headcount,
      slotIndex: widget.role.slotIndex,
      selectionFolder: selectionFolder,
    );
  }

  Future<void> _saveSelectionAsDraft(List<TalentModel> talentsList) async {
    final drafted = _buildRoleFromSelection(
      talentsList: talentsList,
      selectionFolder: 'draft',
    );
    var ok = true;
    if (widget.onPersistDraftSelection != null) {
      ok = await widget.onPersistDraftSelection!(drafted);
    } else if (widget.onSaveDraft != null) {
      ok = await widget.onSaveDraft!();
    } else {
      ok = false;
    }
    if (!mounted) return;
    AppMessenger.showSnackBar(
      context,
      SnackBar(
        duration: const Duration(seconds: 1),
        content: Text(ok ? 'Draft saved' : 'Could not save draft'),
        backgroundColor: ok ? const Color(0xFFFF7A1A) : Colors.redAccent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final talentsList = _roleMatchedTalents;
    final hasRoleStatusData = widget.role.selectedTalents.isNotEmpty ||
        widget.role.selectedTalentStatus.isNotEmpty;
    final effectiveSearchQuery = widget.externalSearchQuery ?? _searchQuery;
    final hidePipelineActions = widget.hidePipelineActions;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.hideSearchField) ...[
          TextField(
            onChanged: (value) {
              setState(() => _searchQuery = value.trim());
            },
            decoration: InputDecoration(
              hintText: 'Search talents...',
              hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
              prefixIcon: const Icon(Icons.search, color: Colors.white38),
              filled: true,
              fillColor: const Color(0xff1A1A1A),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (widget.useShortlistPipeline) ...[
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  clipBehavior: Clip.none,
                  borderRadius: BorderRadius.circular(26),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final entry in [
                          ('All', 'all'),
                          (widget.pipelineSecondaryTabLabel, 'selected'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  _roleResponseFilter = entry.$2;
                                  _pipelinePickIds.clear();
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _roleResponseFilter == entry.$2
                                      ? AppColors.notice
                                      : const Color(0xFF2F3135),
                                  borderRadius: BorderRadius.circular(26),
                                  border: Border.all(
                                    color: const Color(0xFF2F3135),
                                  ),
                                ),
                                child: Text(
                                  entry.$1,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w500,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: widget.viewOnly ? null : _showPipelineFilterSheet,
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _hasActiveRoleFilters(widget.role)
                        ? AppColors.notice
                        : const Color(0xFF2F3135),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFF2F3135)),
                  ),
                  child: Icon(
                    Icons.tune,
                    size: 18,
                    color: _hasActiveRoleFilters(widget.role)
                        ? Colors.white
                        : Colors.white70,
                  ),
                ),
              ),
            ],
          ),
        ] else if (widget.useDetailStatusPipeline) ...[
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  clipBehavior: Clip.none,
                  borderRadius: BorderRadius.circular(26),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final entry in _detailStatusPipelineTabs)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  _roleResponseFilter = entry.$2;
                                  _pipelinePickIds.clear();
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _roleResponseFilter == entry.$2
                                      ? AppColors.notice
                                      : const Color(0xFF2F3135),
                                  borderRadius: BorderRadius.circular(26),
                                  border: Border.all(
                                    color: const Color(0xFF2F3135),
                                  ),
                                ),
                                child: Text(
                                  entry.$1,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w500,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: widget.viewOnly ? null : _showPipelineFilterSheet,
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _hasActiveRoleFilters(widget.role)
                        ? AppColors.notice
                        : const Color(0xFF2F3135),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFF2F3135)),
                  ),
                  child: Icon(
                    Icons.tune,
                    size: 18,
                    color: _hasActiveRoleFilters(widget.role)
                        ? Colors.white
                        : Colors.white70,
                  ),
                ),
              ),
            ],
          ),
        ] else if (hasRoleStatusData) ...[
          // const SizedBox(height: 12),
          HorizontalPadding(
            child: const Text(
              'On this role',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  for (final label in (() {
                    final isClosed =
                        widget.role.roleStatus.trim().toLowerCase() == 'closed';
                    final positiveLabel = widget.useInterestedResponses
                        ? 'Interested'
                        : 'Accepted';
                    return isClosed
                        ? <String>[
                            'Finalized',
                            'All',
                            positiveLabel,
                            'Rejected',
                            'Pending',
                          ]
                        : <String>[
                            'All',
                            'Pending',
                            positiveLabel,
                            'Rejected',
                            'Finalized',
                          ];
                  })())
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _roleResponseFilter = label.toLowerCase();
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: _roleResponseFilter == label.toLowerCase()
                                ? AppColors.notice
                                : const Color(0xFF2F3135),
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(
                              color: const Color(0xFF2F3135),
                            ),
                          ),
                          child: Text(
                            label,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w500,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Expanded(
          child: _isLoadingRoleTalents
              ? const Center(child: GradientCircularProgressIndicator())
              : _roleTalentsError
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Could not load matching talents',
                            style: TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 10),
                          TextButton(
                            onPressed: _fetchTalentsForRole,
                            child: const Text(
                              'Retry',
                              style: TextStyle(color: AppColors.notice),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Builder(builder: (context) {
                      final allTalents = talentsList;
                      final List<TalentModel> filteredTalents;
                      if (widget.useShortlistPipeline) {
                        filteredTalents = _roleResponseFilter == 'selected'
                            ? allTalents
                                .where((t) => _selectedTalentIds.contains(t.id))
                                .toList()
                            : allTalents
                                .where(
                                  (t) =>
                                      !_selectedTalentIds.contains(t.id) &&
                                      _talentMatchesRoleGender(
                                        t,
                                        widget.role.gender,
                                      ),
                                )
                                .toList();
                      } else if (widget.useDetailStatusPipeline) {
                        if (_roleResponseFilter == 'all') {
                          filteredTalents = allTalents
                              .where(
                                (t) => _talentMatchesRoleGender(
                                  t,
                                  widget.role.gender,
                                ),
                              )
                              .toList();
                        } else {
                          filteredTalents = allTalents.where((t) {
                            final onRole = _isTalentOnRole(t.id);
                            if (!onRole) return false;
                            final status = _effectiveTalentStatusKey(
                              widget.role,
                              t.id,
                            );
                            if (_roleResponseFilter == 'accepted') {
                              return _isFinalizableTalentStatus(status);
                            }
                            return status == _roleResponseFilter;
                          }).toList();
                        }
                      } else {
                        final byCategory = _selectedCategoryFilter == 'All'
                            ? allTalents
                            : _selectedCategoryFilter == 'Draft'
                                ? allTalents.where((t) {
                                    return _selectedTalentIds.contains(t.id) ||
                                        widget.role.selectedTalents
                                            .any((x) => x.id == t.id);
                                  }).toList()
                                : allTalents.where((t) {
                                    return t.categoryNames
                                        .contains(_selectedCategoryFilter);
                                  }).toList();
                        final hasSearchQuery =
                            effectiveSearchQuery.trim().isNotEmpty;
                        filteredTalents = _roleResponseFilter == 'all'
                            ? (widget.useInterestedResponses && !hasSearchQuery
                                ? byCategory.where((t) {
                                    return widget.role.selectedTalents
                                        .any((x) => x.id == t.id);
                                  }).toList()
                                : byCategory)
                            : byCategory.where((t) {
                                final onRole = widget.role.selectedTalents
                                    .any((x) => x.id == t.id);
                                if (!onRole) return false;
                                return _auditionTalentStatusKey(
                                        widget.role, t.id) ==
                                    _roleResponseFilter;
                              }).toList();
                      }

                      if (!widget.useShortlistPipeline &&
                          !widget.useDetailStatusPipeline &&
                          _roleResponseFilter == 'all') {
                        final positiveStatusKey = widget.useInterestedResponses
                            ? 'interested'
                            : 'accepted';
                        final statusRank = <String, int>{
                          'finalized': 0,
                          positiveStatusKey: 1,
                          'rejected': 2,
                          'pending': 3,
                        };
                        filteredTalents.sort((a, b) {
                          final aStatus =
                              _auditionTalentStatusKey(widget.role, a.id);
                          final bStatus =
                              _auditionTalentStatusKey(widget.role, b.id);
                          final aRank = statusRank[aStatus] ?? 99;
                          final bRank = statusRank[bStatus] ?? 99;
                          if (aRank != bRank) {
                            return aRank.compareTo(bRank);
                          }
                          return a.name
                              .toLowerCase()
                              .compareTo(b.name.toLowerCase());
                        });
                      }

                      final q = effectiveSearchQuery.toLowerCase();
                      final searchFiltered = q.isEmpty
                          ? filteredTalents
                          : filteredTalents.where((t) {
                              final name = t.name.trim().toLowerCase();
                              return name.contains(q);
                            }).toList();

                      if (searchFiltered.isEmpty) {
                        return Center(
                          child: Text(
                            q.isNotEmpty
                                ? 'No talents match your search'
                                : widget.useShortlistPipeline
                                    ? (_roleResponseFilter == 'all'
                                        ? 'No artists found'
                                        : 'No ${widget.pipelineSecondaryTabLabel.toLowerCase()} artists')
                                    : widget.useDetailStatusPipeline
                                        ? 'No talents in this status for this role'
                                        : 'No talents in this status for this role',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        );
                      }

                      if (widget.useShortlistPipeline ||
                          widget.useDetailStatusPipeline) {
                        return _SelectableTalentGrid(
                          talents: searchFiltered,
                          pickedIds: _pipelinePickIds,
                          onToggle: _togglePipelinePick,
                          viewOnly: widget.viewOnly,
                        );
                      }

                      return ListView.builder(
                        itemCount: searchFiltered.length,
                        itemBuilder: (context, index) {
                          final talent = searchFiltered[index];
                          final selected =
                              _selectedTalentIds.contains(talent.id);
                          final isLocked =
                              selected && _lockedTalentIds.contains(talent.id);
                          final blockNewSelectionInRejectMode =
                              widget.useInterestedResponses &&
                                  _rejectedTalentIds.isNotEmpty &&
                                  !selected;
                          return GestureDetector(
                            onTap: widget.viewOnly ||
                                    blockNewSelectionInRejectMode
                                ? null
                                : () {
                                    setState(() {
                                      if (selected) {
                                        if (isLocked) return;
                                        _selectedTalentIds.remove(talent.id);
                                      } else {
                                        _selectedTalentIds.add(talent.id);
                                        _rejectedTalentIds.remove(talent.id);
                                      }
                                    });
                                  },
                            child: Stack(
                              children: [
                                Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.notice.withOpacity(.15)
                                        : const Color(0xff1A1A1A),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      width: .5,
                                      color: selected
                                          ? AppColors.notice
                                          : const Color(0xff1A1A1A),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      InkWell(
                                        onTap: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  TalentDetailScreen(
                                                talentId: talent.id,
                                              ),
                                            ),
                                          );
                                        },
                                        child: CircleAvatar(
                                          radius: screenWidth * 0.07,
                                          backgroundColor: Colors.grey[700],
                                          backgroundImage:
                                              talent.image.isNotEmpty
                                                  ? NetworkImage(talent.image)
                                                  : null,
                                          child: talent.image.isEmpty
                                              ? const Icon(Icons.person,
                                                  color: Colors.white)
                                              : null,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            InkWell(
                                              onTap: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (context) =>
                                                        TalentDetailScreen(
                                                      talentId: talent.id,
                                                    ),
                                                  ),
                                                );
                                              },
                                              child: Text(
                                                talent.name,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              'Exp - ${talent.age} yrs',
                                              style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 12,
                                              ),
                                            ),
                                            if (widget
                                                .useDetailStatusPipeline) ...[
                                              Builder(builder: (_) {
                                                final scheduling =
                                                    _mergedTalentScheduling()[
                                                        talent.id.toString()];
                                                String? label;
                                                if (scheduling != null) {
                                                  if (scheduling.hasChosen &&
                                                      scheduling.chosenSlot !=
                                                          null) {
                                                    final slot =
                                                        scheduling.chosenSlot!;
                                                    label =
                                                        'Chose ${_formatOrgSchedulingDate(slot.date)} · ${slot.displayRange()}';
                                                  } else if (scheduling
                                                      .hasOffers) {
                                                    final n = scheduling
                                                        .offeredSlots.length;
                                                    label =
                                                        'Slots shared — waiting ($n)';
                                                  }
                                                }
                                                if (label == null) {
                                                  return const SizedBox
                                                      .shrink();
                                                }
                                                final chose =
                                                    label.startsWith('Chose ');
                                                return Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    top: 6,
                                                  ),
                                                  child: chose
                                                      ? Material(
                                                          color: Colors
                                                              .transparent,
                                                          child: InkWell(
                                                            onTap: () {
                                                              Navigator.push(
                                                                context,
                                                                MaterialPageRoute(
                                                                  builder: (_) =>
                                                                      TalentDetailScreen(
                                                                    talentId:
                                                                        talent
                                                                            .id,
                                                                  ),
                                                                ),
                                                              );
                                                            },
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                              20,
                                                            ),
                                                            child: Container(
                                                              padding:
                                                                  const EdgeInsets
                                                                      .symmetric(
                                                                horizontal: 8,
                                                                vertical: 6,
                                                              ),
                                                              decoration:
                                                                  BoxDecoration(
                                                                color: const Color(
                                                                        0xFF00D26A)
                                                                    .withValues(
                                                                  alpha: 0.12,
                                                                ),
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                  20,
                                                                ),
                                                                border:
                                                                    Border.all(
                                                                  color: const Color(
                                                                          0xFF00D26A)
                                                                      .withValues(
                                                                    alpha: 0.4,
                                                                  ),
                                                                ),
                                                              ),
                                                              child: Row(
                                                                children: [
                                                                  CircleAvatar(
                                                                    radius: 11,
                                                                    backgroundColor:
                                                                        Colors.grey[
                                                                            700],
                                                                    backgroundImage: talent
                                                                            .image
                                                                            .isNotEmpty
                                                                        ? NetworkImage(
                                                                            talent.image)
                                                                        : null,
                                                                    child: talent
                                                                            .image
                                                                            .isEmpty
                                                                        ? const Icon(
                                                                            Icons.person,
                                                                            size:
                                                                                12,
                                                                            color:
                                                                                Colors.white,
                                                                          )
                                                                        : null,
                                                                  ),
                                                                  const SizedBox(
                                                                      width: 6),
                                                                  const Icon(
                                                                    Icons.lock,
                                                                    size: 13,
                                                                    color: Color(
                                                                        0xFF00D26A),
                                                                  ),
                                                                  const SizedBox(
                                                                      width: 4),
                                                                  Expanded(
                                                                    child: Text(
                                                                      label.replaceFirst(
                                                                          'Chose ',
                                                                          'Locked · '),
                                                                      style:
                                                                          const TextStyle(
                                                                        color: Color(
                                                                            0xFF00D26A),
                                                                        fontSize:
                                                                            11,
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                      ),
                                                                      maxLines:
                                                                          1,
                                                                      overflow:
                                                                          TextOverflow
                                                                              .ellipsis,
                                                                    ),
                                                                  ),
                                                                  const Icon(
                                                                    Icons
                                                                        .chevron_right,
                                                                    size: 16,
                                                                    color: Colors
                                                                        .white54,
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                          ),
                                                        )
                                                      : Row(
                                                          children: [
                                                            Icon(
                                                              Icons.schedule,
                                                              size: 14,
                                                              color: AppColors
                                                                  .notice,
                                                            ),
                                                            const SizedBox(
                                                                width: 6),
                                                            Expanded(
                                                              child: Text(
                                                                label,
                                                                style:
                                                                    TextStyle(
                                                                  color: AppColors
                                                                      .notice,
                                                                  fontSize: 11,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                );
                                              }),
                                            ],
                                            const SizedBox(height: 4),
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(26),
                                              child: SingleChildScrollView(
                                                scrollDirection:
                                                    Axis.horizontal,
                                                child: Wrap(
                                                  spacing: 6,
                                                  runSpacing: 6,
                                                  children: talent.categoryNames
                                                      .map(
                                                        (s) => Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal:
                                                                      12,
                                                                  vertical: 6),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: const Color(
                                                                0xFF2F3135),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        26),
                                                            border: Border.all(
                                                              color: const Color(
                                                                  0xFF2F3135),
                                                            ),
                                                          ),
                                                          child: Text(
                                                            s,
                                                            style: TextStyle(
                                                              color: Colors
                                                                  .white54,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                              fontSize: 10,
                                                            ),
                                                          ),
                                                        ),
                                                      )
                                                      .toList(),
                                                ),
                                              ),
                                            ),
                                            if (widget.useInterestedResponses)
                                              Builder(builder: (_) {
                                                final isMarkedRejected =
                                                    _rejectedTalentIds
                                                        .contains(talent.id);
                                                final persistedStatusKey =
                                                    _auditionTalentStatusKey(
                                                  widget.role,
                                                  talent.id,
                                                );
                                                final statusKey =
                                                    isMarkedRejected
                                                        ? 'rejected'
                                                        : persistedStatusKey;
                                                final isOnRole = widget
                                                    .role.selectedTalents
                                                    .any((x) =>
                                                        x.id == talent.id);
                                                final canReject =
                                                    !isMarkedRejected &&
                                                        isOnRole &&
                                                        (statusKey ==
                                                                'interested' ||
                                                            statusKey ==
                                                                'accepted');
                                                return Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          top: 8),
                                                  child: Align(
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        if (isMarkedRejected)
                                                          Container(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        10,
                                                                    vertical:
                                                                        6),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: Colors
                                                                  .redAccent
                                                                  .withOpacity(
                                                                      0.18),
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          18),
                                                            ),
                                                            child: const Text(
                                                              'Marked as Rejected',
                                                              style: TextStyle(
                                                                color: Colors
                                                                    .redAccent,
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                            ),
                                                          )
                                                        else if (canReject)
                                                          OutlinedButton(
                                                            onPressed: () {
                                                              setState(() {
                                                                _rejectedTalentIds
                                                                    .add(talent
                                                                        .id);
                                                              });
                                                            },
                                                            style:
                                                                OutlinedButton
                                                                    .styleFrom(
                                                              foregroundColor:
                                                                  Colors
                                                                      .redAccent,
                                                              side: const BorderSide(
                                                                  color: Colors
                                                                      .redAccent),
                                                              visualDensity:
                                                                  VisualDensity
                                                                      .compact,
                                                            ),
                                                            child: const Text(
                                                              'Reject',
                                                            ),
                                                          ),
                                                        if (isMarkedRejected)
                                                          TextButton(
                                                            onPressed: () {
                                                              setState(() {
                                                                _rejectedTalentIds
                                                                    .remove(
                                                                        talent
                                                                            .id);
                                                              });
                                                            },
                                                            child: const Text(
                                                              'Undo',
                                                              style: TextStyle(
                                                                color: AppColors
                                                                    .notice,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                  ),
                                                );
                                              }),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (selected)
                                  Positioned(
                                      right: 16,
                                      top: 16,
                                      child: Icon(
                                          isLocked
                                              ? Icons.lock
                                              : Icons.check_circle,
                                          size: 20,
                                          color: AppColors.notice)),
                              ],
                            ),
                          );
                        },
                      );
                    }),
        ),
        if (widget.useShortlistPipeline &&
            !widget.viewOnly &&
            !hidePipelineActions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _buildPipelineActionBar(),
          ),
        if (widget.useDetailStatusPipeline &&
            !widget.viewOnly &&
            !hidePipelineActions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _buildDetailPipelineActionBar(),
          ),
        if (!widget.hideInlineNavigation)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: widget.viewOnly
                ? SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _handleBack,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1C1E24),
                        foregroundColor: Colors.white70,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(25),
                        ),
                      ),
                      icon: const Icon(Icons.arrow_back_ios_new, size: 15),
                      label: const Text('Back'),
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _handleBack,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1C1E24),
                              foregroundColor: Colors.white70,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
                              ),
                            ),
                            icon:
                                const Icon(Icons.arrow_back_ios_new, size: 15),
                            label: const Text('Back'),
                          ),
                        ),
                      ),
                      if (widget.onSaveDraft != null ||
                          widget.onPersistDraftSelection != null) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 50,
                            child: OutlinedButton(
                              onPressed: () =>
                                  _saveSelectionAsDraft(talentsList),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFFF7A1A),
                                side: const BorderSide(
                                  color: Color(0xFFFF7A1A),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                ),
                              ),
                              child: const Text(
                                'Draft',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 50,
                          child: ElevatedButton(
                            onPressed: widget.useShortlistPipeline
                                ? (_selectedTalentIds.isNotEmpty
                                    ? () {
                                        final nextRole =
                                            _buildRoleFromSelection(
                                          talentsList: talentsList,
                                          selectionFolder: widget
                                                  .role.selectionFolder.isEmpty
                                              ? 'draft'
                                              : widget.role.selectionFolder,
                                        );
                                        _completeWithRole(nextRole);
                                      }
                                    : null)
                                : (widget.useInterestedResponses
                                        ? (_rejectedTalentIds.isNotEmpty ||
                                            _selectedTalentIds.any((id) =>
                                                !_lockedTalentIds.contains(id)))
                                        : _selectedTalentIds.any((id) =>
                                            !_lockedTalentIds.contains(id)))
                                    ? () {
                                        final hasRejectionChanges =
                                            widget.useInterestedResponses &&
                                                _rejectedTalentIds.isNotEmpty;
                                        final nextRole =
                                            _buildRoleFromSelection(
                                          talentsList: talentsList,
                                          selectionFolder: widget
                                                  .role.selectionFolder.isEmpty
                                              ? 'draft'
                                              : widget.role.selectionFolder,
                                        );
                                        final saver = widget.onSaveRole;
                                        if (saver != null &&
                                            hasRejectionChanges) {
                                          saver(nextRole).then((ok) {
                                            if (!mounted) return;
                                            AppMessenger.showSnackBar(
                                              context,
                                              SnackBar(
                                                content: Text(ok
                                                    ? 'Saved'
                                                    : 'Failed to save'),
                                                backgroundColor: ok
                                                    ? Colors.green
                                                    : Colors.redAccent,
                                              ),
                                            );
                                            if (ok && widget.saveInPlace) {
                                              setState(() {
                                                _lockedTalentIds
                                                  ..clear()
                                                  ..addAll(_selectedTalentIds);
                                                _rejectedTalentIds.clear();
                                              });
                                              return;
                                            }
                                            if (ok) {
                                              _completeWithRole(nextRole);
                                            }
                                          });
                                          return;
                                        }
                                        _completeWithRole(nextRole);
                                      }
                                    : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.notice,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(widget.useInterestedResponses
                                    ? (_rejectedTalentIds.isNotEmpty
                                        ? 'Save'
                                        : 'Continue')
                                    : 'Continue'),
                                SizedBox(width: 8),
                                Icon(Icons.arrow_forward_ios, size: 16),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
      ],
    );
    if (widget.embedded) {
      return LayoutBuilder(
        builder: (context, constraints) {
          // Keep casting usable when parent overview steals height.
          if (constraints.hasBoundedHeight && constraints.maxHeight < 260) {
            return SingleChildScrollView(
              child: SizedBox(
                height: 420,
                child: body,
              ),
            );
          }
          return body;
        },
      );
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: _handleBack,
          icon: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1B1D),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.chevron_left,
              color: Color(0xFFE8E8E8),
              size: 27,
            ),
          ),
        ),
        title: Text(
          widget.useShortlistPipeline
              ? (widget.role.roleTitle.trim().isNotEmpty
                  ? widget.role.roleTitle.trim()
                  : 'Select talents')
              : '${widget.role.roleTitle} - ${widget.role.roleType}',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        actions: [
          if ((widget.onSaveDraft != null ||
                  widget.onPersistDraftSelection != null) &&
              !widget.viewOnly)
            TextButton(
              onPressed: () => _saveSelectionAsDraft(talentsList),
              child: const Text(
                'Save Draft',
                style: TextStyle(color: Color(0xFFFF7A1A)),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration:
                  BoxDecoration(gradient: AppColors.screenScaffoldGradient),
            ),
          ),
          SafeArea(child: body),
        ],
      ),
    );
  }
}

class RoleReviewScreen extends StatefulWidget {
  final Role role;
  final String projectTitle;
  final DateTime? shootDate;
  final Future<bool> Function()? onSaveDraft;
  final Set<int> lockedTalentIds;
  const RoleReviewScreen({
    super.key,
    required this.role,
    required this.projectTitle,
    required this.shootDate,
    this.onSaveDraft,
    this.lockedTalentIds = const <int>{},
  });
  @override
  State<RoleReviewScreen> createState() => _RoleReviewScreenState();
}

class _RoleReviewScreenState extends State<RoleReviewScreen> {
  final TextEditingController _personalNoteController = TextEditingController();
  String _reviewStatusFilter = 'all';

  @override
  void initState() {
    super.initState();
    if (widget.role.roleStatus.trim().toLowerCase() == 'closed') {
      _reviewStatusFilter = 'finalized';
    }
  }

  @override
  void dispose() {
    _personalNoteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.role;
    final projectTitle = widget.projectTitle;
    final shootDate = widget.shootDate;
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1B1D),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.chevron_left,
              color: Color(0xFFE8E8E8),
              size: 27,
            ),
          ),
        ),
        title: Text(
          'Role ${role.roleCount} Details',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        actions: [
          if (widget.onSaveDraft != null)
            TextButton(
              onPressed: () async {
                final ok = await widget.onSaveDraft?.call() ?? false;
                if (!context.mounted) return;
                AppMessenger.showSnackBar(
                  context,
                  SnackBar(
                    duration: Duration(seconds: 1),
                    content: Text(ok ? 'Draft saved' : 'Could not save draft'),
                    backgroundColor:
                        ok ? const Color(0xFFFF7A1A) : Colors.redAccent,
                  ),
                );
              },
              child: const Text(
                'Save Draft',
                style: TextStyle(color: Color(0xFFFF7A1A)),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration:
                  BoxDecoration(gradient: AppColors.screenScaffoldGradient),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.05),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 1,
                                child: Text(
                                  '📨',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 24),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 10,
                                child: Text(
                                  "You're sending a direct audition request to "
                                  "${role.selectedTalents.length} selected "
                                  "${role.selectedTalents.length == 1 ? 'talent' : 'talents'}. "
                                  "They'll be notified immediately on the platform + email.",
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xffF6F084),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Sending to',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                          const SizedBox(height: 8),
                          if (role.selectedTalents.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                  color: AppColors.notice.withOpacity(.1),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                      color: AppColors.notice, width: .5)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: () {
                                  final filtered =
                                      role.selectedTalents.where((t) {
                                    if (_reviewStatusFilter == 'all') {
                                      return true;
                                    }
                                    return _auditionTalentStatusKey(
                                            role, t.id) ==
                                        _reviewStatusFilter;
                                  }).toList();
                                  return filtered.map((t) {
                                    final isLocked =
                                        widget.lockedTalentIds.contains(t.id);

                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 8, horizontal: 8),
                                      child: Row(
                                        children: [
                                          CircleAvatar(
                                            radius: screenWidth * 0.07,
                                            backgroundColor: Colors.grey[700],
                                            backgroundImage: t.image.isNotEmpty
                                                ? NetworkImage(t.image)
                                                : null,
                                            child: t.image.isEmpty
                                                ? const Icon(Icons.person,
                                                    color: Colors.white)
                                                : null,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  t.name,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                Text(
                                                  t.categoryNames.join(', '),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                  style: const TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (!isLocked)
                                            IconButton(
                                              onPressed: () {
                                                setState(() {
                                                  role.selectedTalents
                                                      .remove(t);
                                                });
                                              },
                                              icon: Icon(
                                                Icons.close,
                                                color: AppColors.notice,
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                  }).toList();
                                }(),
                              ),
                            ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF181818),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _reviewRow('Role type', role.roleType),
                                _reviewRow('Project title', projectTitle),
                                _reviewRow(
                                  'Shoot date',
                                  shootDate == null
                                      ? '-'
                                      : '${shootDate!.day.toString().padLeft(2, '0')}-${shootDate!.month.toString().padLeft(2, '0')}-${shootDate!.year}',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Personal note to talent (optional)',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                          _inputField(
                            controller: _personalNoteController,
                            hintText: 'Type a short note for the talent',
                            maxLines: 5,
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () {
                        final d = widget.role;
                        Navigator.pop(
                          context,
                          d.copyWith(
                            characterBrief: _personalNoteController.text.trim(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.notice,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26),
                        ),
                      ),
                      child: const Text('Save & Continue'),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _inputField(
      {required TextEditingController controller,
      required String hintText,
      int maxLines = 1,
      final ValueChanged<String>? onChanged}) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        onChanged: onChanged,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(color: Colors.grey, fontSize: 12),
          filled: true,
          fillColor: const Color(0xFF2F3135),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF3F4248)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF3F4248)),
          ),
        ),
      ),
    );
  }

  Widget _reviewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Colors.white60, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(color: AppColors.notice, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class RoleDetailsScreen extends StatefulWidget {
  final int roleNumber;
  final Future<bool> Function()? onSaveDraft;
  final Role? initialRole;
  final bool readOnly;
  final bool skipTalentSelection;
  final bool useInterestedFinalize;

  /// When true: listing already has role name; this screen is headcount character details.
  final bool headcountSlotMode;
  final String? slotLabel;
  final Future<bool> Function(Role role)? onPersistSelectedFolder;

  const RoleDetailsScreen({
    super.key,
    required this.roleNumber,
    this.onSaveDraft,
    this.initialRole,
    this.readOnly = false,
    this.skipTalentSelection = false,
    this.useInterestedFinalize = false,
    this.headcountSlotMode = false,
    this.slotLabel,
    this.onPersistSelectedFolder,
  });

  @override
  State<RoleDetailsScreen> createState() => _RoleDetailsScreenState();
}

class _RoleDetailsScreenState extends State<RoleDetailsScreen> {
  final TextEditingController _roleTitleController = TextEditingController();
  final TextEditingController _characterBriefController =
      TextEditingController();

  final List<String> _roleTypeOptions = [
    'Lead',
    'Supporting',
    'Character',
    'Cameo',
    'Background',
    'Others',
  ];
  List<String> _categoryOptions = [];
  bool _isLoadingCategories = false;
  final List<String> _genderOptions = ['Male', 'Female', 'Others'];
  final List<String> _experienceOptions = [
    'Fresher',
    '0-1 yrs',
    '1-3 yrs',
    '3-7 yrs',
    '7+ yrs',
  ];
  final List<String> _languageOptions = [
    'Tamil',
    'English',
    'Hindi',
    'Telugu',
    'Malayalam',
    'Kannadam',
    'Any',
  ];

  String _selectedRoleType = '';
  final Set<String> _selectedCategories = {};
  String _selectedGender = '';
  String _selectedExperience = '';
  final Set<String> _selectedLanguages = {};
  RangeValues _ageRange = const RangeValues(0, 120);
  String _selectedEyeColor = '';
  String _selectedSkinTone = '';
  String roleTitle = '';
  int _tabIndex = 0;
  Role? _confirmedRole;

  bool get _usesTalentTabs => !widget.skipTalentSelection;

  @override
  void initState() {
    super.initState();
    _setInitialTitle();
    _hydrateFromInitialRole();
    _fetchCategories();
    if (_usesTalentTabs && _isRoleDetailsComplete()) {
      _confirmedRole = _buildDraftRole();
    }
  }

  void _hydrateFromInitialRole() {
    final initial = widget.initialRole;
    if (initial == null) return;
    _selectedRoleType = initial.roleType;
    _roleTitleController.text = initial.roleTitle;
    _characterBriefController.text = initial.characterBrief;
    _selectedCategories
      ..clear()
      ..addAll(initial.category);
    _selectedGender = initial.gender;
    _selectedExperience = initial.experience;
    _selectedLanguages
      ..clear()
      ..addAll(initial.languages);
    _ageRange = RangeValues(
      initial.ageMin.toDouble(),
      initial.ageMax.toDouble(),
    );
    _selectedEyeColor = initial.eyeColor;
    _selectedSkinTone = initial.skinTone;
  }

  void _setInitialTitle() {
    final initial = widget.initialRole;
    if (widget.headcountSlotMode) {
      final parent = (initial?.roleTitle ?? '').trim();
      final slot = (widget.slotLabel ?? '').trim();
      roleTitle = [
        if (parent.isNotEmpty) parent,
        if (slot.isNotEmpty) slot,
      ].join(' · ');
      if (roleTitle.isEmpty) {
        roleTitle = 'Character ${initial?.slotIndex ?? widget.roleNumber}';
      }
      if (parent.isNotEmpty) {
        _roleTitleController.text = parent;
      }
      return;
    }
    if (initial != null && initial.roleTitle.trim().isNotEmpty) {
      roleTitle = initial.roleTitle.trim();
      return;
    }
    roleTitle = 'Role ${widget.roleNumber} Details';
  }

  bool _isRoleDetailsComplete() {
    if (_selectedRoleType.isEmpty) return false;
    if (!widget.headcountSlotMode && _roleTitleController.text.trim().isEmpty) {
      return false;
    }
    if (_characterBriefController.text.trim().isEmpty) return false;
    if (_selectedCategories.isEmpty ||
        _selectedGender.isEmpty ||
        _selectedExperience.isEmpty ||
        _selectedLanguages.isEmpty ||
        _selectedEyeColor.isEmpty ||
        _selectedSkinTone.isEmpty) {
      return false;
    }
    return true;
  }

  Role _buildDraftRole() {
    final resolvedTitle = widget.headcountSlotMode
        ? (widget.initialRole?.roleTitle.trim().isNotEmpty == true
            ? widget.initialRole!.roleTitle.trim()
            : _roleTitleController.text.trim())
        : _roleTitleController.text.trim();
    return Role(
      roleCount: widget.initialRole?.roleCount ?? widget.roleNumber,
      roleType: _selectedRoleType,
      roleTitle: resolvedTitle,
      characterBrief: _characterBriefController.text.trim(),
      category: _selectedCategories.toList(),
      gender: _selectedGender,
      ageMin: _ageRange.start.toInt(),
      ageMax: _ageRange.end.toInt(),
      city: '',
      experience: _selectedExperience,
      languages: _selectedLanguages.toList(),
      eyeColor: _selectedEyeColor,
      skinTone: _selectedSkinTone,
      selectedTalents: widget.initialRole != null
          ? List<TalentModel>.from(widget.initialRole!.selectedTalents)
          : const [],
      selectedTalentStatus: widget.initialRole != null
          ? Map<String, String>.from(widget.initialRole!.selectedTalentStatus)
          : const <String, String>{},
      headcount: widget.initialRole?.headcount ?? 1,
      slotIndex: widget.initialRole?.slotIndex ?? 1,
      selectionFolder: widget.initialRole?.selectionFolder ?? 'draft',
    );
  }

  bool _validateRoleDetails({bool showErrors = true}) {
    if (_selectedRoleType.isEmpty) {
      if (showErrors) _showError('Please select role type');
      return false;
    }
    if (!widget.headcountSlotMode && _roleTitleController.text.trim().isEmpty) {
      if (showErrors) _showError('Please enter role title');
      return false;
    }
    if (_characterBriefController.text.trim().isEmpty) {
      if (showErrors) _showError('Please enter character brief');
      return false;
    }
    if (_selectedCategories.isEmpty ||
        _selectedGender.isEmpty ||
        _selectedExperience.isEmpty ||
        _selectedLanguages.isEmpty ||
        _selectedEyeColor.isEmpty ||
        _selectedSkinTone.isEmpty) {
      if (showErrors) _showError('Please complete all role details');
      return false;
    }
    return true;
  }

  void _openTalentTab({bool showErrors = true}) {
    if (!_validateRoleDetails(showErrors: showErrors)) return;
    setState(() {
      _confirmedRole = _buildDraftRole();
      _tabIndex = 1;
    });
  }

  Future<void> _onTalentListingComplete(Role withTalents) async {
    if (widget.headcountSlotMode) {
      final drafted = withTalents.copyWith(selectionFolder: 'draft');
      await widget.onPersistSelectedFolder?.call(drafted);
      if (!mounted) return;
      final submitted = await Navigator.push<Role>(
        context,
        MaterialPageRoute(
          builder: (context) => SelectedTalentsFolderScreen(
            role: drafted,
            onPersistDraft: widget.onPersistSelectedFolder,
          ),
        ),
      );
      if (!mounted) return;
      Navigator.pop(context, submitted ?? drafted);
      return;
    }
    if (!mounted) return;
    Navigator.pop(context, withTalents);
  }

  Future<void> _onContinue() async {
    if (widget.skipTalentSelection) {
      if (!_validateRoleDetails()) return;
      final draft = _buildDraftRole();
      if (!mounted) return;
      Navigator.pop(context, draft);
      return;
    }
    if (widget.readOnly) {
      await _onFinalTalents();
      return;
    }
    _openTalentTab();
  }

  Future<void> _fetchCategories() async {
    setState(() => _isLoadingCategories = true);
    try {
      final names = await CategoryService.fetchCategoryNames();
      if (mounted) {
        setState(() {
          _categoryOptions = names;
          _isLoadingCategories = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingCategories = false);
    }
  }

  @override
  void dispose() {
    _roleTitleController.dispose();
    _characterBriefController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    AppMessenger.showSnackBar(
      context,
      SnackBar(
        content: Text(
          message,
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.redAccent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isReadOnly = widget.readOnly;
    final isClosedRole = isReadOnly &&
        (widget.initialRole?.roleStatus ?? '').trim().toLowerCase() == 'closed';
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1B1D),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.chevron_left,
              color: Color(0xFFE8E8E8),
              size: 27,
            ),
          ),
        ),
        title: Text(
          roleTitle,
          style:
              const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        actions: [
          if (!isReadOnly && widget.onSaveDraft != null)
            TextButton(
              onPressed: () async {
                final ok = await widget.onSaveDraft?.call() ?? false;
                if (!context.mounted) return;
                AppMessenger.showSnackBar(
                  context,
                  SnackBar(
                    duration: Duration(seconds: 1),
                    content: Text(ok ? 'Draft saved' : 'Could not save draft'),
                    backgroundColor:
                        ok ? const Color(0xFFFF7A1A) : Colors.redAccent,
                  ),
                );
              },
              child: const Text(
                'Save Draft',
                style: TextStyle(color: Color(0xFFFF7A1A)),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration:
                  BoxDecoration(gradient: AppColors.screenScaffoldGradient),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: (_usesTalentTabs && _tabIndex == 1) ? 0 : 16,
              ),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: (_usesTalentTabs && _tabIndex == 1) ? 16 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionGap(),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Role ${widget.roleNumber}',
                            style: const TextStyle(
                                color: AppColors.notice, fontSize: 12),
                          ),
                        ),
                        if (_usesTalentTabs) ...[
                          SectionGap(),
                          _buildRoleModuleTabs(
                            detailsUnlocked: _isRoleDetailsComplete(),
                          ),
                        ],
                        SectionGap(),
                      ],
                    ),
                  ),
                  Expanded(
                    child: (_usesTalentTabs && _tabIndex == 1)
                        ? TalentSelectScreen(
                            key: ValueKey(
                              'talent-${_confirmedRole?.roleType}-'
                              '${_confirmedRole?.gender}-'
                              '${_confirmedRole?.category.join(',')}',
                            ),
                            embedded: true,
                            role: _confirmedRole ?? _buildDraftRole(),
                            onSaveDraft: widget.onSaveDraft,
                            onPersistDraftSelection: (role) async {
                              setState(() => _confirmedRole = role);
                              if (widget.onPersistSelectedFolder != null) {
                                return await widget.onPersistSelectedFolder!(
                                  role,
                                );
                              }
                              return await widget.onSaveDraft?.call() ?? false;
                            },
                            viewOnly: isReadOnly,
                            useInterestedResponses:
                                widget.useInterestedFinalize,
                            onEmbeddedBack: () {
                              setState(() => _tabIndex = 0);
                            },
                            onEmbeddedComplete: (role) {
                              _onTalentListingComplete(role);
                            },
                          )
                        : Column(
                            children: [
                              Expanded(
                                child: SingleChildScrollView(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SectionGap(),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: _roleTypeOptions.map((value) {
                                          return SelectableChip(
                                            label: value,
                                            isSelected:
                                                _selectedRoleType == value,
                                            onTap: isReadOnly
                                                ? () {}
                                                : () => setState(() =>
                                                    _selectedRoleType = value),
                                          );
                                        }).toList(),
                                      ),
                                      if (_selectedRoleType.isNotEmpty) ...[
                                        SectionDivider(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF3A2A1D),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                                color: const Color(0xFFFF7A1A)),
                                          ),
                                          child: Text(
                                            'Role type - $_selectedRoleType selected',
                                            style: TextStyle(
                                              color: const Color(0xFFFFB37A),
                                              fontSize: screenWidth * 0.03,
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 14),
                                      if (!widget.headcountSlotMode) ...[
                                        _sectionLabel('Role Title'),
                                        _inputField(
                                          controller: _roleTitleController,
                                          hintText: 'Enter role title',
                                          enabled: !isReadOnly,
                                          onChanged: (value) {},
                                        ),
                                        SectionDivider(),
                                      ] else ...[
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF2A2A2A),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            'Role: ${(widget.initialRole?.roleTitle ?? roleTitle).trim()}\n'
                                            '${widget.slotLabel ?? 'Character'} · Headcount profile',
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              height: 1.35,
                                            ),
                                          ),
                                        ),
                                        SectionDivider(),
                                      ],
                                      _sectionLabel(
                                        widget.headcountSlotMode
                                            ? 'Character Brief'
                                            : 'Character Brief',
                                      ),
                                      _inputField(
                                        controller: _characterBriefController,
                                        hintText: 'Describe role profile',
                                        maxLines: 4,
                                        enabled: !isReadOnly,
                                      ),
                                      SectionDivider(),
                                      _sectionLabel('Category'),
                                      SectionGap(),
                                      _isLoadingCategories
                                          ? Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children:
                                                  List.generate(5, (index) {
                                                return Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 14,
                                                      vertical: 6),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFF2F3135),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            26),
                                                    border: Border.all(
                                                      color: const Color(
                                                          0xFF2F3135),
                                                    ),
                                                  ),
                                                  child: Text(
                                                    'label',
                                                    style: TextStyle(
                                                      color: Colors.transparent,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                );
                                              }),
                                            )
                                          : Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children:
                                                  _categoryOptions.map((value) {
                                                final isSelected =
                                                    _selectedCategories
                                                        .contains(value);
                                                return SelectableChip(
                                                  label: value,
                                                  isSelected: isSelected,
                                                  onTap: isReadOnly
                                                      ? () {}
                                                      : () {
                                                          setState(() {
                                                            if (isSelected) {
                                                              _selectedCategories
                                                                  .remove(
                                                                      value);
                                                            } else {
                                                              _selectedCategories
                                                                  .add(value);
                                                            }
                                                          });
                                                        },
                                                );
                                              }).toList(),
                                            ),
                                      SectionDivider(),
                                      _sectionLabel('Gender'),
                                      SectionGap(),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: _genderOptions.map((value) {
                                          return SelectableChip(
                                            label: value,
                                            isSelected:
                                                _selectedGender == value,
                                            onTap: isReadOnly
                                                ? () {}
                                                : () => setState(() =>
                                                    _selectedGender = value),
                                          );
                                        }).toList(),
                                      ),
                                      SectionDivider(),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text(
                                            'Age Range',
                                            style: TextStyle(
                                                color: Colors.white70,
                                                fontSize: 13),
                                          ),
                                          Text(
                                            '${_ageRange.start.round()}-${_ageRange.end.round()} yrs',
                                            style: const TextStyle(
                                              color: AppColors.notice,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                      RangeSlider(
                                        values: _ageRange,
                                        min: 0,
                                        max: 120,
                                        // divisions: 100,
                                        activeColor: AppColors.notice,
                                        labels: RangeLabels('min', 'max'),
                                        inactiveColor: Colors.white24,
                                        onChanged: isReadOnly
                                            ? null
                                            : (value) {
                                                setState(() {
                                                  _ageRange = value;
                                                });
                                              },
                                      ),
                                      SectionGap(),
                                      _sectionLabel('Experience Level'),
                                      SectionGap(),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children:
                                            _experienceOptions.map((value) {
                                          return SelectableChip(
                                            label: value,
                                            isSelected:
                                                _selectedExperience == value,
                                            onTap: isReadOnly
                                                ? () {}
                                                : () => setState(
                                                      () =>
                                                          _selectedExperience =
                                                              value,
                                                    ),
                                          );
                                        }).toList(),
                                      ),
                                      SectionDivider(),
                                      _sectionLabel('Language Fluency'),
                                      SectionGap(),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: _languageOptions.map((value) {
                                          final selected = _selectedLanguages
                                              .contains(value);
                                          return SelectableChip(
                                            label: value,
                                            isSelected: selected,
                                            onTap: isReadOnly
                                                ? () {}
                                                : () {
                                                    setState(() {
                                                      if (selected) {
                                                        _selectedLanguages
                                                            .remove(value);
                                                      } else {
                                                        _selectedLanguages
                                                            .add(value);
                                                      }
                                                    });
                                                  },
                                          );
                                        }).toList(),
                                      ),
                                      SectionDivider(),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _dropdownField(
                                              label: 'Eye Color',
                                              value: _selectedEyeColor,
                                              hintText: 'Select eye color',
                                              onTap: isReadOnly
                                                  ? null
                                                  : () => _showSimplePicker(
                                                        title: 'Eye Color',
                                                        options: const [
                                                          'Brown',
                                                          'Black',
                                                          'Green'
                                                        ],
                                                        selected:
                                                            _selectedEyeColor,
                                                        onSelected: (value) {
                                                          setState(() {
                                                            _selectedEyeColor =
                                                                value;
                                                          });
                                                        },
                                                      ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: _dropdownField(
                                              label: 'Skin Tone',
                                              value: _selectedSkinTone,
                                              hintText: 'Select skin tone',
                                              onTap: isReadOnly
                                                  ? null
                                                  : () => _showSimplePicker(
                                                        title: 'Skin Tone',
                                                        options: const [
                                                          'Very Fair',
                                                          'Fair',
                                                          'Wheatish',
                                                          'Dark'
                                                        ],
                                                        selected:
                                                            _selectedSkinTone,
                                                        onSelected: (value) {
                                                          setState(() {
                                                            _selectedSkinTone =
                                                                value;
                                                          });
                                                        },
                                                      ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 20),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.only(bottom: 12, top: 8),
                                child: isClosedRole
                                    ? SizedBox(
                                        width: double.infinity,
                                        height: 50,
                                        child: ElevatedButton.icon(
                                          onPressed: () =>
                                              Navigator.pop(context),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xFF1C1E24),
                                            foregroundColor: Colors.white70,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(25),
                                            ),
                                          ),
                                          icon: const Icon(
                                              Icons.arrow_back_ios_new,
                                              size: 15),
                                          label: const Text('Back'),
                                        ),
                                      )
                                    : Row(
                                        children: [
                                          Expanded(
                                            child: SizedBox(
                                              height: 50,
                                              child: ElevatedButton.icon(
                                                onPressed: () =>
                                                    Navigator.pop(context),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      const Color(0xFF1C1E24),
                                                  foregroundColor:
                                                      Colors.white70,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            25),
                                                  ),
                                                ),
                                                icon: const Icon(
                                                    Icons.arrow_back_ios_new,
                                                    size: 15),
                                                label: const Text('Back'),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            flex: 2,
                                            child: SizedBox(
                                              height: 50,
                                              child: ElevatedButton(
                                                onPressed: isReadOnly
                                                    ? _onFinalTalents
                                                    : _onContinue,
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      AppColors.notice,
                                                  foregroundColor: Colors.white,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            25),
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Text(isReadOnly
                                                        ? 'Final Talents'
                                                        : (_usesTalentTabs
                                                            ? 'Next'
                                                            : 'Continue')),
                                                    if (!isReadOnly) ...[
                                                      SizedBox(width: 8),
                                                      Icon(
                                                        Icons.arrow_forward_ios,
                                                        size: 16,
                                                      ),
                                                    ]
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleModuleTabs({required bool detailsUnlocked}) {
    Widget tab({
      required int index,
      required String label,
      required bool enabled,
    }) {
      final selected = _tabIndex == index;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            if (index == 0) {
              setState(() => _tabIndex = 0);
              return;
            }
            if (!enabled) {
              _showError('Please complete all role details first');
              return;
            }
            _openTalentTab(showErrors: true);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.notice : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: !enabled
                    ? Colors.white38
                    : selected
                        ? Colors.white
                        : Colors.white70,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1E24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2F3135)),
      ),
      child: Row(
        children: [
          tab(index: 0, label: 'Role Details', enabled: true),
          const SizedBox(width: 4),
          tab(
            index: 1,
            label: 'Talent Listing',
            enabled: detailsUnlocked || widget.readOnly,
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        color: Colors.white70,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  Widget _inputField(
      {required TextEditingController controller,
      required String hintText,
      int maxLines = 1,
      bool enabled = true,
      final ValueChanged<String>? onChanged}) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        enabled: enabled,
        onChanged: onChanged,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(color: Colors.grey),
          filled: true,
          fillColor: const Color(0xFF2F3135),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF3F4248)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF3F4248)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF3F4248)),
          ),
        ),
      ),
    );
  }

  Widget _dropdownField({
    required String label,
    required String value,
    required String hintText,
    VoidCallback? onTap,
    bool showTrailingIcon = true,
  }) {
    final hasValue = value.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(label),
        SectionGap(),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFF2F3135),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    hasValue ? value : hintText,
                    style: TextStyle(
                      color: hasValue ? Colors.white : Colors.white54,
                    ),
                  ),
                ),
                if (showTrailingIcon)
                  const Icon(Icons.keyboard_arrow_down, color: Colors.white70),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _onFinalTalents() async {
    final base = widget.initialRole;
    if (base == null) {
      Navigator.pop(context);
      return;
    }
    if (base.roleStatus.trim().toLowerCase() == 'closed') {
      return;
    }
    final interestedTalents = base.selectedTalents.where((talent) {
      final status = (base.selectedTalentStatus[talent.id.toString()] ?? '')
          .trim()
          .toLowerCase();
      return status == 'interested' || status == 'interest';
    }).toList();
    final acceptedTalents = base.selectedTalents.where((talent) {
      final status = (base.selectedTalentStatus[talent.id.toString()] ?? '')
          .trim()
          .toLowerCase();
      return status == 'accepted';
    }).toList();
    final candidates =
        widget.useInterestedFinalize ? interestedTalents : acceptedTalents;
    final selectedIds = <int>{};
    String query = '';
    if (candidates.isEmpty) {
      AppMessenger.showSnackBar(
        context,
        SnackBar(
          duration: Duration(seconds: 1),
          content: Text(
            widget.useInterestedFinalize
                ? 'No interested talents available.'
                : 'No accepted talents available.',
            style: TextStyle(
              color: Colors.white,
            ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    final resultIds = await showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final q = query.toLowerCase();
            final filtered = candidates.where((talent) {
              final name = talent.name.trim().toLowerCase();
              if (q.isEmpty) return true;
              return name.startsWith(q) || name.contains(q);
            }).toList()
              ..sort((a, b) {
                final aName = a.name.trim().toLowerCase();
                final bName = b.name.trim().toLowerCase();
                final aStarts = q.isNotEmpty && aName.startsWith(q);
                final bStarts = q.isNotEmpty && bName.startsWith(q);
                if (aStarts != bStarts) return aStarts ? -1 : 1;
                return aName.compareTo(bName);
              });
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 12,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 12,
                ),
                child: SizedBox(
                  height: MediaQuery.of(context).size.height * 0.7,
                  child: Column(
                    children: [
                      TextField(
                        onChanged: (value) =>
                            setModalState(() => query = value.trim()),
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'Search by talent name',
                          hintStyle: const TextStyle(color: Colors.white38),
                          prefixIcon:
                              const Icon(Icons.search, color: Colors.white54),
                          filled: true,
                          fillColor: const Color(0xFF252525),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Expanded(
                        child: SingleChildScrollView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          child: FinalizeTalentAvatarGrid(
                            talents: filtered,
                            selectedIds: selectedIds,
                            onToggle: (talentId) {
                              setModalState(() {
                                if (selectedIds.contains(talentId)) {
                                  selectedIds.remove(talentId);
                                } else {
                                  selectedIds.add(talentId);
                                }
                              });
                            },
                          ),
                        ),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: selectedIds.isEmpty
                              ? null
                              : () => Navigator.pop(context, selectedIds),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.notice,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Final'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    if (resultIds == null) return;
    final mergedStatus = Map<String, String>.from(base.selectedTalentStatus);
    for (final id in resultIds) {
      if (id > 0) mergedStatus[id.toString()] = 'finalized';
    }
    final updated = Role(
      roleCount: base.roleCount,
      roleType: base.roleType,
      roleTitle: base.roleTitle,
      roleStatus: 'Closed',
      characterBrief: base.characterBrief,
      category: base.category,
      gender: base.gender,
      ageMin: base.ageMin,
      ageMax: base.ageMax,
      city: base.city,
      experience: base.experience,
      languages: base.languages,
      eyeColor: base.eyeColor,
      skinTone: base.skinTone,
      selectedTalents: List<TalentModel>.from(base.selectedTalents),
      selectedTalentStatus: mergedStatus,
    );
    if (!mounted) return;
    Navigator.pop(context, updated);
  }

  void _showSimplePicker({
    required String title,
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelected,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1D1D1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SectionGap(),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SectionGap(),
              ...options.map((option) {
                final isActive = option == selected;
                return ListTile(
                  title: Text(
                    option,
                    style: TextStyle(
                      color: isActive ? const Color(0xFFFF7A1A) : Colors.white,
                    ),
                  ),
                  trailing: isActive
                      ? const Icon(Icons.check, color: Color(0xFFFF7A1A))
                      : null,
                  onTap: () {
                    Navigator.pop(context);
                    onSelected(option);
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }
}

class SelectedTalentsFolderScreen extends StatefulWidget {
  final Role role;
  final Future<bool> Function(Role role)? onPersistDraft;

  const SelectedTalentsFolderScreen({
    super.key,
    required this.role,
    this.onPersistDraft,
  });

  @override
  State<SelectedTalentsFolderScreen> createState() =>
      _SelectedTalentsFolderScreenState();
}

class _SelectedTalentsFolderScreenState
    extends State<SelectedTalentsFolderScreen> {
  late Role _role;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _role = widget.role.copyWith(selectionFolder: 'draft');
  }

  Future<void> _submitRequests() async {
    if (_role.selectedTalents.isEmpty) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('No talents in Selected'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    setState(() => _submitting = true);
    final sent = _role.copyWith(selectionFolder: 'sent');
    await widget.onPersistDraft?.call(sent);
    if (!mounted) return;
    setState(() {
      _role = sent;
      _submitting = false;
    });
    AppMessenger.showSnackBar(
      context,
      const SnackBar(
        duration: Duration(seconds: 2),
        content: Text(
          'Selected talents queued to receive requests (sent folder)',
        ),
        backgroundColor: Color(0xFFFF7A1A),
      ),
    );
    Navigator.pop(context, sent);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context, _role),
          icon: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1B1D),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.chevron_left,
              color: Color(0xFFE8E8E8),
              size: 27,
            ),
          ),
        ),
        title: Text(
          'Selected · ${_role.roleTitle}',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: AppColors.screenScaffoldGradient,
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Text(
                    _role.selectionFolder == 'sent'
                        ? 'Sent folder — requests marked for these talents'
                        : 'Drafts / Selected folder — review before submit',
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: screenWidth * 0.033,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: _role.selectedTalents.isEmpty
                        ? const Center(
                            child: Text(
                              'No talents selected yet',
                              style: TextStyle(color: Colors.white54),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _role.selectedTalents.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final t = _role.selectedTalents[index];
                              return Dismissible(
                                key: ValueKey('draft-talent-${t.id}'),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.symmetric(horizontal: 20),
                                  decoration: BoxDecoration(
                                    color: Colors.redAccent,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.delete_outline, color: Colors.white, size: 22),
                                      SizedBox(width: 6),
                                      Text(
                                        'Delete',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                onDismissed: (_) async {
                                  setState(() {
                                    _role = _role.copyWith(
                                      selectedTalents: _role.selectedTalents
                                          .where((item) => item.id != t.id)
                                          .toList(),
                                    );
                                  });
                                  await widget.onPersistDraft?.call(_role);
                                  if (mounted) {
                                    AppMessenger.showSnackBar(
                                      context,
                                      SnackBar(
                                        content: Text('${t.name} removed from draft'),
                                        duration: const Duration(milliseconds: 1500),
                                        backgroundColor: Colors.redAccent,
                                      ),
                                    );
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1A1A1A),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: SizedBox(
                                          width: 48,
                                          height: 48,
                                          child: t.image.isNotEmpty
                                              ? Image.network(
                                                  t.image,
                                                  fit: BoxFit.cover,
                                                )
                                              : Container(
                                                  color: const Color(0xFF3A3A3A),
                                                  child: const Icon(
                                                    Icons.person_outline,
                                                    color: Colors.white70,
                                                  ),
                                                ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              t.name.isEmpty
                                                  ? 'Talent #${t.id}'
                                                  : t.name,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              t.categoryNames.isEmpty
                                                  ? 'Selected'
                                                  : t.categoryNames.join(', '),
                                              style: const TextStyle(
                                                color: Colors.white54,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        _role.selectionFolder == 'sent'
                                            ? 'Sent'
                                            : 'Draft',
                                        style: TextStyle(
                                          color: _role.selectionFolder == 'sent'
                                              ? const Color(0xFF6B8F71)
                                              : const Color(0xFFFFB37A),
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _submitting ||
                              _role.selectedTalents.isEmpty ||
                              _role.selectionFolder == 'sent'
                          ? null
                          : _submitRequests,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.notice,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.white24,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26),
                        ),
                      ),
                      child: Text(
                        _submitting
                            ? 'Submitting…'
                            : _role.selectionFolder == 'sent'
                                ? 'Already submitted'
                                : 'Submit request to selected',
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AuditionTypeOption {
  final String icon;
  final String title;
  final String subtitle;

  const AuditionTypeOption({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
}

class SectionDivider extends StatelessWidget {
  const SectionDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(height: 20);
  }
}

class SectionGap extends StatelessWidget {
  const SectionGap({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(height: 8);
  }
}

class FinalizeTalentAvatarGrid extends StatelessWidget {
  final List<TalentModel> talents;
  final Set<int> selectedIds;
  final ValueChanged<int> onToggle;

  const FinalizeTalentAvatarGrid({
    super.key,
    required this.talents,
    required this.selectedIds,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final crossAxisCount = (screenWidth / 90).floor().clamp(3, 6);
    final avatarRadius = screenWidth * 0.07;
    final itemWidth = screenWidth / crossAxisCount;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: talents.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        mainAxisSpacing: 14,
        crossAxisSpacing: 8,
        childAspectRatio: 0.9,
      ),
      itemBuilder: (context, index) {
        final talent = talents[index];
        final isSelected = selectedIds.contains(talent.id);
        return GestureDetector(
          onTap: () => onToggle(talent.id),
          child: SizedBox(
            width: itemWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected ? AppColors.notice : Colors.white38,
                          width: isSelected ? 2 : 1.2,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: avatarRadius,
                        backgroundColor: Colors.grey[700],
                        backgroundImage: talent.image.isNotEmpty
                            ? NetworkImage(talent.image)
                            : null,
                        child: talent.image.isEmpty
                            ? const Icon(
                                Icons.person,
                                color: Colors.white,
                                size: 24,
                              )
                            : null,
                      ),
                    ),
                    if (isSelected)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: const BoxDecoration(
                            color: AppColors.notice,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 12,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  talent.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontSize: 12,
                      height: 1.1),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
