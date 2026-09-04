import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/models/concert_event_form_models.dart';
import 'package:house_of_talent/models/event_day_schedule.dart';
import 'package:house_of_talent/models/seat_structure_config.dart';
import 'package:house_of_talent/providers/org_event_provider.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';
import 'package:house_of_talent/providers/image_upload_provider.dart';
import 'package:house_of_talent/providers/org_user_provider.dart';
import 'package:house_of_talent/screens/home/home_providers.dart';
import 'package:house_of_talent/screens/shared/success_screen.dart';
import 'package:house_of_talent/data/india_locations.dart';
import 'package:house_of_talent/widgets/india_city_picker.dart';
import 'package:house_of_talent/screens/organization/widgets/concert_event_form_widgets.dart';
import 'package:house_of_talent/screens/organization/widgets/seat_structure_editor.dart';
import 'package:house_of_talent/screens/talent/talent_detail_screen.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

enum _SeatZonePhase {
  selectionType,
  seatDimensions,
  seatStageSide,
  seatMapEditor,
  seatPreview,
}

class CreateEventScreen extends ConsumerStatefulWidget {
  const CreateEventScreen({super.key});

  @override
  ConsumerState<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends ConsumerState<CreateEventScreen> {
  static const int totalSteps = 8;
  static const int maxBannerBytes = 5 * 1024 * 1024;
  static const int maxLayoutBytes = 5 * 1024 * 1024;
  static const int bannerWidth = 1280;
  static const int bannerHeight = 720;

  static const List<String> tabTitles = [
    'Organisation & Event Basics',
    'Venue & Schedule',
    'Talents & Activity',
    'Ticket Categories',
    'Seat / Zone Map',
    'Cancellation',
    // 'E-Ticket & Delivery',
    'Publish & Visibility',
    'Review',
  ];

  /// Ticket / public event types only.
  static const List<String> eventTypeOptions = [
    'Commercials',
    'Concert',
    'Stand-ups',
    'Meeting',
    'Promotions',
  ];

  // static const List<String> paymentMethodOptions = [
  //   'UPI',
  //   'Credit / Debit Card',
  //   'Net Banking',
  //   'Paytm',
  //   'PhonePe',
  //   'Amazon Pay',
  // ];

  int currentStep = 0;
  final ImagePicker _imagePicker = ImagePicker();

  // Step 0
  String _selectedEventType = '';
  final TextEditingController _eventTitleController = TextEditingController();
  final TextEditingController _eventDescriptionController =
      TextEditingController();
  static const int maxBannerImages = 10;
  final List<XFile> _bannerImages = [];

  // Step 1
  final TextEditingController _venueNameController = TextEditingController();
  final TextEditingController _venueAddressController = TextEditingController();
  String _selectedState = '';
  String _selectedCity = '';
  bool _isMultiDay = false;
  final List<DateTime> _eventDates = [];
  TimeOfDay? _gatesOpenTime;
  TimeOfDay? _showStartTime;
  bool _gatesTimeCustomized = false;
  final TextEditingController _gatesOpenTimeController =
      TextEditingController();
  final TextEditingController _showStartTimeController =
      TextEditingController();
  final TextEditingController _venueCapacityController =
      TextEditingController();

  // Multi-day schedule
  TimeOfDay? _multiDayTemplateStart;
  TimeOfDay? _multiDayTemplateEnd;
  final TextEditingController _multiDayStartController =
      TextEditingController();
  final TextEditingController _multiDayEndController = TextEditingController();
  bool? _applyTimesToAllDays;
  final Map<String, EventDaySchedule> _daySchedules = {};

  // Step 2 — selected talents and assigned activities
  final Set<int> _selectedTalentIds = <int>{};
  final Map<int, TextEditingController> _talentActivityControllers = {};
  final TextEditingController _talentSearchController = TextEditingController();
  String _talentSearchQuery = '';
  String _talentCategoryFilter = 'All';

  // Step 2
  final List<TicketCategoryEntry> _ticketCategories = [TicketCategoryEntry()];
  int _activeSeatTierIndex = 0;
  static const List<Color> _ticketTierColors = kOrgEventTicketTierColors;

  // Step 3 — ticket selection & seat structure
  _SeatZonePhase _seatZonePhase = _SeatZonePhase.selectionType;
  String _ticketSelectionType = 'zone';
  final SeatStructureConfig _seatStructure = SeatStructureConfig();
  final TextEditingController _gridRowsController = TextEditingController();
  final TextEditingController _gridColsController = TextEditingController();
  XFile? _venueLayoutImage;

  // Step 4 — cancellation only (payment/refund disabled for now)
  // final Set<String> _paymentMethods = {};
  // String _refundPolicy = 'no_refund';
  // final TextEditingController _customRefundPolicyController =
  //     TextEditingController();
  DateTime? _cancellationCutoffDate;
  // final TextEditingController _complimentaryTicketsController =
  //     TextEditingController(text: '0');

  // Step 5 — e-ticket & delivery (disabled for now)
  // final Set<String> _deliveryMethods = {'email'};
  // XFile? _orgLogoImage;
  // final TextEditingController _ticketMessageController =
  //     TextEditingController();
  // String _qrScanMode = 'single_scan';

  // Step 5 (publish & visibility)
  String _eventVisibility = 'public';
  String _salesGoLive = 'immediately';
  DateTime? _scheduledSalesDateTime;
  bool _autoCloseWhenSoldOut = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(orgUserProvider.notifier).fetchOrgUser();
      _fetchEventTalentsIfNeeded();
    });
  }

  @override
  void dispose() {
    _eventTitleController.dispose();
    _eventDescriptionController.dispose();
    _venueNameController.dispose();
    _venueAddressController.dispose();
    _gatesOpenTimeController.dispose();
    _showStartTimeController.dispose();
    _multiDayStartController.dispose();
    _multiDayEndController.dispose();
    _venueCapacityController.dispose();
    // _customRefundPolicyController.dispose();
    // _complimentaryTicketsController.dispose();
    // _ticketMessageController.dispose();
    _gridRowsController.dispose();
    _gridColsController.dispose();
    for (final tier in _ticketCategories) {
      tier.dispose();
    }
    for (final controller in _talentActivityControllers.values) {
      controller.dispose();
    }
    _talentSearchController.dispose();
    super.dispose();
  }

  String get _organisationName {
    final org = ref.read(orgUserProvider).user;
    if (org == null) return '';
    final fromBasic = org.basicInformation.organizationName.trim();
    if (fromBasic.isNotEmpty) return fromBasic;
    return org.name.trim();
  }

  int? get _organisationId => ref.read(orgUserProvider).user?.id;

  List<TalentModel> get _availableTalents =>
      ref.read(eventTalentsProvider).talents;

  /// Product getall with `is_event: true` (same as audition talent listing pattern).
  Future<void> _fetchEventTalentsIfNeeded() async {
    final talentsState = ref.read(eventTalentsProvider);
    if (talentsState.isLoading || talentsState.talents.isNotEmpty) return;
    await ref.read(eventTalentsProvider.notifier).fetchTalentsAndCategories();
  }

  TextEditingController _activityControllerFor(int talentId) {
    return _talentActivityControllers.putIfAbsent(
      talentId,
      () => TextEditingController(),
    );
  }

  String _talentNameById(int talentId) {
    final match = _availableTalents.where((t) => t.id == talentId);
    if (match.isEmpty) return 'Talent $talentId';
    return match.first.name.trim().isEmpty
        ? 'Talent $talentId'
        : match.first.name;
  }

  String get _seatZonePhaseLabel {
    switch (_seatZonePhase) {
      case _SeatZonePhase.selectionType:
        return 'Ticket selection type';
      case _SeatZonePhase.seatDimensions:
        return 'Grid size (rows × columns)';
      case _SeatZonePhase.seatStageSide:
        return 'Stage / screen position';
      case _SeatZonePhase.seatMapEditor:
        return 'Mark actual seats';
      case _SeatZonePhase.seatPreview:
        return 'Seat structure preview';
    }
  }

  bool _retreatSeatZonePhase() {
    switch (_seatZonePhase) {
      case _SeatZonePhase.selectionType:
        return true;
      case _SeatZonePhase.seatDimensions:
        setState(() => _seatZonePhase = _SeatZonePhase.selectionType);
        return false;
      case _SeatZonePhase.seatStageSide:
        setState(() => _seatZonePhase = _SeatZonePhase.seatDimensions);
        return false;
      case _SeatZonePhase.seatMapEditor:
        setState(() => _seatZonePhase = _SeatZonePhase.seatStageSide);
        return false;
      case _SeatZonePhase.seatPreview:
        setState(() => _seatZonePhase = _SeatZonePhase.seatMapEditor);
        return false;
    }
  }

  Future<bool> handleBackNavigation() async {
    if (currentStep == 4 && _ticketSelectionType == 'seat') {
      if (!_retreatSeatZonePhase()) return false;
    }
    if (currentStep > 0) {
      setState(() {
        currentStep--;
        if (currentStep == 4) {
          if (_ticketSelectionType == 'seat') {
            _seatZonePhase = _SeatZonePhase.seatPreview;
          } else {
            _seatZonePhase = _SeatZonePhase.selectionType;
          }
        }
      });
      return false;
    }
    return true;
  }

  void _showError(String message) {
    AppMessenger.showSnackBar(context, 
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.redAccent,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showSelectionSheet({
    required String title,
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelected,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1D1D1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      constraints: BoxConstraints(
        minWidth: MediaQuery.sizeOf(context).width,
        maxWidth: MediaQuery.sizeOf(context).width,
      ),
      builder: (sheetContext) {
        final maxListHeight = MediaQuery.sizeOf(sheetContext).height * 0.5;
        return SafeArea(
          bottom: true,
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
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxListHeight),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: options.length,
                  separatorBuilder: (_, __) => const Divider(
                    height: 1,
                    color: Color(0xFF3F4248),
                  ),
                  itemBuilder: (_, index) {
                    final option = options[index];
                    final isActive = option == selected;
                    return ListTile(
                      title: Text(
                        option,
                        style: TextStyle(
                          color: isActive ? AppColors.notice : Colors.white,
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                      trailing: isActive
                          ? const Icon(Icons.check_circle,
                              color: AppColors.notice)
                          : null,
                      onTap: () {
                        Navigator.pop(sheetContext);
                        onSelected(option);
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<bool> _validateBannerDimensions(String path) async {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final valid = image.width == bannerWidth && image.height == bannerHeight;
    image.dispose();
    return valid;
  }

  Future<void> _pickBannerImages() async {
    if (_bannerImages.length >= maxBannerImages) {
      _showError('You can upload up to $maxBannerImages banner images');
      return;
    }
    final remaining = maxBannerImages - _bannerImages.length;
    final picked = await _imagePicker.pickMultiImage(
      limit: remaining,
    );
    if (picked.isEmpty) return;

    final accepted = <XFile>[];
    for (final file in picked) {
      if (_bannerImages.length + accepted.length >= maxBannerImages) break;

      final ext = file.name.split('.').last.toLowerCase();
      if (!['jpg', 'jpeg', 'png', 'webp'].contains(ext)) {
        _showError('Banner must be JPG, PNG, or WebP');
        continue;
      }
      final bytes = await File(file.path).length();
      if (bytes > maxBannerBytes) {
        _showError('Each banner must be 5MB or smaller');
        continue;
      }
      final validSize = await _validateBannerDimensions(file.path);
      if (!validSize) {
        _showError(
          'Each banner must be exactly ${bannerWidth}×$bannerHeight px',
        );
        continue;
      }
      accepted.add(file);
    }

    if (accepted.isEmpty) return;
    setState(() => _bannerImages.addAll(accepted));
  }

  void _removeBannerImageAt(int index) {
    setState(() => _bannerImages.removeAt(index));
  }

  Future<void> _pickImage({
    required bool isBanner,
    required bool isLayout,
    required bool isLogo,
  }) async {
    if (isBanner) {
      await _pickBannerImages();
      return;
    }
    final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    final ext = picked.name.split('.').last.toLowerCase();
    if (isLayout) {
      if (!['jpg', 'jpeg', 'png'].contains(ext)) {
        _showError('Layout image must be JPG, PNG');
        return;
      }
    }
    // else if (isLogo) {
    //   if (!['jpg', 'jpeg', 'png', 'webp'].contains(ext)) {
    //     _showError('Logo must be JPG, PNG, or WebP');
    //     return;
    //   }
    // }

    final bytes = await File(picked.path).length();
    if (bytes > maxLayoutBytes) {
      _showError('File must be 5MB or smaller');
      return;
    }

    setState(() {
      if (isLayout) {
        _venueLayoutImage = picked;
      }
      // else if (isLogo) {
      //   _orgLogoImage = picked;
      // }
    });
  }

  Future<String?> _uploadEventImageUrl(XFile? file) async {
    if (file == null) return null;
    return ref
        .read(imageUploadProvider.notifier)
        .uploadSingleImage(File(file.path));
  }

  Future<void> _openVenueOnMap() async {
    final address = _venueAddressController.text.trim();
    if (address.isEmpty) {
      _showError('Enter venue address first');
      return;
    }
    final query = Uri.encodeComponent(
      '$address${_selectedCity.isEmpty ? '' : ', $_selectedCity'}',
    );
    final uri =
        Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _showError('Could not open maps');
    }
  }

  DateTime _todayDate() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime? get _eventStartDay =>
      _eventDates.isEmpty ? null : _dateOnly(_eventDates.first);

  DateTime _clampDay(DateTime day, DateTime min, DateTime max) {
    if (day.isBefore(min)) return min;
    if (day.isAfter(max)) return max;
    return day;
  }

  Future<void> _pickDate({
    DateTime? initial,
    DateTime? firstDate,
    DateTime? lastDate,
    required ValueChanged<DateTime> onSelected,
  }) async {
    final first = firstDate ?? _todayDate();
    final last = lastDate ?? DateTime(first.year + 3);
    var initialDay = initial != null ? _dateOnly(initial) : first;
    initialDay = _clampDay(initialDay, first, last);
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDay,
      firstDate: first,
      lastDate: last,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFFFF7A1A),
            onPrimary: Colors.white,
            surface: Color(0xFF202020),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) onSelected(_dateOnly(picked));
  }

  Future<void> _pickTicketSaleStart(TicketCategoryEntry tier) async {
    final eventStart = _eventStartDay;
    if (eventStart == null) {
      _showError('Add event date in Venue & Schedule first');
      return;
    }
    final today = _todayDate();
    if (eventStart.isBefore(today)) {
      _showError('Event start date must be today or later');
      return;
    }
    await _pickDateTime(
      initial: tier.saleStart,
      firstDate: today,
      lastDate: eventStart,
      onSelected: (dt) {
        if (dt.isBefore(DateTime.now())) {
          _showError('Sale start cannot be in the past');
          return;
        }
        setState(() {
          tier.saleStart = dt;
          if (tier.saleEnd != null &&
              (_dateOnly(tier.saleEnd!).isAfter(eventStart) ||
                  !tier.saleEnd!.isAfter(dt))) {
            tier.saleEnd = null;
          }
        });
      },
    );
  }

  Future<void> _pickTicketSaleEnd(TicketCategoryEntry tier) async {
    final eventStart = _eventStartDay;
    if (eventStart == null) {
      _showError('Add event date in Venue & Schedule first');
      return;
    }
    if (tier.saleStart == null) {
      _showError('Set sale start date first');
      return;
    }
    final firstDay = _dateOnly(tier.saleStart!);
    if (firstDay.isAfter(eventStart)) {
      _showError('Sale start must be on or before event start date');
      return;
    }
    await _pickDateTime(
      initial: tier.saleEnd,
      firstDate: firstDay,
      lastDate: eventStart,
      onSelected: (dt) {
        final start = tier.saleStart;
        if (start != null && !dt.isAfter(start)) {
          _showError('Sale end must be after sale start');
          return;
        }
        setState(() => tier.saleEnd = dt);
      },
    );
  }

  Future<void> _pickTime({
    TimeOfDay? initial,
    required ValueChanged<TimeOfDay> onSelected,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: initial ?? const TimeOfDay(hour: 19, minute: 0),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
          child: Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.dark(
                primary: Color(0xFFFF7A1A),
                onPrimary: Colors.white,
                surface: Color(0xFF202020),
                onSurface: Colors.white,
              ),
            ),
            child: child!,
          ),
        );
      },
    );
    if (picked != null) onSelected(picked);
  }

  Future<void> _pickDateTime({
    DateTime? initial,
    DateTime? firstDate,
    DateTime? lastDate,
    required ValueChanged<DateTime> onSelected,
  }) async {
    await _pickDate(
      initial: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      onSelected: (date) async {
        await _pickTime(
          initial: initial != null
              ? TimeOfDay(hour: initial.hour, minute: initial.minute)
              : null,
          onSelected: (time) {
            onSelected(DateTime(
              date.year,
              date.month,
              date.day,
              time.hour,
              time.minute,
            ));
          },
        );
      },
    );
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  String _formatTime24(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatTimeAmPm(TimeOfDay time) {
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    final hour12 = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final m = time.minute.toString().padLeft(2, '0');
    return '$hour12:$m $period';
  }

  TimeOfDay _gatesOpenFromShowStart(TimeOfDay showStart) {
    final totalMinutes = showStart.hour * 60 + showStart.minute - 30;
    if (totalMinutes < 0) {
      return const TimeOfDay(hour: 0, minute: 0);
    }
    return TimeOfDay(
      hour: totalMinutes ~/ 60,
      minute: totalMinutes % 60,
    );
  }

  int _timeToMinutes(TimeOfDay time) => time.hour * 60 + time.minute;

  bool _isAtLeast30MinBeforeShow(TimeOfDay gates, TimeOfDay showStart) {
    return _timeToMinutes(showStart) - _timeToMinutes(gates) >= 30;
  }

  bool _isEndAfterStart(TimeOfDay start, TimeOfDay end) {
    return _timeToMinutes(end) > _timeToMinutes(start);
  }

  bool _canApplyStartEndTime({
    required TimeOfDay start,
    required TimeOfDay end,
    String? contextLabel,
  }) {
    final prefix = contextLabel == null ? '' : '$contextLabel: ';
    if (_timeToMinutes(start) == _timeToMinutes(end)) {
      _showError('${prefix}Start and end time cannot be the same');
      return false;
    }
    if (!_isEndAfterStart(start, end)) {
      _showError(
        '${prefix}End time must be after start time on the same day',
      );
      return false;
    }
    return true;
  }

  void _syncDaySchedulesFromDates() {
    final keys = _eventDates.map(EventDaySchedule.dateKey).toSet();
    _daySchedules.removeWhere((key, _) => !keys.contains(key));
    for (final date in _eventDates) {
      final key = EventDaySchedule.dateKey(date);
      _daySchedules.putIfAbsent(
        key,
        () => EventDaySchedule(date: _dateOnly(date)),
      );
    }
  }

  void _clearMultiDayScheduleState() {
    _multiDayTemplateStart = null;
    _multiDayTemplateEnd = null;
    _multiDayStartController.clear();
    _multiDayEndController.clear();
    _applyTimesToAllDays = null;
    _daySchedules.clear();
  }

  void _setMultiDayTemplateStart(TimeOfDay time) {
    _multiDayTemplateStart = time;
    _multiDayStartController.text = _formatTimeAmPm(time);
    if (_applyTimesToAllDays == true) {
      _applyTemplateToAllDaySchedules();
    }
  }

  void _setMultiDayTemplateEnd(TimeOfDay time) {
    _multiDayTemplateEnd = time;
    _multiDayEndController.text = _formatTimeAmPm(time);
    if (_applyTimesToAllDays == true) {
      _applyTemplateToAllDaySchedules();
    }
  }

  void _applyTemplateToAllDaySchedules() {
    if (_multiDayTemplateStart == null || _multiDayTemplateEnd == null) {
      return;
    }
    for (final schedule in _daySchedules.values) {
      schedule.startTime = _multiDayTemplateStart;
      schedule.endTime = _multiDayTemplateEnd;
    }
  }

  void _onApplyTimesToAllDaysChanged(bool value) {
    _applyTimesToAllDays = value;
    _syncDaySchedulesFromDates();
    if (value) {
      if (_multiDayTemplateStart != null && _multiDayTemplateEnd != null) {
        _applyTemplateToAllDaySchedules();
      }
    } else {
      for (final schedule in _daySchedules.values) {
        schedule.startTime = null;
        schedule.endTime = null;
      }
    }
  }

  bool _hasValidVenueCapacity() {
    final cap = int.tryParse(_venueCapacityController.text.trim());
    return cap != null && cap > 0;
  }

  void _applyCapacityFromSeatSelection() {
    final count = _seatStructure.totalSeats;
    if (count > 0) {
      _venueCapacityController.text = count.toString();
    }
  }

  void _removeTicketTierAt(int index) {
    if (_ticketCategories.length <= 1) return;
    _ticketCategories[index].dispose();
    _ticketCategories.removeAt(index);

    final keys = _seatStructure.tierBySeatKey.keys.toList();
    for (final key in keys) {
      final current = _seatStructure.tierBySeatKey[key] ?? 0;
      if (current == index) {
        _seatStructure.tierBySeatKey[key] = 0;
      } else if (current > index) {
        _seatStructure.tierBySeatKey[key] = current - 1;
      }
    }

    if (_activeSeatTierIndex >= _ticketCategories.length) {
      _activeSeatTierIndex = _ticketCategories.length - 1;
    }
  }

  Map<int, int> get _tierSeatCounts => _seatStructure.seatCountsByTier();

  int _seatCountForTier(int index) => _tierSeatCounts[index] ?? 0;

  List<EventDaySchedule> get _sortedDaySchedules {
    return _eventDates
        .map((d) => _daySchedules[EventDaySchedule.dateKey(d)])
        .whereType<EventDaySchedule>()
        .toList();
  }

  Future<void> _pickMultiDayTemplateStart() async {
    await _pickTime(
      initial: _multiDayTemplateStart,
      onSelected: (time) {
        if (_multiDayTemplateEnd != null &&
            !_canApplyStartEndTime(
              start: time,
              end: _multiDayTemplateEnd!,
            )) {
          return;
        }
        setState(() => _setMultiDayTemplateStart(time));
      },
    );
  }

  Future<void> _pickMultiDayTemplateEnd() async {
    await _pickTime(
      initial: _multiDayTemplateEnd,
      onSelected: (time) {
        if (_multiDayTemplateStart != null &&
            !_canApplyStartEndTime(
              start: _multiDayTemplateStart!,
              end: time,
            )) {
          return;
        }
        setState(() => _setMultiDayTemplateEnd(time));
      },
    );
  }

  Future<void> _pickDayScheduleStart(EventDaySchedule schedule) async {
    await _pickTime(
      initial: schedule.startTime,
      onSelected: (time) {
        if (schedule.endTime != null &&
            !_canApplyStartEndTime(
              start: time,
              end: schedule.endTime!,
              contextLabel: _formatDate(schedule.date),
            )) {
          return;
        }
        setState(() => schedule.startTime = time);
      },
    );
  }

  Future<void> _pickDayScheduleEnd(EventDaySchedule schedule) async {
    await _pickTime(
      initial: schedule.endTime,
      onSelected: (time) {
        if (schedule.startTime != null &&
            !_canApplyStartEndTime(
              start: schedule.startTime!,
              end: time,
              contextLabel: _formatDate(schedule.date),
            )) {
          return;
        }
        setState(() => schedule.endTime = time);
      },
    );
  }

  String _multiDayScheduleSummary() {
    if (!_isMultiDay || _sortedDaySchedules.isEmpty) return '—';
    if (_applyTimesToAllDays == true &&
        _multiDayTemplateStart != null &&
        _multiDayTemplateEnd != null) {
      return '${_eventDates.length} days · '
          '${_formatTimeAmPm(_multiDayTemplateStart!)} – '
          '${_formatTimeAmPm(_multiDayTemplateEnd!)} (all days)';
    }
    return _sortedDaySchedules.map((s) {
      final start = s.startTime == null ? '?' : _formatTimeAmPm(s.startTime!);
      final end = s.endTime == null ? '?' : _formatTimeAmPm(s.endTime!);
      return '${_formatDate(s.date)} $start–$end';
    }).join('; ');
  }

  Map<String, dynamic> _venueScheduleTimesPayload() {
    if (_isMultiDay) {
      final days = _sortedDaySchedules
          .map(
            (s) => s.toJson(
              formatTime24: _formatTime24,
              formatTimeDisplay: _formatTimeAmPm,
            ),
          )
          .toList();

      if (_applyTimesToAllDays == true) {
        return {
          'time_apply_mode': 'same_for_all',
          'apply_same_times_to_all_days': true,
          'template_start_time': _multiDayTemplateStart == null
              ? null
              : _formatTime24(_multiDayTemplateStart!),
          'template_end_time': _multiDayTemplateEnd == null
              ? null
              : _formatTime24(_multiDayTemplateEnd!),
          'template_start_time_display': _multiDayStartController.text.trim(),
          'template_end_time_display': _multiDayEndController.text.trim(),
          'days': days,
        };
      }

      return {
        'time_apply_mode': 'per_day',
        'apply_same_times_to_all_days': false,
        'days': days,
      };
    }
    return {
      'gates_open_time':
          _gatesOpenTime == null ? null : _formatTime24(_gatesOpenTime!),
      'gates_open_time_display': _gatesOpenTimeController.text.trim(),
      'show_start_time':
          _showStartTime == null ? null : _formatTime24(_showStartTime!),
      'show_start_time_display': _showStartTimeController.text.trim(),
    };
  }

  bool _validateMultiDaySchedule() {
    if (_applyTimesToAllDays == null) {
      _showError('Choose whether to apply the same times to all dates');
      return false;
    }
    _syncDaySchedulesFromDates();
    if (_applyTimesToAllDays == true) {
      if (_multiDayTemplateStart == null ||
          _multiDayStartController.text.trim().isEmpty) {
        _showError('Select start time for all days');
        return false;
      }
      if (_multiDayTemplateEnd == null ||
          _multiDayEndController.text.trim().isEmpty) {
        _showError('Select end time for all days');
        return false;
      }
      if (!_canApplyStartEndTime(
        start: _multiDayTemplateStart!,
        end: _multiDayTemplateEnd!,
      )) {
        return false;
      }
      _applyTemplateToAllDaySchedules();
      return true;
    }
    for (final schedule in _sortedDaySchedules) {
      if (schedule.startTime == null || schedule.endTime == null) {
        _showError('Set start and end time for ${_formatDate(schedule.date)}');
        return false;
      }
      if (!_canApplyStartEndTime(
        start: schedule.startTime!,
        end: schedule.endTime!,
        contextLabel: _formatDate(schedule.date),
      )) {
        return false;
      }
    }
    return true;
  }

  void _applyShowStartTime(TimeOfDay showStart) {
    _showStartTime = showStart;
    _showStartTimeController.text = _formatTimeAmPm(showStart);
    if (!_gatesTimeCustomized) {
      final gatesOpen = _gatesOpenFromShowStart(showStart);
      _gatesOpenTime = gatesOpen;
      _gatesOpenTimeController.text = _formatTimeAmPm(gatesOpen);
    }
  }

  void _applyGatesOpenTime(TimeOfDay gatesOpen, {bool customized = true}) {
    _gatesOpenTime = gatesOpen;
    _gatesOpenTimeController.text = _formatTimeAmPm(gatesOpen);
    if (customized) _gatesTimeCustomized = true;
  }

  Future<void> _pickShowStartTime() async {
    await _pickTime(
      initial: _showStartTime,
      onSelected: (time) => setState(() => _applyShowStartTime(time)),
    );
  }

  Future<void> _pickGatesOpenTime() async {
    await _pickTime(
      initial: _gatesOpenTime ?? const TimeOfDay(hour: 18, minute: 0),
      onSelected: (time) => setState(() => _applyGatesOpenTime(time)),
    );
  }

  String _formatDateTime(DateTime dt) =>
      '${_formatDate(dt)} ${_formatTimeAmPm(TimeOfDay(hour: dt.hour, minute: dt.minute))}';

  bool _validateCurrentStep() {
    switch (currentStep) {
      case 0:
        if (_organisationName.isEmpty) {
          _showError('Organisation profile not loaded');
          return false;
        }
        if (_selectedEventType.isEmpty) {
          _showError('Select event type');
          return false;
        }
        if (_eventTitleController.text.trim().isEmpty) {
          _showError('Enter event title');
          return false;
        }
        if (_eventDescriptionController.text.trim().isEmpty) {
          _showError('Enter event description');
          return false;
        }
        if (_bannerImages.isEmpty) {
          _showError('Upload at least one event banner image');
          return false;
        }
        return true;
      case 1:
        if (_venueNameController.text.trim().isEmpty) {
          _showError('Enter venue name');
          return false;
        }
        if (_venueAddressController.text.trim().isEmpty) {
          _showError('Enter venue address');
          return false;
        }
        if (_selectedCity.isEmpty) {
          _showError('Select city');
          return false;
        }
        if (_eventDates.isEmpty) {
          _showError('Add at least one event date');
          return false;
        }
        if (_isMultiDay) {
          if (!_validateMultiDaySchedule()) return false;
        } else {
          if (_showStartTime == null || _showStartTimeController.text.isEmpty) {
            _showError('Select show start time');
            return false;
          }
          if (_gatesOpenTime == null || _gatesOpenTimeController.text.isEmpty) {
            _showError('Select gates open time');
            return false;
          }
          if (!_isAtLeast30MinBeforeShow(_gatesOpenTime!, _showStartTime!)) {
            _showError(
              'Gates must open at least 30 minutes before show start',
            );
            return false;
          }
        }
        return true;
      case 2:
        if (_selectedTalentIds.isEmpty) {
          _showError('Select at least one talent');
          return false;
        }
        for (final talentId in _selectedTalentIds) {
          final desc = _activityControllerFor(talentId).text.trim();
          if (desc.isEmpty) {
            _showError(
              'Add activity description for ${_talentNameById(talentId)}',
            );
            return false;
          }
        }
        return true;
      case 3:
        if (_eventDates.isEmpty) {
          _showError('Add event date in Venue & Schedule first');
          return false;
        }
        if (_ticketCategories.isEmpty) {
          _showError('Add at least one ticket category');
          return false;
        }
        final eventStartDay = _eventStartDay!;
        final now = DateTime.now();
        for (var i = 0; i < _ticketCategories.length; i++) {
          final t = _ticketCategories[i];
          final label = 'Category ${i + 1}';
          if (t.categoryNameController.text.trim().isEmpty) {
            _showError('$label: enter category name');
            return false;
          }
          final basePrice =
              double.tryParse(t.basePriceController.text.trim()) ?? 0;
          if (basePrice <= 0) {
            _showError('$label: enter base price');
            return false;
          }
          if (t.saleStart == null || t.saleEnd == null) {
            _showError('$label: set sale start and end');
            return false;
          }
          if (t.saleStart!.isBefore(now)) {
            _showError('$label: sale start cannot be in the past');
            return false;
          }
          if (_dateOnly(t.saleStart!).isAfter(eventStartDay)) {
            _showError(
              '$label: sale start cannot be after event start date',
            );
            return false;
          }
          if (_dateOnly(t.saleEnd!).isAfter(eventStartDay)) {
            _showError(
              '$label: sale end cannot be after event start date',
            );
            return false;
          }
          if (!t.saleEnd!.isAfter(t.saleStart!)) {
            _showError('$label: sale end must be after sale start');
            return false;
          }
        }
        return true;
      case 4:
        return _validateSeatZonePhase();
      case 5:
        final eventStartDay = _eventStartDay;
        if (_cancellationCutoffDate != null &&
            eventStartDay != null &&
            _dateOnly(_cancellationCutoffDate!).isAfter(eventStartDay)) {
          _showError(
              'Cancellation cutoff date must be on or before event start date');
          return false;
        }
        return true;
      // case 5: e-ticket & delivery (disabled for now)
      //   if (_deliveryMethods.isEmpty) {
      //     _showError('Select at least one delivery method');
      //     return false;
      //   }
      //   return true;
      case 6:
        if (_salesGoLive == 'scheduled' && _scheduledSalesDateTime == null) {
          _showError('Set scheduled sales go-live datetime');
          return false;
        }
        return true;
      default:
        return true;
    }
  }

  /// Zone events only — seat inventory is in `ticket_selection.seat_structure`
  /// and live rows in the ticket collection (`7912`/`7913`).
  List<Map<String, dynamic>> _buildZoneTicketsList() {
    final tickets = <Map<String, dynamic>>[];
    for (var tierIndex = 0; tierIndex < _ticketCategories.length; tierIndex++) {
      final tier = _ticketCategories[tierIndex];
      final count = int.tryParse(tier.totalTicketsController.text.trim()) ?? 0;
      final categoryName = tier.categoryNameController.text.trim();
      for (var n = 1; n <= count; n++) {
        tickets.add({
          'ticket_id': '${tierIndex}_$n',
          'ticket_number': n,
          'ticket_tier_index': tierIndex,
          'category_name': categoryName,
          'type': 'zone',
          'status': 'open',
          'blocked_time': '',
        });
      }
    }
    return tickets;
  }

  /// Event create API: each talent in product/getall shape + activity.
  List<Map<String, dynamic>> _buildEventTalentDetailsPayload() {
    return _selectedTalentIds.map((talentId) {
      final activity = _activityControllerFor(talentId).text.trim();
      final match = _availableTalents.where((t) => t.id == talentId);
      if (match.isEmpty) {
        return {
          'id': talentId,
          'name': '',
          'assets': <Map<String, dynamic>>[],
          'categories': <Map<String, dynamic>>[],
          'activity_description': activity,
        };
      }

      final talent = match.first;
      return {
        'id': talent.id,
        'customer_id': talent.customerId,
        'name': talent.name,
        'profile_image': talent.profileImage,
        'assets': talent.assets
            .map(
              (asset) => <String, dynamic>{
                'image_source': (asset['image_source'] ?? '').toString(),
                'image_width': int.tryParse('${asset['image_width']}') ?? 0,
                'image_height': int.tryParse('${asset['image_height']}') ?? 0,
              },
            )
            .toList(growable: false),
        'categories': talent.categories
            .map(
              (category) => <String, dynamic>{
                'id': int.tryParse('${category['id']}') ?? 0,
                'categories': (category['categories'] ?? '').toString(),
                'path': (category['path'] ?? '').toString(),
              },
            )
            .toList(growable: false),
        'activity_description': activity,
      };
    }).toList(growable: false);
  }

  Future<Map<String, dynamic>?> _buildPayload() async {
    final bannerUrls = <String>[];
    for (final file in _bannerImages) {
      final url = await _uploadEventImageUrl(file);
      if (url == null || url.isEmpty) {
        return null;
      }
      bannerUrls.add(url);
    }

    String? layoutUrl;
    if (_ticketSelectionType == 'zone' && _venueLayoutImage != null) {
      layoutUrl = await _uploadEventImageUrl(_venueLayoutImage);
      if (layoutUrl == null || layoutUrl.isEmpty) {
        return null;
      }
    }

    return {
      "creator_id": _organisationId,
      'organisation': {
        'org_id': _organisationId,
        'organisation_name': _organisationName,
      },
      'event_basics': {
        'event_type': _selectedEventType,
        'title': _eventTitleController.text.trim(),
        'description': _eventDescriptionController.text.trim(),
        'banner_image': bannerUrls,
      },
      'venue_details': {
        'venue_name': _venueNameController.text.trim(),
        'venue_address': _venueAddressController.text.trim(),
        'city': _selectedCity,
        'is_multi_day': _isMultiDay,
        'event_dates': _eventDates
            .map((d) => d.toIso8601String().split('T').first)
            .toList(),
        ..._venueScheduleTimesPayload(),
        'total_venue_capacity': int.parse(_venueCapacityController.text.trim()),
        'capacity_source':
            _ticketSelectionType == 'seat' ? 'seat_map' : 'manual',
      },
      'talent_details': _buildEventTalentDetailsPayload(),
      'ticket_categories': _ticketCategories.asMap().entries.map((entry) {
        final index = entry.key;
        final e = entry.value;
        return {
          ...e.toJson(),
          'tier_index': index,
          'total_tickets':
              _ticketSelectionType == 'seat' ? _seatCountForTier(index) : 0,
        };
      }).toList(growable: false),
      if (_ticketSelectionType == 'zone') 'tickets': _buildZoneTicketsList(),
      'ticket_selection': {
        'type': _ticketSelectionType,
        if (_ticketSelectionType == 'zone' && layoutUrl != null)
          'layout_image': layoutUrl,
        if (_ticketSelectionType == 'seat')
          'seat_structure': _seatStructure.toJson(),
      },
      'cancellation': {
        'cancellation_cutoff_date':
            _cancellationCutoffDate?.toIso8601String().split('T').first,
      },
      // Payment & refund policy (disabled for now):
      // 'payment_refund': {
      //   'payment_methods': _paymentMethods.toList()..sort(),
      //   'refund_policy': _refundPolicy,
      //   'custom_refund_policy': _refundPolicy == 'custom'
      //       ? _customRefundPolicyController.text.trim()
      //       : null,
      //   'complimentary_tickets':
      //       int.tryParse(_complimentaryTicketsController.text.trim()) ?? 0,
      //   'platform_commission': null,
      // },
      // E-ticket & delivery (disabled for now):
      // 'eticket_delivery': {
      //   'delivery_methods': _deliveryMethods.toList()..sort(),
      //   'org_logo': logo?.toJson(),
      //   'custom_ticket_message': _ticketMessageController.text.trim(),
      //   'qr_scan_mode': _qrScanMode,
      // },
      'publish_visibility': {
        'event_visibility': _eventVisibility,
        'sales_go_live': _salesGoLive,
        'scheduled_sales_datetime': _scheduledSalesDateTime?.toIso8601String(),
        'auto_close': _autoCloseWhenSoldOut,
      },
      'is_event': true,
    };
  }

  Future<void> _handlePublish() async {
    final payload = await _buildPayload();
    if (payload == null) {
      if (!mounted) return;
      _showError('Failed to upload images. Please try again.');
      return;
    }
    // if (kDebugMode) {
    //   debugPrint(
    //     'Create event payload (audition/create, is_event: true):\n'
    //     '${const JsonEncoder.withIndent('  ').convert(payload)}',
    //   );
    // }

    ref.read(orgEventProvider.notifier).setPayload(payload);
    final created = await ref.read(orgEventProvider.notifier).createEvent();

    if (!mounted) return;
    if (!created) {
      final err = ref.read(orgEventProvider).error;
      _showError(err ?? 'Failed to create event');
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => SuccessScreen(
          isEventSuccess: true,
          projectName: _eventTitleController.text.trim(),
        ),
      ),
    );
  }

  bool _validateSeatZonePhase() {
    switch (_seatZonePhase) {
      case _SeatZonePhase.selectionType:
        if (_ticketSelectionType.isEmpty) {
          _showError('Select ticket selection type (Zone or Seat)');
          return false;
        }
        if (_ticketSelectionType == 'zone' && !_hasValidVenueCapacity()) {
          _showError('Enter valid venue capacity');
          return false;
        }
        return true;
      case _SeatZonePhase.seatDimensions:
        final rows = int.tryParse(_gridRowsController.text.trim()) ?? 0;
        final cols = int.tryParse(_gridColsController.text.trim()) ?? 0;
        if (rows < 1 || cols < 1) {
          _showError('Enter rows and columns (minimum 1 each)');
          return false;
        }
        if (rows > 40 || cols > 40) {
          _showError('Grid cannot exceed 40 rows or 40 columns');
          return false;
        }
        return true;
      case _SeatZonePhase.seatStageSide:
        if (_seatStructure.stageSide.isEmpty) {
          _showError('Select stage / screen side');
          return false;
        }
        return true;
      case _SeatZonePhase.seatMapEditor:
        if (_seatStructure.totalSeats < 1) {
          _showError('Select at least one seat on the grid');
          return false;
        }
        return true;
      case _SeatZonePhase.seatPreview:
        return true;
    }
  }

  void _advanceSeatZonePhase() {
    switch (_seatZonePhase) {
      case _SeatZonePhase.selectionType:
        if (_ticketSelectionType == 'zone') {
          currentStep++;
        } else {
          _seatZonePhase = _SeatZonePhase.seatDimensions;
        }
        break;
      case _SeatZonePhase.seatDimensions:
        _seatStructure.rows = int.parse(_gridRowsController.text.trim());
        _seatStructure.cols = int.parse(_gridColsController.text.trim());
        _seatStructure.clearSelection();
        _seatZonePhase = _SeatZonePhase.seatStageSide;
        break;
      case _SeatZonePhase.seatStageSide:
        _seatZonePhase = _SeatZonePhase.seatMapEditor;
        break;
      case _SeatZonePhase.seatMapEditor:
        _seatZonePhase = _SeatZonePhase.seatPreview;
        break;
      case _SeatZonePhase.seatPreview:
        _applyCapacityFromSeatSelection();
        currentStep++;
        break;
    }
  }

  String _primaryActionLabel() {
    if (currentStep == 4) {
      if (_seatZonePhase == _SeatZonePhase.selectionType &&
          _ticketSelectionType == 'zone') {
        return 'Continue to Cancellation';
      }
      if (_seatZonePhase == _SeatZonePhase.seatPreview) {
        return 'Continue';
      }
      return 'Next';
    }
    return 'Continue';
  }

  void _onContinue() {
    if (!_validateCurrentStep()) return;

    if (currentStep == 4) {
      setState(_advanceSeatZonePhase);
      return;
    }

    if (currentStep < totalSteps - 1) {
      setState(() => currentStep++);
      return;
    }
    if (!_hasValidVenueCapacity()) {
      _showError(
        _ticketSelectionType == 'seat'
            ? 'Complete the seat map to set venue capacity'
            : 'Enter venue capacity in the Seat / Zone Map step',
      );
      return;
    }
    _handlePublish();
  }

  Widget _buildBannerImagesUploadSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConcertFormLabel(
          text: 'Event Banner Images',
          subtitle:
              'JPG/PNG/WebP, exactly ${bannerWidth}×$bannerHeight px each, max 5MB · up to $maxBannerImages',
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 120,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              ...List.generate(_bannerImages.length, (index) {
                final file = _bannerImages[index];
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: SizedBox(
                    width: 200,
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.file(
                              File(file.path),
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: IconButton(
                              onPressed: () => _removeBannerImageAt(index),
                              icon:
                                  const Icon(Icons.close, color: Colors.white),
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.black54,
                                padding: const EdgeInsets.all(4),
                                minimumSize: const Size(32, 32),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              if (_bannerImages.length < maxBannerImages)
                SizedBox(
                  width: 200,
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: InkWell(
                      onTap: _pickBannerImages,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF2F3135),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFF3F4248)),
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_photo_alternate_outlined,
                                color: Colors.white54, size: 28),
                            SizedBox(height: 6),
                            Text(
                              'Add image',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_bannerImages.isEmpty) ...[
          const SizedBox(height: 8),
          const Text(
            'Add at least one banner. Multiple images scroll in event detail.',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ],
      ],
    );
  }

  Widget _buildImageUploadTile({
    required String label,
    required String hint,
    required XFile? file,
    required VoidCallback onPick,
    required VoidCallback? onRemove,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConcertFormLabel(text: label, subtitle: hint),
        InkWell(
          onTap: onPick,
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF2F3135),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF3F4248)),
              ),
              child: file == null
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.cloud_upload_outlined,
                            color: Colors.white54, size: 36),
                        SizedBox(height: 8),
                        Text('Tap to upload',
                            style: TextStyle(color: Colors.white54)),
                      ],
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.file(
                            File(file.path),
                            fit: BoxFit.cover,
                          ),
                        ),
                        if (onRemove != null)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: IconButton(
                              onPressed: onRemove,
                              icon:
                                  const Icon(Icons.close, color: Colors.white),
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.black54,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStepContent(double screenWidth, double screenHeight) {
    switch (currentStep) {
      case 0:
        return _buildBasicsStep(screenWidth);
      case 1:
        return _buildVenueStep(screenWidth);
      case 2:
        return _buildTalentActivityStep(screenWidth);
      case 3:
        return _buildTicketCategoriesStep(screenWidth);
      case 4:
        return _buildSeatZoneStep(screenWidth);
      case 5:
        return _buildPaymentStep(screenWidth);
      case 6:
        return _buildPublishStep(screenWidth);
      default:
        return _buildReviewStep(screenWidth);
    }
  }

  Widget _buildBasicsStep(double screenWidth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ConcertHeaderText(text: 'Organisation & Event Basics'),
        const ConcertSectionGap(),
        ConcertReadOnlyField(
          label: 'Organisation Name',
          value: _organisationName.isEmpty ? 'Loading...' : _organisationName,
        ),
        const SizedBox(height: 14),
        const ConcertFormLabel(text: 'Event Type'),
        ConcertDropdownTile(
          value: _selectedEventType,
          hintText: 'Select event type',
          onTap: () => _showSelectionSheet(
            title: 'Select Event Type',
            options: eventTypeOptions,
            selected: _selectedEventType,
            onSelected: (v) => setState(() => _selectedEventType = v),
          ),
        ),
        const SizedBox(height: 14),
        const ConcertFormLabel(text: 'Event Title'),
        ConcertTextField(
          controller: _eventTitleController,
          hintText: 'Enter event title',
          maxLength: 150,
        ),
        const SizedBox(height: 14),
        const ConcertFormLabel(text: 'Event Description'),
        ConcertTextField(
          controller: _eventDescriptionController,
          hintText: 'Describe your event',
          maxLines: 6,
          maxLength: 1000,
        ),
        const SizedBox(height: 14),
        _buildBannerImagesUploadSection(),
      ],
    );
  }

  Widget _buildPerDayScheduleCard(EventDaySchedule schedule) {
    final startLabel =
        schedule.startTime == null ? '' : _formatTimeAmPm(schedule.startTime!);
    final endLabel =
        schedule.endTime == null ? '' : _formatTimeAmPm(schedule.endTime!);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF3F4248)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _formatDate(schedule.date),
            style: const TextStyle(
              color: AppColors.notice,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          ConcertFormSplitRow(
            spacing: 10,
            first: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ConcertFormLabel(text: 'Start'),
                ConcertDropdownTile(
                  value: startLabel,
                  hintText: 'Start time',
                  onTap: () => _pickDayScheduleStart(schedule),
                ),
              ],
            ),
            second: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ConcertFormLabel(text: 'End'),
                ConcertDropdownTile(
                  value: endLabel,
                  hintText: 'End time',
                  onTap: () => _pickDayScheduleEnd(schedule),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVenueStep(double screenWidth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ConcertHeaderText(text: 'Venue & Schedule'),
        const ConcertSectionGap(),
        const ConcertFormLabel(text: 'Venue Name'),
        ConcertTextField(
          controller: _venueNameController,
          hintText: 'Enter venue name',
        ),
        const SizedBox(height: 14),
        const ConcertFormLabel(text: 'Venue Address'),
        ConcertTextField(
          controller: _venueAddressController,
          hintText: 'Street, area, landmark',
          maxLines: 3,
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _openVenueOnMap,
            icon: const Icon(Icons.map_outlined, color: AppColors.notice),
            label: const Text('View on map',
                style: TextStyle(color: AppColors.notice)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.notice),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const ConcertFormLabel(text: 'State'),
        ConcertDropdownTile(
          value: _selectedState,
          hintText: 'Select state',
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
        const SizedBox(height: 14),
        const ConcertFormLabel(text: 'City'),
        ConcertDropdownTile(
          value: _selectedCity,
          hintText:
              _selectedState.isEmpty ? 'Select state first' : 'Select city',
          onTap: _selectedState.isEmpty
              ? null
              : () async {
                  final picked = await showIndiaCityPickerForState(
                    context,
                    state: _selectedState,
                    selected: _selectedCity,
                  );
                  if (picked != null) {
                    setState(() => _selectedCity = picked);
                  }
                },
        ),
        const SizedBox(height: 14),
        ConcertSwitchRow(
          label: 'Multi-day event',
          value: _isMultiDay,
          onChanged: (v) => setState(() {
            _isMultiDay = v;
            if (!v) {
              if (_eventDates.length > 1) {
                _eventDates.sort();
                final firstDate = _eventDates.first;
                _eventDates
                  ..clear()
                  ..add(firstDate);
              }
              _clearMultiDayScheduleState();
            } else {
              _syncDaySchedulesFromDates();
            }
          }),
        ),
        const SizedBox(height: 10),
        const ConcertFormLabel(text: 'Event Date'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (!_isMultiDay)
              Flexible(
                child: Text(
                  _eventDates.isEmpty
                      ? 'No dates added'
                      : _eventDates.map(_formatDate).join(', '),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
            TextButton.icon(
              onPressed: () => _pickDate(onSelected: (date) {
                final normalized = DateTime(date.year, date.month, date.day);
                if (_isMultiDay) {
                  setState(() {
                    if (!_eventDates.any((d) =>
                        d.year == normalized.year &&
                        d.month == normalized.month &&
                        d.day == normalized.day)) {
                      _eventDates.add(normalized);
                      _eventDates.sort();
                      _syncDaySchedulesFromDates();
                      if (_applyTimesToAllDays == true) {
                        _applyTemplateToAllDaySchedules();
                      }
                    }
                  });
                } else {
                  setState(() {
                    _eventDates
                      ..clear()
                      ..add(normalized);
                    _clearMultiDayScheduleState();
                  });
                }
              }),
              icon: (_isMultiDay || _eventDates.isEmpty)
                  ? const Icon(Icons.add, color: AppColors.notice, size: 18)
                  : const Icon(Icons.edit, color: AppColors.notice, size: 18),
              label: Text(
                (_isMultiDay || _eventDates.isEmpty) ? 'Add date' : 'Edit date',
                style: const TextStyle(color: AppColors.notice),
              ),
            ),
          ],
        ),
        if (_isMultiDay && _eventDates.isNotEmpty)
          Wrap(
            spacing: 6,
            children: _eventDates.map((d) {
              return InputChip(
                label: Text(_formatDate(d)),
                onDeleted: () => setState(() {
                  _eventDates.remove(d);
                  _daySchedules.remove(EventDaySchedule.dateKey(d));
                }),
                deleteIconColor: Colors.white54,
                backgroundColor: const Color(0xFF2F3135),
                labelStyle: const TextStyle(color: Colors.white70),
              );
            }).toList(),
          ),
        if (_isMultiDay && _eventDates.isNotEmpty) ...[
          const SizedBox(height: 14),
          const ConcertFormLabel(
            text: 'Apply same start & end time to all dates?',
          ),
          Row(
            children: [
              Expanded(
                child: RadioListTile<bool>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Yes',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  value: true,
                  groupValue: _applyTimesToAllDays,
                  activeColor: AppColors.notice,
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _onApplyTimesToAllDaysChanged(value));
                  },
                ),
              ),
              Expanded(
                child: RadioListTile<bool>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'No',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  value: false,
                  groupValue: _applyTimesToAllDays,
                  activeColor: AppColors.notice,
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _onApplyTimesToAllDaysChanged(value));
                  },
                ),
              ),
            ],
          ),
          if (_applyTimesToAllDays == true) ...[
            const SizedBox(height: 14),
            ConcertFormLabel(
              text: 'Event start & end time',
              subtitle: 'Used for all dates',
            ),
            ConcertFormSplitRow(
              spacing: 10,
              first: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ConcertFormLabel(text: 'Start time'),
                  ConcertTextField(
                    controller: _multiDayStartController,
                    hintText: 'Select start time',
                    readOnly: true,
                    onTap: _pickMultiDayTemplateStart,
                    suffixIcon:
                        const Icon(Icons.access_time, color: Colors.white54),
                  ),
                ],
              ),
              second: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ConcertFormLabel(text: 'End time'),
                  ConcertTextField(
                    controller: _multiDayEndController,
                    hintText: 'Select end time',
                    readOnly: true,
                    onTap: _pickMultiDayTemplateEnd,
                    suffixIcon:
                        const Icon(Icons.access_time, color: Colors.white54),
                  ),
                ],
              ),
            ),
          ],
          if (_applyTimesToAllDays == false) ...[
            const SizedBox(height: 14),
            const ConcertFormLabel(
              text: 'Schedule per day',
              subtitle: 'Set start and end time for each date',
            ),
            ..._sortedDaySchedules.map(_buildPerDayScheduleCard),
          ],
        ] else ...[
          const SizedBox(height: 14),
          const ConcertFormLabel(text: 'Show Start Time'),
          ConcertTextField(
            controller: _showStartTimeController,
            hintText: 'Select show start time',
            readOnly: true,
            onTap: _pickShowStartTime,
            suffixIcon: const Icon(Icons.access_time, color: Colors.white54),
          ),
          const SizedBox(height: 14),
          const ConcertFormLabel(
            text: 'Gates Open Time',
          ),
          ConcertTextField(
            controller: _gatesOpenTimeController,
            hintText: 'Select gates open time',
            readOnly: true,
            onTap: _pickGatesOpenTime,
            suffixIcon: const Icon(Icons.access_time, color: Colors.white54),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  List<String> _talentCategoryOptions(HomeTalentsState state) {
    final fromApi = state.categories
        .whereType<Map>()
        .map((e) => (e['name'] ?? '').toString().trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ['All', ...fromApi];
  }

  List<TalentModel> _filterConcertTalents(
    List<TalentModel> talents,
    String categoryFilter,
    String searchQuery,
  ) {
    final byCategory = categoryFilter == 'All'
        ? talents
        : talents
            .where((t) => t.categoryNames.contains(categoryFilter))
            .toList();
    return filterConcertTalentsByName(byCategory, searchQuery);
  }

  Widget _buildTalentActivityStep(double screenWidth) {
    final eventTalents = ref.watch(eventTalentsProvider);
    final allTalents = eventTalents.talents;
    final categories = _talentCategoryOptions(eventTalents);
    final filteredTalents = _filterConcertTalents(
      allTalents,
      _talentCategoryFilter,
      _talentSearchQuery,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ConcertHeaderText(text: 'Talents & Activity'),
        const ConcertSectionGap(),
        const Text(
          'Select one or more talents and describe what each will do in this concert.',
          style: TextStyle(color: Colors.white54, fontSize: 13),
        ),
        const SizedBox(height: 12),
        if (eventTalents.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: GradientCircularProgressIndicator(),
            ),
          )
        else if (allTalents.isEmpty)
          Text(
            eventTalents.hasError
                ? 'Could not load talents. Check your connection and try again.'
                : 'No talents available.',
            style: const TextStyle(color: Colors.orangeAccent, fontSize: 13),
          )
        else ...[
          ConcertTalentBrowseHeader(
            searchController: _talentSearchController,
            onSearchChanged: (value) {
              setState(() => _talentSearchQuery = value.trim());
            },
            categories: categories,
            selectedCategory: _talentCategoryFilter,
            onCategorySelected: (category) {
              setState(() => _talentCategoryFilter = category);
            },
          ),
          if (filteredTalents.isEmpty)
            Text(
              _talentSearchQuery.isNotEmpty || _talentCategoryFilter != 'All'
                  ? 'No talents match your search'
                  : 'No talents available.',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            )
          else
            ...filteredTalents.map((talent) {
              final isSelected = _selectedTalentIds.contains(talent.id);
              final activityController = _activityControllerFor(talent.id);
              return ConcertTalentSelectionTile(
                talent: talent,
                isSelected: isSelected,
                onToggle: () {
                  setState(() {
                    if (isSelected) {
                      _selectedTalentIds.remove(talent.id);
                      final removed =
                          _talentActivityControllers.remove(talent.id);
                      removed?.dispose();
                    } else {
                      _selectedTalentIds.add(talent.id);
                    }
                  });
                },
                onOpenProfile: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => TalentDetailScreen(
                        talentId: talent.id,
                      ),
                    ),
                  );
                },
                activitySection: isSelected
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const ConcertFormLabel(
                            text: 'Activity Description',
                            subtitle: 'What this talent will do in the concert',
                          ),
                          ConcertTextField(
                            controller: activityController,
                            hintText: 'Describe the activity...',
                            maxLines: 3,
                            maxLength: 300,
                          ),
                        ],
                      )
                    : null,
              );
            }),
        ],
      ],
    );
  }

  Widget _buildTicketCategoryCard(int index) {
    final tier = _ticketCategories[index];
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF3F4248)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Tier ${index + 1}',
                style: const TextStyle(
                  color: AppColors.notice,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (_ticketCategories.length > 1)
                IconButton(
                  onPressed: () {
                    setState(() {
                      _removeTicketTierAt(index);
                    });
                  },
                  icon:
                      const Icon(Icons.delete_outline, color: Colors.redAccent),
                ),
            ],
          ),
          const ConcertFormLabel(text: 'Category Name'),
          ConcertTextField(
            controller: tier.categoryNameController,
            hintText: 'eg: VIP Pass',
          ),
          const SizedBox(height: 10),
          const ConcertFormLabel(text: 'Seating Type'),
          ConcertChipSelector(
            options: const ['standing', 'seated', 'lounge'],
            selected: tier.seatingType,
            onSelected: (v) => setState(() => tier.seatingType = v),
          ),
          const SizedBox(height: 10),
          const ConcertFormLabel(text: 'Base Price (INR)'),
          ConcertTextField(
            controller: tier.basePriceController,
            hintText: 'eg: 999',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 8),
          ConcertSwitchRow(
            label: 'GST (18% at checkout)',
            value: tier.gstEnabled,
            onChanged: (v) => setState(() => tier.gstEnabled = v),
          ),
          const SizedBox(height: 10),
          ConcertFormLabel(
            text: 'Sale Start',
          ),
          ConcertDropdownTile(
            value:
                tier.saleStart == null ? '' : _formatDateTime(tier.saleStart!),
            hintText: 'Sale start datetime',
            onTap: () => _pickTicketSaleStart(tier),
          ),
          const SizedBox(height: 10),
          ConcertFormLabel(
            text: 'Sale End',
          ),
          ConcertDropdownTile(
            value: tier.saleEnd == null ? '' : _formatDateTime(tier.saleEnd!),
            hintText: 'Sale end datetime',
            onTap: () => _pickTicketSaleEnd(tier),
          ),
          const SizedBox(height: 10),
          const ConcertFormLabel(
            text: 'Max Tickets Per Booking',
          ),
          ConcertTextField(
            controller: tier.maxPerBookingController,
            hintText: 'eg: 4',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 10),
          const ConcertFormLabel(
            text: 'Category Description',
            subtitle: 'Optional, max 300 characters',
          ),
          ConcertTextField(
            controller: tier.descriptionController,
            hintText: 'Short description',
            maxLines: 2,
            maxLength: 300,
          ),
          const SizedBox(height: 10),
          const ConcertFormLabel(text: 'Category Visibility'),
          ConcertChipSelector(
            options: const ['public', 'invite-only'],
            selected: tier.visibility,
            onSelected: (v) => setState(() => tier.visibility = v),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketCategoriesStep(double screenWidth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ConcertHeaderText(text: 'Ticket Categories'),
        if (_eventDates.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'Add event date(s) in Venue & Schedule before setting sale dates.',
              style: TextStyle(color: Colors.orangeAccent, fontSize: 13),
            ),
          ),
        const SizedBox(height: 14),
        ...List.generate(_ticketCategories.length, _buildTicketCategoryCard),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => setState(() {
              _ticketCategories.add(TicketCategoryEntry());
            }),
            icon: const Icon(Icons.add, color: AppColors.notice),
            label: const Text(
              'Add Ticket Category',
              style: TextStyle(color: AppColors.notice),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.notice),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSeatZoneStep(double screenWidth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ConcertHeaderText(text: 'Seat / Zone Map'),
        const ConcertSectionGap(),
        Text(
          _seatZonePhaseLabel,
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: screenWidth * 0.035,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 14),
        switch (_seatZonePhase) {
          _SeatZonePhase.selectionType => _buildTicketSelectionTypePhase(),
          _SeatZonePhase.seatDimensions => _buildSeatDimensionsPhase(),
          _SeatZonePhase.seatStageSide => _buildSeatStageSidePhase(),
          _SeatZonePhase.seatMapEditor => _buildSeatMapEditorPhase(),
          _SeatZonePhase.seatPreview => _buildSeatPreviewPhase(),
        },
      ],
    );
  }

  Widget _buildTicketSelectionTypePhase() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConcertChipSelector(
          options: const ['Zone', 'Seat'],
          selected: _ticketSelectionType == 'zone'
              ? 'Zone'
              : _ticketSelectionType == 'seat'
                  ? 'Seat'
                  : '',
          onSelected: (v) => setState(() {
            _ticketSelectionType = v.toLowerCase();
            if (_ticketSelectionType == 'zone') {
              _seatStructure.reset();
            } else {
              _venueCapacityController.clear();
            }
          }),
        ),
        const SizedBox(height: 8),
        Text(
          _ticketSelectionType == 'zone'
              ? 'Zone: general admission — continue goes to cancellation.'
              : _ticketSelectionType == 'seat'
                  ? 'Seat: define grid, mark real seats, set stage side, then preview.'
                  : 'Choose how customers select tickets.',
          style: const TextStyle(color: Colors.white54, fontSize: 13),
        ),
        if (_ticketSelectionType == 'zone') ...[
          const SizedBox(height: 16),
          const ConcertFormLabel(text: 'Total Venue Capacity'),
          ConcertTextField(
            controller: _venueCapacityController,
            hintText: 'eg: 5000',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 14),
          _buildImageUploadTile(
            label: 'Venue Layout Image (optional)',
            hint: 'JPG/PNG/SVG, max 5MB',
            file: _venueLayoutImage,
            onPick: () =>
                _pickImage(isBanner: false, isLayout: true, isLogo: false),
            onRemove: () => setState(() => _venueLayoutImage = null),
          ),
        ],
      ],
    );
  }

  Widget _buildSeatDimensionsPhase() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Enter total rows (Y) and columns (X) for the venue grid. '
          'On the next screen you tap only the cells that are real seats; '
          'unselected cells are gaps or walkways.',
          style: TextStyle(color: Colors.white54, fontSize: 13),
        ),
        const SizedBox(height: 14),
        ConcertFormSplitRow(
          first: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ConcertFormLabel(
                text: 'Rows (Y)',
                subtitle: 'Front → back from stage',
              ),
              ConcertTextField(
                controller: _gridRowsController,
                hintText: 'e.g. 10',
                keyboardType: TextInputType.number,
              ),
            ],
          ),
          second: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ConcertFormLabel(
                text: 'Columns (X)',
                subtitle: 'Left → right',
              ),
              ConcertTextField(
                controller: _gridColsController,
                hintText: 'e.g. 20',
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSeatStageSidePhase() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Which side is the stage or screen?',
          style: TextStyle(color: Colors.white54, fontSize: 13),
        ),
        const SizedBox(height: 14),
        const ConcertFormLabel(text: 'Stage / Screen Side'),
        ConcertChipSelector(
          options: const ['top', 'bottom', 'left', 'right'],
          selected: _seatStructure.stageSide,
          onSelected: (v) => setState(() => _seatStructure.stageSide = v),
        ),
        const SizedBox(height: 16),
        SeatStageIndicator(stageSide: _seatStructure.stageSide),
      ],
    );
  }

  Widget _buildSeatMapEditorPhase() {
    if (!_seatStructure.hasGrid) {
      return const Text(
        'Go back and enter grid rows and columns.',
        style: TextStyle(color: Colors.orangeAccent),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ConcertFormLabel(
          text: 'Assign seats to ticket tier',
          subtitle: 'Pick a tier, then tap seats to mark them in that tier.',
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List.generate(_ticketCategories.length, (index) {
            final selected = _activeSeatTierIndex == index;
            final color = _ticketTierColors[index % _ticketTierColors.length];
            final name =
                _ticketCategories[index].categoryNameController.text.trim();
            final label = name.isEmpty ? 'Tier ${index + 1}' : name;
            return InkWell(
              onTap: () => setState(() => _activeSeatTierIndex = index),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? color.withValues(alpha: 0.28) : null,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: color, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$label (${_seatCountForTier(index)})',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 10),
        Text(
          '${_seatStructure.rows}×${_seatStructure.cols} grid — '
          '${_seatStructure.totalSeats} seat(s) selected. '
          'Selected seats take the currently active tier color.',
          style: const TextStyle(color: Colors.white54, fontSize: 13),
        ),
        const SizedBox(height: 12),
        SeatGridEditor(
          config: _seatStructure,
          activeTierIndex: _activeSeatTierIndex,
          tierColors: _ticketTierColors,
          onChanged: () => setState(() {}),
        ),
      ],
    );
  }

  Widget _buildSeatPreviewPhase() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.notice.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.notice.withValues(alpha: 0.4)),
          ),
          child: Text(
            'Venue capacity will be set to ${_seatStructure.totalSeats} '
            '(number of seats selected).',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ),
        const SizedBox(height: 14),
        SeatStructurePreview(config: _seatStructure),
      ],
    );
  }

  Widget _buildPaymentStep(double screenWidth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ConcertHeaderText(text: 'Cancellation'),
        const ConcertSectionGap(),
        const ConcertFormLabel(
          text: 'Cancellation Cutoff Date',
          subtitle: 'Optional — last date attendees may cancel',
        ),
        ConcertDropdownTile(
          value: _cancellationCutoffDate == null
              ? ''
              : _formatDate(_cancellationCutoffDate!),
          hintText: 'Select date',
          onTap: () => _pickDate(
            initial: _cancellationCutoffDate,
            lastDate: _eventStartDay,
            onSelected: (d) => setState(() => _cancellationCutoffDate = d),
          ),
        ),
        // Payment & refund policy UI (disabled for now):
        // const SizedBox(height: 14),
        // const ConcertFormLabel(text: 'Accepted Payment Methods'),
        // ConcertMultiChipSelector(
        //   options: paymentMethodOptions,
        //   selected: _paymentMethods,
        //   onChanged: (v) => setState(() => _paymentMethods
        //     ..clear()
        //     ..addAll(v)),
        // ),
        // const SizedBox(height: 14),
        // const ConcertFormLabel(text: 'Refund Policy'),
        // ConcertChipSelector(
        //   options: const [
        //     'no_refund',
        //     '7_day',
        //     '3_day',
        //     'custom',
        //   ],
        //   selected: _refundPolicy,
        //   onSelected: (v) => setState(() => _refundPolicy = v),
        // ),
        // if (_refundPolicy == 'custom') ...[
        //   const SizedBox(height: 10),
        //   ConcertTextField(
        //     controller: _customRefundPolicyController,
        //     hintText: 'Describe custom refund policy',
        //     maxLines: 3,
        //   ),
        // ],
        // const SizedBox(height: 14),
        // const ConcertFormLabel(text: 'Complimentary Tickets'),
        // ConcertTextField(
        //   controller: _complimentaryTicketsController,
        //   hintText: '0',
        //   keyboardType: TextInputType.number,
        // ),
        // const SizedBox(height: 14),
        // const ConcertReadOnlyField(
        //   label: 'Platform Commission',
        //   value: 'Set by admin (not editable)',
        // ),
      ],
    );
  }

  // Widget _buildEticketStep(double screenWidth) {
  //   return Column(
  //     crossAxisAlignment: CrossAxisAlignment.start,
  //     children: [
  //       const ConcertHeaderText(text: 'E-Ticket & Delivery Settings'),
  //       const ConcertSectionGap(),
  //       const ConcertFormLabel(text: 'Ticket Delivery Method'),
  //       ConcertMultiChipSelector(
  //         options: const ['email', 'sms'],
  //         selected: _deliveryMethods,
  //         onChanged: (v) => setState(() => _deliveryMethods
  //           ..clear()
  //           ..addAll(v)),
  //       ),
  //       const SizedBox(height: 14),
  //       _buildImageUploadTile(
  //         label: 'Org Logo for E-Ticket (optional)',
  //         hint: 'JPG/PNG, max 5MB',
  //         file: _orgLogoImage,
  //         onPick: () =>
  //             _pickImage(isBanner: false, isLayout: false, isLogo: true),
  //         onRemove: () => setState(() => _orgLogoImage = null),
  //       ),
  //       const SizedBox(height: 14),
  //       const ConcertFormLabel(
  //         text: 'Custom Message on Ticket',
  //         subtitle: 'Optional, max 200 characters',
  //       ),
  //       ConcertTextField(
  //         controller: _ticketMessageController,
  //         hintText: 'Thank you for booking!',
  //         maxLength: 200,
  //         maxLines: 3,
  //       ),
  //       const SizedBox(height: 14),
  //       const ConcertFormLabel(text: 'QR Scan Mode'),
  //       ConcertChipSelector(
  //         options: const ['single_scan', 'multi_scan'],
  //         selected: _qrScanMode,
  //         onSelected: (v) => setState(() => _qrScanMode = v),
  //       ),
  //     ],
  //   );
  // }

  Widget _buildPublishStep(double screenWidth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ConcertHeaderText(text: 'Publish & Visibility Settings'),
        const ConcertSectionGap(),
        const ConcertFormLabel(text: 'Event Visibility'),
        ConcertChipSelector(
          options: const ['public', 'private'],
          selected: _eventVisibility,
          onSelected: (v) => setState(() => _eventVisibility = v),
        ),
        const SizedBox(height: 14),
        const ConcertFormLabel(text: 'When Ticket Sales Go Live'),
        ConcertChipSelector(
          options: const [
            'immediately',
            'scheduled',
            'manual',
          ],
          selected: _salesGoLive,
          onSelected: (v) => setState(() => _salesGoLive = v),
        ),
        if (_salesGoLive == 'scheduled') ...[
          const SizedBox(height: 10),
          ConcertDropdownTile(
            value: _scheduledSalesDateTime == null
                ? ''
                : _formatDateTime(_scheduledSalesDateTime!),
            hintText: 'Scheduled go-live datetime',
            onTap: () => _pickDateTime(
              initial: _scheduledSalesDateTime,
              onSelected: (dt) => setState(() => _scheduledSalesDateTime = dt),
            ),
          ),
        ],
        const SizedBox(height: 10),
        ConcertSwitchRow(
          label: 'Auto-close sales when sold out',
          value: _autoCloseWhenSoldOut,
          onChanged: (v) => setState(() => _autoCloseWhenSoldOut = v),
        ),
      ],
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            flex: 2,
            fit: FlexFit.loose,
            child: Text(label,
                style: const TextStyle(color: Colors.white54, fontSize: 13)),
          ),
          const SizedBox(width: 12),
          Flexible(
            flex: 3,
            fit: FlexFit.loose,
            child: Text(
              value.isEmpty ? '—' : value,
              textAlign: TextAlign.end,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewStep(double screenWidth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ConcertHeaderText(text: 'Review & Publish'),
        const ConcertSectionGap(),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              _summaryRow('Organisation', _organisationName),
              _summaryRow(
                'Event Type',
                _selectedEventType.isEmpty ? '—' : _selectedEventType,
              ),
              _summaryRow('Title', _eventTitleController.text.trim()),
              _summaryRow('Venue', _venueNameController.text.trim()),
              _summaryRow(
                'Venue Capacity',
                _venueCapacityController.text.trim().isEmpty
                    ? '—'
                    : _venueCapacityController.text.trim(),
              ),
              _summaryRow('City', _selectedCity),
              _summaryRow(
                'Talents',
                _selectedTalentIds.isEmpty
                    ? '—'
                    : _selectedTalentIds.map(_talentNameById).join(', '),
              ),
              _summaryRow(
                'Dates',
                _eventDates.map(_formatDate).join(', '),
              ),
              _summaryRow(
                _isMultiDay ? 'Daily schedule' : 'Show times',
                _isMultiDay
                    ? _multiDayScheduleSummary()
                    : '${_gatesOpenTimeController.text.trim().isEmpty ? '—' : _gatesOpenTimeController.text.trim()} → '
                        '${_showStartTimeController.text.trim().isEmpty ? '—' : _showStartTimeController.text.trim()}',
              ),
              _summaryRow(
                'Ticket Tiers',
                '${_ticketCategories.length}',
              ),
              _summaryRow(
                'Ticket Selection',
                _ticketSelectionType.isEmpty
                    ? '—'
                    : _ticketSelectionType == 'zone'
                        ? 'Zone'
                        : 'Seat (${_seatStructure.totalSeats} seats, numbered 1–${_seatStructure.totalSeats})',
              ),
              _summaryRow(
                'Cancellation Cutoff',
                _cancellationCutoffDate == null
                    ? '—'
                    : _formatDate(_cancellationCutoffDate!),
              ),
              // _summaryRow(
              //   'Payment Methods',
              //   _paymentMethods.join(', '),
              // ),
              _summaryRow('Visibility', _eventVisibility),
              _summaryRow('Sales Go Live', _salesGoLive),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Tap Publish to print the final create payload JSON to the console.',
          style: TextStyle(color: Colors.white54, fontSize: 13),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final screenHeight = size.height;
    final screenWidth = size.width;
    final layoutBase = concertLayoutBaseSize(context);
    final isLandscape = concertIsLandscape(context);
    final padding = MediaQuery.paddingOf(context);
    final toolbarHeight = kToolbarHeight + padding.top * 0.3;
    final isReview = currentStep == totalSteps - 1;

    return WillPopScope(
      onWillPop: handleBackNavigation,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          toolbarHeight: toolbarHeight,
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: Colors.transparent,
          forceMaterialTransparency: true,
          leadingWidth: layoutBase * 0.18,
          leading: Center(
            child: GestureDetector(
              onTap: () async {
                final shouldPop = await handleBackNavigation();
                if (!mounted || !shouldPop) return;
                Navigator.pop(context);
              },
              child: Container(
                padding: EdgeInsets.all(layoutBase * 0.03),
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
          centerTitle: true,
          title: Text(
            'Create Event',
            style: TextStyle(
              color: Colors.white,
              fontSize: layoutBase * 0.05,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        body: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppColors.screenScaffoldGradient,
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isLandscape ? 640 : double.infinity,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        const ConcertSectionGap(),
                        ConcertStepProgressBar(
                          totalSteps: totalSteps,
                          currentStep: currentStep,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                tabTitles[currentStep],
                                style: TextStyle(
                                  color: Colors.grey[300],
                                  fontSize: layoutBase * 0.032,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              isReview
                                  ? 'Ready to publish'
                                  : 'Step ${currentStep + 1} of $totalSteps',
                              style: TextStyle(
                                color: AppColors.notice,
                                fontSize: layoutBase * 0.033,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Expanded(
                          child: SingleChildScrollView(
                            child: ConcertResponsiveLayout(
                              child: _buildStepContent(
                                screenWidth,
                                screenHeight,
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12, top: 10),
                          child: isReview
                              ? Align(
                                  alignment: Alignment.center,
                                  child: SizedBox(
                                    height: 44,
                                    width: isLandscape ? 320 : double.infinity,
                                    child: ElevatedButton(
                                      onPressed: _onContinue,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.notice,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(22),
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      child: const Text('Create'),
                                    ),
                                  ),
                                )
                              : ConcertStepActionBar(
                                  backButton: ElevatedButton.icon(
                                    onPressed: () async {
                                      final shouldPop =
                                          await handleBackNavigation();
                                      if (!mounted || !shouldPop) return;
                                      Navigator.pop(context);
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF1C1E24),
                                      foregroundColor: Colors.white70,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(22),
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    icon: const Icon(Icons.arrow_back_ios_new,
                                        size: 14),
                                    label: const Text('Back'),
                                  ),
                                  continueButton: ElevatedButton(
                                    onPressed: _onContinue,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.notice,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(22),
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            _primaryActionLabel(),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Icon(Icons.arrow_forward_ios,
                                            size: 14),
                                      ],
                                    ),
                                  ),
                                ),
                        ),
                      ],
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
}
