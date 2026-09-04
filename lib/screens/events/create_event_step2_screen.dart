import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/screens/events/create_event_step3_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class CreateEventStep2Screen extends ConsumerStatefulWidget {
  final String eventType;
  final int eventID;
  final String eventName;
  final DateTime eventDate;
  final String eventTime;

  const CreateEventStep2Screen({
    super.key,
    required this.eventType,
    required this.eventID,
    required this.eventName,
    required this.eventDate,
    required this.eventTime,
  });

  @override
  ConsumerState<CreateEventStep2Screen> createState() =>
      _CreateEventStep2ScreenState();
}

class _CreateEventStep2ScreenState
    extends ConsumerState<CreateEventStep2Screen> {
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _stateController = TextEditingController();
  final TextEditingController _zipController = TextEditingController();
  final TextEditingController _aboutController = TextEditingController();

  @override
  void dispose() {
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _zipController.dispose();
    _aboutController.dispose();
    super.dispose();
  }

  Future<void> _onContinue() async {
    if (_addressController.text.trim().isEmpty ||
        _cityController.text.trim().isEmpty ||
        _stateController.text.trim().isEmpty ||
        _zipController.text.trim().isEmpty ||
        _aboutController.text.trim().isEmpty) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Please fill all fields'),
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

    // Always go to step 3. In Book Now flow, step 3 will lock the
    // pre-selected talent category and pre-select the chosen talent.
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreateEventStep3Screen(
          eventType: widget.eventType,
          eventID: widget.eventID,
          eventName: widget.eventName,
          eventDate: widget.eventDate,
          eventTime: widget.eventTime,
          address: _addressController.text.trim(),
          city: _cityController.text.trim(),
          state: _stateController.text.trim(),
          zip: _zipController.text.trim(),
          aboutEvent: _aboutController.text.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                      SizedBox(height: screenHeight * 0.05),
                      // Title
                      Text(
                        'Enter event details',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.06,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),

                      SizedBox(height: screenHeight * 0.02),
                      // About the Event
                      Text(
                        'About Event',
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
                          vertical: screenHeight * 0.01,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3A3A3A),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: TextField(
                          controller: _aboutController,
                          maxLines: 4,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.04,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Type here about your event',
                            hintStyle: TextStyle(
                              color: Colors.grey,
                              fontSize: screenWidth * 0.04,
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),

                      SizedBox(height: screenHeight * 0.02),
                      // Address Field
                      Text(
                        'Event Address',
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
                          vertical: screenHeight * 0.01,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3A3A3A),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: TextField(
                          controller: _addressController,
                          maxLines: 3,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.04,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Enter the event address',
                            hintStyle: TextStyle(
                              color: Colors.grey,
                              fontSize: screenWidth * 0.04,
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),

                      SizedBox(height: screenHeight * 0.02),

                      // City Field
                      Text(
                        'City',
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
                          controller: _cityController,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.04,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Enter the event city',
                            hintStyle: TextStyle(
                              color: Colors.grey,
                              fontSize: screenWidth * 0.04,
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),

                      SizedBox(height: screenHeight * 0.02),

                      // State Field
                      Text(
                        'State',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.045,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),

                      SizedBox(height: screenHeight * 0.015),

                      // State TextField
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3A3A3A),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: TextField(
                          controller: _stateController,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.04,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Enter the event state',
                            hintStyle: TextStyle(
                              color: Colors.grey,
                              fontSize: screenWidth * 0.04,
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),

                      SizedBox(height: screenHeight * 0.02),

                      // ZIP Field
                      Text(
                        'ZIP / postcode',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.045,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),

                      SizedBox(height: screenHeight * 0.015),

                      Container(
                        width: screenWidth * 0.5,
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3A3A3A),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: TextField(
                          controller: _zipController,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          maxLength: 6,
                          keyboardType: TextInputType.number,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.04,
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: 'Postcode',
                            hintStyle: TextStyle(
                              color: Colors.grey,
                              fontSize: screenWidth * 0.04,
                            ),
                            border: InputBorder.none,
                          ),
                        ),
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
                    onPressed: _onContinue,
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
