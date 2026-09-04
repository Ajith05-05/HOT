class OrgBasicInformation {
  final String organizationName;
  final String organizationType;
  final String yearOfEstablishment;
  final String registrationNumber;
  final String logo;

  const OrgBasicInformation({
    required this.organizationName,
    required this.organizationType,
    required this.yearOfEstablishment,
    required this.registrationNumber,
    required this.logo,
  });

  factory OrgBasicInformation.fromJson(Map<String, dynamic>? json) {
    final data = json ?? const <String, dynamic>{};
    return OrgBasicInformation(
      organizationName: (data['organization_name'] ?? '').toString(),
      organizationType: (data['organization_type'] ?? '').toString(),
      yearOfEstablishment: (data['year_of_establishment'] ?? '').toString(),
      registrationNumber: (data['registration_number'] ?? '').toString(),
      logo: (data['logo'] ?? '').toString(),
    );
  }
}

class OrgOwnerDetails {
  final String ownerName;
  final String designation;
  final String mobileNumber;
  final bool mobileVerified;
  final String organizationEmail;
  final String ownerEmail;
  final String ownerIdProofUrl;

  const OrgOwnerDetails({
    required this.ownerName,
    required this.designation,
    required this.mobileNumber,
    required this.mobileVerified,
    required this.organizationEmail,
    required this.ownerEmail,
    required this.ownerIdProofUrl,
  });

  factory OrgOwnerDetails.fromJson(Map<String, dynamic>? json) {
    final data = json ?? const <String, dynamic>{};
    return OrgOwnerDetails(
      ownerName: (data['owner_name'] ?? '').toString(),
      designation: (data['designation'] ?? '').toString(),
      mobileNumber: (data['mobile_number'] ?? '').toString(),
      mobileVerified: data['mobile_verified'] == true,
      organizationEmail: (data['organization_email'] ?? '').toString(),
      ownerEmail: (data['owner_email'] ?? '').toString(),
      ownerIdProofUrl: (data['owner_id_proof_url'] ?? '').toString(),
    );
  }
}

class OrgOfficeAddress {
  final String addressLine1;
  final String addressLine2;
  final String city;
  final String state;
  final String pincode;

  const OrgOfficeAddress({
    required this.addressLine1,
    required this.addressLine2,
    required this.city,
    required this.state,
    required this.pincode,
  });

  factory OrgOfficeAddress.fromJson(Map<String, dynamic>? json) {
    final data = json ?? const <String, dynamic>{};
    return OrgOfficeAddress(
      addressLine1: (data['address_line_1'] ?? '').toString(),
      addressLine2: (data['address_line_2'] ?? '').toString(),
      city: (data['city'] ?? '').toString(),
      state: (data['state'] ?? '').toString(),
      pincode: (data['pincode'] ?? '').toString(),
    );
  }
}

class OrgFinancialDetails {
  final String panNumber;
  final String gstNumber;
  final String bankName;
  final String accountNumber;
  final String ifscCode;

  const OrgFinancialDetails({
    required this.panNumber,
    required this.gstNumber,
    required this.bankName,
    required this.accountNumber,
    required this.ifscCode,
  });

  factory OrgFinancialDetails.fromJson(Map<String, dynamic>? json) {
    final data = json ?? const <String, dynamic>{};
    return OrgFinancialDetails(
      panNumber: (data['pan_number'] ?? '').toString(),
      gstNumber: (data['gst_number'] ?? '').toString(),
      bankName: (data['bank_name'] ?? '').toString(),
      accountNumber: (data['account_number'] ?? '').toString(),
      ifscCode: (data['ifsc_code'] ?? '').toString(),
    );
  }
}

class OrgProductionDetails {
  final List<String> typeOfProduction;
  final List<String> servicesOffered;

  const OrgProductionDetails({
    required this.typeOfProduction,
    required this.servicesOffered,
  });

  factory OrgProductionDetails.fromJson(Map<String, dynamic>? json) {
    final data = json ?? const <String, dynamic>{};
    return OrgProductionDetails(
      typeOfProduction: (data['type_of_production'] is List)
          ? List<String>.from(
              (data['type_of_production'] as List).map((e) => e.toString()),
            )
          : const <String>[],
      servicesOffered: (data['services_offered'] is List)
          ? List<String>.from(
              (data['services_offered'] as List).map((e) => e.toString()),
            )
          : const <String>[],
    );
  }
}

class OrgDocuments {
  final String panCardCopyUrl;
  final String aadharCardCopyUrl;
  final String businessRegistrationProofUrl;
  final String addressProofUrl;
  final String cancelledChequeUrl;

  const OrgDocuments({
    required this.panCardCopyUrl,
    required this.aadharCardCopyUrl,
    required this.businessRegistrationProofUrl,
    required this.addressProofUrl,
    required this.cancelledChequeUrl,
  });

  factory OrgDocuments.fromJson(Map<String, dynamic>? json) {
    final data = json ?? const <String, dynamic>{};
    return OrgDocuments(
      panCardCopyUrl: (data['pan_card_copy_url'] ?? '').toString(),
      aadharCardCopyUrl: (data['aadhar_card_copy_url'] ?? '').toString(),
      businessRegistrationProofUrl:
          (data['business_registration_proof_url'] ?? '').toString(),
      addressProofUrl: (data['address_proof_url'] ?? '').toString(),
      cancelledChequeUrl: (data['cancelled_cheque_url'] ?? '').toString(),
    );
  }
}

