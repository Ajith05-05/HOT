import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/audition_availability.dart';
import 'package:house_of_talent/models/talent_audition_scheduling.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:intl/intl.dart';

/// Org picks one or more audition availability slots to offer accepted talents.
Future<List<AuditionTimeSlot>?> showAuditionTimingOfferSheet({
  required BuildContext context,
  required Map<String, AuditionDateAvailability> availabilities,
  Map<String, AuditionSlotClaim> slotClaims = const {},
}) {
  return showModalBottomSheet<List<AuditionTimeSlot>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _AuditionTimingOfferSheet(
      availabilities: availabilities,
      slotClaims: slotClaims,
    ),
  );
}

class _AuditionTimingOfferSheet extends StatefulWidget {
  final Map<String, AuditionDateAvailability> availabilities;
  final Map<String, AuditionSlotClaim> slotClaims;

  const _AuditionTimingOfferSheet({
    required this.availabilities,
    this.slotClaims = const {},
  });

  @override
  State<_AuditionTimingOfferSheet> createState() =>
      _AuditionTimingOfferSheetState();
}

class _AuditionTimingOfferSheetState extends State<_AuditionTimingOfferSheet> {
  late final List<AuditionTimeSlot> _sortedSlots;
  final Set<String> _selectedKeys = {};

  @override
  void initState() {
    super.initState();
    _sortedSlots = AuditionDateAvailability.flattenSlots(widget.availabilities);
  }

  String _formatDateLabel(String isoDate) {
    final parsed = DateTime.tryParse(isoDate);
    if (parsed == null) return isoDate;
    return DateFormat('EEE, d MMM yyyy').format(parsed);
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

  Widget _lockedTalentRow(AuditionSlotClaim claim) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openTalentDetail(claim.talentId),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: Colors.grey[700],
                backgroundImage: claim.imageUrl.isNotEmpty
                    ? NetworkImage(claim.imageUrl)
                    : null,
                child: claim.imageUrl.isEmpty
                    ? const Icon(Icons.person, size: 12, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 8),
              const Icon(Icons.lock, size: 13, color: Color(0xFF00D26A)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Locked by ${claim.name}',
                  style: const TextStyle(
                    color: Color(0xFF00D26A),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.chevron_right, size: 16, color: Colors.white54),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      margin: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A1A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Choose timings to send',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Select open slots to send. Locked slots cannot be offered again.',
                style: TextStyle(color: Colors.white60, fontSize: 13),
              ),
              const SizedBox(height: 16),
              if (_sortedSlots.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'No availability slots saved yet.\nUse the calendar on the audition page first.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54, height: 1.4),
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.45,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _sortedSlots.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final slot = _sortedSlots[index];
                      final key = slot.slotKey();
                      final claim = widget.slotClaims[key];
                      final locked = claim != null;
                      final selected = !locked && _selectedKeys.contains(key);
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: locked
                              ? () => _openTalentDetail(claim.talentId)
                              : () {
                                  setState(() {
                                    if (selected) {
                                      _selectedKeys.remove(key);
                                    } else {
                                      _selectedKeys.add(key);
                                    }
                                  });
                                },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: locked
                                  ? const Color(0xFF00D26A)
                                      .withValues(alpha: 0.1)
                                  : selected
                                      ? AppColors.notice
                                          .withValues(alpha: 0.15)
                                      : const Color(0xFF252525),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: locked
                                    ? const Color(0xFF00D26A)
                                        .withValues(alpha: 0.5)
                                    : selected
                                        ? AppColors.notice
                                        : Colors.white12,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      locked
                                          ? Icons.lock
                                          : selected
                                              ? Icons.check_circle
                                              : Icons.radio_button_unchecked,
                                      color: locked
                                          ? const Color(0xFF00D26A)
                                          : selected
                                              ? AppColors.notice
                                              : Colors.white38,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _formatDateLabel(slot.date),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            slot.displayRange(),
                                            style: const TextStyle(
                                              color: Colors.white60,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if (claim != null) _lockedTalentRow(claim),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: const BorderSide(color: Colors.white24),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: GradientButton(
                      onPressed: _selectedKeys.isEmpty
                          ? null
                          : () {
                              final picked = _sortedSlots
                                  .where(
                                    (s) =>
                                        _selectedKeys.contains(s.slotKey()) &&
                                        !widget.slotClaims
                                            .containsKey(s.slotKey()),
                                  )
                                  .toList();
                              if (picked.isEmpty) {
                                ScaffoldMessenger.maybeOf(context)
                                    ?.showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Locked slots cannot be sent. Pick open ones.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              Navigator.pop(context, picked);
                            },
                      borderRadius: 12,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        _selectedKeys.isEmpty
                            ? 'Send timings'
                            : 'Send timings (${_selectedKeys.length})',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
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
  }
}
