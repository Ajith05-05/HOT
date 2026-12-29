import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/services/category_service.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/screens/events/event_flow_helpers.dart';
import 'package:house_of_talent/screens/events/talent_selection_screen.dart';
import 'package:house_of_talent/providers/pre_selected_talent_provider.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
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

class CreateEventStep3Screen extends ConsumerStatefulWidget {
  final String eventType;
  final int eventID;
  final String eventName;
  final DateTime eventDate;
  final String eventTime;
  final String address;
  final String city;
  final String state;
  final String zip;
  final String aboutEvent;

  const CreateEventStep3Screen({
    super.key,
    required this.eventType,
    required this.eventID,
    required this.eventName,
    required this.eventDate,
    required this.eventTime,
    required this.address,
    required this.city,
    required this.state,
    required this.zip,
    required this.aboutEvent,
  });

  @override
  ConsumerState<CreateEventStep3Screen> createState() =>
      _CreateEventStep3ScreenState();
}

class _CreateEventStep3ScreenState
    extends ConsumerState<CreateEventStep3Screen> {
  final Set<String> _selectedTalentCategories = {};
  String? _lockedBookNowCategory;
  RangeValues _priceRange = const RangeValues(0, 1000000);
  final double _maxPrice = 1000000;
  int? _bookNowTalentPriceFloor;
  bool _isLoading = false;
  String? _categoryError;

  List<String> _talentCategories = [];
  bool _isLoadingCategories = false;

  @override
  void initState() {
    super.initState();
    _fetchCategories();
    _loadBookNowTalentPriceFloor();
  }

  Future<void> _fetchCategories() async {
    if (!mounted) return;
    setState(() => _isLoadingCategories = true);

    try {
      final names = await CategoryService.fetchCategoryNames();

      if (!mounted) return;
      setState(() {
        _talentCategories = names;
        final preSelectedTalentId = ref.read(preSelectedTalentIdProvider);
        final preSelectedCategory = _normalizeCategoryValue(
          ref.read(preSelectedTalentCategoryProvider),
          widget.eventType,
        );

        if (preSelectedTalentId != null) {
          _lockedBookNowCategory = preSelectedCategory;
          if (!_talentCategories.contains(preSelectedCategory)) {
            _talentCategories = [..._talentCategories, preSelectedCategory];
          }
          _selectedTalentCategories
            ..clear()
            ..add(preSelectedCategory);
        } else if (_talentCategories.isNotEmpty &&
            _selectedTalentCategories.isEmpty) {
          _selectedTalentCategories.add(_talentCategories.first);
        }
        _isLoadingCategories = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingCategories = false);
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  String _normalizeCategoryValue(dynamic raw, String fallback) {
    if (raw == null) return fallback;
    final value = raw.toString().trim();
    if (value.isEmpty) return fallback;
    final match = RegExp(r'^\{name:\s*(.+)\}$').firstMatch(value);
    if (match != null) return match.group(1)?.trim() ?? fallback;
    return value;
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
      if (floor == null || floor < 0) return;

      if (!mounted) return;
      setState(() {
        _bookNowTalentPriceFloor = floor;
        if (_priceRange.start < floor) {
          _priceRange = RangeValues(floor.toDouble(), _priceRange.end);
        }
      });
    } catch (_) {}
  }

  int? _extractEventPriceFromTalent(Map<String, dynamic> talent) {
    final availableEvents = talent['available_events'];
    if (availableEvents is! List) return null;
    final String targetName = widget.eventType.trim().toLowerCase();

    int? parsePrice(dynamic value) {
      if (value is int) return value;
      if (value is double) return value.toInt();
      if (value is String) {
        final cleaned = value.replaceAll(',', '').replaceAll('₹', '').trim();
        if (cleaned.isEmpty) return null;
        final asInt = int.tryParse(cleaned);
        if (asInt != null) return asInt;
        final asDouble = double.tryParse(cleaned);
        if (asDouble != null) return asDouble.toInt();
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
      if (parsedPrice != null && firstValidPrice == null) {
        firstValidPrice = parsedPrice;
      }

      final bool idMatch = eventId?.toString() == widget.eventID.toString();
      final bool nameMatch = eventName == targetName;
      if (idMatch || nameMatch) {
        return parsedPrice;
      }
    }
    // Fallback to first valid available_event price when exact match isn't found.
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

  Future<void> _onSave() async {
    if (_selectedTalentCategories.isEmpty) {
      setState(() {
        _categoryError = 'Please select at least one talent category';
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final double floorForTo = _dragFloorPrice;
      final int maximumPrice =
          (_priceRange.end < floorForTo ? floorForTo : _priceRange.end).toInt();

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: GradientCircularProgressIndicator(),
        ),
      );

      final result = await EventFlowHelpers.filterTalents(
        ref: ref,
        eventName: widget.eventName,
        eventCategoryId: widget.eventID,
        eventCategoryName: widget.eventType,
        eventDate: widget.eventDate,
        eventTime: widget.eventTime,
        address: widget.address,
        city: widget.city,
        state: widget.state,
        zip: widget.zip,
        aboutEvent: widget.aboutEvent,
        selectedCategories: _selectedTalentCategories.toList(),
        maximumPrice: maximumPrice,
        includePriceFilter: _priceRange.start > 0 || _priceRange.end < 1000000,
        lockedBookNowCategory: _lockedBookNowCategory,
      );

      if (Navigator.canPop(context)) Navigator.pop(context);
      setState(() {
        _isLoading = false;
      });
      if (!mounted) return;

      if (!result.success) {
        AppMessenger.showSnackBar(
          context,
          SnackBar(
            content: Text(result.message ?? 'Failed to filter talents'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final preSelectedTalentId = ref.read(preSelectedTalentIdProvider);
      final bool fromBookNow = preSelectedTalentId != null;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TalentSelectionScreen(
            talents: result.talents,
            eventName: result.eventName,
            eventCategoryId: result.eventCategoryId,
            eventCategoryName: result.eventCategoryName,
            eventDate: result.eventDate,
            eventDetails: result.eventDetails,
            initialSelectedTalentIds:
                fromBookNow ? <int>{preSelectedTalentId} : const <int>{},
            lockedTalentIds:
                fromBookNow ? <int>{preSelectedTalentId} : const <int>{},
          ),
        ),
      );
    } catch (e) {
      print('err in getting filter talents $e');
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      setState(() {
        _isLoading = false;
      });
      if (!mounted) return;
      AppMessenger.showSnackBar(
        context,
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
    final sliderMin = _dragFloorPrice;
    final sliderValues = RangeValues(
      0,
      _priceRange.end < sliderMin ? sliderMin : _priceRange.end,
    );

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header with back button
              Padding(
                padding: EdgeInsets.all(screenWidth * 0.04),
                child: Row(
                  children: [
                    Center(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          Navigator.pop(context);
                        },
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
                    ),
                  ],
                ),
              ),

              // Content
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: screenHeight * 0.02),

                      // Title
                      Text(
                        'Select talent category',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.045,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),

                      SizedBox(height: screenHeight * 0.02),

                      // Talent Category Multi Select
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                          vertical: screenHeight * 0.005,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3A3A3A),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: _categoryError != null
                                ? Colors.redAccent
                                : Colors.transparent,
                            width: 1,
                          ),
                        ),
                        child: _isLoadingCategories
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: screenWidth * 0.05,
                                    height: screenWidth * 0.05,
                                    child:
                                        const GradientCircularProgressIndicator(
                                            strokeWidth: 2),
                                  ),
                                  SizedBox(width: screenWidth * 0.03),
                                  Text(
                                    'Loading categories...',
                                    style: TextStyle(
                                      color: Colors.grey[300],
                                      fontSize: screenWidth * 0.035,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                ],
                              )
                            : Container(
                                width: double.infinity,
                                padding: EdgeInsets.all(16),
                                child: Wrap(
                                  spacing: screenWidth * 0.02,
                                  runSpacing: screenHeight * 0.01,
                                  children: _talentCategories.map((category) {
                                    final isLocked =
                                        _lockedBookNowCategory == category;
                                    final isSelected =
                                        _selectedTalentCategories.contains(
                                      category,
                                    );

                                    return GestureDetector(
                                      onTap: () {
                                        if (isLocked) return;
                                        setState(() {
                                          if (isSelected) {
                                            _selectedTalentCategories
                                                .remove(category);
                                          } else {
                                            _selectedTalentCategories
                                                .add(category);
                                          }
                                          if (_selectedTalentCategories.isNotEmpty) {
                                            _categoryError = null;
                                          }
                                        });
                                      },
                                      child: Container(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: screenWidth * 0.03,
                                          vertical: screenHeight * 0.01,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? AppColors.rainbowAccent
                                              : const Color(0xFF3A3A3A),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                            color: isLocked
                                                ? Colors.orange[200]!
                                                : (isSelected
                                                    ? AppColors.rainbowAccent
                                                    : Colors.grey[700]!),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            // if (isSelected)
                                            // Padding(
                                            //   padding: EdgeInsets.only(
                                            //       right: screenWidth * 0.015),
                                            //   child: Icon(
                                            //     Icons.check,
                                            //     size: screenWidth * 0.035,
                                            //     color: Colors.white,
                                            //   ),
                                            // ),
                                            Text(
                                              category,
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: screenWidth * 0.034,
                                                fontWeight: isLocked
                                                    ? FontWeight.w600
                                                    : FontWeight.w500,
                                              ),
                                              textScaler:
                                                  const TextScaler.linear(1.0),
                                            ),
                                            // if (isLocked)
                                            //   Padding(
                                            //     padding: EdgeInsets.only(
                                            //         left: screenWidth * 0.015),
                                            //     child: Text(
                                            //       'Locked',
                                            //       style: TextStyle(
                                            //         color: Colors.orange[100],
                                            //         fontSize:
                                            //             screenWidth * 0.028,
                                            //         fontWeight: FontWeight.w600,
                                            //       ),
                                            //       textScaler:
                                            //           const TextScaler.linear(
                                            //               1.0),
                                            //     ),
                                            //   ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                      ),
                      if (_categoryError != null) ...[
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text(
                            _categoryError!,
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],

                      SizedBox(height: screenHeight * 0.03),

                      if (_showPriceRangeSection) ...[
                        // Price Range Section
                        Text(
                          'Price range',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.045,
                            fontWeight: FontWeight.bold,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                        SizedBox(height: screenHeight * 0.015),
                        Container(
                          padding: EdgeInsets.all(screenWidth * 0.04),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3A3A3A),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'Select your desired price range',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: screenWidth * 0.04,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                              SizedBox(height: screenHeight * 0.02),
                              SliderTheme(
                                data: SliderThemeData(
                                  trackHeight: 4,
                                  activeTrackColor: AppColors.rainbowAccent,
                                  inactiveTrackColor: Colors.grey[700],
                                  thumbColor: AppColors.rainbowAccent,
                                  overlayColor:
                                      AppColors.rainbowAccent.withOpacity(0.2),
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 12,
                                  ),
                                  overlayShape: const RoundSliderOverlayShape(
                                    overlayRadius: 20,
                                  ),
                                  rangeThumbShape:
                                      const _RightOnlyRangeThumbShape(
                                    enabledThumbRadius: 12,
                                  ),
                                ),
                                child: RangeSlider(
                                  values: sliderValues,
                                  min: 0,
                                  max: _maxPrice,
                                  divisions: 100,
                                  onChanged: (RangeValues values) {
                                    final clamped = RangeValues(
                                      0,
                                      values.end < sliderMin
                                          ? sliderMin
                                          : values.end,
                                    );
                                    setState(() {
                                      _priceRange = clamped;
                                    });
                                  },
                                ),
                              ),
                              SizedBox(height: screenHeight * 0.008),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'From is fixed at 0',
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: screenWidth * 0.03,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '0',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: screenWidth * 0.035,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                  Text(
                                    '10 Lakhs',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: screenWidth * 0.035,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                ],
                              ),
                              SizedBox(height: screenHeight * 0.02),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'From',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: screenWidth * 0.04,
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                        SizedBox(height: screenHeight * 0.008),
                                        Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: screenWidth * 0.04,
                                            vertical: screenHeight * 0.015,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF2A2A2A),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: Colors.grey[700]!,
                                              width: 1,
                                            ),
                                          ),
                                          child: Text(
                                            '₹${sliderValues.start.toInt()}',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: screenWidth * 0.04,
                                            ),
                                            textScaler:
                                                const TextScaler.linear(1.0),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: screenWidth * 0.04),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'To',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: screenWidth * 0.04,
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                        ),
                                        SizedBox(height: screenHeight * 0.008),
                                        Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: screenWidth * 0.04,
                                            vertical: screenHeight * 0.015,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF2A2A2A),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: Colors.grey[700]!,
                                              width: 1,
                                            ),
                                          ),
                                          child: Text(
                                            '₹${sliderValues.end.toInt()}',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: screenWidth * 0.04,
                                            ),
                                            textScaler:
                                                const TextScaler.linear(1.0),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.03),
                      ],
                    ],
                  ),
                ),
              ),

              // Save Button
              Padding(
                padding: EdgeInsets.all(screenWidth * 0.04),
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: GradientButton(
                    onPressed: _isLoading
                        ? null
                        : () {
                            FocusScope.of(context).unfocus();
                            _onSave();
                          },
                    borderRadius: 22,
                    child: _isLoading
                        ? const GradientCircularProgressIndicator()
                        : Text(
                            'Save',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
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
