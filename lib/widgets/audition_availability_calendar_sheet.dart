import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/audition_availability.dart';
import 'package:house_of_talent/models/talent_audition_scheduling.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:intl/intl.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

Future<void> showAuditionAvailabilityCalendar(
  BuildContext context, {
  required Map<String, AuditionDateAvailability> initialAvailabilities,
  Future<bool> Function(Map<String, AuditionDateAvailability> availabilities)?
      onPersist,
  Map<String, AuditionSlotClaim> slotClaims = const {},
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF1B1B1D),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (context) {
      return _AuditionAvailabilityCalendarSheet(
        initialAvailabilities: initialAvailabilities,
        onPersist: onPersist,
        slotClaims: slotClaims,
      );
    },
  );
}

class _AuditionAvailabilityCalendarSheet extends StatefulWidget {
  final Map<String, AuditionDateAvailability> initialAvailabilities;
  final Future<bool> Function(Map<String, AuditionDateAvailability>)? onPersist;
  final Map<String, AuditionSlotClaim> slotClaims;

  const _AuditionAvailabilityCalendarSheet({
    required this.initialAvailabilities,
    this.onPersist,
    this.slotClaims = const {},
  });

  @override
  State<_AuditionAvailabilityCalendarSheet> createState() =>
      _AuditionAvailabilityCalendarSheetState();
}

