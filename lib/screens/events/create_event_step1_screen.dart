import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/models/event_category_model.dart';
import 'package:house_of_talent/screens/events/events_providers.dart';
import 'package:house_of_talent/screens/home/home_providers.dart';
import 'package:house_of_talent/screens/events/create_event_step2_screen.dart';
import 'package:house_of_talent/screens/plans/choose_plan_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class CreateEventStep1Screen extends ConsumerStatefulWidget {
  const CreateEventStep1Screen({super.key});

  @override
  ConsumerState<CreateEventStep1Screen> createState() =>
      _CreateEventStep1ScreenState();
}

class _CreateEventStep1ScreenState
    extends ConsumerState<CreateEventStep1Screen> {
  String? _selectedEventType;
  final TextEditingController _eventNameController = TextEditingController();
  DateTime? _selectedDate;
  String? _selectedTimeSlot;
  final List<String> _timeSlots = [
    'Morning',
    'Afternoon',
    'Evening',
    'Night',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkSubscriptionPlan();
      if (!mounted) return;
      ref.read(eventCategoriesStateProvider.notifier).fetchEventCategories();
      ref.read(homeTalentsProvider.notifier).fetchTalentsAndCategories();
    });
    // No default date - user must select one
    // Set default time slot
    _selectedTimeSlot = _timeSlots[0];
  }
  void _checkSubscriptionPlan() {
    final subscriptionState = ref.read(subscriptionProvider);
    final plan = subscriptionState.plan;
    final bool isExpired =
        plan != null && _isSubscriptionExpired(plan.subscriptionEndDate);
    if (plan == null || isExpired) {
      // User doesn't have a valid subscription plan, redirect to ChoosePlan
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text(
            'Please upgrade to create events',
          ),
          backgroundColor: Colors.red,
          duration: Duration(milliseconds: 1500),
        ),
      );

      Future.delayed(const Duration(milliseconds: 1600), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const ChoosePlanScreen(),
          ),
        );
      });
    }
  }

  bool _isSubscriptionExpired(String? endDateStr) {
    if (endDateStr == null || endDateStr.isEmpty) return false;
    try {
      final endDate = DateTime.parse(endDateStr);
      return endDate.isBefore(DateTime.now());
    } catch (_) {
      // If parsing fails, don't block the user
      return false;
    }
  }

  @override
  void dispose() {
    _eventNameController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final DateTime oneWeekFromNow = DateTime.now().add(const Duration(days: 7));
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? oneWeekFromNow,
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

    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  void _onContinue() {
    // Always clear focus from this screen before navigating forward.
    FocusScope.of(context).unfocus();
    if (_selectedEventType == null ||
        _eventNameController.text.trim().isEmpty ||
        _selectedDate == null ||
        _selectedTimeSlot == null) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Please fill all fields'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final categoriesState = ref.read(eventCategoriesStateProvider);
    final categoryIndexMap = <String, int>{
      for (final c in categoriesState.categories) c.name: c.id,
    };
    int eventID = categoryIndexMap[_selectedEventType] ?? -1;

    if (eventID == -1) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Invalid event type selected'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Navigate to step 2 with data
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreateEventStep2Screen(
          eventType: _selectedEventType!,
          eventID: eventID,
          eventName: _eventNameController.text.trim(),
          eventDate: _selectedDate!,
          eventTime: _selectedTimeSlot!,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categoriesState = ref.watch(eventCategoriesStateProvider);
    final List<EventCategory> categories = categoriesState.categories;
    final eventTypes = categories.map((c) => c.name).toList();
    final isLoading = categoriesState.isLoading;

    if (!isLoading && _selectedEventType == null && eventTypes.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _selectedEventType = eventTypes.first;
        });
      });
    }

    if (!isLoading &&
        _selectedEventType != null &&
        !eventTypes.contains(_selectedEventType)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _selectedEventType = eventTypes.isEmpty
              ? null
              : (eventTypes.contains("Shop Opening")
                  ? "Shop Opening"
                  : eventTypes.first);
        });
      });
    }
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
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
                child: isLoading
                    ? const Center(
                        child: GradientCircularProgressIndicator(),
                      )
                    : SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.04),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(height: screenHeight * 0.05),
                            // Title
                            Text(
                              'Select event type',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenWidth * 0.045,
                                fontWeight: FontWeight.bold,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                            SizedBox(height: screenHeight * 0.015),
                            // Event Type Dropdown
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: screenWidth * 0.04,
                                vertical: screenHeight * 0.005,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF3A3A3A),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _selectedEventType,
                                  isExpanded: true,
                                  hint: Text(
                                    'Select event type',
                                    style: TextStyle(
                                      color: Colors.grey,
                                      fontSize: screenWidth * 0.04,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                  dropdownColor: const Color(0xFF3A3A3A),
                                  icon: const Icon(Icons.keyboard_arrow_down,
                                      color: Colors.white),
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: screenWidth * 0.04,
                                  ),
                                  items: eventTypes.map((String type) {
                                    return DropdownMenuItem<String>(
                                      value: type,
                                      child: Text(
                                        type,
                                        textScaler:
                                            const TextScaler.linear(1.0),
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (String? newValue){
                                    setState(() {
                                      _selectedEventType = newValue;
                                    });
                                  },
                                ),
                              ),
                            ),

                            SizedBox(height: screenHeight * 0.02),
                            // Event Name
                            Text(
                              'Event name',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenWidth * 0.045,
                                fontWeight: FontWeight.bold,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                            SizedBox(height: screenHeight * 0.015),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: screenWidth * 0.04,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF3A3A3A),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: TextField(
                                controller: _eventNameController,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: screenWidth * 0.04,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Type your event name...',
                                  hintStyle: TextStyle(
                                    color: Colors.grey,
                                    fontSize: screenWidth * 0.04,
                                  ),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                            SizedBox(height: screenHeight * 0.02),
                            // Event Date
                            Text(
                              'Select event date',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenWidth * 0.045,
                                fontWeight: FontWeight.bold,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                            SizedBox(height: screenHeight * 0.015),
                            GestureDetector(
                              onTap: _selectDate,
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: screenWidth * 0.04,
                                  vertical: screenHeight * 0.02,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF3A3A3A),
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      _selectedDate != null
                                          ? '${_selectedDate!.day.toString().padLeft(2, '0')}/${_selectedDate!.month.toString().padLeft(2, '0')}/${_selectedDate!.year}'
                                          : 'dd/mm/yyyy',
                                      style: TextStyle(
                                        color: _selectedDate != null
                                            ? Colors.white
                                            : Colors.grey,
                                        fontSize: screenWidth * 0.04,
                                      ),
                                      textScaler: const TextScaler.linear(1.0),
                                    ),
                                    Icon(
                                      Icons.calendar_today,
                                      color: Colors.white,
                                      size: screenWidth * 0.06,
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            SizedBox(height: screenHeight * 0.02),

                            // Event Time
                            Text(
                              'Select event time',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenWidth * 0.045,
                                fontWeight: FontWeight.bold,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),

                            SizedBox(height: screenHeight * 0.015),

                            // Time Slots
                            Wrap(
                              spacing: screenWidth * 0.03,
                              runSpacing: screenHeight * 0.015,
                              children: _timeSlots.map((slot) {
                                final isSelected = _selectedTimeSlot == slot;
                                return GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedTimeSlot = slot;
                                    });
                                  },
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: screenWidth * 0.045,
                                      vertical: screenHeight * 0.015,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColors.rainbowAccent
                                          : const Color(0xFF3A3A3A),
                                      borderRadius: BorderRadius.circular(25),
                                    ),
                                    child: Text(
                                      slot,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: screenWidth * 0.04,
                                        fontWeight: isSelected
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                      textScaler: const TextScaler.linear(1.0),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),

                            SizedBox(height: screenHeight * 0.05),
                          ],
                        ),
                      ),
              ),

              // Continue Button
              Padding(
                padding: EdgeInsets.all(screenWidth * 0.04),
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: GradientButton(
                    onPressed: () {
                      FocusScope.of(context).unfocus();
                      _onContinue();
                    },
                    borderRadius: 22,
                    child: Text(
                      'Continue',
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
