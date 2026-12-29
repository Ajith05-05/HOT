import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/providers/selected_subscription_plan_provider.dart';
import 'package:house_of_talent/screens/events/event_request_success_screen.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/event_services.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/utils/event_dedupe_utils.dart';

class ReviewEventDetailsScreen extends ConsumerStatefulWidget {
  final String eventName;
  final int eventCategoryId;
  final String eventCategoryName;
  final String eventDate;
  final Map<String, dynamic> eventDetails;
  final List<Map<String, dynamic>> selectedTalents;

  const ReviewEventDetailsScreen({
    super.key,
    required this.eventName,
    required this.eventCategoryId,
    required this.eventCategoryName,
    required this.eventDate,
    required this.eventDetails,
    required this.selectedTalents,
  });

  @override
  ConsumerState<ReviewEventDetailsScreen> createState() =>
      _ReviewEventDetailsScreenState();
}

class _ReviewEventDetailsScreenState
    extends ConsumerState<ReviewEventDetailsScreen> {
  bool _isSubmitting = false;
  bool _hasSubmitted = false;

  Future<void> _submitEventRequest() async {
    if (_isSubmitting || _hasSubmitted) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final uniqueSelectedTalents = dedupeTalentsById(widget.selectedTalents);

      // Get user details
      final userId = HiveStorageService.getUserId();
      final userName = HiveStorageService.getName();
      final phoneNumber = HiveStorageService.getPhoneNumber();

      if (userId == null || userName == null || phoneNumber == null) {
        throw Exception('User details not found. Please login again.');
      }

      // Get order status flow
      final statusFlowResponse = await EventServices.getOrderStatusFlow();
      final parsedStatusFlowData = jsonDecode(statusFlowResponse.body);

      if (parsedStatusFlowData["success"] != 1 ||
          parsedStatusFlowData["result"]["data"][0]["statuses"] == null) {
        throw Exception('Failed to get order status flow');
      }

      final statuses = parsedStatusFlowData["result"]["data"][0]["statuses"];

      // Determine if multiple celebrities are selected
      final bool alongMultipleCelebrity = uniqueSelectedTalents.length > 1;

      // Prepare complete address string
      final eventLocation = widget.eventDetails['event_location'] ?? {};
      final String fullAddress = [
        eventLocation['address'] ?? '',
        eventLocation['city'] ?? '',
        eventLocation['state'] ?? '',
        eventLocation['zip'] ?? '',
      ].where((s) => s.isNotEmpty).join(', ');

      final isPrUser =
          (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim() ==
              'pr';
      final currentPrId = isPrUser
          ? (HiveStorageService.getPRId() ?? HiveStorageService.getUserId())
          : null;

      // Prepare forms data with all details
      final Map<String, dynamic> formsData = {
        'talent_category': widget.eventDetails['talent_category'] ?? '',
        'along_multiple_celebrity': alongMultipleCelebrity,
        'event_time': widget.eventDetails['event_time'] ?? '',
        'address': fullAddress,
        'event_location': eventLocation,
        'about_event': widget.eventDetails['about_event'] ?? '',
        'selected_talent_prices': _buildSelectedTalentPrices(
          uniqueSelectedTalents,
        ),
        if (isPrUser) 'created_by_pr': true,
        if (isPrUser && currentPrId != null) 'creator_pr_id': currentPrId,
      };

      // Get selected subscription plan from provider
      final selectedPlan = ref.read(selectedSubscriptionPlanProvider);
      String subscriptionPlanString = selectedPlan?.id.toString() ?? '';

      HttpLogger.logEvent('ReviewEventDetailsScreen.submit', 'Submitting event request', {
        'domain_name': PrimaryConfigData.domainName,
        'user_id': userId,
        'user_name': userName,
        'phone_number': phoneNumber,
        'event_name': widget.eventName,
        'event_category_name': widget.eventCategoryName,
        'event_category_id': widget.eventCategoryId,
        'event_date': widget.eventDate,
        'selected_talents_count': uniqueSelectedTalents.length,
        'subscription_plan': subscriptionPlanString,
        'forms_data': formsData,
      });

      // Create event
      final createEventResponse = await EventServices.submitEvent(
        widget.eventName,
        widget.eventCategoryName,
        widget.eventCategoryId,
        widget.eventDate,
        formsData,
        uniqueSelectedTalents,
        statuses,
        userId,
        userName,
        phoneNumber,
        0, // invite_count
        0, // available_count
        subscriptionPlanString, // subscription_plan from provider
      );

      final parseCreateEventResponse = jsonDecode(createEventResponse.body);
      HttpLogger.logEvent('ReviewEventDetailsScreen.submit', 'Event create response parsed', {
        'domain_name': PrimaryConfigData.domainName,
        'status_code': createEventResponse.statusCode,
        'response': parseCreateEventResponse,
      });

      if (parseCreateEventResponse["success"] == 1) {
        // Lock submission permanently once the backend confirms creation so
        // the button cannot be tapped again while notifications are sent.
        _hasSubmitted = true;

        HttpLogger.logEvent('ReviewEventDetailsScreen.submit', 'Event request created successfully', {
          'domain_name': PrimaryConfigData.domainName,
          'result': parseCreateEventResponse['result'],
        });

        final int? createdEventId =
            _extractCreatedEventId(parseCreateEventResponse);

        if (createdEventId != null) {
          await _sendEventCreatedNotifications(createdEventId);
        } else {
          HttpLogger.logEvent('ReviewEventDetailsScreen.submit',
              'Event created but could not resolve created event id from response');
        }

        if (!mounted) return;
        // Navigate to success screen
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const EventRequestSuccessScreen(),
          ),
        );
      } else {
        if (mounted) {
          setState(() {
            _isSubmitting = false;
          });
        }
        HttpLogger.logEvent('ReviewEventDetailsScreen.submit', 'Event creation unsuccessful', {
          'domain_name': PrimaryConfigData.domainName,
          'response': parseCreateEventResponse,
        });
        if (!mounted) return;
        AppMessenger.showSnackBar(context, 
          SnackBar(
            content: Text('Failed to create event'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e, st) {
      HttpLogger.logEvent('ReviewEventDetailsScreen.submit', 'Submit event request failed: $e\n$st');
      if (mounted && !_hasSubmitted) {
        setState(() {
          _isSubmitting = false;
        });
      }
      if (!mounted) return;
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text(
            'Could not submit event request. Please try again.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _formatLocation() {
    final eventLocation = widget.eventDetails['event_location'] ?? {};
    final address = eventLocation['address'] ?? '';
    final city = eventLocation['city'] ?? '';
    final state = eventLocation['state'] ?? '';

    final parts =
        [address, city, state].where((s) => s.toString().isNotEmpty).join(', ');
    return parts.isEmpty ? 'Location not specified' : parts;
  }

  int? _extractCreatedEventId(Map<String, dynamic> response) {
    final result = response['result'];
    dynamic data;
    if (result is Map<String, dynamic>) {
      data = result['data'];
    }

    int? parseDynamicId(dynamic value) {
      if (value is int) return value;
      if (value is String) return int.tryParse(value);
      return null;
    }

    if (data is Map<String, dynamic>) {
      return parseDynamicId(data['id'] ?? data['event_id'] ?? data['order_id']);
    }

    if (data is List && data.isNotEmpty && data.first is Map<String, dynamic>) {
      final first = data.first as Map<String, dynamic>;
      return parseDynamicId(
          first['id'] ?? first['event_id'] ?? first['order_id']);
    }

    return parseDynamicId(response['event_id'] ?? response['order_id']);
  }

  int? _extractTalentId(dynamic talent) {
    if (talent is! Map) return null;
    final dynamic rawId = talent['id'] ?? talent['product_id'];
    if (rawId is int) return rawId;
    if (rawId is String) return int.tryParse(rawId);
    return null;
  }

  Future<void> _sendEventCreatedNotifications(int createdEventId) async {
    final talentIds = _extractSelectedTalentIds();

    for (final talentId in talentIds) {
      await EventNotificationService.sendEventCreatedNotificationToTalent(
        talentId: talentId,
        eventId: createdEventId,
        eventName: widget.eventName,
        title: 'New Event Request',
        body: 'You have received a new event request for ${widget.eventName}',
      );
    }

    final isPrUser =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim() ==
            'pr';
    final currentPrId = isPrUser
        ? (HiveStorageService.getPRId() ?? HiveStorageService.getUserId())
        : null;
    final currentUserId = HiveStorageService.getUserId();

    final prTalentPairs =
        await _resolvePrTalentPairsForEventNotifications(talentIds);
    for (final pair in prTalentPairs) {
      // If the event was created by a PR and this talent's PR is that same PR,
      // do not send notification to the PR.
      final bool isSamePr = isPrUser &&
          ((currentPrId != null && pair.prId == currentPrId) ||
              (currentUserId != null && pair.prId == currentUserId));
      if (isSamePr) {
        HttpLogger.logEvent(
          'ReviewEventDetailsScreen._sendEventCreatedNotifications',
          'Skipping PR notification: event creator PR ($currentPrId) is the same as talent PR (${pair.prId})',
        );
        continue;
      }

      await EventNotificationService.sendEventCreatedNotificationToPR(
        prId: pair.prId,
        talentProductId: pair.talentProductId,
        eventId: createdEventId,
        eventName: widget.eventName,
        title: 'New Event Request',
        body: 'New event request received for ${widget.eventName}',
      );
    }
  }

  Set<int> _extractSelectedTalentIds() {
    final ids = <int>{};
    for (final talent in widget.selectedTalents) {
      final talentId = _extractTalentId(talent);
      if (talentId != null && talentId > 0) {
        ids.add(talentId);
      }
    }
    return ids;
  }

  /// One notification per (PR, talent) so the app can open [MyTalentWorkScreen]
  /// for the correct talent when the PR taps the banner.
  Future<List<({int prId, int talentProductId})>>
      _resolvePrTalentPairsForEventNotifications(
          Set<int> selectedTalentIds) async {
    final pairs = <({int prId, int talentProductId})>[];
    if (selectedTalentIds.isEmpty) return pairs;

    try {
      final response = await UserServices.getAllPrUsers();
      final decoded = jsonDecode(response.body);
      final rawList = decoded['result']?['data'];
      if (rawList is! List) return pairs;

      for (final item in rawList) {
        if (item is! Map) continue;
        final pr = Map<String, dynamic>.from(item);
        final prId =
            _extractInt(pr['id']) ?? _extractInt(pr['publicrelation_id']);
        if (prId == null || prId <= 0) continue;

        final myTalents = pr['my_talents'];
        if (myTalents is! List) continue;

        for (final talentProductId in selectedTalentIds) {
          final prHasTalent = myTalents.any((entry) {
            if (entry is Map) {
              final map = Map<String, dynamic>.from(entry);
              final tid = _extractInt(
                map['talent_id'] ?? map['product_id'] ?? map['id'],
              );
              return tid != null && tid == talentProductId;
            }
            if (entry is int) return entry == talentProductId;
            if (entry is String) {
              final parsed = int.tryParse(entry);
              return parsed != null && parsed == talentProductId;
            }
            return false;
          });

          if (prHasTalent) {
            pairs.add((prId: prId, talentProductId: talentProductId));
          }
        }
      }
    } catch (e) {
      print("Error resolving PR–talent pairs for event notifications: $e");
    }

    return pairs;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    final eventTime = widget.eventDetails['event_time'] ?? 'Time not specified';
    final aboutEvent = widget.eventDetails['about_event'] ?? '';
    final bool fromBookNow = widget.eventDetails['from_book_now'] == true;
    final int? selectedTalentBudget = fromBookNow
        ? _extractTalentBudgetForEvent(
            widget.selectedTalents,
            widget.eventCategoryId,
            widget.eventCategoryName,
          )
        : null;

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
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Icon(
                            Icons.chevron_left,
                            color: Color(0xFFE8E8E8),
                            size: 27.r,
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
                      // Title
                      Text(
                        'Review Your Details',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.07,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      SizedBox(height: screenHeight * 0.01),
                      Text(
                        'Make sure everything looks correct before sending your request.',
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: screenWidth * 0.04,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),

                      SizedBox(height: screenHeight * 0.03),

                      // Event Details Card
                      Container(
                        padding: EdgeInsets.all(screenWidth * 0.04),
                        decoration: BoxDecoration(
                          color: const Color(0xFF242424),
                          borderRadius: BorderRadius.circular(15.r),
                        ),
                        child: Column(
                          children: [
                            _buildDetailRow(
                              'Event type',
                              widget.eventCategoryName,
                              screenWidth,
                            ),
                            // _buildDivider(),
                            _buildDetailRow(
                              'Event name',
                              widget.eventName,
                              screenWidth,
                            ),
                            //_buildDivider(),
                            _buildDetailRow(
                              'Date',
                              _formatDate(widget.eventDate),
                              screenWidth,
                            ),
                            // _buildDivider(),
                            _buildDetailRow(
                              'Time',
                              eventTime,
                              screenWidth,
                            ),
                            // _buildDivider(),
                            _buildDetailRow(
                              'Location',
                              _formatLocation(),
                              screenWidth,
                              isMultiline: true,
                            ),
                            if (fromBookNow &&
                                selectedTalentBudget != null) ...[
                              _buildDivider(),
                              _buildDetailRow(
                                'Selected talent budget',
                                '₹$selectedTalentBudget',
                                screenWidth,
                              ),
                            ],
                            if (aboutEvent.isNotEmpty) ...[
                              _buildDivider(),
                              _buildAboutSection(aboutEvent, screenWidth),
                            ],
                          ],
                        ),
                      ),

                      SizedBox(height: screenHeight * 0.03),

                      // Talents Section
                      Text(
                        'Talents',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.055,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      SizedBox(height: screenHeight * 0.02),

                      // Talent List - Horizontal scroll
                      SizedBox(
                        height: screenWidth * 0.32,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.symmetric(
                              horizontal: screenWidth * 0.04),
                          itemCount: widget.selectedTalents.length,
                          separatorBuilder: (_, __) =>
                              SizedBox(width: screenWidth * 0.04),
                          itemBuilder: (context, index) {
                            return _buildTalentItem(
                              widget.selectedTalents[index],
                              screenWidth,
                            );
                          },
                        ),
                      ),

                      SizedBox(height: screenHeight * 0.1),
                    ],
                  ),
                ),
              ),

              // Submit Button
              Padding(
                padding: EdgeInsets.all(screenWidth * 0.04),
                child: GradientButton(
                  onPressed: (_isSubmitting || _hasSubmitted)
                      ? null
                      : _submitEventRequest,
                  height: 44,
                  width: double.infinity,
                  borderRadius: 22,
                  child: (_isSubmitting || _hasSubmitted)
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: GradientCircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Send Event Request',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          textScaler: TextScaler.linear(1.0),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int? _extractTalentBudgetForEvent(
    List<Map<String, dynamic>> talents,
    int eventCategoryId,
    String eventCategoryName,
  ) {
    if (talents.isEmpty) return null;
    final t = talents.first;
    final available = t['available_events'];
    if (available is! List) return null;

    Map<String, dynamic>? matched;
    for (final e in available) {
      if (e is! Map) continue;
      final map = Map<String, dynamic>.from(e);
      final dynamic idDyn = map['id'];
      int? id;
      if (idDyn is int) {
        id = idDyn;
      } else if (idDyn is String) {
        id = int.tryParse(idDyn);
      }
      final name = (map['name'] ?? '').toString();

      if (id == eventCategoryId ||
          name.toLowerCase() == eventCategoryName.toLowerCase()) {
        matched = map;
        break;
      }
    }

    if (matched == null) return null;
    final details = matched['details'];
    if (details is! Map) return null;
    final dynamic priceRaw = details['price'];
    if (priceRaw is int) return priceRaw;
    if (priceRaw is double) return priceRaw.toInt();
    if (priceRaw is String) return int.tryParse(priceRaw);
    return null;
  }

  List<Map<String, dynamic>> _buildSelectedTalentPrices(
    List<Map<String, dynamic>> selectedTalents,
  ) {
    final List<Map<String, dynamic>> prices = [];
    for (final talent in selectedTalents) {
      final t = Map<String, dynamic>.from(talent);
      final int? talentId = _extractInt(t['id']);
      if (talentId == null) continue;

      final int? chosenPrice = _extractChosenPriceForTalent(t);
      if (chosenPrice == null || chosenPrice <= 0) continue;
      final String talentImage = _extractTalentImage(t);

      prices.add({
        'talent_id': talentId,
        'price': chosenPrice,
        'talent_image': talentImage,
      });
    }
    return prices;
  }

  int? _extractChosenPriceForTalent(Map<String, dynamic> talent) {
    final available = talent['available_events'];
    if (available is! List) return null;
    final targetEventName = widget.eventCategoryName.trim().toLowerCase();
    final targetEventId = widget.eventCategoryId;

    int? fallback;
    for (final item in available) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final int? eventId =
          _extractInt(map['id']) ?? _extractInt(map['event_id']);
      final String eventName =
          (map['name'] ?? '').toString().trim().toLowerCase();
      final details = map['details'];
      final int? price =
          _extractInt((details is Map) ? details['price'] : map['price']);
      fallback ??= price;
      if (price == null) continue;

      if ((eventId != null && eventId == targetEventId) ||
          (eventName.isNotEmpty && eventName == targetEventName)) {
        return price;
      }
    }
    return fallback;
  }

  int? _extractInt(dynamic value) {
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

  String _extractTalentImage(Map<String, dynamic> talent) {
    final direct = (talent['profile_image'] ?? '').toString().trim();
    if (direct.isNotEmpty) return direct;

    final assets = talent['assets'];
    if (assets is List && assets.isNotEmpty && assets.first is Map) {
      final first = Map<String, dynamic>.from(assets.first as Map);
      final fromAsset = (first['image_source'] ?? '').toString().trim();
      if (fromAsset.isNotEmpty) return fromAsset;
    }
    return '';
  }

  Widget _buildDetailRow(
    String label,
    String value,
    double screenWidth, {
    bool isMultiline = false,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: screenWidth * 0.03),
      child: Row(
        crossAxisAlignment:
            isMultiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: screenWidth * 0.04,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
          SizedBox(width: screenWidth * 0.04),
          Flexible(
            child: GradientColorize(
              child: Text(
                value,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: screenWidth * 0.04,
                  fontWeight: FontWeight.w600,
                ),
                textScaler: const TextScaler.linear(1.0),
                textAlign: TextAlign.right,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutSection(String aboutText, double screenWidth) {
    return Padding(
      padding: EdgeInsets.only(top: screenWidth * 0.03),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: GradientColorize(
              child: Text(
                'About',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: screenWidth * 0.04,
                  fontWeight: FontWeight.w600,
                ),
                textScaler: const TextScaler.linear(1.0),
                textAlign: TextAlign.left,
              ),
            ),
          ),
          SizedBox(height: screenWidth * 0.02),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              aboutText,
              style: TextStyle(
                color: Colors.white,
                fontSize: screenWidth * 0.038,
                height: 1.4,
              ),
              textScaler: const TextScaler.linear(1.0),
              textAlign: TextAlign.left,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTalentItem(Map<String, dynamic> talent, double screenWidth) {
    final talentName = talent['name'] ?? 'Unknown';

    final imageUrl = (talent['assets'] != null &&
            (talent['assets'] as List).isNotEmpty &&
            talent['assets'][0]['image_source'] != null)
        ? talent['assets'][0]['image_source']
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ProfileImageWidget(
          imageUrl: imageUrl,
          size: screenWidth * 0.2,
          borderColor: Colors.white,
          borderWidth: 2,
        ),
        SizedBox(height: screenWidth * 0.02),
        SizedBox(
          width: screenWidth * 0.22,
          child: Text(
            talentName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: screenWidth * 0.035,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Divider(
      color: Colors.grey[800],
      thickness: 0.5,
      height: 1,
    );
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      final months = [
        'January',
        'February',
        'March',
        'April',
        'May',
        'June',
        'July',
        'August',
        'September',
        'October',
        'November',
        'December'
      ];
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      return dateStr;
    }
  }
}
