import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider to store the pre-selected talent's product_id
/// when user taps "Book Now" from TalentDetailScreen.
/// This is checked in CreateEventStep3Screen to validate
/// that the talent matches the selected criteria.
final preSelectedTalentIdProvider = StateProvider<int?>((ref) => null);

/// Provider to store the pre-selected talent's category name
/// so it can be auto-selected in CreateEventStep3Screen's dropdown.
final preSelectedTalentCategoryProvider = StateProvider<String?>((ref) => null);
