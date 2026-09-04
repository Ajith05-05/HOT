import 'package:house_of_talent/services/string_services.dart';

enum CustomerType { individual, business }

enum BusinessType { talent, public_relation }

/// The following enum and two helper functions give the talent categories
/// currently being used in the app
enum TalentCategories { film, comedian, tv, music, mc, dance }

List<String> getAllTalentCategoriesAsStrings() {
  return TalentCategories.values
      .map((e) => StringService.toCamelCase(e.toString().split('.').last))
      .toList();
}

String getTalentCategoryAsString(TalentCategories category) {
  return StringService.toCamelCase(category.toString().split('.').last);
}

enum StatusCodeForSnackbars {
  success,
  alert,
  information,
  error
} // For now this is being used for snackbars
