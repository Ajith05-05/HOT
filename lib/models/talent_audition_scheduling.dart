import 'package:house_of_talent/models/audition_availability.dart';

/// Talent who locked an audition calendar slot (org UI).
class AuditionSlotClaim {
  final int talentId;
  final String name;
  final String imageUrl;
  final String roleLabel;

  const AuditionSlotClaim({
    required this.talentId,
    required this.name,
    this.imageUrl = '',
    this.roleLabel = '',
  });
}

/// Per-talent audition timing offers and the slot they chose (one-time).
class TalentAuditionScheduling {
  final List<AuditionTimeSlot> offeredSlots;
  final AuditionTimeSlot? chosenSlot;
  final DateTime? chosenAt;

  const TalentAuditionScheduling({
    this.offeredSlots = const [],
    this.chosenSlot,
    this.chosenAt,
  });

  bool get hasOffers => offeredSlots.isNotEmpty;
  bool get hasChosen => chosenSlot != null;

  TalentAuditionScheduling copyWith({
    List<AuditionTimeSlot>? offeredSlots,
    AuditionTimeSlot? chosenSlot,
    DateTime? chosenAt,
    bool clearChosenSlot = false,
  }) {
    return TalentAuditionScheduling(
      offeredSlots: offeredSlots ?? this.offeredSlots,
      chosenSlot: clearChosenSlot ? null : (chosenSlot ?? this.chosenSlot),
      chosenAt: clearChosenSlot ? null : (chosenAt ?? this.chosenAt),
    );
  }

  factory TalentAuditionScheduling.fromJson(Map<String, dynamic> json) {
    final offeredRaw = json['offered_slots'];
    final offered = <AuditionTimeSlot>[];
    if (offeredRaw is List) {
      for (final item in offeredRaw) {
        if (item is! Map) continue;
        final slot = AuditionTimeSlot.fromSlotJson(
          Map<String, dynamic>.from(item),
        );
        if (slot.fromTime.trim().isNotEmpty) offered.add(slot);
      }
    }

    AuditionTimeSlot? chosen;
    final chosenRaw = json['chosen_slot'];
    if (chosenRaw is Map) {
      final parsed = AuditionTimeSlot.fromSlotJson(
        Map<String, dynamic>.from(chosenRaw),
      );
      if (parsed.fromTime.trim().isNotEmpty) chosen = parsed;
    }

    final chosenAtRaw = (json['chosen_at'] ?? '').toString().trim();
    return TalentAuditionScheduling(
      offeredSlots: offered,
      chosenSlot: chosen,
      chosenAt:
          chosenAtRaw.isEmpty ? null : DateTime.tryParse(chosenAtRaw),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (offeredSlots.isNotEmpty)
        'offered_slots': offeredSlots.map((e) => e.toSlotJson()).toList(),
      if (chosenSlot != null) 'chosen_slot': chosenSlot!.toSlotJson(),
      if (chosenAt != null) 'chosen_at': chosenAt!.toIso8601String(),
    };
  }

  static Map<String, TalentAuditionScheduling> mapFromJson(dynamic raw) {
    if (raw is! Map) return {};
    final out = <String, TalentAuditionScheduling>{};
    for (final entry in raw.entries) {
      final key = entry.key.toString().trim();
      if (key.isEmpty) continue;
      final value = entry.value;
      if (value is! Map) continue;
      out[key] = TalentAuditionScheduling.fromJson(
        Map<String, dynamic>.from(value),
      );
    }
    return out;
  }

  static Map<String, dynamic> mapToJson(
    Map<String, TalentAuditionScheduling> map,
  ) {
    if (map.isEmpty) return {};
    return map.map((key, value) => MapEntry(key, value.toJson()));
  }
}
