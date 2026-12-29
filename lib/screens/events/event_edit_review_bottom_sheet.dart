import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/models/event_category_model.dart';
import 'package:house_of_talent/providers/pre_selected_talent_provider.dart';
import 'package:house_of_talent/screens/events/event_flow_helpers.dart';
import 'package:house_of_talent/screens/events/events_providers.dart';
import 'package:house_of_talent/services/category_service.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';

import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class _RightOnlyRangeThumbShape extends RangeSliderThumbShape {
  const _RightOnlyRangeThumbShape({this.enabledThumbRadius = 12});

  final double enabledThumbRadius;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) {
    return Size.fromRadius(enabledThumbRadius);
  }

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    bool isDiscrete = false,
    bool isEnabled = false,
    bool isOnTop = false,
    required SliderThemeData sliderTheme,
    TextDirection textDirection = TextDirection.ltr,
    Thumb thumb = Thumb.start,
    bool isPressed = false,
  }) {
    if (thumb == Thumb.start) return;
    final Canvas canvas = context.canvas;
    final Paint paint = Paint()
      ..color = sliderTheme.thumbColor ?? AppColors.rainbowAccent;
    canvas.drawCircle(center, enabledThumbRadius, paint);
  }
}

typedef EventEditSheetSaved = void Function({
  required String eventName,
  required int eventCategoryId,
  required String eventCategoryName,
  required String eventDate,
  required Map<String, dynamic> eventDetails,
});

class EventEditReviewBottomSheet extends ConsumerStatefulWidget {
  final String eventName;
  final int eventCategoryId;
  final String eventCategoryName;
  final String eventDate;
  final Map<String, dynamic> eventDetails;
  final EventEditSheetSaved onSaved;

  const EventEditReviewBottomSheet({
    super.key,
    required this.eventName,
    required this.eventCategoryId,
    required this.eventCategoryName,
    required this.eventDate,
    required this.eventDetails,
    required this.onSaved,
  });

  static Future<void> show({
    required BuildContext context,
    required String eventName,
    required int eventCategoryId,
    required String eventCategoryName,
    required String eventDate,
    required Map<String, dynamic> eventDetails,
    required EventEditSheetSaved onSaved,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E1E),
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => EventEditReviewBottomSheet(
        eventName: eventName,
        eventCategoryId: eventCategoryId,
        eventCategoryName: eventCategoryName,
        eventDate: eventDate,
        eventDetails: eventDetails,
        onSaved: onSaved,
      ),
    );
  }

  @override
  ConsumerState<EventEditReviewBottomSheet> createState() =>
      _EventEditReviewBottomSheetState();
}

