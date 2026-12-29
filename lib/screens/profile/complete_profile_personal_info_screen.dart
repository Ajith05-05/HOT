import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/providers/image_upload_provider.dart';
import 'package:house_of_talent/services/category_service.dart';
import 'package:house_of_talent/utils/category_utils.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:image_picker/image_picker.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/talent_profile_extended_data.dart';
import 'package:house_of_talent/screens/profile/complete_profile_business_info_screen.dart';
import 'package:house_of_talent/widgets/profile_gate_logout_button.dart';
import 'package:house_of_talent/data/india_locations.dart';
import 'package:house_of_talent/widgets/india_city_picker.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/social_platform_icon.dart';
import 'dart:convert';
import 'package:house_of_talent/utils/app_messenger.dart';

class CompleteProfilePersonalInfoScreen extends ConsumerStatefulWidget {
  final bool forceCompletionGate;

  const CompleteProfilePersonalInfoScreen({
    super.key,
    this.forceCompletionGate = false,
  });

  @override
  ConsumerState<CompleteProfilePersonalInfoScreen> createState() =>
      _CompleteProfilePersonalInfoScreenState();
}

class _CompleteProfilePersonalInfoScreenState
    extends ConsumerState<CompleteProfilePersonalInfoScreen> {
  static const double _tabletBreakpoint = 600;
  static const double _formMaxWidth = 760;
  static const Color _fieldFillColor = Color(0xFF2F3135);
  static const Color _fieldBorderColor = Color(0xFF3A3A3A);
  static const double _fieldRadius = 12;

  final TextEditingController _artistNameController = TextEditingController();
  final TextEditingController _aboutController = TextEditingController();
  final TextEditingController _yearsOfExperienceController =
      TextEditingController();
  String _selectedIndustry = '';

  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _notableWorkInputController =
      TextEditingController();
  final TextEditingController _awardInputController = TextEditingController();
  final TextEditingController _heightFeetController = TextEditingController();
  final TextEditingController _heightInchesController = TextEditingController();
  final TextEditingController _weightRangeController = TextEditingController();
  final TextEditingController _instagramUrlController = TextEditingController();
  final TextEditingController _youtubeUrlController = TextEditingController();
  final TextEditingController _twitterUrlController = TextEditingController();
  final TextEditingController _facebookUrlController = TextEditingController();
  final TextEditingController _imdbUrlController = TextEditingController();
  String _selectedState = '';
  String _selectedCity = '';
  List<String> _selectedLanguagesSpoken = [];
  List<String> _selectedPerformanceLanguages = [];

  String? _selectedGender;
  String _selectedEyeColor = '';
  String _selectedSkinTone = '';
  final List<String> _notableWorks = [];
  final List<String> _awards = [];
  bool _hasTattoo = false;
  Map<String, bool> _availabilities =
      Map<String, bool>.from(TalentProfileExtendedData.defaultAvailabilities);

  List<dynamic> _categories = [];
  List<Map<String, dynamic>> _allCategories = [];
  bool _isLoadingCategories = true;

  List<Map<String, dynamic>> _selectedCategories = [];

  List<XFile> _selectedImages = [];
  List<String> _networkImageUrls = [];
  final ImagePicker _picker = ImagePicker();

  bool _isTablet(double width) => width >= _tabletBreakpoint;

  double _padH(double width) => _isTablet(width) ? 32.0 : width * 0.04;

  double _labelFont(double width) => _isTablet(width) ? 14.0 : width * 0.038;

  double _bodyFont(double width) => _isTablet(width) ? 15.0 : width * 0.038;

  double _titleFont(double width) => _isTablet(width) ? 26.0 : width * 0.062;

  double _sectionFont(double width) => _isTablet(width) ? 17.0 : width * 0.045;

  double _fieldGapFor(double screenHeight) => screenHeight * 0.006;

  double _sectionGapFor(double screenHeight) => screenHeight * 0.01;

  double _fieldVPadFor(double screenHeight) => screenHeight * 0.012;

  BoxDecoration _fieldBoxDecoration() {
    return BoxDecoration(
      color: _fieldFillColor,
      borderRadius: BorderRadius.circular(_fieldRadius),
      border: Border.all(color: _fieldBorderColor),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required double screenWidth,
    required double screenHeight,
    String? counterText,
  }) {
    final radius = BorderRadius.circular(_fieldRadius);
    return InputDecoration(
      filled: true,
      fillColor: _fieldFillColor,
      hintText: hint,
      hintStyle: TextStyle(
        color: Colors.grey[500],
        fontSize: _bodyFont(screenWidth),
      ),
      counterText: counterText,
      contentPadding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.04,
        vertical: _fieldVPadFor(screenHeight),
      ),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: _fieldBorderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: _fieldBorderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: AppColors.notice.withOpacity(0.75)),
      ),
    );
  }

  bool _isLoadingImage = false;
  String profileImage = '';
  String _initialCustomerName = '';

  int get _portfolioImageCount =>
      _networkImageUrls.length + _selectedImages.length;

  String _resolvedProfileImageUrl() {
    if (profileImage.trim().isNotEmpty) return profileImage.trim();
    final fromProvider = ref.read(profileImageProvider)?.trim() ?? '';
    if (fromProvider.isNotEmpty) return fromProvider;
    return (HiveStorageService.getProfileImage() ?? '').trim();
  }

  Future<void> _pickAndUploadImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;

    setState(() => _isLoadingImage = true);

    try {
      HttpLogger.logEvent(
        'CompleteProfilePersonalInfo._pickAndUploadImage',
        'Picking and uploading profile avatar: ${image.path}',
      );
      final uploadedUrl = await ref
          .read(imageUploadProvider.notifier)
          .uploadSingleImage(File(image.path));

      if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
        HttpLogger.logEvent(
          'CompleteProfilePersonalInfo._pickAndUploadImage',
          'Avatar uploaded to AWS, saving to customer record: $uploadedUrl',
        );
        await HiveStorageService.saveProfileImage(uploadedUrl);
        final userId = HiveStorageService.getUserId();
        if (userId != null) {
          await UserServices.updateUserDetails(
            payload: {'profile_image': uploadedUrl},
            userId: userId,
          );
        }
        profileImage = uploadedUrl;
        ref.read(profileImageProvider.notifier).setImage(uploadedUrl);

        if (mounted) {
          AppMessenger.showSnackBar(
            context,
            const SnackBar(
              content: Text('Profile image updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else if (mounted) {
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Failed to upload image'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Error uploading profile image: $e');
      if (mounted) {
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Could not upload profile image. Please try again.',
                style: const TextStyle(color: Colors.white)),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingImage = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _initialCustomerName = HiveStorageService.getName()?.trim() ?? '';
    _fetchCategories();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final url = ref.read(profileImageProvider)?.trim() ?? '';
      if (mounted && url.isNotEmpty && profileImage.isEmpty) {
        setState(() => profileImage = url);
      }
    });
  }

  /// Updates customer `name` when artist name differs from last known value.
  Future<bool> _syncCustomerNameIfChanged() async {
    final newName = _artistNameController.text.trim();
    if (newName.isEmpty) return true;
    if (newName == _initialCustomerName.trim()) return true;

    final userId = HiveStorageService.getUserId();
    if (userId == null) return false;

    try {
      HttpLogger.logEvent(
        'CompleteProfilePersonalInfo._syncCustomerNameIfChanged',
        'Syncing changed customer name: "$newName" for userId: $userId',
      );
      final response = await UserServices.updateUserDetails(
        payload: {'name': newName},
        userId: userId,
      );
      final result = jsonDecode(response.body);
      if (result['success'] == 1) {
        await HiveStorageService.saveName(newName);
        _initialCustomerName = newName;
        HttpLogger.logEvent(
          'CompleteProfilePersonalInfo._syncCustomerNameIfChanged',
          'Customer name synced successfully to "$newName"',
        );
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _fetchProductData() async {
    try {
      final productId = await _resolveProductId();
      if (productId == null) {
        print('No product ID found, skipping data fetch');
        return;
      }

      final response = await TalentService.getTalentById(productId);
      final data = jsonDecode(response.body);

      if (data['success'] == 1 &&
          data['result'] != null &&
          data['result']['data'] != null) {
        final dynamic dataNode = data['result']['data'];
        final productData = dataNode is List
            ? (dataNode.isNotEmpty ? dataNode[0] : null)
            : dataNode;

        // final productData = {
        //   "name": "Aravindh seiju",
        //   "email": "aravindh@gmail.com",
        //   "phone_number": "6381872183",
        //   "status": "approved",
        //   "organization_id": 23,
        //   "is_active": true,
        //   "about":
        //       "Seiju took part in various cultural events and performed mimicry and hosted multiple events as emcee during his college years. After completing his studies, he moved to Chennai to pursue his career in cinema and television. During his initial days in Chennai, he struggled a lot along with his best friend Vishnu while pursuing their career in cinema by attending auditions in various channels and was rejected then.",
        //   "age": 0,
        //   "assets": [
        //     {
        //       "image_source":
        //           "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192176899%20-%201000236434.jpg",
        //       "image_width": 0,
        //       "image_height": 0
        //     },
        //     {
        //       "image_source":
        //           "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192177522%20-%201000236433.jpg",
        //       "image_width": 0,
        //       "image_height": 0
        //     },
        //     {
        //       "image_source":
        //           "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192178224%20-%201000236432.jpg",
        //       "image_width": 0,
        //       "image_height": 0
        //     }
        //   ],
        //   "available_events": [
        //     {
        //       "id": 1,
        //       "name": "Shop Opening",
        //       "details": {
        //         "price": 80000,
        //         "negotiable": false,
        //         "along_mutilple_celebrity": false,
        //         "selfie_in_photobooth": false
        //       }
        //     }
        //   ],
        //   "business_contacts": {
        //     "name": "Seiju",
        //     "phone_number": "9876543210",
        //     "email_id": "seiju@gmail.com"
        //   },
        //   "categories": [
        //     {"id": 54, "categories": "Flim Actor", "path": "/Flim Actor"}
        //   ],
        //   "govt_id_front_url":
        //       "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192247757%20-%201000236433.jpg",
        //   "govt_id_type": "Pan Card",
        //   "industry_experiences": "5",
        //   "modified_by": 17,
        //   "product_type": " ",
        //   "profile_image":
        //       "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192176899%20-%201000236434.jpg",
        //   "sku": "Aravindhseiju_SKU",
        //   "pr_manage_events": true,
        //   "categorynames": [
        //     {"name": "Flim Actor"},
        //     {"name": "MC"},
        //     {"name": "Music"}
        //   ],
        //   "parentcategories": [
        //     {"name": "Flim Actor"},
        //     {"name": "MC"},
        //     {"name": "Music"}
        //   ],
        //   "search": [
        //     {"name": "Aravindhseiju_SKU", "type": "SKU"},
        //     {"name": "Aravindh seiju", "type": "Product Name"},
        //     {"name": "Flim Actor", "type": "Category", "name1": "Flim Actor"},
        //     {"name": "MC", "type": "Category", "name1": "MC"},
        //     {"name": "Music", "type": "Category", "name1": "Music"}
        //   ],
        //   "weight_range": "72",
        //   "govt_id_back_url": "",
        //   "gender": "Male",
        //   "industry": "Tamil",
        //   "date_of_birth": "1995-01-01",
        //   "category": ["Flim Actor"],
        //   "notable_works": [
        //     "Ayyanar Thunai",
        //     "Kana Kaanum Kaalangal",
        //     "Black Sheep"
        //   ],
        //   "awards": ["Find of the year - Male (2025)"],
        //   "height": "5'9",
        //   "weight": "80",
        //   "eye_color": "Black",
        //   "tattoo": false,
        //   "skin_tone": "Wheatish",
        //   "city": "Chennai",
        //   "language_spoken": ["English", "Hindi", "Malayalam", "Telugu"],
        //   "performance_language": ["English", "Hindi", "Tamil"],
        //   "availabilities": {
        //     "photoshoots": true,
        //     "ramp_show": false,
        //     "tv_commercials": true,
        //     "music_videos": true,
        //     "feature_films": true,
        //     "tv_shows": true,
        //     "web_series": true,
        //     "outstation": true,
        //     "international": true,
        //     "stay_food_travel": true
        //   }
        // };

        if (productData != null) {
          final productMap = Map<String, dynamic>.from(productData as Map);
          setState(() {
            // Map categories from categories field - match with available categories
            if (productMap['categories'] != null &&
                productMap['categories'] is List) {
              final categoriesList = productMap['categories'] as List;
              _selectedCategories = [];

              for (var productCat in categoriesList) {
                final catId = productCat['id'];
                final catName = CategoryUtils.toTitleCaseCategory(
                  (productCat['categories'] ?? productCat['name'] ?? '')
                      .toString(),
                );
                if (catName.isEmpty) continue;

                // Try to find matching category in _allCategories by ID or name
                final matchingCat = _allCategories.firstWhere(
                  (cat) =>
                      cat['id'] == catId ||
                      CategoryUtils.toTitleCaseCategory(
                            (cat['name'] ?? '').toString(),
                          ).toLowerCase() ==
                          catName.toLowerCase(),
                  orElse: () => {
                    'id': catId ?? 0,
                    'name': catName,
                    'path': productCat['path'] ?? '/$catName',
                  },
                );

                // Only add if not already selected (by name)
                final matchName = CategoryUtils.toTitleCaseCategory(
                  (matchingCat['name'] ?? '').toString(),
                );
                if (!_selectedCategories.any(
                  (c) =>
                      CategoryUtils.toTitleCaseCategory(
                        (c['name'] ?? '').toString(),
                      ).toLowerCase() ==
                      matchName.toLowerCase(),
                )) {
                  _selectedCategories.add({
                    ...matchingCat,
                    'name': matchName,
                  });
                }
              }
            }

            // Also hydrate from string category list when categories[] was empty.
            if (_selectedCategories.isEmpty && productMap['category'] is List) {
              for (final raw in productMap['category'] as List) {
                final catName =
                    CategoryUtils.toTitleCaseCategory(raw.toString());
                if (catName.isEmpty) continue;
                if (_selectedCategories.any(
                  (c) =>
                      CategoryUtils.toTitleCaseCategory(
                        (c['name'] ?? '').toString(),
                      ).toLowerCase() ==
                      catName.toLowerCase(),
                )) {
                  continue;
                }
                final matchingCat = _allCategories.firstWhere(
                  (cat) =>
                      CategoryUtils.toTitleCaseCategory(
                        (cat['name'] ?? '').toString(),
                      ).toLowerCase() ==
                      catName.toLowerCase(),
                  orElse: () => {
                    'id': 0,
                    'name': catName,
                    'path': '/$catName',
                  },
                );
                _selectedCategories.add({
                  ...matchingCat,
                  'name': catName,
                });
              }
            }

            final extended =
                TalentProfileExtendedData.fromProductJson(productMap);
            _artistNameController.text = extended.artistName;
            final loadedName = extended.artistName.trim();
            _initialCustomerName = loadedName.isNotEmpty
                ? loadedName
                : (HiveStorageService.getName()?.trim() ?? '');
            _aboutController.text = extended.about;
            if (extended.yearsOfExperience > 0) {
              _yearsOfExperienceController.text =
                  extended.yearsOfExperience.toString();
            }
            _selectedIndustry = extended.industry;
            _dobController.text = extended.dateOfBirth;
            _notableWorks
              ..clear()
              ..addAll(extended.notableWorks);
            _awards
              ..clear()
              ..addAll(extended.awards);
            final heightParts =
                TalentProfileExtendedData.parseHeightParts(extended.height);
            _heightFeetController.text = heightParts.feet;
            _heightInchesController.text = heightParts.inches;
            _weightRangeController.text = extended.weightRange;
            _selectedEyeColor = extended.eyeColor;
            _selectedSkinTone = extended.skinTone;
            _selectedCity = extended.city;
            _selectedState = extended.state.trim().isNotEmpty
                ? extended.state
                : (IndiaLocations.stateForCity(_selectedCity) ?? '');
            _selectedLanguagesSpoken =
                List<String>.from(extended.languageSpoken);
            _selectedPerformanceLanguages =
                List<String>.from(extended.performanceLanguage);
            _instagramUrlController.text = extended.instagramUrl;
            _youtubeUrlController.text = extended.youtubeUrl;
            _twitterUrlController.text = extended.twitterUrl;
            _facebookUrlController.text = extended.facebookUrl;
            _imdbUrlController.text = extended.imdbUrl;
            var gender = extended.gender.trim();
            if (gender == 'Other') gender = 'Non-binary';
            _selectedGender = gender.isEmpty ? null : gender;

            if (extended.category.isNotEmpty && _selectedCategories.isEmpty) {
              for (final name in extended.category) {
                final matchingCat = _allCategories.firstWhere(
                  (cat) =>
                      (cat['name'] as String).toLowerCase() ==
                      name.toLowerCase(),
                  orElse: () => {
                    'id': 0,
                    'name': name,
                    'path': '/$name',
                  },
                );
                if (!_selectedCategories
                    .any((c) => c['name'] == matchingCat['name'])) {
                  _selectedCategories.add(matchingCat);
                }
              }
            }
            profileImage = productMap['profile_image'] ?? '';

            _hasTattoo = extended.tattoo;
            _availabilities = Map<String, bool>.from(extended.availabilities);

            // Map images from assets array - store as network URLs
            if (productMap['assets'] != null && productMap['assets'] is List) {
              final assetsList = productMap['assets'] as List;
              _networkImageUrls = assetsList
                  .where((asset) => asset['image_source'] != null)
                  .map((asset) => asset['image_source'].toString())
                  .toList();
            }
          });
        }
      }
    } catch (e) {
      print('Error fetching product data: $e');
    }
  }

  Future<int?> _resolveProductId() async {
    final savedProductId = HiveStorageService.getProductId();
    if (savedProductId != null) return savedProductId;

    final currentUserId = HiveStorageService.getUserId();
    if (currentUserId == null) return null;

    try {
      final response = await TalentService.getTalents();
      final data = jsonDecode(response.body);
      final rawTalents = data['result']?['data'];
      if (rawTalents is! List) return null;

      for (final item in rawTalents) {
        if (item is! Map) continue;
        final talent = Map<String, dynamic>.from(item);
        final customerIdRaw = talent['customer_id'];
        final customerId = customerIdRaw is int
            ? customerIdRaw
            : int.tryParse(customerIdRaw?.toString() ?? '');
        if (customerId == currentUserId) {
          final productIdRaw = talent['id'];
          final resolvedProductId = productIdRaw is int
              ? productIdRaw
              : int.tryParse(productIdRaw?.toString() ?? '');
          if (resolvedProductId != null && resolvedProductId > 0) {
            await HiveStorageService.saveProductId(resolvedProductId);
            return resolvedProductId;
          }
        }
      }
    } catch (e) {
      print('Error resolving product ID from talents list: $e');
    }

    return null;
  }

  Future<void> _fetchCategories() async {
    try {
      final response = await CategoryService.getCategories();
      final data = jsonDecode(response.body);
      if (!mounted) return;
      setState(() {
        _allCategories = CategoryService.mapsFromGetAllBody(data);
        _categories = _allCategories;
        _isLoadingCategories = false;
      });
      _fetchProductData();
    } catch (e) {
      setState(() {
        _isLoadingCategories = false;
      });
      if (mounted) {
        print('err getting cate $e');
        AppMessenger.showSnackBar(
          context,
          const SnackBar(content: Text('Failed to load categories')),
        );
      }
      _fetchProductData();
    }
  }

  void _showCategoriesMultiPicker() {
    final tempNames = <String>{
      for (final c in _selectedCategories)
        CategoryUtils.toTitleCaseCategory((c['name'] ?? '').toString()),
    }..removeWhere((s) => s.isEmpty);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1D1D1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      builder: (ctx) {
        return _CategoryMultiPickerSheet(
          allCategories: _allCategories,
          initialSelectedNames: tempNames,
          isLoading: _isLoadingCategories,
          onAddCategory: (title) {
            final nextId = _allCategories.isEmpty
                ? 1
                : (_allCategories
                        .map((c) => (c['id'] as num?)?.toInt() ?? 0)
                        .fold<int>(0, (a, b) => a > b ? a : b) +
                    1);
            final map = <String, dynamic>{
              'id': nextId,
              'name': title,
              'path': '/$title',
            };
            setState(() {
              _allCategories = [..._allCategories, map];
            });
            return map;
          },
          onApply: (selectedNames) {
            setState(() {
              _selectedCategories = _allCategories
                  .where((c) {
                    final n = CategoryUtils.toTitleCaseCategory(
                      (c['name'] ?? '').toString(),
                    );
                    return selectedNames.contains(n);
                  })
                  .map((c) => Map<String, dynamic>.from(c))
                  .toList();
              for (final name in selectedNames) {
                final exists = _selectedCategories.any(
                  (c) =>
                      CategoryUtils.toTitleCaseCategory(
                        (c['name'] ?? '').toString(),
                      ) ==
                      name,
                );
                if (!exists) {
                  _selectedCategories.add({
                    'id': 0,
                    'name': name,
                    'path': '/$name',
                  });
                }
              }
            });
          },
        );
      },
    );
  }

  Future<void> _pickImages() async {
    try {
      final pickedFiles = await _picker.pickMultiImage();
      if (pickedFiles.isEmpty) return;

      setState(() {
        _selectedImages.addAll(pickedFiles);
      });
    } catch (e) {
      print('Error picking images: $e');
    }
  }

  void _removeImage(int index) {
    setState(() {
      if (index < _networkImageUrls.length) {
        _networkImageUrls.removeAt(index);
      } else {
        _selectedImages.removeAt(index - _networkImageUrls.length);
      }
    });
  }

  Widget _buildImageTile(int index, double imageSize, double screenWidth) {
    final isNetworkImage = index < _networkImageUrls.length;

    if (isNetworkImage) {
      return _buildImagePreview(index, imageSize, screenWidth);
    }

    final localIndex = index - _networkImageUrls.length;
    return LongPressDraggable<int>(
      key: ValueKey(_selectedImages[localIndex].path),
      data: index,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        color: Colors.transparent,
        child: _buildImagePreview(
          index,
          imageSize,
          screenWidth,
          includeControls: false,
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.4,
        child: _buildImagePreview(index, imageSize, screenWidth),
      ),
      child: DragTarget<int>(
        onWillAccept: (fromIndex) =>
            fromIndex != null &&
            fromIndex != index &&
            fromIndex >= _networkImageUrls.length,
        onAccept: (fromIndex) {
          if (fromIndex == index) return;
          if (fromIndex < _networkImageUrls.length ||
              index < _networkImageUrls.length) {
            return;
          }

          setState(() {
            final fromLocalIndex = fromIndex - _networkImageUrls.length;
            final toLocalIndex = index - _networkImageUrls.length;
            final draggedImage = _selectedImages.removeAt(fromLocalIndex);
            int insertIndex =
                fromLocalIndex < toLocalIndex ? toLocalIndex - 1 : toLocalIndex;
            if (insertIndex < 0) insertIndex = 0;
            if (insertIndex > _selectedImages.length) {
              insertIndex = _selectedImages.length;
            }
            _selectedImages.insert(insertIndex, draggedImage);
          });
        },
        builder: (context, candidateData, rejectedData) {
          return Stack(
            children: [
              _buildImagePreview(index, imageSize, screenWidth),
              if (candidateData.isNotEmpty)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAddImageTile({
    required double imageSize,
    required double screenWidth,
    required double screenHeight,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: imageSize,
        height: imageSize,
        child: Container(
          decoration: BoxDecoration(
            color: _fieldFillColor,
            borderRadius: BorderRadius.circular(_fieldRadius),
            border: Border.all(color: _fieldBorderColor),
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.file_upload_outlined,
                  color: Colors.grey[400],
                  size: screenWidth * 0.08,
                ),
                SizedBox(height: screenHeight * 0.008),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey[400],
                      fontSize: screenWidth * 0.032,
                    ),
                    textScaleFactor: 1.0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImagePreview(
    int index,
    double imageSize,
    double screenWidth, {
    bool includeControls = true,
  }) {
    final isNetworkImage = index < _networkImageUrls.length;
    final borderRadius = BorderRadius.circular(18);

    return SizedBox(
      width: imageSize,
      height: imageSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(borderRadius: borderRadius),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: isNetworkImage
                    ? Image.network(
                        _networkImageUrls[index],
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return _imagePlaceholder(
                              screenWidth, Icons.broken_image);
                        },
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            color: Colors.grey[800],
                            child: Center(
                              child: GradientCircularProgressIndicator(
                                  value: loadingProgress.expectedTotalBytes !=
                                          null
                                      ? loadingProgress.cumulativeBytesLoaded /
                                          loadingProgress.expectedTotalBytes!
                                      : null),
                            ),
                          );
                        },
                      )
                    : Image.file(
                        File(_selectedImages[index - _networkImageUrls.length]
                            .path),
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return _imagePlaceholder(
                              screenWidth, Icons.broken_image);
                        },
                      ),
              ),
            ),
          ),
          if (includeControls) ...[
            Positioned(
              top: 8,
              right: 8,
              child: GestureDetector(
                onTap: () => _removeImage(index),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  padding: EdgeInsets.all(screenWidth * 0.015),
                  child: Icon(
                    Icons.close,
                    color: Colors.white,
                    size: screenWidth * 0.04,
                  ),
                ),
              ),
            ),
            if (!isNetworkImage)
              Positioned(
                bottom: 8,
                right: 8,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: EdgeInsets.all(screenWidth * 0.015),
                  child: const Icon(
                    Icons.drag_indicator,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _imagePlaceholder(double screenWidth, IconData icon) {
    return Container(
      color: Colors.grey[800],
      child: Icon(
        icon,
        color: Colors.grey[600],
        size: screenWidth * 0.1,
      ),
    );
  }

  TalentProfileExtendedData _buildExtendedData() {
    final years = int.tryParse(_yearsOfExperienceController.text.trim()) ?? 0;
    final categoryNames = _selectedCategories
        .map((c) => (c['name'] ?? '').toString().trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    final payload = TalentProfileExtendedData(
      artistName: _artistNameController.text.trim(),
      about: _aboutController.text.trim(),
      gender: _selectedGender ?? '',
      yearsOfExperience: years,
      industry: _selectedIndustry.trim(),
      dateOfBirth: _dobController.text.trim(),
      category: categoryNames,
      notableWorks: List<String>.from(_notableWorks),
      awards: List<String>.from(_awards),
      height: TalentProfileExtendedData.formatHeightPayload(
        _heightFeetController.text,
        _heightInchesController.text,
      ),
      weightRange: TalentProfileExtendedData.normalizeWeightRangeForPayload(
        _weightRangeController.text,
      ),
      eyeColor: _selectedEyeColor,
      tattoo: _hasTattoo,
      skinTone: _selectedSkinTone,
      state: _selectedState.trim(),
      city: _selectedCity.trim(),
      languageSpoken: List<String>.from(_selectedLanguagesSpoken),
      performanceLanguage: List<String>.from(_selectedPerformanceLanguages),
      availabilities: Map<String, bool>.from(_availabilities),
      instagramUrl: TalentProfileExtendedData.normalizeSocialUrl(
        _instagramUrlController.text,
      ),
      youtubeUrl: TalentProfileExtendedData.normalizeSocialUrl(
        _youtubeUrlController.text,
      ),
      twitterUrl: TalentProfileExtendedData.normalizeSocialUrl(
        _twitterUrlController.text,
      ),
      facebookUrl: TalentProfileExtendedData.normalizeSocialUrl(
        _facebookUrlController.text,
      ),
      imdbUrl: TalentProfileExtendedData.normalizeSocialUrl(
        _imdbUrlController.text,
      ),
    );
    return payload;
  }

  String? _firstInvalidSocialLinkMessage() {
    final checks = <(String?, String)>[
      (
        TalentProfileExtendedData.validateInstagramUrl(
          _instagramUrlController.text,
        ),
        'Instagram',
      ),
      (
        TalentProfileExtendedData.validateYoutubeUrl(
            _youtubeUrlController.text),
        'YouTube',
      ),
      (
        TalentProfileExtendedData.validateTwitterUrl(
            _twitterUrlController.text),
        'Twitter / X',
      ),
      (
        TalentProfileExtendedData.validateFacebookUrl(
          _facebookUrlController.text,
        ),
        'Facebook',
      ),
      (
        TalentProfileExtendedData.validateImdbUrl(
          _imdbUrlController.text,
        ),
        'IMDb',
      ),
    ];
    for (final check in checks) {
      if (check.$1 != null) return check.$1;
    }
    return null;
  }

  Future<void> _selectDateOfBirth() async {
    DateTime initial = DateTime(1996, 1, 27);
    final text = _dobController.text.trim();
    if (text.isNotEmpty) {
      try {
        initial = DateTime.parse(text);
      } catch (_) {
        final parts = text.split(RegExp(r'[./-]'));
        if (parts.length == 3) {
          final d = int.tryParse(parts[0]) ?? 1;
          final m = int.tryParse(parts[1]) ?? 1;
          final y = int.tryParse(parts[2]) ?? 1996;
          initial = DateTime(y, m, d);
        }
      }
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.rainbowAccent,
              onPrimary: Colors.white,
              surface: Color(0xFF1A1F3A),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _dobController.text =
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _showOptionPicker({
    required String title,
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelected,
    bool useEyeIcon = false,
    bool showTrailingIcon = true,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1D1D1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              ...options.map((opt) {
                final isActive = opt == selected;
                final accent = TalentProfileExtendedData.optionAccentColor(opt);
                final icon = useEyeIcon ? Icons.remove_red_eye : Icons.face;
                return ListTile(
                  title: Text(
                    opt,
                    style: TextStyle(
                      color: isActive ? AppColors.notice : Colors.white,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                  // trailing: showTrailingIcon ? Icon(icon, color: accent) : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    onSelected(opt);
                  },
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _showLanguagesMultiPicker({
    required String title,
    required List<String> options,
    required List<String> initialSelection,
    required ValueChanged<List<String>> onApply,
  }) {
    final tempSelection = Set<String>.from(initialSelection);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1D1D1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final size = MediaQuery.of(context).size;
            final screenWidth = size.width;
            final screenHeight = size.height;
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.all(screenWidth * 0.05),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.045,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.015),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: options.map((language) {
                            final isSelected = tempSelection.contains(language);
                            return SelectableChip(
                              label: language,
                              isSelected: isSelected,
                              onTap: () {
                                setModalState(() {
                                  if (isSelected) {
                                    tempSelection.remove(language);
                                  } else {
                                    tempSelection.add(language);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.02),
                    SizedBox(
                      width: double.infinity,
                      child: GradientButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          onApply(tempSelection.toList()..sort());
                        },
                        borderRadius: 24,
                        child: const Text(
                          'Apply',
                          style: TextStyle(color: Color(0xFF131313)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _multiSelectChipsField({
    required String label,
    required List<String> selected,
    required String hint,
    required VoidCallback onTap,
    required double screenWidth,
    required double screenHeight,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(label, screenWidth),
        SizedBox(height: screenHeight * 0.01),
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: screenWidth * 0.04,
              vertical: _fieldVPadFor(screenHeight),
            ),
            decoration: _fieldBoxDecoration(),
            child: Row(
              children: [
                Expanded(
                  child: selected.isEmpty
                      ? Text(
                          hint,
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: _bodyFont(screenWidth),
                          ),
                        )
                      : Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: selected
                              .map(
                                (language) => SelectableChip(
                                  label: language,
                                  isSelected: true,
                                  onTap: onTap,
                                ),
                              )
                              .toList(),
                        ),
                ),
                Icon(
                  Icons.keyboard_arrow_down,
                  color: Colors.white,
                  size: screenWidth * 0.06,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _addNotableWork() {
    final value = _notableWorkInputController.text.trim();
    if (value.isEmpty) return;
    setState(() {
      _notableWorks.add(value);
      _notableWorkInputController.clear();
    });
  }

  void _removeNotableWork(String value) {
    setState(() => _notableWorks.remove(value));
  }

  void _addAward() {
    final value = _awardInputController.text.trim();
    if (value.isEmpty) return;
    setState(() {
      _awards.add(value);
      _awardInputController.clear();
    });
  }

  void _removeAward(String value) {
    setState(() => _awards.remove(value));
  }

  Future<void> _onNext() async {
    // Validation
    if (_artistNameController.text.trim().isEmpty) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(content: Text('Please enter artist name')),
      );
      return;
    }

    if (_selectedCategories.isEmpty) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(content: Text('Please select at least one category')),
      );
      return;
    }

    final experienceText = _yearsOfExperienceController.text.trim();
    final experienceValue = int.tryParse(experienceText);

    if (experienceValue == null || experienceValue <= 0) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(content: Text('Please enter your years of experience')),
      );
      return;
    }

    if (_selectedGender == null || _selectedGender!.isEmpty) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(content: Text('Please select gender')),
      );
      return;
    }

    if (_aboutController.text.trim().isEmpty) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(content: Text('Please tell us about yourself')),
      );
      return;
    }

    if (_portfolioImageCount < 2) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(content: Text('Please upload at least two images')),
      );
      return;
    }

    if (_selectedState.trim().isEmpty) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(content: Text('Please select your state')),
      );
      return;
    }

    if (_selectedCity.trim().isEmpty) {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(content: Text('Please select your city')),
      );
      return;
    }

    final socialError = _firstInvalidSocialLinkMessage();
    if (socialError != null) {
      AppMessenger.showSnackBar(
        context,
        SnackBar(
          content:
              Text(socialError, style: const TextStyle(color: Colors.white)),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: GradientCircularProgressIndicator(),
      ),
    );

    final nameSynced = await _syncCustomerNameIfChanged();
    if (!nameSynced) {
      if (mounted) Navigator.pop(context);
      if (mounted) {
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Failed to update your name. Please try again.',
                style: const TextStyle(color: Colors.white)),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final profileUrl = _resolvedProfileImageUrl();
    final uploadedUrls = <String>[..._networkImageUrls];

    for (final selectedImage in _selectedImages) {
      HttpLogger.logEvent(
        'CompleteProfilePersonalInfo._onNext',
        'Uploading portfolio image: ${selectedImage.path}',
      );
      final url = await ref
          .read(imageUploadProvider.notifier)
          .uploadSingleImage(File(selectedImage.path));
      if (url != null) {
        uploadedUrls.add(url);
      }
    }

    if (mounted) Navigator.pop(context);

    HttpLogger.logEvent(
      'CompleteProfilePersonalInfo._onNext',
      'Completed portfolio images upload, total: ${uploadedUrls.length}',
    );

    if (uploadedUrls.length < _networkImageUrls.length) {
      if (mounted) {
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
              content: Text('Failed to process images. Please try again.')),
        );
      }
      return;
    }

    // Format categories for API: {id, categories: name, path}
    final formattedCategories = _selectedCategories
        .map((cat) {
          final name = CategoryUtils.toTitleCaseCategory(
            (cat['name'] ?? '').toString(),
          );
          return {
            'id': cat['id'] ?? 0,
            'categories': name,
            'path': (cat['path'] ?? '/$name').toString(),
          };
        })
        .where((c) => (c['categories'] as String).isNotEmpty)
        .toList();

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CompleteProfileBusinessInfoScreen(
            selectedCategories: formattedCategories,
            yearsOfExperience: experienceValue,
            aboutText: _aboutController.text.trim(),
            imageUrls: uploadedUrls,
            profileImageUrl: profileUrl,
            extendedProfile: _buildExtendedData(),
            forceCompletionGate: widget.forceCompletionGate,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _artistNameController.dispose();
    _aboutController.dispose();
    _yearsOfExperienceController.dispose();
    _dobController.dispose();
    _notableWorkInputController.dispose();
    _awardInputController.dispose();
    _heightFeetController.dispose();
    _heightInchesController.dispose();
    _weightRangeController.dispose();
    _instagramUrlController.dispose();
    _youtubeUrlController.dispose();
    _twitterUrlController.dispose();
    _facebookUrlController.dispose();
    _imdbUrlController.dispose();
    super.dispose();
  }

  Widget _socialPlatformFields({
    required String label,
    required String iconAsset,
    required TextEditingController urlController,
    required String urlHint,
    required double screenWidth,
    required double screenHeight,
    required double fieldGap,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 1,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SocialPlatformIcon(
                assetPath: iconAsset,
                size: 36,
                borderRadius: SocialPlatformAssets.defaultRadius,
              ),
            ],
          ),
        ),
        SizedBox(width: screenHeight * 0.008),
        Expanded(
          flex: 7,
          child: _textField(
            controller: urlController,
            hint: urlHint,
            screenWidth: screenWidth,
            screenHeight: screenHeight,
            keyboardType: TextInputType.url,
          ),
        ),
        SizedBox(width: fieldGap),
      ],
    );
  }

  Widget _fieldLabel(String text, double screenWidth) {
    return Text(
      text,
      style: TextStyle(
        color: Colors.grey[300],
        fontSize: _labelFont(screenWidth),
      ),
      textScaleFactor: 1.0,
    );
  }

  Widget _formFieldColumn({
    required List<Widget> children,
    required double gap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          children[i],
        ],
      ],
    );
  }

  Widget _responsiveFormRow({
    required bool isTablet,
    required double gap,
    required List<Widget> columns,
  }) {
    if (!isTablet || columns.length < 2) {
      return _formFieldColumn(children: columns, gap: gap);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < columns.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(child: columns[i]),
        ],
      ],
    );
  }

  Widget _wrappingFormRow({
    required double gap,
    required List<Widget> fields,
    double minFieldWidth = 150,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final sideBySide = maxWidth >= (minFieldWidth * 2) + gap;
        final itemWidth = sideBySide ? (maxWidth - gap) / 2 : maxWidth;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: fields
              .map((field) => SizedBox(width: itemWidth, child: field))
              .toList(growable: false),
        );
      },
    );
  }

  Widget _heightFeetInchesFields(double screenWidth, double screenHeight) {
    InputDecoration decoration(String hint) => _inputDecoration(
          hint: hint,
          screenWidth: screenWidth,
          screenHeight: screenHeight,
          counterText: '',
        );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _fieldLabel('Feet', screenWidth),
              SizedBox(height: screenHeight * 0.01),
              TextField(
                controller: _heightFeetController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: TextStyle(
                  color: Colors.white,
                  fontSize: _bodyFont(screenWidth),
                ),
                decoration: decoration('eg: 5'),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: screenWidth * 0.01,
            vertical: _fieldVPadFor(screenHeight),
          ),
          child: Text(
            "-",
            style: TextStyle(
              color: Colors.white,
              fontSize: _bodyFont(screenWidth) * 1.1,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _fieldLabel('Inches', screenWidth),
              SizedBox(height: screenHeight * 0.01),
              TextField(
                controller: _heightInchesController,
                keyboardType: TextInputType.number,
                maxLength: 2,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: TextStyle(
                  color: Colors.white,
                  fontSize: _bodyFont(screenWidth),
                ),
                decoration: decoration('eg: 9'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _yearsExperienceField(double screenWidth, double screenHeight) {
    return TextField(
      controller: _yearsOfExperienceController,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: TextStyle(color: Colors.white, fontSize: _bodyFont(screenWidth)),
      decoration: _inputDecoration(
        hint: 'Enter years of experience',
        screenWidth: screenWidth,
        screenHeight: screenHeight,
      ),
    );
  }

  Widget _availabilitiesSection(double screenWidth, bool isTablet) {
    const items = <MapEntry<String, String>>[
      MapEntry('photoshoots', 'Photoshoots'),
      MapEntry('ramp_show', 'Ramp show'),
      MapEntry('tv_commercials', 'TV commercials'),
      MapEntry('music_videos', 'Music videos'),
      MapEntry('feature_films', 'Feature films'),
      MapEntry('tv_shows', 'TV shows'),
      MapEntry('web_series', 'Web series'),
      MapEntry('outstation', 'Outstation'),
      MapEntry('international', 'International'),
      MapEntry('stay_food_travel', 'Stay, food, travel'),
    ];

    if (!isTablet) {
      return Column(
        children: items
            .map((e) => _availabilitySwitch(e.value, e.key, screenWidth))
            .toList(),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 16) / 2;
        return Wrap(
          spacing: 16,
          runSpacing: 0,
          children: items
              .map(
                (e) => SizedBox(
                  width: itemWidth,
                  child: _availabilitySwitch(e.value, e.key, screenWidth),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _textField(
      {required TextEditingController controller,
      required String hint,
      required double screenWidth,
      required double screenHeight,
      TextInputType keyboardType = TextInputType.text,
      int maxLines = 1,
      bool check = false,
      List<TextInputFormatter>? inputFormatters}) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      inputFormatters: inputFormatters,
      onChanged: (value) => check ? setState(() {}) : null,
      style: TextStyle(color: Colors.white, fontSize: _bodyFont(screenWidth)),
      decoration: _inputDecoration(
        hint: hint,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
      ),
    );
  }

  Widget _genderDropdown(double screenWidth, double screenHeight) {
    return _optionDropdown(
      label: '',
      value: _selectedGender ?? '',
      hint: 'Select gender',
      screenWidth: screenWidth,
      screenHeight: screenHeight,
      showLabel: false,
      onTap: () => _showOptionPicker(
        title: 'Gender',
        showTrailingIcon: false,
        options: TalentProfileExtendedData.genderOptions,
        selected: _selectedGender ?? '',
        onSelected: (v) => setState(() => _selectedGender = v),
      ),
    );
  }

  Widget _optionDropdown({
    required String label,
    required String value,
    required String hint,
    VoidCallback? onTap,
    required double screenWidth,
    required double screenHeight,
    bool showLabel = true,
    bool showTrailingIcon = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showLabel && label.isNotEmpty) ...[
          _fieldLabel(label, screenWidth),
          SizedBox(height: screenHeight * 0.01),
        ],
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: screenWidth * 0.04,
              vertical: _fieldVPadFor(screenHeight),
            ),
            decoration: _fieldBoxDecoration(),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value.isEmpty ? hint : value,
                    style: TextStyle(
                      color: value.isEmpty ? Colors.grey[500] : Colors.white,
                      fontSize: _bodyFont(screenWidth),
                    ),
                  ),
                ),
                if (showTrailingIcon)
                  Icon(
                    Icons.keyboard_arrow_down,
                    color: Colors.white,
                    size: screenWidth * 0.06,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _stringListSection({
    required String label,
    required TextEditingController inputController,
    required List<String> items,
    required String hint,
    required VoidCallback onAdd,
    required void Function(String value) onRemove,
    required double screenWidth,
    required double screenHeight,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(label, screenWidth),
        SizedBox(height: screenHeight * 0.01),
        Row(
          children: [
            Expanded(
              child: _textField(
                check: true,
                controller: inputController,
                hint: hint,
                screenWidth: screenWidth,
                screenHeight: screenHeight,
              ),
            ),
            if (inputController.text.isNotEmpty)
              IconButton(
                onPressed: onAdd,
                icon: Icon(
                  Icons.add_circle,
                  color: AppColors.notice,
                  size: screenWidth * 0.09,
                ),
              ),
          ],
        ),
        if (items.isNotEmpty) ...[
          SizedBox(height: screenHeight * 0.01),
          Wrap(
            spacing: screenWidth * 0.02,
            runSpacing: screenHeight * 0.00,
            children: items.map((item) {
              return Chip(
                label: Text(
                  item,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: _isTablet(screenWidth) ? 13 : screenWidth * 0.032,
                  ),
                ),
                backgroundColor: AppColors.rainbowAccent,
                deleteIcon:
                    const Icon(Icons.close, color: Colors.white, size: 18),
                onDeleted: () => onRemove(item),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _yesNoSelector({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
    required double screenWidth,
    required double screenHeight,
  }) {
    final isTablet = _isTablet(screenWidth);
    final buttonWidth = isTablet ? 96.0 : (screenWidth * 0.2).clamp(64.0, 88.0);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: screenHeight * 0.004),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey[300],
                fontSize: _labelFont(screenWidth),
              ),
            ),
          ),
          _yesNoOption(
            text: 'Yes',
            selected: value,
            width: buttonWidth,
            screenHeight: screenHeight,
            screenWidth: screenWidth,
            onTap: () {
              if (!value) onChanged(true);
            },
          ),
          SizedBox(width: screenWidth * 0.02),
          _yesNoOption(
            text: 'No',
            selected: !value,
            width: buttonWidth,
            screenHeight: screenHeight,
            screenWidth: screenWidth,
            onTap: () {
              if (value) onChanged(false);
            },
          ),
        ],
      ),
    );
  }

  Widget _yesNoOption({
    required String text,
    required bool selected,
    required double width,
    required double screenWidth,
    required double screenHeight,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(_fieldRadius),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: width,
          padding: EdgeInsets.symmetric(vertical: screenHeight * 0.012),
          decoration: BoxDecoration(
            color: selected ? AppColors.rainbowAccent : _fieldFillColor,
            borderRadius: BorderRadius.circular(_fieldRadius),
            border: Border.all(
              color: selected ? AppColors.rainbowAccent : _fieldBorderColor,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            text,
            style: TextStyle(
              color: Colors.white,
              fontSize: _bodyFont(screenWidth) * 0.92,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _availabilitySwitch(
    String label,
    String key,
    double screenWidth,
  ) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        label,
        style: TextStyle(
            color: Colors.grey[300], fontSize: _labelFont(screenWidth)),
      ),
      value: _availabilities[key] ?? false,
      activeThumbColor: AppColors.rainbowAccent,
      onChanged: (v) {
        setState(() => _availabilities[key] = v);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = _isTablet(screenWidth);
    final horizontalPad = _padH(screenWidth);
    final fieldGap = _fieldGapFor(screenHeight);
    final sectionGap = _sectionGapFor(screenHeight);
    final portfolioThumbSize =
        isTablet ? 112.0 : (screenWidth * 0.24).clamp(84.0, 112.0);
    final dpHeight = isTablet ? 112.0 : 80.0;
    final displayProfileUrl = _resolvedProfileImageUrl();

    final screen = Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: AppColors.screenScaffoldGradient,
          ),
          child: SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPad,
                    vertical: screenHeight * 0.01,
                  ),
                  child: Row(
                    children: [
                      if (!widget.forceCompletionGate)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            padding: EdgeInsets.all(screenWidth * 0.03),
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
                      const Spacer(),
                      if (widget.forceCompletionGate)
                        ProfileGateLogoutButton(
                          size: screenWidth * 0.05,
                        ),
                    ],
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isTablet ? _formMaxWidth : double.infinity,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Complete Your Profile',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: _titleFont(screenWidth),
                                fontWeight: FontWeight.bold,
                              ),
                              textScaleFactor: 1.0,
                            ),
                            SizedBox(height: screenHeight * 0.01),
                            Text(
                              'Fill in your details to get more event opportunities.',
                              style: TextStyle(
                                color: Colors.grey[400],
                                fontSize: _bodyFont(screenWidth),
                              ),
                              textScaleFactor: 1.0,
                            ),
                            SizedBox(height: screenHeight * 0.01),
                            Text(
                              'Personal Information',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: _sectionFont(screenWidth),
                                fontWeight: FontWeight.bold,
                              ),
                              textScaleFactor: 1.0,
                            ),
                            SizedBox(height: sectionGap),
                            Center(
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    width: dpHeight + 6,
                                    height: dpHeight + 6,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  SizedBox(
                                    width: dpHeight,
                                    height: dpHeight,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        ProfileImageWidget(
                                          borderRadius: 50,
                                          imageUrl: displayProfileUrl.isNotEmpty
                                              ? displayProfileUrl
                                              : null,
                                          size: dpHeight,
                                          borderColor: Colors.white,
                                          borderWidth: 4,
                                          backgroundColor:
                                              const Color(0xFF1C1C1C),
                                          placeholderIconColor: Colors.grey,
                                        ),
                                        if (_isLoadingImage)
                                          const GradientCircularProgressIndicator(),
                                      ],
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: GestureDetector(
                                      onTap: _pickAndUploadImage,
                                      child: Container(
                                        padding:
                                            EdgeInsets.all(screenWidth * 0.025),
                                        decoration: const BoxDecoration(
                                          color: AppColors.rainbowAccent,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.edit,
                                          color: Colors.white,
                                          size: screenWidth * 0.05,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: sectionGap),

                            SizedBox(height: fieldGap),
                            _fieldLabel('Artist name', screenWidth),
                            SizedBox(height: fieldGap),
                            _textField(
                              controller: _artistNameController,
                              hint: 'Enter artist name',
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                            ),
                            SizedBox(height: fieldGap),

                            _multiSelectChipsField(
                              label: 'Category',
                              selected: _selectedCategories
                                  .map((c) => (c['name'] ?? '').toString())
                                  .where((s) => s.isNotEmpty)
                                  .toList(),
                              hint: 'Select categories',
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                              onTap: _showCategoriesMultiPicker,
                            ),

                            SizedBox(height: sectionGap),

                            _fieldLabel('About', screenWidth),
                            SizedBox(height: fieldGap),
                            _textField(
                              controller: _aboutController,
                              hint: 'Tell us about yourself',
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                              maxLines: isTablet ? 5 : 4,
                            ),
                            SizedBox(height: sectionGap),

                            _wrappingFormRow(
                              gap: 16,
                              fields: [
                                _formFieldColumn(
                                  gap: fieldGap,
                                  children: [
                                    _fieldLabel('Gender', screenWidth),
                                    _genderDropdown(screenWidth, screenHeight),
                                  ],
                                ),
                                _formFieldColumn(
                                  gap: fieldGap,
                                  children: [
                                    _fieldLabel('Date of birth', screenWidth),
                                    GestureDetector(
                                      onTap: _selectDateOfBirth,
                                      child: AbsorbPointer(
                                        child: _textField(
                                          controller: _dobController,
                                          hint: 'Select date of birth',
                                          screenWidth: screenWidth,
                                          screenHeight: screenHeight,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            SizedBox(height: sectionGap),

                            _wrappingFormRow(
                              gap: 16,
                              fields: [
                                _formFieldColumn(
                                  gap: fieldGap,
                                  children: [
                                    _fieldLabel(
                                        'Years of experience', screenWidth),
                                    _yearsExperienceField(
                                        screenWidth, screenHeight),
                                  ],
                                ),
                                _formFieldColumn(
                                  gap: fieldGap,
                                  children: [
                                    _optionDropdown(
                                      label: 'Industry',
                                      value: _selectedIndustry,
                                      hint: 'Select industry',
                                      screenWidth: screenWidth,
                                      screenHeight: screenHeight,
                                      onTap: () => _showOptionPicker(
                                        title: 'Industry',
                                        showTrailingIcon: false,
                                        options: TalentProfileExtendedData
                                            .industryOptions,
                                        selected: _selectedIndustry,
                                        onSelected: (v) => setState(
                                            () => _selectedIndustry = v),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            SizedBox(height: sectionGap),

                            _stringListSection(
                              label: 'Notable works',
                              inputController: _notableWorkInputController,
                              items: _notableWorks,
                              hint: 'Add a work',
                              onAdd: _addNotableWork,
                              onRemove: _removeNotableWork,
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                            ),
                            SizedBox(height: sectionGap),

                            _stringListSection(
                              label: 'Awards',
                              inputController: _awardInputController,
                              items: _awards,
                              hint: 'Add an award',
                              onAdd: _addAward,
                              onRemove: _removeAward,
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                            ),
                            SizedBox(height: sectionGap),

                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _heightFeetInchesFields(
                                      screenWidth, screenHeight),
                                ),
                                SizedBox(width: screenWidth * 0.02),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _fieldLabel('Weight', screenWidth),
                                      SizedBox(height: fieldGap),
                                      _textField(
                                        controller: _weightRangeController,
                                        hint: '80',
                                        screenWidth: screenWidth,
                                        screenHeight: screenHeight,
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: fieldGap),

                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _optionDropdown(
                                    label: 'Eye color',
                                    value: _selectedEyeColor,
                                    hint: 'Select',
                                    screenWidth: screenWidth,
                                    screenHeight: screenHeight,
                                    onTap: () => _showOptionPicker(
                                      title: 'Eye Color',
                                      showTrailingIcon: false,
                                      options: TalentProfileExtendedData
                                          .eyeColorOptions,
                                      selected: _selectedEyeColor,
                                      onSelected: (v) =>
                                          setState(() => _selectedEyeColor = v),
                                    ),
                                  ),
                                ),
                                SizedBox(width: screenWidth * 0.02),
                                Expanded(
                                  child: _optionDropdown(
                                    label: 'Skin tone',
                                    value: _selectedSkinTone,
                                    hint: 'Select',
                                    screenWidth: screenWidth,
                                    screenHeight: screenHeight,
                                    onTap: () => _showOptionPicker(
                                      title: 'Skin Tone',
                                      options: TalentProfileExtendedData
                                          .skinToneOptions,
                                      selected: _selectedSkinTone,
                                      onSelected: (v) =>
                                          setState(() => _selectedSkinTone = v),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: fieldGap),

                            _yesNoSelector(
                              label: 'Tattooed',
                              value: _hasTattoo,
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                              onChanged: (v) => setState(() => _hasTattoo = v),
                            ),
                            SizedBox(height: sectionGap),

                            _optionDropdown(
                              label: 'State',
                              value: _selectedState,
                              hint: 'Select state',
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                              onTap: () async {
                                final picked = await showIndiaStatePicker(
                                  context,
                                  selected: _selectedState,
                                );
                                if (picked != null) {
                                  setState(() {
                                    _selectedState = picked;
                                    _selectedCity = resolveCityForState(
                                      state: _selectedState,
                                      city: _selectedCity,
                                    );
                                  });
                                }
                              },
                            ),
                            SizedBox(height: sectionGap),
                            _optionDropdown(
                              label: 'City',
                              value: _selectedCity,
                              hint: _selectedState.isEmpty
                                  ? 'Select state first'
                                  : 'Select city',
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                              onTap: _selectedState.isEmpty
                                  ? null
                                  : () async {
                                      final picked =
                                          await showIndiaCityPickerForState(
                                        context,
                                        state: _selectedState,
                                        selected: _selectedCity,
                                      );
                                      if (picked != null) {
                                        setState(() => _selectedCity = picked);
                                      }
                                    },
                            ),
                            SizedBox(height: sectionGap),

                            _responsiveFormRow(
                              isTablet: isTablet,
                              gap: 16,
                              columns: [
                                _formFieldColumn(
                                  gap: fieldGap,
                                  children: [
                                    _multiSelectChipsField(
                                      label: 'Language spoken',
                                      selected: _selectedLanguagesSpoken,
                                      hint: 'Select languages',
                                      screenWidth: screenWidth,
                                      screenHeight: screenHeight,
                                      onTap: () => _showLanguagesMultiPicker(
                                        title: 'Language spoken',
                                        options: TalentProfileExtendedData
                                            .languageOptions,
                                        initialSelection:
                                            _selectedLanguagesSpoken,
                                        onApply: (v) => setState(
                                            () => _selectedLanguagesSpoken = v),
                                      ),
                                    ),
                                  ],
                                ),
                                _formFieldColumn(
                                  gap: fieldGap,
                                  children: [
                                    _multiSelectChipsField(
                                      label: 'Performance language',
                                      selected: _selectedPerformanceLanguages,
                                      hint: 'Select languages',
                                      screenWidth: screenWidth,
                                      screenHeight: screenHeight,
                                      onTap: () => _showLanguagesMultiPicker(
                                        title: 'Performance language',
                                        options: TalentProfileExtendedData
                                            .languageOptions,
                                        initialSelection:
                                            _selectedPerformanceLanguages,
                                        onApply: (v) => setState(() =>
                                            _selectedPerformanceLanguages = v),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            SizedBox(height: sectionGap),

                            Text(
                              'Social links',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: _sectionFont(screenWidth),
                                fontWeight: FontWeight.bold,
                              ),
                              textScaleFactor: 1.0,
                            ),
                            SizedBox(height: fieldGap),
                            Text(
                              'Optional. Paste the profile URL for each platform.',
                              style: TextStyle(
                                color: Colors.grey[500],
                                fontSize: screenWidth * 0.032,
                              ),
                              textScaleFactor: 1.0,
                            ),
                            SizedBox(height: fieldGap),
                            _socialPlatformFields(
                              label: 'Instagram',
                              iconAsset: SocialPlatformAssets.instagram,
                              urlController: _instagramUrlController,
                              urlHint:
                                  TalentProfileExtendedData.instagramUrlExample,
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                              fieldGap: fieldGap,
                            ),
                            SizedBox(height: fieldGap),
                            _socialPlatformFields(
                              label: 'YouTube',
                              iconAsset: SocialPlatformAssets.youtube,
                              urlController: _youtubeUrlController,
                              urlHint:
                                  TalentProfileExtendedData.youtubeUrlExample,
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                              fieldGap: fieldGap,
                            ),
                            SizedBox(height: fieldGap),
                            _socialPlatformFields(
                              label: 'Twitter / X',
                              iconAsset: SocialPlatformAssets.twitter,
                              urlController: _twitterUrlController,
                              urlHint:
                                  TalentProfileExtendedData.twitterUrlExample,
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                              fieldGap: fieldGap,
                            ),
                            SizedBox(height: fieldGap),
                            _socialPlatformFields(
                              label: 'Facebook',
                              iconAsset: SocialPlatformAssets.facebook,
                              urlController: _facebookUrlController,
                              urlHint:
                                  TalentProfileExtendedData.facebookUrlExample,
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                              fieldGap: fieldGap,
                            ),
                            SizedBox(height: fieldGap),
                            _socialPlatformFields(
                              label: 'IMDb',
                              iconAsset: SocialPlatformAssets.imdb,
                              urlController: _imdbUrlController,
                              urlHint: TalentProfileExtendedData.imdbUrlExample,
                              screenWidth: screenWidth,
                              screenHeight: screenHeight,
                              fieldGap: fieldGap,
                            ),
                            SizedBox(height: sectionGap),

                            Text(
                              'Availabilities',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: _sectionFont(screenWidth),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            // SizedBox(height: fieldGap),
                            _availabilitiesSection(screenWidth, isTablet),
                            SizedBox(height: sectionGap),
                            _fieldLabel(
                                'Upload your portfolio images', screenWidth),

                            SizedBox(height: screenHeight * 0.012),
                            Builder(
                              builder: (context) {
                                final needsMorePortfolio =
                                    _portfolioImageCount < 2;

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (_selectedImages.isNotEmpty) ...[
                                      Text(
                                        'Long press and drag a local image to reorder.',
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: screenWidth * 0.032,
                                        ),
                                        textScaleFactor: 1.0,
                                      ),
                                      SizedBox(height: screenHeight * 0.01),
                                    ],
                                    if (needsMorePortfolio) ...[
                                      Text(
                                        _portfolioImageCount == 0
                                            ? 'Add at least 2 images to continue.'
                                            : 'Select one more image to continue.',
                                        style: TextStyle(
                                          color: Colors.red[300],
                                          fontSize: screenWidth * 0.035,
                                        ),
                                        textScaleFactor: 1.0,
                                      ),
                                      SizedBox(height: screenHeight * 0.01),
                                    ],
                                    Wrap(
                                      spacing: screenWidth * 0.03,
                                      runSpacing: screenHeight * 0.01,
                                      children: [
                                        _buildAddImageTile(
                                          imageSize: portfolioThumbSize,
                                          screenWidth: screenWidth,
                                          screenHeight: screenHeight,
                                          label: _portfolioImageCount < 2
                                              ? 'Add at least 2 images'
                                              : 'Add more images',
                                          onTap: _pickImages,
                                        ),
                                        ...List.generate(
                                          _portfolioImageCount,
                                          (index) => _buildImageTile(
                                            index,
                                            portfolioThumbSize,
                                            screenWidth,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),

                            SizedBox(height: screenHeight * 0.01),

                            // Footer text
                            Center(
                              child: Text(
                                'You can edit your details anytime later.',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: _labelFont(screenWidth),
                                ),
                                textScaleFactor: 1.0,
                              ),
                            ),
                            SizedBox(height: screenHeight * 0.06),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: SizedBox(
          width: screenWidth < 600 ? screenWidth : screenWidth / 2,
          child: Padding(
            padding:
                EdgeInsets.symmetric(horizontal: screenWidth < 600 ? 16.0 : 0),
            child: GradientButton(
              onPressed: _onNext,
              borderRadius: 22,
              height: 44,
              child: Text(
                'Next',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
                textScaleFactor: 1.0,
              ),
            ),
          ),
        ));
    if (!widget.forceCompletionGate) return screen;
    return PopScope(
      canPop: false,
      child: screen,
    );
  }
}

class _CategoryMultiPickerSheet extends StatefulWidget {
  final List<Map<String, dynamic>> allCategories;
  final Set<String> initialSelectedNames;
  final bool isLoading;
  final Map<String, dynamic> Function(String title) onAddCategory;
  final void Function(Set<String> selectedNames) onApply;

  const _CategoryMultiPickerSheet({
    required this.allCategories,
    required this.initialSelectedNames,
    required this.isLoading,
    required this.onAddCategory,
    required this.onApply,
  });

  @override
  State<_CategoryMultiPickerSheet> createState() =>
      _CategoryMultiPickerSheetState();
}

class _CategoryMultiPickerSheetState extends State<_CategoryMultiPickerSheet> {
  late final TextEditingController _searchController;
  late Set<String> _tempNames;
  late List<Map<String, dynamic>> _categories;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _tempNames = {...widget.initialSelectedNames};
    _categories = [
      for (final c in widget.allCategories) Map<String, dynamic>.from(c),
    ];
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final q = _searchQuery.trim().toLowerCase();
    final visible = _categories.where((category) {
      final name = (category['name'] ?? '').toString();
      if (q.isEmpty) return true;
      return name.toLowerCase().contains(q);
    }).toList();
    final typedTitle =
        CategoryUtils.toTitleCaseCategory(_searchController.text);
    final canAddCustom = typedTitle.isNotEmpty &&
        !_categories.any(
          (c) =>
              (c['name'] ?? '').toString().toLowerCase() ==
              typedTitle.toLowerCase(),
        );

    void addCustomCategory() {
      if (!canAddCustom) return;
      final map = widget.onAddCategory(typedTitle);
      setState(() {
        _categories = [..._categories, Map<String, dynamic>.from(map)];
        _tempNames.add(typedTitle);
        _searchController.clear();
        _searchQuery = '';
      });
    }

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          screenWidth * 0.05,
          screenWidth * 0.05,
          screenWidth * 0.05,
          screenWidth * 0.05 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Category',
              style: TextStyle(
                color: Colors.white,
                fontSize: screenWidth * 0.045,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: screenHeight * 0.015),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() => _searchQuery = value);
                    },
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Search or add category',
                      hintStyle: const TextStyle(color: Colors.white38),
                      filled: true,
                      fillColor: const Color(0xFF2A2A2A),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: Colors.white54,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: canAddCustom ? addCustomCategory : null,
                  style: IconButton.styleFrom(
                    backgroundColor: canAddCustom
                        ? AppColors.notice
                        : const Color(0xFF2A2A2A),
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white24,
                  ),
                  icon: const Icon(Icons.add),
                  tooltip: 'Add category',
                ),
              ],
            ),
            if (canAddCustom) ...[
              const SizedBox(height: 8),
              Text(
                'Add “$typedTitle”',
                style: const TextStyle(
                  color: AppColors.notice,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            SizedBox(height: screenHeight * 0.015),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: screenHeight * 0.42),
              child: widget.isLoading
                  ? const Center(
                      child: GradientCircularProgressIndicator(),
                    )
                  : visible.isEmpty
                      ? Center(
                          child: Text(
                            canAddCustom
                                ? 'No match. Tap + to add “$typedTitle”.'
                                : 'No categories found.',
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        )
                      : SingleChildScrollView(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: visible.map((category) {
                              final name = CategoryUtils.toTitleCaseCategory(
                                (category['name'] ?? '').toString(),
                              );
                              final isSelected = _tempNames.contains(name);
                              return SelectableChip(
                                label: name,
                                isSelected: isSelected,
                                onTap: () {
                                  setState(() {
                                    if (isSelected) {
                                      _tempNames.remove(name);
                                    } else {
                                      _tempNames.add(name);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ),
            ),
            SizedBox(height: screenHeight * 0.02),
            SizedBox(
              width: double.infinity,
              child: GradientButton(
                onPressed: widget.isLoading
                    ? null
                    : () {
                        final selected = {..._tempNames};
                        Navigator.pop(context);
                        widget.onApply(selected);
                      },
                borderRadius: 24,
                child: const Text(
                  'Apply',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
