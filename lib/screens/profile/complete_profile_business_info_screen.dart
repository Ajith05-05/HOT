import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/models/event_category_model.dart';
import 'package:house_of_talent/providers/image_upload_provider.dart';
import 'package:house_of_talent/screens/events/events_providers.dart';
import 'package:image_picker/image_picker.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/profile/profile_verification_progress_screen.dart';
import 'package:house_of_talent/services/updater_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/models/talent_profile_extended_data.dart';
import 'package:house_of_talent/models/talent_update_model.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/widgets/profile_gate_logout_button.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class CompleteProfileBusinessInfoScreen extends ConsumerStatefulWidget {
  final List<Map<String, dynamic>> selectedCategories;
  final int yearsOfExperience;
  final String aboutText;
  final List<String> imageUrls;
  final String profileImageUrl;
  final TalentProfileExtendedData extendedProfile;
  final bool forceCompletionGate;

  const CompleteProfileBusinessInfoScreen({
    super.key,
    required this.selectedCategories,
    required this.yearsOfExperience,
    required this.aboutText,
    required this.imageUrls,
    required this.profileImageUrl,
    required this.extendedProfile,
    this.forceCompletionGate = false,
  });

  @override
  ConsumerState<CompleteProfileBusinessInfoScreen> createState() =>
      _CompleteProfileBusinessInfoScreenState();
}

