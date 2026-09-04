import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/audition_availability.dart';
import 'package:house_of_talent/models/audition_model.dart';
import 'package:house_of_talent/screens/organization/create_audition_screen.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class _CastingRoleShell {
  int roleNumber;
  final TextEditingController titleController;
  final TextEditingController descriptionController;
  String gender;
  bool isConfigured;
  Role? character;

  _CastingRoleShell({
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

  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
  }
}

/// Shared Roles Profile + inline talent casting UI for create and detail flows.
class AuditionCastingRolesScreen extends ConsumerStatefulWidget {
  final List<Role> initialRoles;
  final int initialRoleIndex;
  final String projectTitle;
  final String pipelineSecondaryTabLabel;
  final String defaultSelectionFolder;
  final bool allowAddRole;
  final bool allowRemoveRole;
  final String? initialPipelineFilter;
  final bool viewOnlyTalents;
  final bool embedded;
  final bool useDetailPipeline;
  final Future<bool> Function(List<Role> updatedRoles)? onRolesUpdated;
  final Map<String, AuditionDateAvailability> auditionAvailabilities;
  final int? auditionId;

  const AuditionCastingRolesScreen({
    super.key,
    required this.initialRoles,
    this.initialRoleIndex = 0,
    this.projectTitle = '',
    this.pipelineSecondaryTabLabel = 'Sent',
    this.defaultSelectionFolder = 'sent',
    this.allowAddRole = false,
    this.allowRemoveRole = false,
    this.initialPipelineFilter,
    this.viewOnlyTalents = false,
    this.embedded = false,
    this.useDetailPipeline = false,
    this.onRolesUpdated,
    this.auditionAvailabilities = const {},
    this.auditionId,
  });

  @override
  ConsumerState<AuditionCastingRolesScreen> createState() =>
      _AuditionCastingRolesScreenState();
}