class _AuditionAvailabilityCalendarSheetState
    extends State<_AuditionAvailabilityCalendarSheet> {
  late DateTime _focusedMonth;
  late Map<String, AuditionDateAvailability> _availabilities;

  @override
  void initState() {
    super.initState();
    _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
    _availabilities = Map<String, AuditionDateAvailability>.from(
      widget.initialAvailabilities,
    );
  }

  void _shiftMonth(int delta) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta);
    });
  }

  bool _dateHasLockedSlot(String dateKey) {
    final day = _availabilities[dateKey];
    if (day == null) return false;
    for (final slot in day.validSlots) {
      if (widget.slotClaims.containsKey(slot.slotKey())) return true;
    }
    return false;
  }

  Future<void> _onDateTap(DateTime date) async {
    final key = AuditionDateAvailability.dateKey(date);
    final existing = _availabilities[key];
    final updated = await showAuditionAvailabilityTimeSheet(
      context,
      date: date,
      existing: existing,
      slotClaims: widget.slotClaims,
    );
    if (!mounted || updated == null) return;

    setState(() {
      if (!updated.hasSlots) {
        _availabilities.remove(key);
      } else {
        _availabilities[key] = updated;
      }
    });

    final persist = widget.onPersist;
    if (persist == null) return;

    final ok = await persist(Map<String, AuditionDateAvailability>.from(
      _availabilities,
    ));
    if (!mounted) return;
    AppMessenger.showSnackBar(
      context,
      SnackBar(
        content: Text(
          ok
              ? (!updated.hasSlots ? 'Date removed' : 'Availability saved')
              : 'Failed to save availability',
        ),
        backgroundColor: ok ? Colors.green : Colors.redAccent,
      ),
    );
  }

  List<DateTime?> _buildMonthCells() {
    final firstDay = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leading = firstDay.weekday % 7;
    final cells = <DateTime?>[];
    for (var i = 0; i < leading; i++) {
      cells.add(null);
    }
    for (var day = 1; day <= daysInMonth; day++) {
      cells.add(DateTime(_focusedMonth.year, _focusedMonth.month, day));
    }
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return cells;
  }

  @override
  Widget build(BuildContext context) {
    final monthLabel = DateFormat.yMMMM().format(_focusedMonth);
    final cells = _buildMonthCells();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Audition availability',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white70),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    onPressed: () => _shiftMonth(-1),
                    icon: const Icon(Icons.chevron_left, color: Colors.white),
                  ),
                  Expanded(
                    child: Text(
                      monthLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _shiftMonth(1),
                    icon: const Icon(Icons.chevron_right, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Row(
                children: [
                  Expanded(
                    child: Center(
                      child: Text('S', style: TextStyle(color: Colors.white38)),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text('M', style: TextStyle(color: Colors.white38)),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text('T', style: TextStyle(color: Colors.white38)),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text('W', style: TextStyle(color: Colors.white38)),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text('T', style: TextStyle(color: Colors.white38)),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text('F', style: TextStyle(color: Colors.white38)),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text('S', style: TextStyle(color: Colors.white38)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: cells.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                ),
                itemBuilder: (context, index) {
                  final date = cells[index];
                  if (date == null) return const SizedBox.shrink();
                  final key = AuditionDateAvailability.dateKey(date);
                  final hasSlot = _availabilities[key]?.hasSlots == true;
                  final hasLocked = _dateHasLockedSlot(key);
                  final isToday =
                      AuditionDateAvailability.dateKey(DateTime.now()) == key;

                  return InkWell(
                    onTap: () => _onDateTap(date),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: hasLocked
                            ? const Color(0xFF00D26A).withValues(alpha: 0.18)
                            : hasSlot
                                ? AppColors.notice.withValues(alpha: 0.18)
                                : const Color(0xFF2F3135),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isToday
                              ? AppColors.notice
                              : hasLocked
                                  ? const Color(0xFF00D26A)
                                      .withValues(alpha: 0.55)
                                  : hasSlot
                                      ? AppColors.notice
                                          .withValues(alpha: 0.45)
                                      : const Color(0xFF3A3A3A),
                        ),
                      ),
                      child: Stack(
                        children: [
                          Center(
                            child: Text(
                              '${date.day}',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: hasSlot || hasLocked
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (hasLocked)
                            const Positioned(
                              right: 3,
                              top: 3,
                              child: Icon(
                                Icons.lock,
                                size: 10,
                                color: Color(0xFF00D26A),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<AuditionDateAvailability?> showAuditionAvailabilityTimeSheet(
  BuildContext context, {
  required DateTime date,
  AuditionDateAvailability? existing,
  Map<String, AuditionSlotClaim> slotClaims = const {},
}) {
  return showModalBottomSheet<AuditionDateAvailability>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF1B1B1D),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (context) {
      return _AuditionAvailabilityTimeSheet(
        date: date,
        existing: existing,
        slotClaims: slotClaims,
      );
    },
  );
}

class _AuditionAvailabilityTimeSheet extends StatefulWidget {
  final DateTime date;
  final AuditionDateAvailability? existing;
  final Map<String, AuditionSlotClaim> slotClaims;

  const _AuditionAvailabilityTimeSheet({
    required this.date,
    this.existing,
    this.slotClaims = const {},
  });

  @override
  State<_AuditionAvailabilityTimeSheet> createState() =>
      _AuditionAvailabilityTimeSheetState();
}

class _DraftSlot {
  TimeOfDay? from;
  TimeOfDay? to;
  AuditionSlotClaim? claim;

  _DraftSlot({this.from, this.to, this.claim});

  bool get isLocked => claim != null;
}

class _AuditionAvailabilityTimeSheetState
    extends State<_AuditionAvailabilityTimeSheet> {
  late final List<_DraftSlot> _slots;

  String get _dateKey => AuditionDateAvailability.dateKey(widget.date);

  AuditionSlotClaim? _claimFor(TimeOfDay? from, TimeOfDay? to) {
    if (from == null) return null;
    final slot = AuditionTimeSlot(
      date: _dateKey,
      fromTime: AuditionTimeSlot.formatTime(from),
      toTime: to == null ? null : AuditionTimeSlot.formatTime(to),
    );
    return widget.slotClaims[slot.slotKey()];
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.existing?.validSlots ?? const <AuditionTimeSlot>[];
    if (existing.isEmpty) {
      _slots = [_DraftSlot()];
    } else {
      _slots = existing
          .map(
            (s) => _DraftSlot(
              from: AuditionTimeSlot.parseTime(s.fromTime),
              to: s.toTime == null || s.toTime!.trim().isEmpty
                  ? null
                  : AuditionTimeSlot.parseTime(s.toTime!),
              claim: widget.slotClaims[s.slotKey()],
            ),
          )
          .toList();
    }
  }

  void _openTalentDetail(int talentId) {
    if (talentId <= 0) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TalentDetailScreen(talentId: talentId),
      ),
    );
  }

  Future<void> _pickTime({
    required int index,
    required bool isFrom,
  }) async {
    final draft = _slots[index];
    if (draft.isLocked) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('This slot is locked by a talent and cannot be edited.'),
        ),
      );
      return;
    }
    final initial = isFrom
        ? (draft.from ?? const TimeOfDay(hour: 10, minute: 0))
        : (draft.to ?? draft.from ?? const TimeOfDay(hour: 11, minute: 0));
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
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
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        draft.from = picked;
      } else {
        draft.to = picked;
      }
      draft.claim = _claimFor(draft.from, draft.to);
    });
  }

  void _addSlot() {
    setState(() {
      final last = _slots.isEmpty ? null : _slots.last;
      TimeOfDay? suggestedFrom = last?.to;
      if (suggestedFrom == null && last?.from != null) {
        final minutes = last!.from!.hour * 60 + last.from!.minute + 60;
        suggestedFrom = TimeOfDay(
          hour: (minutes ~/ 60) % 24,
          minute: minutes % 60,
        );
      }
      TimeOfDay? suggestedTo;
      if (suggestedFrom != null) {
        final minutes = suggestedFrom.hour * 60 + suggestedFrom.minute + 60;
        suggestedTo = TimeOfDay(
          hour: (minutes ~/ 60) % 24,
          minute: minutes % 60,
        );
      }
      _slots.add(_DraftSlot(from: suggestedFrom, to: suggestedTo));
    });
  }

  void _removeSlotAt(int index) {
    final draft = _slots[index];
    if (draft.isLocked) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('This slot is locked by a talent and cannot be removed.'),
        ),
      );
      return;
    }
    setState(() {
      if (_slots.length <= 1) {
        _slots[0] = _DraftSlot();
      } else {
        _slots.removeAt(index);
      }
    });
  }

  void _removeDate() {
    final hasLocked = _slots.any((s) => s.isLocked);
    if (hasLocked) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text(
            'Cannot remove this date — one or more slots are locked by talent.',
          ),
        ),
      );
      return;
    }
    Navigator.pop(
      context,
      AuditionDateAvailability(date: _dateKey, slots: const []),
    );
  }

  void _save() {
    final incomplete = _slots.any((s) => s.from == null);
    if (incomplete) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
            content: Text('Please select a from time for each slot')),
      );
      return;
    }

    final built = <AuditionTimeSlot>[];
    final seen = <String>{};
    for (final draft in _slots) {
      if (draft.from == null) continue;
      final slot = AuditionTimeSlot(
        date: _dateKey,
        fromTime: AuditionTimeSlot.formatTime(draft.from!),
        toTime:
            draft.to == null ? null : AuditionTimeSlot.formatTime(draft.to!),
      );
      if (!seen.add(slot.slotKey())) continue;
      built.add(slot);
    }

    if (built.isEmpty) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(content: Text('Add at least one time slot')),
      );
      return;
    }

    // Keep any previously locked slots that were on this date.
    for (final entry in widget.slotClaims.entries) {
      final claimSlotKey = entry.key;
      if (!claimSlotKey.startsWith('$_dateKey|')) continue;
      if (seen.contains(claimSlotKey)) continue;
      // Reconstruct from key parts if org somehow dropped it.
      final parts = claimSlotKey.split('|');
      if (parts.length < 3) continue;
      final restored = AuditionTimeSlot(
        date: parts[0],
        fromTime: parts[1],
        toTime: parts[2].isEmpty ? null : parts[2],
      );
      built.add(restored);
      seen.add(claimSlotKey);
    }

    Navigator.pop(
      context,
      AuditionDateAvailability(date: _dateKey, slots: built),
    );
  }

  Widget _lockedByChip(AuditionSlotClaim claim) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openTalentDetail(claim.talentId),
        borderRadius: BorderRadius.circular(24),
        child: Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF00D26A).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: const Color(0xFF00D26A).withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: Colors.grey[700],
                backgroundImage: claim.imageUrl.isNotEmpty
                    ? NetworkImage(claim.imageUrl)
                    : null,
                child: claim.imageUrl.isEmpty
                    ? const Icon(Icons.person, size: 14, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 8),
              const Icon(Icons.lock, size: 14, color: Color(0xFF00D26A)),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Locked by ${claim.name}',
                      style: const TextStyle(
                        color: Color(0xFF00D26A),
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (claim.roleLabel.trim().isNotEmpty)
                      Text(
                        claim.roleLabel,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 10,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 18, color: Colors.white54),
            ],
          ),
        ),
      ),
    );
  }

  Widget _timeRow({
    required String label,
    required String hint,
    required TimeOfDay? value,
    required VoidCallback onTap,
    VoidCallback? onClear,
    bool locked = false,
  }) {
    return InkWell(
      onTap: locked ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF2F3135),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: locked
                ? const Color(0xFF00D26A).withValues(alpha: 0.35)
                : const Color(0xFF3A3A3A),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value == null
                        ? hint
                        : AuditionTimeSlot.displayTime(
                            AuditionTimeSlot.formatTime(value),
                          ),
                    style: TextStyle(
                      color: value == null ? Colors.white38 : Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (!locked && onClear != null && value != null)
              IconButton(
                onPressed: onClear,
                icon: const Icon(Icons.close, color: Colors.white54, size: 18),
              ),
            Icon(
              locked ? Icons.lock_outline : Icons.access_time,
              color: locked ? const Color(0xFF00D26A) : AppColors.notice,
            ),
          ],
        ),
      ),
    );
  }

  Widget _slotCard(int index) {
    final draft = _slots[index];
    final locked = draft.isLocked;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: locked
            ? const Color(0xFF00D26A).withValues(alpha: 0.06)
            : const Color(0xFF222428),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: locked
              ? const Color(0xFF00D26A).withValues(alpha: 0.35)
              : Colors.white12,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                locked ? 'Slot ${index + 1} · Locked' : 'Slot ${index + 1}',
                style: TextStyle(
                  color: locked ? const Color(0xFF00D26A) : Colors.white70,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              if (!locked)
                IconButton(
                  onPressed: () => _removeSlotAt(index),
                  tooltip: _slots.length <= 1 ? 'Clear slot' : 'Remove slot',
                  icon: Icon(
                    _slots.length <= 1 ? Icons.clear : Icons.delete_outline,
                    color: Colors.white54,
                    size: 20,
                  ),
                ),
            ],
          ),
          _timeRow(
            label: 'From time',
            hint: 'Select start time',
            value: draft.from,
            locked: locked,
            onTap: () => _pickTime(index: index, isFrom: true),
          ),
          const SizedBox(height: 10),
          _timeRow(
            label: 'To time (optional)',
            hint: 'Select end time',
            value: draft.to,
            locked: locked,
            onTap: () => _pickTime(index: index, isFrom: false),
            onClear:
                draft.to == null ? null : () => setState(() => draft.to = null),
          ),
          if (draft.claim != null) _lockedByChip(draft.claim!),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat('EEE, d MMM yyyy').format(widget.date);
    final isEditing = widget.existing?.hasSlots == true;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              const SizedBox(height: 14),
              Text(
                isEditing ? 'Update availability' : 'Set availability',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                dateLabel,
                style: const TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 4),
              const Text(
                'Add multiple slots for this day (e.g. 10–11, 11–12).',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.42,
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _slots.length,
                  itemBuilder: (context, index) => _slotCard(index),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _addSlot,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.notice,
                          side: const BorderSide(color: AppColors.notice),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: const Icon(Icons.add, size: 20),
                        label: const Text(
                          'Add time slot',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (isEditing) ...[
                    Expanded(
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: _removeDate,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: const BorderSide(color: Colors.redAccent),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: const Text(
                            'Remove date',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: GradientButton(
                  onPressed: _save,
                  borderRadius: 24,
                  child: Text(
                    isEditing ? 'Update' : 'Save',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