class _CompleteProfileBusinessInfoScreenState
    extends ConsumerState<CompleteProfileBusinessInfoScreen> {
  final TextEditingController _businessNameController = TextEditingController();
  final TextEditingController _businessEmailController =
      TextEditingController();
  final TextEditingController _businessPhoneController =
      TextEditingController();

  Map<String, int> _selectedEvents = {}; // Event name -> Price
  Map<String, int> _prefilledEventsFromProduct = {};
  bool _didHydrateProductEvents = false;
  bool _awaitingFirstEventFetch = true;

  List<String> _govtIdOptions = ['Pan Card', 'Driving License', 'Adhar Card'];
  String? _selectedGovtId;
  String? _govtIdFrontUrl;
  String? _govtIdBackUrl;
  bool _isGovtIdLocked = false;

  XFile? _frontImage;
  XFile? _backImage;
  final ImagePicker _picker = ImagePicker();

  bool _isSubmitting = false;

  static const double _tabletBreakpoint = 600;
  static const Color _fieldFillColor = Color(0xFF2F3135);
  static const Color _fieldBorderColor = Color(0xFF3A3A3A);
  static const double _fieldRadius = 12;

  bool _isTablet(double width) => width >= _tabletBreakpoint;

  double _padH(double width) => _isTablet(width) ? 32.0 : width * 0.04;

  double _labelFont(double width) => _isTablet(width) ? 14.0 : width * 0.038;

  double _bodyFont(double width) => _isTablet(width) ? 15.0 : width * 0.038;

  double _titleFont(double width) => _isTablet(width) ? 26.0 : width * 0.062;

  double _sectionFont(double width) => _isTablet(width) ? 17.0 : width * 0.045;

  double _fieldGap(double screenHeight) => screenHeight * 0.006;

  double _sectionGap(double screenHeight) => screenHeight * 0.01;

  double _fieldVPad(double screenHeight) => screenHeight * 0.012;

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
      contentPadding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.04,
        vertical: _fieldVPad(screenHeight),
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

  Widget _businessTextField({
    required TextEditingController controller,
    required String hint,
    required double screenWidth,
    required double screenHeight,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: TextStyle(
        color: Colors.white,
        fontSize: _bodyFont(screenWidth),
      ),
      decoration: _inputDecoration(
        hint: hint,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
      ),
    );
  }

  ImageProvider? _govtIdImageProvider({
    required XFile? localImage,
    required String? networkUrl,
  }) {
    if (localImage != null) {
      if (kIsWeb) {
        return NetworkImage(localImage.path);
      }
      return FileImage(File(localImage.path));
    }
    if (networkUrl != null && networkUrl.trim().isNotEmpty) {
      return NetworkImage(networkUrl);
    }
    return null;
  }

  Widget _govtIdUploadTile({
    required VoidCallback? onTap,
    required String label,
    required double screenWidth,
    required double fieldGap,
    ImageProvider? imageProvider,
    required bool showPlaceholder,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: _fieldFillColor,
            borderRadius: BorderRadius.circular(_fieldRadius),
            border: Border.all(color: _fieldBorderColor),
            image: imageProvider != null
                ? DecorationImage(
                    image: imageProvider,
                    fit: BoxFit.cover,
                  )
                : null,
          ),
          child: showPlaceholder
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.file_upload_outlined,
                        color: Colors.grey[400],
                        size: screenWidth * 0.08,
                      ),
                      SizedBox(height: fieldGap),
                      Text(
                        label,
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: _labelFont(screenWidth),
                        ),
                        textScaleFactor: 1.0,
                      ),
                    ],
                  ),
                )
              : null,
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ref
          .read(eventCategoriesStateProvider.notifier)
          .fetchEventCategories();
      if (mounted) {
        setState(() => _awaitingFirstEventFetch = false);
        _applyPrefilledEventsFromProduct();
      }
    });
    _fetchProductData();
  }

  void _applyPrefilledEventsFromProduct() {
    if (_didHydrateProductEvents || _prefilledEventsFromProduct.isEmpty) return;
    final categoryState = ref.read(eventCategoriesStateProvider);
    if (categoryState.categories.isEmpty) return;

    final validNames = categoryState.categories
        .map((c) => c.name.trim())
        .where((n) => n.isNotEmpty)
        .toSet();

    final mapped = <String, int>{};
    for (final entry in _prefilledEventsFromProduct.entries) {
      final name = entry.key.trim();
      if (validNames.contains(name)) {
        mapped[name] = entry.value;
      }
    }

    _didHydrateProductEvents = true;
    if (!mounted || mapped.isEmpty) return;
    setState(() {
      _selectedEvents = mapped;
    });
  }

  Future<int?> _resolveProductId() async {
    final savedProductId = HiveStorageService.getProductId();
    if (savedProductId != null && savedProductId > 0) return savedProductId;

    final currentUserId = HiveStorageService.getUserId();
    HttpLogger.logEvent(
      'CompleteProfileBusinessInfo._resolveProductId',
      'Saved productId is null; attempting resolution from talents API for userId: $currentUserId',
    );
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
            HttpLogger.logEvent(
              'CompleteProfileBusinessInfo._resolveProductId',
              'Resolved and saved productId: $resolvedProductId',
            );
            await HiveStorageService.saveProductId(resolvedProductId);
            return resolvedProductId;
          }
        }
      }
    } catch (e, st) {
      HttpLogger.logEvent(
        'CompleteProfileBusinessInfo._resolveProductId',
        'Error resolving product ID from talents: $e\n$st',
      );
    }

    return null;
  }

  Future<void> _fetchProductData() async {
    try {
      final productId = await _resolveProductId();
      if (productId == null) {
        HttpLogger.logEvent(
          'CompleteProfileBusinessInfo._fetchProductData',
          'No product ID found after resolution, skipping data fetch',
        );
        return;
      }
      HttpLogger.logEvent(
        'CompleteProfileBusinessInfo._fetchProductData',
        'Fetching product data for productId: $productId',
      );

      final response = await TalentService.getTalentById(productId);
      final data = jsonDecode(response.body);

      if (data['success'] == 1 &&
          data['result'] != null &&
          data['result']['data'] != null) {
        final productData = data['result']['data'] is List
            ? (data['result']['data'] as List).isNotEmpty
                ? data['result']['data'][0]
                : null
            : data['result']['data'];

        if (productData != null) {
          setState(() {
            // Map business contacts from business_contacts field
            if (productData['business_contacts'] != null) {
              final businessContacts =
                  productData['business_contacts'] as Map<String, dynamic>;
              if (businessContacts['name'] != null) {
                _businessNameController.text =
                    businessContacts['name'].toString();
              }
              if (businessContacts['email_id'] != null) {
                _businessEmailController.text =
                    businessContacts['email_id'].toString();
              }
              if (businessContacts['phone_number'] != null) {
                _businessPhoneController.text =
                    businessContacts['phone_number'].toString();
              }
            }

            final status =
                (productData['status'] ?? '').toString().toLowerCase();
            _selectedGovtId =
                (productData['govt_id_type'] ?? '').toString().trim().isEmpty
                    ? _selectedGovtId
                    : (productData['govt_id_type'] as String);
            _govtIdFrontUrl =
                (productData['govt_id_front_url'] ?? '').toString().trim();
            _govtIdBackUrl =
                (productData['govt_id_back_url'] ?? '').toString().trim();
            _isGovtIdLocked = status == 'approved' && _selectedGovtId != null;

            // Map available events from available_events field
            final hydrated = <String, int>{};
            final availableEvents = productData['available_events'];
            if (availableEvents is List) {
              for (final item in availableEvents) {
                if (item is! Map) continue;
                final name = (item['name'] ?? '').toString().trim();
                if (name.isEmpty) continue;
                final rawPrice = item['details'] is Map
                    ? (item['details'] as Map)['price']
                    : null;
                final int price = rawPrice is int
                    ? rawPrice
                    : int.tryParse(rawPrice?.toString() ?? '') ?? 0;
                hydrated[name] = price;
              }
            }
            _prefilledEventsFromProduct = hydrated;
          });
          _applyPrefilledEventsFromProduct();
        }
      }
    } catch (e) {
      print('Error fetching product data: $e');
    }
  }

  void _showPriceDialog(String eventName, double screenWidth,
      double screenHeight, StateSetter setModalState) {
    final TextEditingController priceController = TextEditingController();

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.7),
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(screenWidth * 0.06),
            ),
            padding: EdgeInsets.all(screenWidth * 0.05),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Set your price for this category',
                  style: TextStyle(
                    color: const Color(0xFFD6D383),
                    fontSize: screenWidth * 0.038,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                SizedBox(height: screenHeight * 0.02),
                Text(
                  eventName,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: screenWidth * 0.045,
                    fontWeight: FontWeight.bold,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                SizedBox(height: screenHeight * 0.03),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.04,
                  ),
                  decoration: _fieldBoxDecoration(),
                  child: TextField(
                    controller: priceController,
                    keyboardType: TextInputType.number,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: _bodyFont(screenWidth),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Enter amount',
                      hintStyle: TextStyle(
                        color: Colors.grey[400],
                        fontSize: _bodyFont(screenWidth),
                      ),
                      prefixText: '₹ ',
                      prefixStyle: TextStyle(
                        color: Colors.white,
                        fontSize: _bodyFont(screenWidth),
                      ),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                SizedBox(height: screenHeight * 0.03),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _fieldFillColor,
                          padding: EdgeInsets.symmetric(
                            vertical: _fieldVPad(screenHeight),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(_fieldRadius),
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: _labelFont(screenWidth),
                            fontWeight: FontWeight.bold,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ),
                    ),
                    SizedBox(width: screenWidth * 0.03),
                    Expanded(
                      child: GradientButton(
                        onPressed: () {
                          final priceText = priceController.text.trim();
                          if (priceText.isEmpty) {
                            AppMessenger.showSnackBar(context, 
                              const SnackBar(
                                  content: Text('Please enter an amount')),
                            );
                            return;
                          }
                          final int? enteredPrice =
                              int.tryParse(priceText.replaceAll(',', ''));
                          if (enteredPrice == null || enteredPrice < 0) {
                            AppMessenger.showSnackBar(context, 
                              const SnackBar(
                                  content: Text('Please enter a valid amount')),
                            );
                            return;
                          }
                          setModalState(() {
                            _selectedEvents[eventName] = enteredPrice;
                          });
                          setState(() {});
                          Navigator.pop(dialogContext);
                        },
                        borderRadius: 25,
                        padding: EdgeInsets.symmetric(
                          vertical: screenHeight * 0.018,
                        ),
                        child: Text(
                          'Apply',
                          style: TextStyle(
                            color: Color(0xFF131313),
                            fontSize: _labelFont(screenWidth),
                            fontWeight: FontWeight.bold,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showEventsBottomSheet(List<String> listOfCategoryNames) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final size = MediaQuery.of(context).size;
            final screenWidth = size.width;
            final screenHeight = size.height;

            return Container(
              constraints: BoxConstraints(
                maxHeight: screenHeight * 0.82,
              ),
              decoration: const BoxDecoration(
                color: Color(0xFF484848),
                borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
              ),
              padding: EdgeInsets.all(screenWidth * 0.05),
              child: Column(
                mainAxisSize: MainAxisSize.max,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Selected events with prices
                          if (_selectedEvents.isNotEmpty) ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Selected Events',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: screenWidth * 0.045,
                                  fontWeight: FontWeight.bold,
                                ),
                                textScaleFactor: 1.0,
                              ),
                            ),
                            SizedBox(height: screenHeight * 0.015),
                            SizedBox(
                              height: screenHeight * 0.25,
                              child: ListView.builder(
                                itemCount: _selectedEvents.length,
                                itemBuilder: (context, index) {
                                  final eventEntry =
                                      _selectedEvents.entries.elementAt(index);
                                  final eventName = eventEntry.key;
                                  final eventPrice = eventEntry.value;
                                  return Padding(
                                    padding: EdgeInsets.only(
                                        bottom: screenHeight * 0.01),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: screenWidth * 0.04,
                                            vertical: screenHeight * 0.01,
                                          ),
                                          decoration: BoxDecoration(
                                            gradient: AppColors.rainbowGradient,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            eventName,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: _labelFont(screenWidth),
                                            ),
                                            textScaleFactor: 1.0,
                                          ),
                                        ),
                                        SizedBox(width: screenWidth * 0.02),
                                        Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: screenWidth * 0.04,
                                            vertical: screenHeight * 0.01,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF2A2A2A),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            '₹${eventPrice.toString().replaceAllMapped(
                                                  RegExp(
                                                      r'(\d{1,3})(?=(\d{3})+(?!\d))'),
                                                  (Match m) => '${m[1]},',
                                                )}',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: screenWidth * 0.038,
                                            ),
                                            textScaleFactor: 1.0,
                                          ),
                                        ),
                                        SizedBox(width: screenWidth * 0.02),
                                        GestureDetector(
                                          onTap: () {
                                            setModalState(() {
                                              _selectedEvents.remove(eventName);
                                            });
                                            setState(() {});
                                          },
                                          child: Container(
                                            padding: EdgeInsets.all(
                                                screenWidth * 0.025),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF2A2A2A),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              Icons.close,
                                              color: Colors.white,
                                              size: screenWidth * 0.05,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                            Divider(
                              color: Colors.grey[600],
                              thickness: 1,
                              height: screenHeight * 0.03,
                            ),
                          ],

                          // Events label
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Select Your Events',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenWidth * 0.045,
                                fontWeight: FontWeight.bold,
                              ),
                              textScaleFactor: 1.0,
                            ),
                          ),
                          SizedBox(height: _sectionGap(screenHeight)),

                          // Available events
                          Wrap(
                            spacing: screenWidth * 0.02,
                            runSpacing: screenHeight * 0.01,
                            children: listOfCategoryNames.map((event) {
                              final isSelected =
                                  _selectedEvents.containsKey(event);
                              return GestureDetector(
                                onTap: () {
                                  if (isSelected) {
                                    setModalState(() {
                                      _selectedEvents.remove(event);
                                    });
                                    setState(() {});
                                  } else {
                                    _showPriceDialog(event, screenWidth,
                                        screenHeight, setModalState);
                                  }
                                },
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: screenWidth * 0.04,
                                    vertical: screenHeight * 0.01,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.rainbowAccent
                                        : const Color(0xFF6B6B6B),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    event,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: screenWidth * 0.03,
                                    ),
                                    textScaleFactor: 1.0,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          SizedBox(height: _sectionGap(screenHeight)),
                        ],
                      ),
                    ),
                  ),

                  // Apply button
                  Row(
                    children: [
                      // Refresh icon
                      GestureDetector(
                        onTap: () {
                          setModalState(() {
                            _selectedEvents.clear();
                          });
                          setState(() {});
                        },
                        child: Container(
                          padding: EdgeInsets.all(screenWidth * 0.04),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6B6B6B),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Icon(
                            Icons.refresh,
                            color: Colors.white,
                            size: screenWidth * 0.06,
                          ),
                        ),
                      ),
                      SizedBox(width: screenWidth * 0.03),
                      // Apply button
                      Expanded(
                        child: GradientButton(
                          onPressed: () {
                            Navigator.pop(context);
                          },
                          borderRadius: 25,
                          padding: EdgeInsets.symmetric(
                            vertical: _fieldVPad(screenHeight),
                          ),
                          child: Text(
                            'Apply',
                            style: TextStyle(
                              color: Color(0xFF131313),
                              fontSize: _labelFont(screenWidth),
                              fontWeight: FontWeight.bold,
                            ),
                            textScaleFactor: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _pickFrontImage() async {
    try {
      final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
      if (pickedFile != null) {
        setState(() {
          _frontImage = pickedFile;
        });
      }
    } catch (e) {
      print('Error picking front image: $e');
    }
  }

  Future<void> _pickBackImage() async {
    try {
      final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
      if (pickedFile != null) {
        setState(() {
          _backImage = pickedFile;
        });
      }
    } catch (e) {
      print('Error picking back image: $e');
    }
  }

  Future<void> _updateCustomerStatus() async {
    final userId = HiveStorageService.getUserId();
    if (userId == null) {
      HttpLogger.logEvent(
        'CompleteProfileBusinessInfo._updateCustomerStatus',
        'Customer status update skipped: userId not found.',
      );
      print('Customer status update skipped: userId not found.');
      return;
    }

    try {
      HttpLogger.logEvent(
        'CompleteProfileBusinessInfo._updateCustomerStatus',
        'Updating customer status to "approved" for userId: $userId',
      );
      final response = await UserServices.updateUserDetails(
        payload: {"status": "approved"},
        userId: userId,
      );

      final data = jsonDecode(response.body);
      if (data['success'] == 1) {
        HttpLogger.logEvent(
          'CompleteProfileBusinessInfo._updateCustomerStatus',
          'Customer status updated to "approved" successfully in Hive & server',
        );
        await HiveStorageService.saveStatus('approved');
      } else {
        print(
            'Customer status update failed: ${data['message'] ?? 'Unknown error'}');
      }
    } catch (e) {
      print('Error updating customer status: $e');
    }
  }

  Future<void> _onVerify() async {
    // Validation
    if (_selectedEvents.isEmpty) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(content: Text('Please select at least one event')),
      );
      return;
    }

    if (_businessNameController.text.trim().isEmpty) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(content: Text('Please enter business contact name')),
      );
      return;
    }

    if (_businessEmailController.text.trim().isEmpty) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(content: Text('Please enter business email')),
      );
      return;
    }

    if (_businessPhoneController.text.trim().isEmpty) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(content: Text('Please enter business phone number')),
      );
      return;
    }

    if (_selectedGovtId == null) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(content: Text('Please select government ID type')),
      );
      return;
    }

    if (_frontImage == null &&
        (_govtIdFrontUrl == null || _govtIdFrontUrl!.isEmpty)) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
            content: Text('Please upload front image of government ID')),
      );
      return;
    }

    // For Driving License and Adhar Card, back image is required
    if ((_selectedGovtId == 'Driving License' ||
            _selectedGovtId == 'Adhar Card') &&
        _backImage == null &&
        (_govtIdBackUrl == null || _govtIdBackUrl!.isEmpty)) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
            content: Text('Please upload back image of government ID')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    HttpLogger.logEvent(
      'CompleteProfileBusinessInfo._onVerify',
      'Starting talent verification submission',
      {
        'artist_name': widget.extendedProfile.artistName,
        'business_name': _businessNameController.text.trim(),
        'business_email': _businessEmailController.text.trim(),
        'business_phone': _businessPhoneController.text.trim(),
        'selected_govt_id': _selectedGovtId,
        'front_image_picked': _frontImage != null,
        'back_image_picked': _backImage != null,
        'existing_front_url': _govtIdFrontUrl,
        'existing_back_url': _govtIdBackUrl,
        'selected_events': _selectedEvents,
        'selected_categories': widget.selectedCategories,
      },
    );

    String? frontImageUrl;
    String? backImageUrl;

    try {
      // Upload front image only when user picked a new file; otherwise keep server URL.
      if (_frontImage != null) {
        HttpLogger.logEvent(
          'CompleteProfileBusinessInfo._onVerify',
          'Uploading front government ID image: ${_frontImage!.path}',
        );
        frontImageUrl = await ref
            .read(imageUploadProvider.notifier)
            .uploadSingleImage(File(_frontImage!.path));
        HttpLogger.logEvent(
          'CompleteProfileBusinessInfo._onVerify',
          'Front government ID upload result: $frontImageUrl',
        );
      } else {
        frontImageUrl = _govtIdFrontUrl;
        HttpLogger.logEvent(
          'CompleteProfileBusinessInfo._onVerify',
          'Using existing front government ID URL: $frontImageUrl',
        );
      }

      // Upload back image if exists
      if (_backImage != null) {
        HttpLogger.logEvent(
          'CompleteProfileBusinessInfo._onVerify',
          'Uploading back government ID image: ${_backImage!.path}',
        );
        backImageUrl = await ref
            .read(imageUploadProvider.notifier)
            .uploadSingleImage(File(_backImage!.path));
        HttpLogger.logEvent(
          'CompleteProfileBusinessInfo._onVerify',
          'Back government ID upload result: $backImageUrl',
        );
      } else {
        backImageUrl = _govtIdBackUrl;
        if (backImageUrl != null && backImageUrl.isNotEmpty) {
          HttpLogger.logEvent(
            'CompleteProfileBusinessInfo._onVerify',
            'Using existing back government ID URL: $backImageUrl',
          );
        }
      }

      if (frontImageUrl == null || frontImageUrl.isEmpty) {
        throw Exception(
          'Failed to upload Government ID front image. Please check image format (JPG/PNG) and network connection.',
        );
      }

      final userId = await _resolveProductId();
      HttpLogger.logEvent(
        'CompleteProfileBusinessInfo._onVerify',
        'Resolved productId for update: $userId',
      );
      if (userId == null) {
        throw Exception(
          'Talent profile record ID not found. Please log in again.',
        );
      }

      final extended = widget.extendedProfile;

      // Create EventModel objects for all selected events
      final categoryState = ref.read(eventCategoriesStateProvider);
      final Map<String, int> eventIdByName = {
        for (final c in categoryState.categories)
          c.name.trim().toLowerCase(): c.id,
      };
      final Set<EventModel> eventModels = _selectedEvents.keys.map((eventName) {
        final eventId =
            eventIdByName[eventName.trim().toLowerCase()] ?? 0;
        return EventModel(id: eventId, name: eventName);
      }).toSet();

      // Create CategoryModel objects for all selected categories safely
      final Set<CategoryModel> categoryModels =
          widget.selectedCategories.map((category) {
        final rawId = category['id'];
        final catId = rawId is int
            ? rawId
            : int.tryParse(rawId?.toString() ?? '') ?? 0;
        final catName = (category['categories'] ?? category['name'] ?? '')
            .toString()
            .trim();
        return CategoryModel(
          id: catId,
          name: catName,
        );
      }).where((c) => c.name.isNotEmpty).toSet();

      HttpLogger.logEvent(
        'CompleteProfileBusinessInfo._onVerify',
        'Prepared categories and events models',
        {
          'category_models': categoryModels
              .map((c) => {'id': c.id, 'name': c.name})
              .toList(),
          'event_models':
              eventModels.map((e) => {'id': e.id, 'name': e.name}).toList(),
        },
      );

      // Prepare event prices and negotiable flags for all events
      final Map<String, int> eventPrices =
          Map<String, int>.from(_selectedEvents);
      final Map<String, bool> eventNegotiable = {};
      for (var eventName in _selectedEvents.keys) {
        eventNegotiable[eventName] = false;
      }

      HttpLogger.logEvent(
        'CompleteProfileBusinessInfo._onVerify',
        'Calling UpdaterService.updateTalentProfile for userId: $userId',
      );

      // Call update talent profile API
      final response = await UpdaterService.updateTalentProfile(
        name: extended.artistName,
        gender: extended.gender,
        age: 0,
        industry: extended.industry,
        yearsOfExperience: extended.yearsOfExperience,
        businessName: _businessNameController.text.trim(),
        businessEmail: _businessEmailController.text.trim(),
        businessPhone: _businessPhoneController.text.trim(),
        paragraph: extended.about,
        extendedProfile: extended,
        eventPrices: eventPrices,
        eventNegotiable: eventNegotiable,
        imageUrls: widget.imageUrls,
        userId: userId,
        selectedEvents: eventModels,
        selectedCategories: categoryModels,
        govtIdType: _selectedGovtId!,
        govtIdFrontUrl: frontImageUrl,
        govtIdBackUrl: backImageUrl,
        profileImage: widget.profileImageUrl,
      );

      HttpLogger.logEvent(
        'CompleteProfileBusinessInfo._onVerify',
        'Update response status: ${response.statusCode}',
        response.body,
      );

      dynamic responseData;
      try {
        responseData = jsonDecode(response.body);
      } catch (e) {
        throw Exception(
          'Server returned invalid response (Status ${response.statusCode})',
        );
      }

      final bool isSuccess =
          responseData is Map && responseData['success'] == 1;

      if (isSuccess) {
        HttpLogger.logEvent(
          'CompleteProfileBusinessInfo._onVerify',
          'Talent profile updated successfully in catalog, now updating customer status',
        );
        await _updateCustomerStatus();
      } else {
        final errorMsg = (responseData is Map ? responseData['message'] : null) ??
            'Failed to update profile';
        HttpLogger.logEvent(
          'CompleteProfileBusinessInfo._onVerify',
          'Talent profile update returned failure: $errorMsg',
        );
      }

      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
      });

      if (isSuccess) {
        // Navigate to verification progress screen
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => const ProfileVerificationProgressScreen(),
          ),
          (route) => route.isFirst,
        );
      } else {
        final errorMsg = (responseData is Map ? responseData['message'] : null) ??
            'Failed to update profile';
        AppMessenger.showSnackBar(context, 
          SnackBar(
            content: Text(errorMsg.toString(),
                style: const TextStyle(color: Colors.white)),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e, stackTrace) {
      HttpLogger.logEvent(
        'CompleteProfileBusinessInfo._onVerify',
        'Exception while saving business profile: $e\n$stackTrace',
      );
      print('Error saving business profile: $e\n$stackTrace');
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
        final rawMsg = e.toString().replaceFirst('Exception: ', '');
        final displayMsg = rawMsg.contains('Failed to upload') ||
                rawMsg.contains('Talent profile') ||
                rawMsg.contains('Server returned')
            ? rawMsg
            : 'Could not save business profile: $rawMsg';
        AppMessenger.showSnackBar(context, 
          SnackBar(
            content: Text(displayMsg,
                style: const TextStyle(color: Colors.white)),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    _businessEmailController.dispose();
    _businessPhoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = _isTablet(screenWidth);
    final horizontalPad = _padH(screenWidth);
    final fieldGap = _fieldGap(screenHeight);
    final sectionGap = _sectionGap(screenHeight);
    final cateState = ref.watch(eventCategoriesStateProvider);
    final List<EventCategory> listOfCategories =
        List<EventCategory>.from(cateState.categories)
          ..sort((a, b) => a.name.compareTo(b.name));
    final listOfCategoryNames = listOfCategories.map((e) => e.name).toList();
    final bool isLoadingEvents =
        cateState.isLoading || _awaitingFirstEventFetch;

    final bool needsBackImage =
        _selectedGovtId == 'Driving License' || _selectedGovtId == 'Adhar Card';

    return Scaffold(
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

              // Title
              Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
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
                    SizedBox(height: fieldGap),
                    Text(
                      'Fill in your details to get more event opportunities.',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: _bodyFont(screenWidth),
                      ),
                      textScaleFactor: 1.0,
                    ),
                  ],
                ),
              ),

              SizedBox(height: sectionGap),

              // Form Content
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Business Information',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: _sectionFont(screenWidth),
                          fontWeight: FontWeight.bold,
                        ),
                        textScaleFactor: 1.0,
                      ),
                      SizedBox(height: sectionGap),

                      // Available events
                      Text(
                        'Available events',
                        style: TextStyle(
                          color: Colors.grey[300],
                          fontSize: _labelFont(screenWidth),
                        ),
                        textScaleFactor: 1.0,
                      ),
                      SizedBox(height: fieldGap),
                      GestureDetector(
                        onTap: isLoadingEvents
                            ? null
                            : () => _showEventsBottomSheet(listOfCategoryNames),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.04,
                            vertical: _fieldVPad(screenHeight),
                          ),
                          decoration: _fieldBoxDecoration(),
                          child: isLoadingEvents
                              ? const Center(
                                  child: GradientCircularProgressIndicator(),
                                )
                              : _selectedEvents.isEmpty
                                  ? Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'Select your available events',
                                            style: TextStyle(
                                              color: Colors.grey[400],
                                              fontSize: _labelFont(screenWidth),
                                            ),
                                            textScaleFactor: 1.0,
                                          ),
                                        ),
                                        Icon(
                                          Icons.keyboard_arrow_down,
                                          color: Colors.white,
                                          size: screenWidth * 0.06,
                                        ),
                                      ],
                                    )
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        ListView.separated(
                                          shrinkWrap: true,
                                          physics:
                                              const NeverScrollableScrollPhysics(),
                                          itemCount: _selectedEvents.length,
                                          separatorBuilder: (context, index) =>
                                              SizedBox(
                                                  height: screenHeight * 0.01),
                                          itemBuilder: (context, index) {
                                            final eventEntry = _selectedEvents
                                                .entries
                                                .elementAt(index);
                                            final eventName = eventEntry.key;
                                            final eventPrice = eventEntry.value;
                                            return Row(
                                              children: [
                                                Container(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal:
                                                        screenWidth * 0.04,
                                                    vertical:
                                                        screenHeight * 0.01,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    gradient: AppColors
                                                        .rainbowGradient,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: Text(
                                                    eventName,
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize:
                                                          screenWidth * 0.04,
                                                    ),
                                                    textScaleFactor: 1.0,
                                                  ),
                                                ),
                                                SizedBox(
                                                    width: screenWidth * 0.02),
                                                Container(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal:
                                                        screenWidth * 0.04,
                                                    vertical:
                                                        screenHeight * 0.008,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFF2A2A2A),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: Text(
                                                    '₹${eventPrice.toString().replaceAllMapped(
                                                          RegExp(
                                                              r'(\d{1,3})(?=(\d{3})+(?!\d))'),
                                                          (Match m) =>
                                                              '${m[1]},',
                                                        )}',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize:
                                                          screenWidth * 0.038,
                                                    ),
                                                    textScaleFactor: 1.0,
                                                  ),
                                                ),
                                                SizedBox(
                                                    width: screenWidth * 0.02),
                                                GestureDetector(
                                                  onTap: () {
                                                    setState(() {
                                                      _selectedEvents
                                                          .remove(eventName);
                                                    });
                                                  },
                                                  child: Container(
                                                    padding: EdgeInsets.all(
                                                        screenWidth * 0.02),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                          0xFF2A2A2A),
                                                      shape: BoxShape.circle,
                                                    ),
                                                    child: Icon(
                                                      Icons.close,
                                                      color: Colors.white,
                                                      size: screenWidth * 0.05,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                        SizedBox(height: fieldGap),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            Icon(
                                              Icons.keyboard_arrow_down,
                                              color: Colors.white,
                                              size: screenWidth * 0.06,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                        ),
                      ),

                      SizedBox(height: sectionGap),

                      // Business Contact Name
                      Text(
                        'Enter your Business Contact Name',
                        style: TextStyle(
                          color: Colors.grey[300],
                          fontSize: _labelFont(screenWidth),
                        ),
                        textScaleFactor: 1.0,
                      ),
                      SizedBox(height: fieldGap),
                      _businessTextField(
                        controller: _businessNameController,
                        hint: 'Enter your business contact name',
                        screenWidth: screenWidth,
                        screenHeight: screenHeight,
                      ),

                      SizedBox(height: sectionGap),

                      // Business Email
                      Text(
                        'Business Email',
                        style: TextStyle(
                          color: Colors.grey[300],
                          fontSize: _labelFont(screenWidth),
                        ),
                        textScaleFactor: 1.0,
                      ),
                      SizedBox(height: fieldGap),
                      _businessTextField(
                        controller: _businessEmailController,
                        hint: 'Enter your business email',
                        screenWidth: screenWidth,
                        screenHeight: screenHeight,
                        keyboardType: TextInputType.emailAddress,
                      ),

                      SizedBox(height: sectionGap),

                      // Business Phone Number
                      Text(
                        'Enter your Business Phone Number',
                        style: TextStyle(
                          color: Colors.grey[300],
                          fontSize: _labelFont(screenWidth),
                        ),
                        textScaleFactor: 1.0,
                      ),
                      SizedBox(height: fieldGap),
                      _businessTextField(
                        controller: _businessPhoneController,
                        hint: 'Enter your business phone number',
                        screenWidth: screenWidth,
                        screenHeight: screenHeight,
                        keyboardType: TextInputType.phone,
                      ),

                      SizedBox(height: sectionGap),

                      // Upload any government ID
                      Text(
                        _isGovtIdLocked
                            ? 'Government ID (Verified)'
                            : 'Upload any government ID',
                        style: TextStyle(
                          color: Colors.grey[300],
                          fontSize: _labelFont(screenWidth),
                        ),
                        textScaleFactor: 1.0,
                      ),
                      SizedBox(height: fieldGap),
                      if (_isGovtIdLocked && _selectedGovtId != null)
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.04,
                            vertical: _fieldVPad(screenHeight),
                          ),
                          decoration: _fieldBoxDecoration(),
                          child: Text(
                            _selectedGovtId!,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: _labelFont(screenWidth),
                            ),
                            textScaleFactor: 1.0,
                          ),
                        )
                      else
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.04,
                          ),
                          decoration: _fieldBoxDecoration(),
                          child: DropdownButton<String>(
                            value: _selectedGovtId,
                            isExpanded: true,
                            underline: const SizedBox(),
                            dropdownColor: _fieldFillColor,
                            icon: const Icon(Icons.keyboard_arrow_down,
                                color: Colors.white),
                            hint: Text(
                              'Select',
                              style: TextStyle(
                                color: Colors.grey[400],
                                fontSize: _labelFont(screenWidth),
                              ),
                              textScaleFactor: 1.0,
                            ),
                            items: _govtIdOptions.map((String id) {
                              return DropdownMenuItem<String>(
                                value: id,
                                child: Text(
                                  id,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: _labelFont(screenWidth),
                                  ),
                                  textScaleFactor: 1.0,
                                ),
                              );
                            }).toList(),
                            onChanged: (String? value) {
                              setState(() {
                                _selectedGovtId = value;
                                // Reset images when changing ID type
                                _frontImage = null;
                                _backImage = null;
                                _govtIdFrontUrl = null;
                                _govtIdBackUrl = null;
                              });
                            },
                          ),
                        ),

                      // Front Image Upload
                      if (_selectedGovtId != null) ...[
                        SizedBox(height: sectionGap),
                        _govtIdUploadTile(
                          onTap: _isGovtIdLocked ? null : _pickFrontImage,
                          label: 'Upload Front Image',
                          screenWidth: screenWidth,
                          fieldGap: fieldGap,
                          imageProvider: _govtIdImageProvider(
                            localImage: _frontImage,
                            networkUrl: _govtIdFrontUrl,
                          ),
                          showPlaceholder: _frontImage == null &&
                              (_govtIdFrontUrl == null ||
                                  _govtIdFrontUrl!.isEmpty),
                        ),
                      ],

                      // Back Image Upload (for Driving License and Adhar Card)
                      if (needsBackImage) ...[
                        SizedBox(height: sectionGap),
                        _govtIdUploadTile(
                          onTap: _isGovtIdLocked ? null : _pickBackImage,
                          label: 'Upload Back Image',
                          screenWidth: screenWidth,
                          fieldGap: fieldGap,
                          imageProvider: _govtIdImageProvider(
                            localImage: _backImage,
                            networkUrl: _govtIdBackUrl,
                          ),
                          showPlaceholder: _backImage == null &&
                              (_govtIdBackUrl == null ||
                                  _govtIdBackUrl!.isEmpty),
                        ),
                      ],

                      SizedBox(height: sectionGap),

                      // Verify button
                      SizedBox(
                        width: double.infinity,
                        child: GradientButton(
                          onPressed: _isSubmitting ? null : _onVerify,
                          borderRadius: 22,
                          padding: EdgeInsets.symmetric(
                            vertical: screenHeight * 0.015,
                          ),
                          child: _isSubmitting
                              ? const GradientCircularProgressIndicator()
                              : Text(
                                  'Verify',
                                  style: TextStyle(
                                    color: Color(0xFF131313),
                                    fontSize: screenWidth * 0.045,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textScaleFactor: 1.0,
                                ),
                        ),
                      ),

                      SizedBox(height: fieldGap),

                      // Footer text
                      Center(
                        child: Text(
                          'You can edit your details anytime later.',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: screenWidth * 0.035,
                          ),
                          textScaleFactor: 1.0,
                        ),
                      ),

                      SizedBox(height: sectionGap),
                    ],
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

