import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/providers/pre_selected_talent_provider.dart';
import 'package:house_of_talent/screens/events/event_flow_helpers.dart';
import 'package:house_of_talent/screens/events/talent_selection_screen.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/services/map_service.dart';

class CreateEventStep2Screen extends ConsumerStatefulWidget {
  final String eventType;
  final int eventID;
  final String eventName;
  final DateTime eventDate;
  final String eventTime;
  final String aboutEvent;

  const CreateEventStep2Screen({
    super.key,
    required this.eventType,
    required this.eventID,
    required this.eventName,
    required this.eventDate,
    required this.eventTime,
    required this.aboutEvent,
  });

  @override
  ConsumerState<CreateEventStep2Screen> createState() =>
      _CreateEventStep2ScreenState();
}

class _CreateEventStep2ScreenState
    extends ConsumerState<CreateEventStep2Screen> {
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _locationSearchController =
      TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _stateController = TextEditingController();
  final TextEditingController _zipController = TextEditingController();
  final LatLng _initialMapLocation = const LatLng(20.5937, 78.9629);
  GoogleMapController? _mapController;
  LatLng? _selectedLocation;
  List<Map<String, dynamic>> _suggestions = [];
  bool _isResolvingLocation = false;
  int _searchRequestId = 0;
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
      case 'address':
        if (_addressController.text.trim().isEmpty) {
          return 'Please enter event address';
        }
        return null;
      case 'city':
        if (_cityController.text.trim().isEmpty) {
          return 'Please enter city';
        }
        return null;
      case 'state':
        if (_stateController.text.trim().isEmpty) {
          return 'Please enter state';
        }
        return null;
      case 'zip':
        final zip = _zipController.text.trim();
        if (zip.isEmpty) {
          return 'Please enter pincode';
        }
        if (zip.length != 6) {
          return 'Pincode must be exactly 6 digits';
        }
        return null;
      default:
        return null;
    }
  }

  bool _validateStep2() {
    final fields = ['address', 'city', 'state', 'zip'];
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

  Set<Marker> get _markers => _selectedLocation == null
      ? const <Marker>{}
      : {
          Marker(
            markerId: const MarkerId('event-location'),
            position: _selectedLocation!,
            draggable: true,
            onDragEnd: _resolveLocation,
          ),
        };

  @override
  void initState() {
    super.initState();
    _addressController.addListener(() => _updateFieldError('address'));
    _cityController.addListener(() => _updateFieldError('city'));
    _stateController.addListener(() => _updateFieldError('state'));
    _zipController.addListener(() => _updateFieldError('zip'));
  }

  @override
  void dispose() {
    _addressController.dispose();
    _locationSearchController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _zipController.dispose();
    super.dispose();
  }

  void _clearLocation() {
    _searchRequestId++;
    FocusScope.of(context).unfocus();
    setState(() {
      _locationSearchController.clear();
      _suggestions = [];
      _selectedLocation = null;
      _addressController.clear();
      _cityController.clear();
      _stateController.clear();
      _zipController.clear();
    });
  }

  Future<void> _searchLocations(String value) async {
    final requestId = ++_searchRequestId;
    if (value.trim().length < 3) {
      if (mounted) setState(() => _suggestions = []);
      return;
    }

    try {
      final suggestions = await MapService.getAddressSuggestion(
        addressHint: value,
      );
      if (!mounted || requestId != _searchRequestId) return;
      setState(() => _suggestions = suggestions);
    } catch (_) {
      if (mounted && requestId == _searchRequestId) {
        setState(() => _suggestions = []);
      }
    }
  }

  Future<void> _selectSuggestion(Map<String, dynamic> suggestion) async {
    final description = suggestion['description']?.toString() ?? '';
    if (description.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _locationSearchController.text = description;
      _suggestions = [];
      _isResolvingLocation = true;
    });

    try {
      final result = await MapService.geocodeAddress(description);
      await _applyGeocodedResult(result);
    } catch (_) {
      if (mounted) {
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Unable to locate that address'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isResolvingLocation = false);
    }
  }

  Future<void> _resolveLocation(LatLng location) async {
    setState(() {
      _selectedLocation = location;
      _isResolvingLocation = true;
    });

    try {
      final result = await MapService.reverseGeocoding(
        latitude: location.latitude,
        longitude: location.longitude,
      );
      await _applyGeocodedResult(result, moveCamera: false);
    } catch (_) {
      if (mounted) {
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Unable to find an address here'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isResolvingLocation = false);
    }
  }

  Future<void> _applyGeocodedResult(
    Map<String, dynamic> result, {
    bool moveCamera = true,
  }) async {
    final geometry = result['geometry'];
    final location = geometry is Map ? geometry['location'] : null;
    if (location is! Map) throw Exception('Location coordinates are missing');

    final selectedLocation = LatLng(
      (location['lat'] as num).toDouble(),
      (location['lng'] as num).toDouble(),
    );
    final components = result['address_components'];
    String? locality;
    String? district;
    String? sublocality;
    String? state;
    String? zip;
    if (components is List) {
      for (final component in components.whereType<Map>()) {
        final types = component['types'];
        if (types is! List) continue;
        final value = component['long_name']?.toString() ?? '';
        if (types.contains('locality')) {
          locality ??= value;
        } else if (types.contains('administrative_area_level_2')) {
          district ??= value;
        } else if (types.contains('sublocality')) {
          sublocality ??= value;
        } else if (types.contains('administrative_area_level_1')) {
          state ??= value;
        } else if (types.contains('postal_code')) {
          zip ??= value;
        }
      }
    }
    final city = locality ?? district ?? sublocality;

    if (!mounted) return;
    setState(() {
      _selectedLocation = selectedLocation;
      _addressController.text = result['formatted_address']?.toString() ?? '';
      _cityController.text = city ?? _cityController.text;
      _stateController.text = state ?? _stateController.text;
      _zipController.text = zip ?? _zipController.text;
      _locationSearchController.text = _addressController.text;
      _errors.clear();
    });
    if (moveCamera) {
      await _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(selectedLocation, 15),
      );
    }
  }

  Future<void> _onContinue() async {
    FocusScope.of(context).unfocus();
    _hasSubmitted = true;
    if (!_validateStep2()) {
      return;
    }

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: GradientCircularProgressIndicator(),
      ),
    );

    try {
      final result = await EventFlowHelpers.filterTalents(
        ref: ref,
        eventName: widget.eventName,
        eventCategoryId: widget.eventID,
        eventCategoryName: widget.eventType,
        eventDate: widget.eventDate,
        eventTime: widget.eventTime,
        address: _addressController.text.trim(),
        city: _cityController.text.trim(),
        state: _stateController.text.trim(),
        zip: _zipController.text.trim(),
        latitude: _selectedLocation?.latitude,
        longitude: _selectedLocation?.longitude,
        aboutEvent: widget.aboutEvent,
        selectedCategories: [widget.eventType],
        maximumPrice: 10000000,
        filterCategories: const [],
        lockedBookNowCategory: widget.eventType,
      );

      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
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
    } catch (_) {
      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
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
                        'Event Address',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.06,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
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
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3A3A3A),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: TextField(
                          controller: _locationSearchController,
                          onChanged: _searchLocations,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.04,
                          ),
                          decoration: InputDecoration(
                            icon: const Icon(
                              Icons.search,
                              color: Colors.white70,
                            ),
                            hintText: 'Search for a venue or address',
                            hintStyle: TextStyle(
                              color: Colors.grey,
                              fontSize: screenWidth * 0.04,
                            ),
                            suffixIcon: _isResolvingLocation
                                ? const Padding(
                                    padding: EdgeInsets.all(14),
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    ),
                                  )
                                : IconButton(
                                    icon: const Icon(
                                      Icons.close,
                                      color: Colors.white70,
                                    ),
                                    tooltip: 'Clear address',
                                    onPressed: _clearLocation,
                                  ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),

                      if (_suggestions.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3A3A3A),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _suggestions.length,
                            separatorBuilder: (_, __) => const Divider(
                              height: 1,
                              color: Colors.white12,
                            ),
                            itemBuilder: (context, index) {
                              final suggestion = _suggestions[index];
                              return Material(
                                color: Colors.transparent,
                                child: ListTile(
                                  dense: true,
                                  leading: const Icon(
                                    Icons.location_on_outlined,
                                    color: Colors.white70,
                                  ),
                                  title: Text(
                                    suggestion['description']?.toString() ?? '',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                  onTap: () => _selectSuggestion(suggestion),
                                ),
                              );
                            },
                          ),
                        ),

                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: SizedBox(
                          height: 240,
                          child: GoogleMap(
                            initialCameraPosition: CameraPosition(
                              target: _initialMapLocation,
                              zoom: 4.5,
                            ),
                            onMapCreated: (controller) =>
                                _mapController = controller,
                            markers: _markers,
                            onTap: _resolveLocation,
                            myLocationButtonEnabled: false,
                            zoomControlsEnabled: false,
                          ),
                        ),
                      ),

                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                          vertical: screenHeight * 0.01,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3A3A3A),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: _errors['address'] != null
                                ? Colors.redAccent
                                : Colors.transparent,
                            width: 1,
                          ),
                        ),
                        child: TextField(
                          controller: _addressController,
                          maxLines: 3,
                          readOnly: false,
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
                          border: Border.all(
                            color: _errors['city'] != null
                                ? Colors.redAccent
                                : Colors.transparent,
                            width: 1,
                          ),
                        ),
                        child: TextField(
                          controller: _cityController,
                          readOnly: false,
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
                          border: Border.all(
                            color: _errors['state'] != null
                                ? Colors.redAccent
                                : Colors.transparent,
                            width: 1,
                          ),
                        ),
                        child: TextField(
                          controller: _stateController,
                          readOnly: false,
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
                          border: Border.all(
                            color: _errors['zip'] != null
                                ? Colors.redAccent
                                : Colors.transparent,
                            width: 1,
                          ),
                        ),
                        child: TextField(
                          controller: _zipController,
                          readOnly: false,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.04,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Postcode',
                            hintStyle: TextStyle(
                              color: Colors.grey,
                              fontSize: screenWidth * 0.04,
                            ),
                            border: InputBorder.none,
                          ),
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