class _AuditionCastingRolesScreenState
    extends ConsumerState<AuditionCastingRolesScreen> {
  final List<_CastingRoleShell> _roleShells = [];
  int _selectedRoleShellIndex = 0;

  bool _inlineTalentSearchActive = false;
  bool _inlineTalentSearchFocused = false;
  String _inlineTalentSearchQuery = '';
  final TextEditingController _inlineTalentSearchController =
      TextEditingController();
  final FocusNode _inlineTalentSearchFocus = FocusNode();

  int _clampShellIndex(int index) {
    if (_roleShells.isEmpty) return 0;
    if (index < 0) return 0;
    if (index >= _roleShells.length) return _roleShells.length - 1;
    return index;
  }

  @override
  void initState() {
    super.initState();
    _rebuildShellsFromRoles(widget.initialRoles);
    _selectedRoleShellIndex =
        _clampShellIndex(_shellIndexForRoleIndex(widget.initialRoleIndex));
    _inlineTalentSearchFocus.addListener(_onInlineTalentSearchFocusChanged);
  }

  bool _rolesSignatureChanged(List<Role> a, List<Role> b) {
    if (identical(a, b)) return false;
    if (a.length != b.length) return true;
    for (var i = 0; i < a.length; i++) {
      final left = a[i];
      final right = b[i];
      if (left.roleCount != right.roleCount) return true;
      if (left.roleTitle != right.roleTitle) return true;
      if (left.selectionFolder != right.selectionFolder) return true;
      if (left.selectedTalents.length != right.selectedTalents.length) {
        return true;
      }
      for (var t = 0; t < left.selectedTalents.length; t++) {
        if (left.selectedTalents[t].id != right.selectedTalents[t].id) {
          return true;
        }
      }
    }
    return false;
  }

  @override
  void didUpdateWidget(AuditionCastingRolesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final rolesChanged =
        _rolesSignatureChanged(oldWidget.initialRoles, widget.initialRoles);
    final indexChanged =
        oldWidget.initialRoleIndex != widget.initialRoleIndex;
    if (!rolesChanged && !indexChanged) return;

    final selectedNumber = _roleShells.isEmpty
        ? 0
        : _roleShells[_clampShellIndex(_selectedRoleShellIndex)].roleNumber;
    if (rolesChanged) {
      _rebuildShellsFromRoles(widget.initialRoles);
    }
    if (indexChanged) {
      _selectedRoleShellIndex =
          _clampShellIndex(_shellIndexForRoleIndex(widget.initialRoleIndex));
    } else {
      final idx =
          _roleShells.indexWhere((s) => s.roleNumber == selectedNumber);
      _selectedRoleShellIndex =
          _clampShellIndex(idx >= 0 ? idx : _selectedRoleShellIndex);
    }
  }

  void _addRoleShell() {
    final nextNumber = _roleShells.isEmpty
        ? 1
        : _roleShells.map((s) => s.roleNumber).reduce((a, b) => a > b ? a : b) +
            1;
    setState(() {
      _roleShells.add(_CastingRoleShell(roleNumber: nextNumber));
      _selectedRoleShellIndex = _roleShells.length - 1;
    });
    _showRoleDefinitionSheet(shellIndex: _selectedRoleShellIndex);
  }

  @override
  void dispose() {
    _inlineTalentSearchFocus.removeListener(_onInlineTalentSearchFocusChanged);
    _inlineTalentSearchController.dispose();
    _inlineTalentSearchFocus.dispose();
    for (final shell in _roleShells) {
      shell.dispose();
    }
    super.dispose();
  }

  void _onInlineTalentSearchFocusChanged() {
    final focused = _inlineTalentSearchFocus.hasFocus;
    if (focused == _inlineTalentSearchFocused) return;
    setState(() => _inlineTalentSearchFocused = focused);
  }

  void _resetInlineTalentSearch() {
    _inlineTalentSearchActive = false;
    _inlineTalentSearchFocused = false;
    _inlineTalentSearchQuery = '';
    _inlineTalentSearchController.clear();
    _inlineTalentSearchFocus.unfocus();
  }

  bool _shouldHideCastingSearchChrome(BuildContext context) {
    if (!_inlineTalentSearchActive) return false;
    return _inlineTalentSearchFocused ||
        MediaQuery.viewInsetsOf(context).bottom > 0;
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
        _CastingRoleShell(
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

  int _shellIndexForRoleIndex(int roleIndex) {
    if (roleIndex < 0 || roleIndex >= widget.initialRoles.length) return 0;
    final targetCount = widget.initialRoles[roleIndex].roleCount;
    final idx = _roleShells.indexWhere((s) => s.roleNumber == targetCount);
    return idx >= 0 ? idx : 0;
  }

  List<Role> _rolesFromShells() {
    final flattened = <Role>[];
    for (final shell in _roleShells) {
      if (!shell.isConfigured && shell.character == null) continue;
      flattened.add(_roleFromShell(shell));
    }
    return flattened;
  }

  Role _roleSeedFromShell(_CastingRoleShell shell) {
    return _roleFromShell(shell);
  }

  Role _roleFromShell(_CastingRoleShell shell) {
    final folder = widget.defaultSelectionFolder.trim().isNotEmpty
        ? widget.defaultSelectionFolder.trim()
        : 'sent';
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
          selectionFolder: folder,
        );
    return base.copyWith(
      roleCount: shell.roleNumber,
      roleTitle: shell.title,
      characterBrief: shell.descriptionController.text.trim(),
      gender: shell.gender,
      headcount: 1,
      slotIndex: 1,
      selectionFolder:
          base.selectionFolder.isEmpty ? folder : base.selectionFolder,
    );
  }

  Future<bool> _persistRoles() async {
    final updated = _rolesFromShells();
    if (widget.onRolesUpdated == null) return true;
    return widget.onRolesUpdated!(updated);
  }

  bool _canRemoveRoleShell(_CastingRoleShell shell) {
    if (!widget.allowRemoveRole || widget.viewOnlyTalents) return false;
    return _roleSeedFromShell(shell).isSelectionDraft;
  }

  Future<void> _confirmAndRemoveRoleShell(int index) async {
    if (index < 0 || index >= _roleShells.length) return;
    final shell = _roleShells[index];
    if (!_canRemoveRoleShell(shell)) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Submitted roles cannot be deleted'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final roleLabel = shell.hasName ? shell.title : 'this role';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        contentPadding: const EdgeInsets.only(
          bottom: 10,
          right: 18,
          left: 18,
          top: 18,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        backgroundColor: const Color(0xFF1C1E24),
        title: Text(
          'Remove $roleLabel?',
          style: const TextStyle(color: Colors.white),
        ),
        content: const Text(
          'This unsubmitted role and any selected talents will be removed.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await _removeRoleShellAt(index);
    }
  }

  Future<void> _removeRoleShellAt(int index) async {
    if (index < 0 || index >= _roleShells.length) return;
    final removedNumber = _roleShells[index].roleNumber;

    setState(() {
      final removed = _roleShells.removeAt(index);
      removed.dispose();
      // Keep remaining roleNumbers stable. Renumbering can collapse sibling
      // draft roles that share identity after persist/rebuild.
      _selectedRoleShellIndex = _roleShells.isEmpty
          ? 0
          : _clampShellIndex(index > 0 ? index - 1 : 0);
      _resetInlineTalentSearch();
    });

    // Build from remaining shells first, then keep any other parent roles
    // that weren't the removed one (e.g. submitted siblings).
    final byCount = <int, Role>{};
    for (final role in widget.initialRoles) {
      if (role.roleCount == removedNumber) continue;
      byCount[role.roleCount] = role;
    }
    for (final shell in _roleShells) {
      if (!shell.isConfigured && shell.character == null) continue;
      byCount[shell.roleNumber] = _roleFromShell(shell);
    }
    byCount.remove(removedNumber);

    final updated = byCount.values.toList()
      ..sort((a, b) => a.roleCount.compareTo(b.roleCount));

    if (widget.onRolesUpdated != null) {
      await widget.onRolesUpdated!(updated);
    }
  }

  void _applyRoleToShell(_CastingRoleShell shell, Role role, int shellIndex) {
    setState(() {
      shell.character = role.copyWith(
        roleCount: shell.roleNumber,
        roleTitle: shell.title,
        characterBrief: shell.descriptionController.text.trim(),
        gender: shell.gender,
        headcount: 1,
        slotIndex: 1,
        selectionFolder: role.selectionFolder.isEmpty
            ? widget.defaultSelectionFolder
            : role.selectionFolder,
      );
    });
    _persistRoles();
  }

  Future<bool> _applyRoleToShellAndPersist(
    _CastingRoleShell shell,
    Role role,
    int shellIndex,
  ) async {
    setState(() {
      shell.character = role.copyWith(
        roleCount: shell.roleNumber,
        roleTitle: shell.title,
        characterBrief: shell.descriptionController.text.trim(),
        gender: shell.gender,
        headcount: 1,
        slotIndex: 1,
        selectionFolder: role.selectionFolder.isEmpty
            ? widget.defaultSelectionFolder
            : role.selectionFolder,
      );
    });
    return _persistRoles();
  }

  void _submitRoleDraft(_CastingRoleShell shell, int shellIndex) {
    final role = _roleSeedFromShell(shell);
    if (!role.isSelectionDraft) return;
    if (role.selectedTalents.isEmpty) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Add talents to this role before submitting'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    _applyRoleToShell(
      shell,
      role.copyWith(selectionFolder: 'sent'),
      shellIndex,
    );
    AppMessenger.showSnackBar(context, 
      const SnackBar(
        content: Text('Role submitted — visible to selected talents'),
        backgroundColor: Colors.green,
      ),
    );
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

  String _roleProfileListLabel(_CastingRoleShell roleShell,
      {int maxChars = 14}) {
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
      shell.character = _roleFromShell(shell);
    });
    await _persistRoles();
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
                  return Padding(
                    padding: const EdgeInsets.only(right: 12, top: 14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        InkWell(
                          onLongPress: _canRemoveRoleShell(roleShell)
                              ? () => _confirmAndRemoveRoleShell(index)
                              : null,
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
                                        : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                                child: ClipOval(
                                  child: Image.asset(
                                    roleShell.isConfigured
                                        ? _headcountPlaceholderAsset(
                                            roleShell.gender)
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
                                if (_canRemoveRoleShell(roleShell))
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
                        if (roleShell.character != null) ...[
                          // const SizedBox(height: 2),
                          // Text(
                          //   roleShell.character!.isSelectionSubmitted
                          //       ? 'Submitted'
                          //       : 'Draft',
                          //   style: TextStyle(
                          //     color: roleShell.character!.isSelectionSubmitted
                          //         ? const Color(0xFF6B8F71)
                          //         : const Color(0xFFFFB37A),
                          //     fontSize: 8,
                          //     fontWeight: FontWeight.w700,
                          //   ),
                          // ),
                        ],
                      ],
                    ),
                  );
                }),
                if (widget.allowAddRole)
                  Padding(
                    padding: const EdgeInsets.only(right: 12, top: 14),
                    child: GestureDetector(
                      onTap: _addRoleShell,
                      child: Column(
                        children: [
                          Container(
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
                            child:
                                const Icon(Icons.add, color: AppColors.notice),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Add',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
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
    );
  }

  Widget _buildCastingBody(double screenWidth, double screenHeight) {
    if (_roleShells.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildRolesProfile(screenWidth, 0),
          const SizedBox(height: 16),
          Expanded(
            child: Center(
              child: Text(
                widget.allowAddRole
                    ? 'Tap Add to create a role,\nthen pick talents below'
                    : 'No roles available',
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
      );
    }

    final safeIndex = _clampShellIndex(_selectedRoleShellIndex);
    final shell = _roleShells[safeIndex];
    final showTalentPanel = shell.isConfigured;
    final hideCastingSearchChrome = _shouldHideCastingSearchChrome(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                          hintText: 'Search talents...',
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
                            InkWell(
                              onTap: widget.viewOnlyTalents
                                  ? null
                                  : () => _submitRoleDraft(shell, safeIndex),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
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
                'casting-talent-${shell.roleNumber}-'
                '${shell.title}-'
                '${shell.character?.selectedTalents.length ?? 0}',
              ),
              embedded: true,
              hideInlineNavigation: true,
              hideSearchField: true,
              hidePipelineActions: hideCastingSearchChrome,
              externalSearchQuery: _inlineTalentSearchQuery,
              useShortlistPipeline: !widget.useDetailPipeline,
              useDetailStatusPipeline: widget.useDetailPipeline,
              pipelineSecondaryTabLabel: widget.pipelineSecondaryTabLabel,
              initialRoleResponseFilter: widget.initialPipelineFilter,
              viewOnly: widget.viewOnlyTalents,
              role: _roleSeedFromShell(shell),
              onRoleFiltersUpdated: (role) {
                _applyRoleToShell(shell, role, safeIndex);
              },
              onPersistDraftSelection: (role) async {
                return _applyRoleToShellAndPersist(shell, role, safeIndex);
              },
              onEmbeddedComplete: (role) {
                _applyRoleToShell(shell, role, safeIndex);
              },
              auditionAvailabilities: widget.auditionAvailabilities,
              slotClaims: slotClaimsFromRoles(
                _roleShells
                    .map((s) => s.character)
                    .whereType<Role>(),
              ),
              auditionId: widget.auditionId,
              auditionTitle: widget.projectTitle,
            ),
          ),
        ] else ...[
          const SizedBox(height: 16),
          Expanded(
            child: Center(
              child: Text(
                'Tap a role to add name & gender,\nthen pick talents below',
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

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    final body = GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: _buildCastingBody(screenWidth, screenHeight),
    );

    if (widget.embedded) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
        child: body,
      );
    }

    final title = widget.projectTitle.trim().isNotEmpty
        ? widget.projectTitle.trim()
        : 'Casting';

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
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
            title,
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
                child: _buildCastingBody(screenWidth, screenHeight),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