// {
//   "name": "Aravindh seiju",
//   "email": "aravindh@gmail.com",
//   "phone_number": "6381872183",
//   "status": "approved",
//   "organization_id": 23,
//   "is_active": true,
//   "about": "Seiju took part in various cultural events and performed mimicry and hosted multiple events as emcee during his college years. After completing his studies, he moved to Chennai to pursue his career in cinema and television. During his initial days in Chennai, he struggled a lot along with his best friend Vishnu while pursuing their career in cinema by attending auditions in various channels and was rejected then.",
//   "age": 0,
//   "assets": [
//     {
//       "image_source": "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192176899%20-%201000236434.jpg",
//       "image_width": 0,
//       "image_height": 0
//     },
//     {
//       "image_source": "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192177522%20-%201000236433.jpg",
//       "image_width": 0,
//       "image_height": 0
//     },
//     {
//       "image_source": "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192178224%20-%201000236432.jpg",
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
//     {
//       "id": 54,
//       "categories": "Flim Actor",
//       "path": "/Flim Actor"
//     }
//   ],
//   "govt_id_front_url": "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192247757%20-%201000236433.jpg",
//   "govt_id_type": "Pan Card",
//   "industry_experiences": "5",
//   "modified_by": 17,
//   "product_type": " ",
//   "profile_image": "https://ecbee-labes-images1.s3.ap-south-1.amazonaws.com/Hot/Product/1775192176899%20-%201000236434.jpg",
//   "sku": "Aravindhseiju_SKU",
//   "pr_manage_events": true,
//   "categorynames": [
//     {
//       "name": "Flim Actor"
//     },
//     {
//       "name": "MC"
//     },
//     {
//       "name": "Music"
//     }
//   ],
//   "parentcategories": [
//     {
//       "name": "Flim Actor"
//     },
//     {
//       "name": "MC"
//     },
//     {
//       "name": "Music"
//     }
//   ],
//   "search": [
//     {
//       "name": "Aravindhseiju_SKU",
//       "type": "SKU"
//     },
//     {
//       "name": "Aravindh seiju",
//       "type": "Product Name"
//     },
//     {
//       "name": "Flim Actor",
//       "type": "Category",
//       "name1": "Flim Actor"
//     },
//     {
//       "name": "MC",
//       "type": "Category",
//       "name1": "MC"
//     },
//     {
//       "name": "Music",
//       "type": "Category",
//       "name1": "Music"
//     }
//   ],
//   "weight_range": "0-20",
//   "govt_id_back_url": "",
//   "gender": "Male",
//   "industry": "Tamil",
//   "date_of_birth": "1995-01-01",
//   "category": [
//     "Flim Actor"
//   ],
//   "notable_works": [
//     "Ayyanar Thunai",
//     "Kana Kaanum Kaalangal",
//     "Black Sheep"
//   ],
//   "awards": [
//     "Find of the year - Male (2025)"
//   ],
//   "height": "5.9",
//   "weight": "80",
//   "eye_color": "Black",
//   "tattoo": false,
//   "skin_tone": "Wheatish",
//   "city": "Chennai",
//   "language_spoken": [
//     "English",
//     "Hindi",
//     "Malayalam",
//     "Telugu"
//   ],
//   "performance_language": [
//     "English",
//     "Hindi",
//     "Tamil"
//   ],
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
// }
