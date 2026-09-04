class Talent {
  String name;
  String dateOfBirth;
  String gender;
  String emailId;
  String status;
  int age;
  String phoneNumber;
  String about;
  String industryExperiences;
  String sku;
  bool isActive;
  List<TalentCategory> categories;
  List<SubscriptionPlan> subscriptionPlan;
  List<String> assets;
  BusinessContact businessContacts;
  int id;

  Talent({
    required this.name,
    required this.dateOfBirth,
    required this.gender,
    required this.emailId,
    required this.age,
    required this.phoneNumber,
    required this.about,
    required this.industryExperiences,
    required this.sku,
    required this.isActive,
    required this.categories,
    required this.subscriptionPlan,
    required this.assets,
    required this.status,
    required this.businessContacts,
    required this.id,
  });

  factory Talent.fromJson(Map<String, dynamic> json) {
    return Talent(
      name: json['name'] as String? ?? '',
      dateOfBirth: json['date_of_birth'] as String? ?? '',
      gender: json['gender'] as String? ?? '',
      emailId: json['email_id'] as String? ?? '',
      age: json['age'] is int ? json['age'] as int : 0,
      phoneNumber: json['phone_number'] as String? ?? '',
      about: json['about'] as String? ?? '',
      industryExperiences: json['industry_experiences'] as String? ?? '',
      sku: json['sku'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? false,
      categories: (json['categories'] as List<dynamic>? ?? [])
          .map((e) => TalentCategory.fromJson(e as Map<String, dynamic>))
          .toList(),
      subscriptionPlan: (json['subcription_plan'] as List<dynamic>? ?? [])
          .map((e) => SubscriptionPlan.fromJson(e as Map<String, dynamic>))
          .toList(),
      assets: (json['assets'] as List<dynamic>? ?? [])
          .map((e) => e is Map<String, dynamic>
              ? e['image_source'] as String? ?? ''
              : '')
          .toList(),
      status: json['status'] as String? ?? '',
      businessContacts: BusinessContact.fromJson(
        json['business_contacts'] as Map<String, dynamic>? ?? {},
      ),
      id: json['id'] is int ? json['id'] : 0,
     
    );
  }
}

class TalentCategory {
  int id;
  String category;

  TalentCategory({
    required this.id,
    required this.category,
  });

  factory TalentCategory.fromJson(Map<String, dynamic> json) {
    return TalentCategory(
      id: json['id'] is int ? json['id'] : 0,
      category: json['categories'] as String? ?? '',
    );
  }
}

class SubscriptionPlan {
  int id;
  String planName;

  SubscriptionPlan({
    required this.id,
    required this.planName,
  });

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) {
    return SubscriptionPlan(
      id: json['id'] is int ? json['id'] : 0,
      planName: json['plan_name'] as String? ?? '',
    );
  }
  
}

class BusinessContact {
  String name;
  String phoneNumber;
  String emailId;

  BusinessContact({
    required this.name,
    required this.phoneNumber,
    required this.emailId,
  });

  factory BusinessContact.fromJson(Map<String, dynamic> json) {
    return BusinessContact(
      name: json['name'] as String? ?? '',
      phoneNumber: json['phone_number'] as String? ?? '',
      emailId: json['email_id'] as String? ?? '',
    );
  }
}

class EventForTalent {
  int id;
  String name;
  Map<dynamic, dynamic> details;

  EventForTalent({
    required this.id,
    required this.name,
    required this.details,
  });

  factory EventForTalent.fromJson(Map<String, dynamic> json) {
    return EventForTalent(
      id: json['id'] is int ? json['id'] : 0,
      name: json['name'] as String? ?? '',
      details: json['details'] as Map<dynamic, dynamic>? ?? {},
    );
  }
}