class OrgDeclaration {
  final String fullName;
  final String signatureImageUrl;

  const OrgDeclaration({
    required this.fullName,
    required this.signatureImageUrl,
  });

  factory OrgDeclaration.fromJson(Map<String, dynamic>? json) {
    final data = json ?? const <String, dynamic>{};
    return OrgDeclaration(
      fullName: (data['full_name'] ?? '').toString(),
      signatureImageUrl: (data['signature_image_url'] ?? '').toString(),
    );
  }
}

class OrgUserModel {
  final int id;
  final String name;
  final String email;
  final String phoneNumber;
  final String businessType;
  final String alias;
  final String profileImage;
  final bool isActive;
  final OrgBasicInformation basicInformation;
  final OrgOwnerDetails ownerDetails;
  final OrgOfficeAddress officeAddress;
  final OrgFinancialDetails financialDetails;
  final OrgProductionDetails productionDetails;
  final OrgDocuments documents;
  final OrgDeclaration declaration;

  final bool isVerified;
  final List<String> fcmDeviceToken;
  /// PR IDs already assigned to this organization (`myprs` from API).
  final List<String> myPrs;

  const OrgUserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phoneNumber,
    required this.businessType,
    required this.alias,
    required this.profileImage,
    required this.isActive,
    required this.basicInformation,
    required this.ownerDetails,
    required this.officeAddress,
    required this.financialDetails,
    required this.productionDetails,
    required this.documents,
    required this.declaration,
    required this.isVerified,
    required this.fcmDeviceToken,
    this.myPrs = const <String>[],
  });

  factory OrgUserModel.fromJson(Map<String, dynamic> json) {
    return OrgUserModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phoneNumber: (json['phone_number'] ?? '').toString(),
      businessType: (json['business_type'] ?? '').toString(),
      alias: (json['alias'] ?? '').toString(),
      profileImage: (json['profile_image'] ?? '').toString(),
      isActive: json['is_active'] == true,
      isVerified: json['is_verified'] ?? false,
      basicInformation:
          OrgBasicInformation.fromJson(_asMap(json['basic_information'])),
      ownerDetails: OrgOwnerDetails.fromJson(_asMap(json['owner_details'])),
      officeAddress: OrgOfficeAddress.fromJson(_asMap(json['office_address'])),
      financialDetails:
          OrgFinancialDetails.fromJson(_asMap(json['financial_details'])),
      productionDetails:
          OrgProductionDetails.fromJson(_asMap(json['production_details'])),
      documents: OrgDocuments.fromJson(_asMap(json['documents'])),
      declaration: OrgDeclaration.fromJson(_asMap(json['declaration'])),
      fcmDeviceToken: (json['fcm_devicetoken'] is List)
          ? List<String>.from(
              (json['fcm_devicetoken'] as List).map((e) => e.toString()),
            )
          : const <String>[],
      myPrs: _parseMyPrs(json['myprs'] ?? json['my_prs']),
    );
  }

  OrgUserModel copyWith({
    String? name,
    String? email,
    String? phoneNumber,
    String? alias,
    String? profileImage,
    bool? isActive,
    bool? isVerified,
    OrgBasicInformation? basicInformation,
    OrgOwnerDetails? ownerDetails,
    OrgOfficeAddress? officeAddress,
    OrgFinancialDetails? financialDetails,
    OrgProductionDetails? productionDetails,
    OrgDocuments? documents,
    OrgDeclaration? declaration,
    int? organizationId,
    int? storeId,
    DateTime? createdOn,
    DateTime? modifiedOn,
    int? createdBy,
    int? modifiedBy,
    bool? isDeleted,
    List<String>? fcmDeviceToken,
    List<String>? myPrs,
  }) {
    return OrgUserModel(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      businessType: businessType,
      alias: alias ?? this.alias,
      profileImage: profileImage ?? this.profileImage,
      isActive: isActive ?? this.isActive,
      isVerified: isVerified ?? this.isVerified,
      basicInformation: basicInformation ?? this.basicInformation,
      ownerDetails: ownerDetails ?? this.ownerDetails,
      officeAddress: officeAddress ?? this.officeAddress,
      financialDetails: financialDetails ?? this.financialDetails,
      productionDetails: productionDetails ?? this.productionDetails,
      documents: documents ?? this.documents,
      declaration: declaration ?? this.declaration,
      fcmDeviceToken: fcmDeviceToken ?? this.fcmDeviceToken,
      myPrs: myPrs ?? this.myPrs,
    );
  }

  String get organizationName => basicInformation.organizationName.isNotEmpty
      ? basicInformation.organizationName
      : name;

  String get organizationLogo =>
      basicInformation.logo.isNotEmpty ? basicInformation.logo : profileImage;

  static Map<String, dynamic>? _asMap(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return null;
  }

  static List<String> _parseMyPrs(dynamic raw) {
    if (raw is! List) return const <String>[];
    return raw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }
}
