import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:house_of_talent/models/talent_profile_extended_data.dart';
import 'package:house_of_talent/models/talent_update_model.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/services/talent_service.dart';

class UpdaterService {
  static Future<http.Response> updateTalentProfile({
    required String name,
    required String? gender,
    required int age,
    required String industry,
    required int yearsOfExperience,
    required TalentProfileExtendedData extendedProfile,
    required String businessName,
    required String businessEmail,
    required String businessPhone,
    required String paragraph,
    required Map<String, int> eventPrices,
    required Map<String, bool> eventNegotiable,
    required List<String> imageUrls,
    required int? userId,
    required Set<EventModel> selectedEvents,
    required Set<CategoryModel> selectedCategories,
    String? govtIdType,
    String? govtIdFrontUrl,
    String? govtIdBackUrl,
    String? profileImage,
  }) async {
    HttpLogger.logEvent(
      'UpdaterService.updateTalentProfile',
      'Initiating talent profile update for userId: $userId, name: $name',
    );

    // Fetch current product data
    Map<String, dynamic>? currentProductData;
    try {
      if (userId != null && userId > 0) {
        final productResponse = await TalentService.getTalentById(userId);
        final productData = jsonDecode(productResponse.body);

        if (productData['success'] == 1 &&
            productData['result'] != null &&
            productData['result']['data'] != null &&
            productData['result']['data'].isNotEmpty) {
          currentProductData =
              Map<String, dynamic>.from(productData['result']['data'][0]);
          HttpLogger.logEvent(
            'UpdaterService.updateTalentProfile',
            'Current product data retrieved successfully for product ID: $userId',
          );
        }
      } else {
        HttpLogger.logEvent(
          'UpdaterService.updateTalentProfile',
          'Warning: userId is null or invalid ($userId), skipping getTalentById',
        );
      }
    } catch (e, st) {
      HttpLogger.logEvent(
        'UpdaterService.updateTalentProfile',
        'Error fetching current product data: $e\n$st',
      );
      print('Error fetching current product data: $e');
      // Continue with new data if fetch fails
    }

    // Remove specified keys from current product data
    final keysToRemove = [
      'id',
      '_id',
      'created_on',
      'modified_on',
      'created_by',
      'store_id',
      'is_deleted'
    ];
    if (currentProductData != null) {
      for (final key in keysToRemove) {
        currentProductData.remove(key);
      }
    }

    // Start with current product data or empty map
    final Map<String, dynamic> productUpdate = currentProductData != null
        ? Map<String, dynamic>.from(currentProductData)
        : <String, dynamic>{};

    // Update with edited data
    final sku = "${name.replaceAll(" ", "")}_SKU";

    productUpdate['name'] = name;
    if (gender != null) productUpdate['gender'] = gender;
    productUpdate['age'] = productUpdate['age'] ?? 0;
    productUpdate['sku'] = sku;
    productUpdate['industry_experiences'] = yearsOfExperience.toString();
    productUpdate['industry'] = industry;
    productUpdate.addAll(extendedProfile.toProductJson());
    productUpdate['height'] = extendedProfile.height.trim();
    productUpdate['weight_range'] =
        TalentProfileExtendedData.normalizeWeightRangeForPayload(
      extendedProfile.weightRange,
    );
    productUpdate.remove('weight');
    // Always send language fields as JSON string arrays, not comma-separated text.
    productUpdate['language_spoken'] =
        TalentProfileExtendedData.apiStringList(extendedProfile.languageSpoken);
    productUpdate['performance_language'] =
        TalentProfileExtendedData.apiStringList(
      extendedProfile.performanceLanguage,
    );
    productUpdate['product_type'] = productUpdate['product_type'] ?? " ";
    productUpdate['is_active'] = productUpdate['is_active'] ?? true;
    productUpdate['status'] = productUpdate['status'] ?? "pending";

    // Update business contacts
    productUpdate['business_contacts'] = {
      "name": businessName,
      "phone_number": businessPhone,
      "email_id": businessEmail,
    };

    productUpdate['about'] = paragraph;
    productUpdate['profile_completion'] = true;

    // Update available events
    productUpdate['available_events'] = selectedEvents.map((event) {
      return {
        "id": event.id,
        "name": event.name,
        "details": {
          "price": eventPrices[event.name] ?? 0,
          "negotiable": eventNegotiable[event.name] ?? false,
          "along_mutilple_celebrity": false,
          "selfie_in_photobooth": false,
        }
      };
    }).toList();

    // Update assets
    productUpdate['assets'] = imageUrls
        .map((url) => {
              "image_source": url,
              "image_width": 0,
              "image_height": 0,
            })
        .toList();

    // Update profile image if provided
    if (profileImage != null && profileImage.isNotEmpty) {
      productUpdate['profile_image'] = profileImage;
    }

    // Update categories
    productUpdate['categories'] = selectedCategories
        .map((cat) =>
            {"id": cat.id, "categories": cat.name, "path": "/${cat.name}"})
        .toList();

    // Update government ID fields if provided
    if (govtIdType != null) productUpdate['govt_id_type'] = govtIdType;
    if (govtIdFrontUrl != null) {
      productUpdate['govt_id_front_url'] = govtIdFrontUrl;
    }
    if (govtIdBackUrl != null) {
      productUpdate['govt_id_back_url'] = govtIdBackUrl;
    }

    final Map<String, dynamic> payload = {
      "productUpdate": productUpdate,
    };

    final Map<String, dynamic> requestBody = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": 17,
      "payload": payload,
      "extras": {
        "find": {
          "id": userId,
        }
      }
    };
    final uri = Uri.parse(
      "${PrimaryConfigData.domainName}:${ApiEndPoints.updateTalent}",
    );
    final encoded = jsonEncode(requestBody);

    HttpLogger.logEvent(
      'UpdaterService.updateTalentProfile',
      'Sending talent profile update request',
      {
        'find_id': userId,
        'sku': sku,
        'business_contacts': productUpdate['business_contacts'],
        'available_events_count':
            (productUpdate['available_events'] as List?)?.length,
        'categories_count': (productUpdate['categories'] as List?)?.length,
        'assets_count': (productUpdate['assets'] as List?)?.length,
        'govt_id_type': productUpdate['govt_id_type'],
        'govt_id_front_url': productUpdate['govt_id_front_url'],
        'govt_id_back_url': productUpdate['govt_id_back_url'],
      },
    );

    final response = await HttpLogger.logRequest(
      tag: 'UpdaterService.updateTalentProfile',
      method: 'POST',
      uri: uri,
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: encoded,
      send: () => http.post(
        uri,
        body: encoded,
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
      ),
    );

    return response;
  }
}