class _EventEditReviewBottomSheetState
    extends ConsumerState<EventEditReviewBottomSheet> {
  static const _timeSlots = ['Morning', 'Afternoon', 'Evening', 'Night'];
  static const _maxPrice = 1000000.0;

  bool _isSaving = false;
  bool _isLoadingCategories = false;
  final Map<String, String> _errors = {};
  bool _hasSubmitted = false;

  void _updateFieldError(String fieldKey) {
    if (!_hasSubmitted) return;
    setState(() {
      final error = _getFieldError(fieldKey);
      if (error == null) {
        _errors.remove(fieldKey);
      } else {
        _errors[fieldKey] = error;
      }
    });
  }

  String? _getFieldError(String fieldKey) {
    switch (fieldKey) {
      case 'name':
        if (_eventNameController.text.trim().isEmpty) return 'Please enter event name';
        return null;
      case 'about':
        if (_aboutController.text.trim().isEmpty) return 'Please enter details about the event';
        return null;
      case 'address':
        if (_addressController.text.trim().isEmpty) return 'Please enter event address';
        return null;
      case 'city':
        if (_cityController.text.trim().isEmpty) return 'Please enter city';
        return null;
      case 'state':
        if (_stateController.text.trim().isEmpty) return 'Please enter state';
        return null;
      case 'zip':
        final zip = _zipController.text.trim();
        if (zip.isEmpty) return 'Please enter pincode';
        if (zip.length != 6) return 'Pincode must be exactly 6 digits';
        return null;
      default:
        return null;
    }
  }

  bool _validateFields() {
    final fields = ['name', 'about', 'address', 'city', 'state', 'zip'];
    final Map<String, String> newErrors = {};
    for (final f in fields) {
      final err = _getFieldError(f);
      if (err != null) {
        newErrors[f] = err;
      }
    }
    setState(() {
      _errors.clear();
      _errors.addAll(newErrors);
    });
    return newErrors.isEmpty;
  }

  late String _eventName;
  late int _eventCategoryId;
  late String _eventCategoryName;
  late DateTime _eventDate;
  late String _eventTime;
  late TextEditingController _addressController;
  late TextEditingController _cityController;
  late TextEditingController _stateController;
  late TextEditingController _zipController;
  late TextEditingController _aboutController;
  late TextEditingController _eventNameController;

  String? _selectedEventType;
  final Set<String> _selectedTalentCategories = {};
  String? _lockedBookNowCategory;
  RangeValues _priceRange = const RangeValues(0, _maxPrice);
  int? _bookNowTalentPriceFloor;
  List<String> _talentCategories = [];

  @override
  void initState() {
    super.initState();
    _initFromProps();
    _fetchTalentCategories();
    _loadBookNowTalentPriceFloor();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(eventCategoriesStateProvider.notifier).fetchEventCategories();
    });
  }

  void _initFromProps() {
    _eventName = widget.eventName;
    _eventCategoryId = widget.eventCategoryId;
    _eventCategoryName = widget.eventCategoryName;
    _selectedEventType = widget.eventCategoryName;
    _eventDate = DateTime.tryParse(widget.eventDate) ?? DateTime.now();
    _eventTime =
        widget.eventDetails['event_time']?.toString() ?? _timeSlots.first;

    final location =
        Map<String, dynamic>.from(widget.eventDetails['event_location'] ?? {});
    _addressController = TextEditingController(
      text: location['address']?.toString() ?? '',
    );
    _cityController = TextEditingController(
      text: location['city']?.toString() ?? '',
    );
    _stateController = TextEditingController(
      text: location['state']?.toString() ?? '',
    );
    _zipController = TextEditingController(
      text: location['zip']?.toString() ?? '',
    );
    _aboutController = TextEditingController(
      text: widget.eventDetails['about_event']?.toString() ?? '',
    );
    _eventNameController = TextEditingController(text: _eventName);
    _eventNameController.addListener(() => _updateFieldError('name'));
    _aboutController.addListener(() => _updateFieldError('about'));
    _addressController.addListener(() => _updateFieldError('address'));
    _cityController.addListener(() => _updateFieldError('city'));
    _stateController.addListener(() => _updateFieldError('state'));
    _zipController.addListener(() => _updateFieldError('zip'));

    final rawCategories = widget.eventDetails['talent_category'];
    if (rawCategories is List) {
      _selectedTalentCategories.addAll(
        rawCategories.map((c) => c.toString()).where((c) => c.isNotEmpty),
      );
    }

    final maxPriceRaw = widget.eventDetails['maximum_price'];
    final maxPrice = maxPriceRaw is int
        ? maxPriceRaw.toDouble()
        : double.tryParse(maxPriceRaw?.toString() ?? '') ?? _maxPrice;
    _priceRange = RangeValues(0, maxPrice.clamp(0, _maxPrice));
  }

  @override
  void dispose() {
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _zipController.dispose();
    _aboutController.dispose();
    _eventNameController.dispose();
    super.dispose();
  }

  Future<void> _fetchTalentCategories() async {
    if (!mounted) return;
    setState(() => _isLoadingCategories = true);
    try {
      final names = await CategoryService.fetchCategoryNames();

      final preSelectedTalentId = ref.read(preSelectedTalentIdProvider);
      final preSelectedCategory = _normalizeCategoryValue(
        ref.read(preSelectedTalentCategoryProvider),
        _eventCategoryName,
      );

      if (!mounted) return;
      setState(() {
        _talentCategories = names;
        if (preSelectedTalentId != null) {
          _lockedBookNowCategory = preSelectedCategory;
          if (!_talentCategories.contains(preSelectedCategory)) {
            _talentCategories = [..._talentCategories, preSelectedCategory];
          }
          if (_selectedTalentCategories.isEmpty) {
            _selectedTalentCategories.add(preSelectedCategory);
          }
        } else if (_selectedTalentCategories.isEmpty &&
            _talentCategories.isNotEmpty) {
          _selectedTalentCategories.add(_talentCategories.first);
        }
        _isLoadingCategories = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingCategories = false);
    }
  }

  Future<void> _loadBookNowTalentPriceFloor() async {
    final preSelectedTalentId = ref.read(preSelectedTalentIdProvider);
    if (preSelectedTalentId == null) return;

    try {
      final response = await TalentService.getTalentById(preSelectedTalentId);
      final parsed = jsonDecode(response.body);
      final data = parsed['result']?['data'];
      if (data is! List || data.isEmpty) return;
      final talent = Map<String, dynamic>.from(data.first as Map);
      final int? floor = _extractEventPriceFromTalent(talent);
      if (floor == null || floor < 0 || !mounted) return;
      setState(() {
        _bookNowTalentPriceFloor = floor;
        if (_priceRange.end < floor) {
          _priceRange = RangeValues(0, floor.toDouble());
        }
      });
    } catch (_) {}
  }

  String _normalizeCategoryValue(dynamic raw, String fallback) {
    if (raw == null) return fallback;
    final value = raw.toString().trim();
    if (value.isEmpty) return fallback;
    final match = RegExp(r'^\{name:\s*(.+)\}$').firstMatch(value);
    if (match != null) return match.group(1)?.trim() ?? fallback;
    return value;
  }

  int? _extractEventPriceFromTalent(Map<String, dynamic> talent) {
    final availableEvents = talent['available_events'];
    if (availableEvents is! List) return null;
    final String targetName = _eventCategoryName.trim().toLowerCase();

    int? parsePrice(dynamic value) {
      if (value is int) return value;
      if (value is double) return value.toInt();
      if (value is String) {
        final cleaned = value.replaceAll(',', '').replaceAll('₹', '').trim();
        return int.tryParse(cleaned) ?? double.tryParse(cleaned)?.toInt();
      }
      return null;
    }

    int? firstValidPrice;
    for (final item in availableEvents) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final dynamic eventId = map['id'] ?? map['event_id'];
      final String eventName =
          (map['name'] ?? '').toString().trim().toLowerCase();
      final details = map['details'];
      final dynamic priceRaw =
          (details is Map) ? details['price'] : map['price'];
      final int? parsedPrice = parsePrice(priceRaw);
      firstValidPrice ??= parsedPrice;

      final bool idMatch = eventId?.toString() == _eventCategoryId.toString();
      final bool nameMatch = eventName == targetName;
      if (idMatch || nameMatch) return parsedPrice;
    }
    return firstValidPrice;
  }

  bool get _isBookNowFlow => ref.read(preSelectedTalentIdProvider) != null;

  bool get _hasAdditionalBookNowCategories {
    if (!_isBookNowFlow || _lockedBookNowCategory == null) return true;
    return _selectedTalentCategories.any((c) => c != _lockedBookNowCategory);
  }

  bool get _showPriceRangeSection =>
      !_isBookNowFlow || _hasAdditionalBookNowCategories;

  double get _dragFloorPrice {
    if (_isBookNowFlow &&
        _showPriceRangeSection &&
        _bookNowTalentPriceFloor != null) {
      final floor = _bookNowTalentPriceFloor!.toDouble();
      if (floor >= _maxPrice) return _maxPrice - 1;
      return floor;
    }
    return 0;
  }

  Future<void> _selectDate() async {
    final DateTime oneWeekFromNow = DateTime.now().add(const Duration(days: 7));
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate:
          _eventDate.isBefore(oneWeekFromNow) ? oneWeekFromNow : _eventDate,
      firstDate: oneWeekFromNow,
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.rainbowAccent,
              onPrimary: Colors.white,
              surface: Color(0xFF2A2A2A),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _eventDate = picked);
    }
  }

  Future<void> _onSave() async {
    FocusScope.of(context).unfocus();
    _hasSubmitted = true;
    if (!_validateFields()) {
      return;
    }

    setState(() => _isSaving = true);
    final eventDetails = Map<String, dynamic>.from(widget.eventDetails);
    eventDetails['event_time'] = _eventTime;
    eventDetails['event_location'] = {
      'address': _addressController.text.trim(),
      'city': _cityController.text.trim(),
      'state': _stateController.text.trim(),
      'zip': _zipController.text.trim(),
    };
    eventDetails['about_event'] = _aboutController.text.trim();
    final formattedDate =
        '${_eventDate.year}-${_eventDate.month.toString().padLeft(2, '0')}-${_eventDate.day.toString().padLeft(2, '0')}';

    widget.onSaved(
      eventName: _eventNameController.text.trim(),
      eventCategoryId: _eventCategoryId,
      eventCategoryName: _eventCategoryName,
      eventDate: formattedDate,
      eventDetails: eventDetails,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: screenHeight * 0.92,
        child: Column(
          children: [
            SizedBox(height: screenHeight * 0.015),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[700],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(screenWidth * 0.04),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Edit Event Details',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.05,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _buildEditForm(
                screenWidth,
                screenHeight,
              ),
            ),
            Padding(
              padding: EdgeInsets.all(screenWidth * 0.04),
              child: SizedBox(
                width: double.infinity,
                height: 44,
                child: GradientButton(
                  onPressed: _isSaving ? null : _onSave,
                  borderRadius: 22,
                  child: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: GradientCircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Save',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditForm(
    double screenWidth,
    double screenHeight,
  ) {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('Event name', screenWidth),
          SizedBox(height: screenHeight * 0.01),
          _dropdownContainer(
            screenWidth,
            TextField(
              controller: _eventNameController,
              style:
                  TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
              decoration: const InputDecoration(
                hintText: 'Type your event name...',
                hintStyle: TextStyle(color: Colors.grey),
                border: InputBorder.none,
              ),
            ),
            hasError: _errors['name'] != null,
          ),
          if (_errors['name'] != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                _errors['name']!,
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          SizedBox(height: screenHeight * 0.02),
          _label('Select event date', screenWidth),
          SizedBox(height: screenHeight * 0.01),
          GestureDetector(
            onTap: _selectDate,
            child: _dropdownContainer(
              screenWidth,
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_eventDate.day.toString().padLeft(2, '0')}/${_eventDate.month.toString().padLeft(2, '0')}/${_eventDate.year}',
                    style: TextStyle(
                        color: Colors.white, fontSize: screenWidth * 0.04),
                  ),
                  Icon(Icons.calendar_today,
                      color: Colors.white, size: screenWidth * 0.06),
                ],
              ),
            ),
          ),
          SizedBox(height: screenHeight * 0.02),
          _label('Select event time', screenWidth),
          SizedBox(height: screenHeight * 0.01),
          Wrap(
            spacing: screenWidth * 0.03,
            runSpacing: screenHeight * 0.012,
            children: _timeSlots.map((slot) {
              final isSelected = _eventTime == slot;
              return GestureDetector(
                onTap: () => setState(() => _eventTime = slot),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.045,
                    vertical: screenHeight * 0.012,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.rainbowAccent
                        : const Color(0xFF3A3A3A),
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: Text(slot,
                      style: TextStyle(
                          color: Colors.white, fontSize: screenWidth * 0.038)),
                ),
              );
            }).toList(),
          ),
          SizedBox(height: screenHeight * 0.02),
          _label('About Event', screenWidth),
          SizedBox(height: screenHeight * 0.01),
          _dropdownContainer(
            screenWidth,
            TextField(
              controller: _aboutController,
              maxLines: 3,
              style:
                  TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
              decoration: const InputDecoration(
                hintText: 'Type here about your event',
                hintStyle: TextStyle(color: Colors.grey),
                border: InputBorder.none,
              ),
            ),
            hasError: _errors['about'] != null,
          ),
          if (_errors['about'] != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                _errors['about']!,
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          SizedBox(height: screenHeight * 0.02),
          _label('Event Address', screenWidth),
          SizedBox(height: screenHeight * 0.01),
          _dropdownContainer(
            screenWidth,
            TextField(
              controller: _addressController,
              maxLines: 2,
              style:
                  TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
              decoration: const InputDecoration(
                hintText: 'Enter the event address',
                hintStyle: TextStyle(color: Colors.grey),
                border: InputBorder.none,
              ),
            ),
            hasError: _errors['address'] != null,
          ),
          if (_errors['address'] != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                _errors['address']!,
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          SizedBox(height: screenHeight * 0.015),
          _label('City', screenWidth),
          SizedBox(height: screenHeight * 0.008),
          _dropdownContainer(
            screenWidth,
            TextField(
              controller: _cityController,
              style:
                  TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
              decoration: const InputDecoration(
                hintText: 'Enter city',
                hintStyle: TextStyle(color: Colors.grey),
                border: InputBorder.none,
              ),
            ),
            hasError: _errors['city'] != null,
          ),
          if (_errors['city'] != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                _errors['city']!,
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          SizedBox(height: screenHeight * 0.015),
          _label('State', screenWidth),
          SizedBox(height: screenHeight * 0.008),
          _dropdownContainer(
            screenWidth,
            TextField(
              controller: _stateController,
              style:
                  TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
              decoration: const InputDecoration(
                hintText: 'Enter state',
                hintStyle: TextStyle(color: Colors.grey),
                border: InputBorder.none,
              ),
            ),
            hasError: _errors['state'] != null,
          ),
          if (_errors['state'] != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                _errors['state']!,
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          SizedBox(height: screenHeight * 0.015),
          _label('ZIP / postcode', screenWidth),
          SizedBox(height: screenHeight * 0.008),
          SizedBox(
            width: screenWidth * 0.5,
            child: _dropdownContainer(
              screenWidth,
              TextField(
                controller: _zipController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: TextStyle(
                    color: Colors.white, fontSize: screenWidth * 0.04),
                decoration: const InputDecoration(
                  counterText: '',
                  hintText: 'Postcode',
                  hintStyle: TextStyle(color: Colors.grey),
                  border: InputBorder.none,
                ),
              ),
              hasError: _errors['zip'] != null,
            ),
          ),
          if (_errors['zip'] != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                _errors['zip']!,
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          SizedBox(height: screenHeight * 0.02),
        ],
      ),
    );
  }

  Widget _label(String text, double screenWidth) {
    return Text(
      text,
      style: TextStyle(
        color: Colors.white,
        fontSize: screenWidth * 0.042,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _dropdownContainer(double screenWidth, Widget child, {bool hasError = false}) {
    return Container(
      width: double.infinity,
      padding:
          EdgeInsets.symmetric(horizontal: screenWidth * 0.04, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF3A3A3A),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: hasError ? Colors.redAccent : Colors.transparent,
          width: 1,
        ),
      ),
      child: child,
    );
  }
}
