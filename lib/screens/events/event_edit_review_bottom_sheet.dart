import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/models/event_category_model.dart';
import 'package:house_of_talent/providers/pre_selected_talent_provider.dart';
import 'package:house_of_talent/screens/events/event_flow_helpers.dart';
import 'package:house_of_talent/screens/events/events_providers.dart';
import 'package:house_of_talent/screens/home/home_providers.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/utils/category_utils.dart';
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
  required List<Map<String, dynamic>> talents,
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
    _eventTime = widget.eventDetails['event_time']?.toString() ?? _timeSlots.first;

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
      final talentsState = ref.read(homeTalentsProvider);
      if (talentsState.categories.isEmpty) {
        await ref.read(homeTalentsProvider.notifier).fetchTalentsAndCategories();
      }

      var names = CategoryUtils.namesFromHomeTalentCategories(
        ref.read(homeTalentsProvider).categories,
      );
      if (names.isEmpty) {
        names = await CategoryUtils.fetchNamesFromFilterProducts();
      }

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
      initialDate: _eventDate.isBefore(oneWeekFromNow)
          ? oneWeekFromNow
          : _eventDate,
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

    if (_selectedEventType == null ||
        _eventNameController.text.trim().isEmpty ||
        _selectedTalentCategories.isEmpty ||
        _addressController.text.trim().isEmpty ||
        _cityController.text.trim().isEmpty ||
        _stateController.text.trim().isEmpty ||
        _zipController.text.trim().isEmpty ||
        _aboutController.text.trim().isEmpty) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Please fill all required fields'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_zipController.text.trim().length != 6) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Pincode must be exactly 6 digits'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final categoriesState = ref.read(eventCategoriesStateProvider);
    final categoryIndexMap = <String, int>{
      for (final c in categoriesState.categories) c.name: c.id,
    };
    final eventId = categoryIndexMap[_selectedEventType] ?? _eventCategoryId;

    setState(() => _isSaving = true);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: GradientCircularProgressIndicator(),
      ),
    );

    try {
      final maximumPrice = _priceRange.end.toInt();
      final result = await EventFlowHelpers.filterTalents(
        ref: ref,
        eventName: _eventNameController.text.trim(),
        eventCategoryId: eventId,
        eventCategoryName: _selectedEventType!,
        eventDate: _eventDate,
        eventTime: _eventTime,
        address: _addressController.text.trim(),
        city: _cityController.text.trim(),
        state: _stateController.text.trim(),
        zip: _zipController.text.trim(),
        aboutEvent: _aboutController.text.trim(),
        selectedCategories: _selectedTalentCategories.toList(),
        maximumPrice: maximumPrice,
        lockedBookNowCategory: _lockedBookNowCategory,
      );

      if (Navigator.canPop(context)) Navigator.pop(context);
      setState(() => _isSaving = false);
      if (!mounted) return;

      if (!result.success) {
        AppMessenger.showSnackBar(context, 
          SnackBar(
            content: Text(result.message ?? 'Failed to filter talents'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      widget.onSaved(
        eventName: result.eventName,
        eventCategoryId: result.eventCategoryId,
        eventCategoryName: result.eventCategoryName,
        eventDate: result.eventDate,
        eventDetails: result.eventDetails,
        talents: result.talents,
      );
      Navigator.pop(context);
    } catch (_) {
      if (Navigator.canPop(context)) Navigator.pop(context);
      setState(() => _isSaving = false);
      if (!mounted) return;
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Failed to filter talents'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final categoriesState = ref.watch(eventCategoriesStateProvider);
    final List<EventCategory> categories = categoriesState.categories;
    final eventTypes = categories.map((c) => c.name).toList();
    final sliderMin = _dragFloorPrice;
    final sliderValues = RangeValues(
      0,
      _priceRange.end < sliderMin ? sliderMin : _priceRange.end,
    );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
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
                eventTypes,
                sliderValues,
                sliderMin,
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
    List<String> eventTypes,
    RangeValues sliderValues,
    double sliderMin,
  ) {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('Select event type', screenWidth),
          SizedBox(height: screenHeight * 0.01),
          _dropdownContainer(
            screenWidth,
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: eventTypes.contains(_selectedEventType)
                    ? _selectedEventType
                    : (eventTypes.isNotEmpty ? eventTypes.first : null),
                isExpanded: true,
                dropdownColor: const Color(0xFF3A3A3A),
                icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white),
                style: TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
                items: eventTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) => setState(() => _selectedEventType = v),
              ),
            ),
          ),
          SizedBox(height: screenHeight * 0.02),
          _label('Event name', screenWidth),
          SizedBox(height: screenHeight * 0.01),
          _dropdownContainer(
            screenWidth,
            TextField(
              controller: _eventNameController,
              style: TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
              decoration: const InputDecoration(
                hintText: 'Type your event name...',
                hintStyle: TextStyle(color: Colors.grey),
                border: InputBorder.none,
              ),
            ),
          ),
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
                    style: TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
                  ),
                  Icon(Icons.calendar_today, color: Colors.white, size: screenWidth * 0.06),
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
                    color: isSelected ? AppColors.rainbowAccent : const Color(0xFF3A3A3A),
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: Text(slot, style: TextStyle(color: Colors.white, fontSize: screenWidth * 0.038)),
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
              style: TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
              decoration: const InputDecoration(
                hintText: 'Type here about your event',
                hintStyle: TextStyle(color: Colors.grey),
                border: InputBorder.none,
              ),
            ),
          ),
          SizedBox(height: screenHeight * 0.02),
          _label('Event Address', screenWidth),
          SizedBox(height: screenHeight * 0.01),
          _dropdownContainer(
            screenWidth,
            TextField(
              controller: _addressController,
              maxLines: 2,
              style: TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
              decoration: const InputDecoration(
                hintText: 'Enter the event address',
                hintStyle: TextStyle(color: Colors.grey),
                border: InputBorder.none,
              ),
            ),
          ),
          SizedBox(height: screenHeight * 0.015),
          _label('City', screenWidth),
          SizedBox(height: screenHeight * 0.008),
          _dropdownContainer(
            screenWidth,
            TextField(
              controller: _cityController,
              style: TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
          SizedBox(height: screenHeight * 0.015),
          _label('State', screenWidth),
          SizedBox(height: screenHeight * 0.008),
          _dropdownContainer(
            screenWidth,
            TextField(
              controller: _stateController,
              style: TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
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
                style: TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
                decoration: const InputDecoration(
                  counterText: '',
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
          SizedBox(height: screenHeight * 0.02),
          _label('Select talent category', screenWidth),
          SizedBox(height: screenHeight * 0.01),
          _dropdownContainer(
            screenWidth,
            _isLoadingCategories
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: GradientCircularProgressIndicator(),
                    ),
                  )
                : Wrap(
                    spacing: screenWidth * 0.02,
                    runSpacing: screenHeight * 0.01,
                    children: _talentCategories.map((category) {
                      final isLocked = _lockedBookNowCategory == category;
                      final isSelected = _selectedTalentCategories.contains(category);
                      return GestureDetector(
                        onTap: () {
                          if (isLocked) return;
                          setState(() {
                            if (isSelected) {
                              _selectedTalentCategories.remove(category);
                            } else {
                              _selectedTalentCategories.add(category);
                            }
                          });
                        },
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.03,
                            vertical: screenHeight * 0.01,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.rainbowAccent : const Color(0xFF3A3A3A),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isSelected ? AppColors.rainbowAccent : Colors.grey[700]!,
                            ),
                          ),
                          child: Text(
                            category,
                            style: TextStyle(color: Colors.white, fontSize: screenWidth * 0.034),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ),
          if (_showPriceRangeSection) ...[
            SizedBox(height: screenHeight * 0.02),
            _label('Price range', screenWidth),
            SizedBox(height: screenHeight * 0.01),
            _dropdownContainer(
              screenWidth,
              Column(
                children: [
                  SliderTheme(
                    data: SliderThemeData(
                      trackHeight: 4,
                      activeTrackColor: AppColors.rainbowAccent,
                      inactiveTrackColor: Colors.grey[700],
                      thumbColor: AppColors.rainbowAccent,
                      rangeThumbShape: const _RightOnlyRangeThumbShape(enabledThumbRadius: 12),
                    ),
                    child: RangeSlider(
                      values: sliderValues,
                      min: 0,
                      max: _maxPrice,
                      divisions: 100,
                      onChanged: (values) {
                        setState(() {
                          _priceRange = RangeValues(
                            0,
                            values.end < sliderMin ? sliderMin : values.end,
                          );
                        });
                      },
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: GradientColorize(
                      child: Text(
                      'Up to ₹${sliderValues.end.toInt()}',
                      style: TextStyle(color: Colors.white, fontSize: screenWidth * 0.04),
                    ),
                    ),
                  ),
                ],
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

  Widget _dropdownContainer(double screenWidth, Widget child) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF3A3A3A),
        borderRadius: BorderRadius.circular(15),
      ),
      child: child,
    );
  }
}
