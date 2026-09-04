import 'package:flutter/material.dart';

Map<String, dynamic> buildFormattedProductData({
  required TextEditingController nameController,
  required TextEditingController dobController,
  required String? selectedGender,
  required TextEditingController emailController,
  required TextEditingController ageController,
  required TextEditingController phoneController,
  required TextEditingController aboutController,
  required TextEditingController industryController,
  required TextEditingController nicknameController,
  required List<CategoryModel> selectedCategories,
  required TextEditingController businessNameController,
  required TextEditingController businessPhoneController,
  required TextEditingController businessEmailController,
  required Set<String> selectedEvents,
  required Map<String, int> eventPrices,
  required Map<String, bool> eventNegotiable,
}) {
  return {
    "name": nameController.text.trim(),
    "date_of_birth": dobController.text.trim(),
    "gender": selectedGender ?? '',
    "email_id": emailController.text.trim(),
    "age": int.tryParse(ageController.text.trim()) ?? 0,
    "phone_number": phoneController.text.trim(),
    "about": aboutController.text.trim(),
    "industry_experiences": industryController.text.trim(),
    "known_by": nicknameController.text.trim(),
    "sku": "${nameController.text.trim()}${dobController.text.trim()}",
    "is_active": true,
    "categories": selectedCategories.map((cat) => {
      "id": cat.id,
      "categories": cat.name,
      "path": "/${cat.name}"
    }).toList(),
    "business_contacts": {
      "name": businessNameController.text.trim(),
      "phone_number": businessPhoneController.text.trim(),
      "email_id": businessEmailController.text.trim(),
    },
    "available_events": selectedEvents.map((event) {
      return {
        "name": event,
        "details": {
          "price": eventPrices[event] ?? 0,
          "negotiable": eventNegotiable[event] ?? false,
          // "along_mutilple_celebrity": false,
          // "selfie_in_photobooth": false,
        }
      };
    }).toList(),
  };
}

class CategoryModel {
  final int id;
  final String name;

  CategoryModel({required this.id, required this.name});
}

class EventModel {
  final int id;
  final String name;

  EventModel({required this.id, required this.name});
}