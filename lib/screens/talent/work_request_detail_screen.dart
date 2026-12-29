import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/order_model.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/notifications/notification_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/screens/chat/chat_screen.dart';
import 'package:house_of_talent/screens/chat/group_chat_options_screen.dart';
import 'package:house_of_talent/screens/talent/talent_find_new_pr_screen.dart';
import 'package:house_of_talent/screens/events/review_customer_screen.dart';
import 'package:house_of_talent/utils/event_date_utils.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/services/map_service.dart';
import 'package:url_launcher/url_launcher.dart';

class WorkRequestDetailScreen extends StatefulWidget {
  final int orderId;
  final bool chatNeed;

  const WorkRequestDetailScreen({
    super.key,
    required this.orderId,
    this.chatNeed = true,
  });

  @override
  State<WorkRequestDetailScreen> createState() =>
      _WorkRequestDetailScreenState();
}

class _WorkRequestDetailScreenState extends State<WorkRequestDetailScreen>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _orderData;
  bool _isLoading = true;
  bool _hasError = false;
  bool _isUpdatingStatus = false;
  bool _isRescheduling = false;
  LatLng? _eventLocationCoordinates;
  bool _isLoadingEventMap = false;
  List<Map<String, dynamic>> _assignedPrProfiles = [];
  bool _isLoadingPrs = false;
  StreamSubscription<int>? _orderRefreshSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetchOrderDetails();
    _orderRefreshSub =
        PushNotificationService.orderRefreshStream.listen((affectedId) {
      if (!mounted) return;
      final currentEventId =
          int.tryParse(_orderData?['event_id']?.toString() ?? '');
      if (affectedId == widget.orderId ||
          (currentEventId != null && affectedId == currentEventId)) {
        _fetchOrderDetails(showLoader: false);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _fetchOrderDetails(showLoader: false);
    }
  }

  @override
  void dispose() {
    _orderRefreshSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _fetchOrderDetails({bool showLoader = true}) async {
    if (!mounted) return;
    if (showLoader) {
      setState(() {
        _isLoading = true;
        _hasError = false;
      });
    }

    try {
      final response = await OrderServices.getOrderById(widget.orderId);
      final data = jsonDecode(response.body);

      if (!mounted) return;

      if (data['success'] == 1 && data['result']?['data'] != null) {
        final List<dynamic> orders = data['result']['data'];
        if (orders.isNotEmpty) {
          final order = Map<String, dynamic>.from(orders[0]);
          setState(() {
            _orderData = order;
            _isLoading = false;
            _hasError = false;
          });
          await Future.wait([
            _resolveEventLocation(order),
            _loadAssignedPrProfiles(order),
          ]);
        } else {
          setState(() {
            _orderData = null;
            _isLoading = false;
            _hasError = true;
          });
        }
      } else {
        setState(() {
          _orderData = null;
          _isLoading = false;
          _hasError = true;
        });
      }
    } catch (e) {
      print('Error fetching order details: $e');
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  Future<void> refresh() => _fetchOrderDetails();

  Future<void> _resolveEventLocation(Map<String, dynamic> order) async {
    Map<String, dynamic>? location;
    String address = '';

    final topLevelLocation = order['event_location'];
    if (topLevelLocation is Map) {
      location = Map<String, dynamic>.from(topLevelLocation);
    }

    final forms = order['forms'];
    if (forms is List && forms.isNotEmpty && forms.first is Map) {
      final form = Map<String, dynamic>.from(forms.first as Map);
      final formLocation = form['event_location'];
      if (formLocation is Map) {
        location ??= Map<String, dynamic>.from(formLocation);
      }
      address = (form['address'] ?? '').toString().trim();
    }

    location ??= <String, dynamic>{};
    address = address.isNotEmpty
        ? address
        : [
            location['address'],
            location['city'],
            location['state'],
            location['zip'],
          ]
            .where((part) => part != null && part.toString().trim().isNotEmpty)
            .join(', ');

    final latitude = _parseCoordinate(location['latitude']);
    final longitude = _parseCoordinate(location['longitude']);
    if (latitude != null && longitude != null) {
      if (mounted) {
        setState(() => _eventLocationCoordinates = LatLng(latitude, longitude));
      }
      return;
    }

    if (address.isEmpty || !mounted) return;
    setState(() => _isLoadingEventMap = true);
    try {
      final result = await MapService.geocodeAddress(address);
      final geometry = result['geometry'];
      final resultLocation = geometry is Map ? geometry['location'] : null;
      if (resultLocation is Map) {
        final resolvedLatitude = _parseCoordinate(resultLocation['lat']);
        final resolvedLongitude = _parseCoordinate(resultLocation['lng']);
        if (resolvedLatitude != null && resolvedLongitude != null && mounted) {
          setState(() {
            _eventLocationCoordinates =
                LatLng(resolvedLatitude, resolvedLongitude);
          });
        }
      }
    } catch (_) {
      // Keep the location text visible when geocoding is unavailable.
    } finally {
      if (mounted) setState(() => _isLoadingEventMap = false);
    }
  }

  double? _parseCoordinate(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  Future<void> _openEventLocationInMaps() async {
    final coordinates = _eventLocationCoordinates;
    if (coordinates == null) return;
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${coordinates.latitude},${coordinates.longitude}',
    });
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Widget _buildEventLocationMap() {
    if (_isLoadingEventMap) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: const Color(0xFF14141B),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.06)),
        ),
        child: const Center(
          child: CircularProgressIndicator(
            color: Color(0xFFFE931E),
            strokeWidth: 2,
          ),
        ),
      );
    }

    final coordinates = _eventLocationCoordinates;
    if (coordinates == null) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.08), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            SizedBox(
              height: 200,
              child: GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: coordinates,
                  zoom: 15,
                ),
                markers: {
                  Marker(
                    markerId: const MarkerId('event-location'),
                    position: coordinates,
                    onTap: _openEventLocationInMaps,
                  ),
                },
                zoomControlsEnabled: false,
                myLocationButtonEnabled: false,
                onTap: (_) => _openEventLocationInMaps(),
              ),
            ),
            Positioned(
              right: 12,
              bottom: 12,
              child: GestureDetector(
                onTap: _openEventLocationInMaps,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B1B24).withOpacity(0.92),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.12),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.navigation_rounded,
                        color: Color(0xFFFE931E),
                        size: 13,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Open Maps',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToChat() {
    if (_orderData == null) return;
    final customerName =
        (_orderData!['customer_name'] ?? 'Customer').toString();

    // Check if this order is 2-way communication (created by PR where customer is the PR)
    final customerId = _orderData!['customer_id'];
    final prId = _orderData!['publicrelation_id'];
    final forms = _orderData!['forms'];
    final formMap = (forms is List && forms.isNotEmpty && forms.first is Map)
        ? Map<String, dynamic>.from(forms.first as Map)
        : (forms is Map ? Map<String, dynamic>.from(forms) : null);
    final bool isTwoWayPrOrder = (customerId != null &&
            prId != null &&
            customerId.toString() == prId.toString()) ||
        formMap?['created_by_pr'] == true ||
        formMap?['is_two_way_communication'] == true;

    if (!isTwoWayPrOrder && _hasAcceptedPr()) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => GroupChatOptionsScreen(
            orderData: _orderData!,
            userType: 'talent',
          ),
        ),
      ).then((_) => _fetchOrderDetails());
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChatScreen(
            orderId: _orderData!['id'] as int,
            contactName: customerName,
            isPrivateChat: false,
            contactImage: _orderData!['customer_profile_image'] as String?,
            orderData: _orderData ?? {},
            senderType: 'talent',
            chatType: 'customer_talent',
          ),
        ),
      ).then((_) => _fetchOrderDetails());
    }
  }

  Color _getStatusColor(String systemLabel) {
    switch (systemLabel.toLowerCase().trim()) {
      case 'requested':
        return const Color(0xFFFE931E);
      case 'interested':
        return const Color(0xFF00B4D8);
      case 'payment requested':
        return const Color(0xFFFFB703);
      case 'confirmed':
        return const Color(0xFF00D26A);
      case 'event day':
        return const Color(0xFFFF5E00);
      case 'event completed':
        return const Color(0xFF10B981);
      case 'not interested':
      case 'rejected':
      case 'cancelled':
        return const Color(0xFF8E8E93);
      default:
        return const Color(0xFFFE931E);
    }
  }

  bool _shouldShowChat() {
    if (_orderData == null) return false;
    final systemLabel = _orderData!['system_label'] as String? ?? 'Requested';
    // Show chat only if status is "Interested" or higher
    return systemLabel.toLowerCase() == 'interested' ||
        systemLabel.toLowerCase() == 'payment requested' ||
        systemLabel.toLowerCase() == 'confirmed' ||
        systemLabel.toLowerCase() == 'event day' ||
        systemLabel.toLowerCase() == 'event completed';
  }

  bool _canReviewCustomer() {
    if (_orderData == null) return false;
    if (!EventDateUtils.hasOrderEventEnded(_orderData!)) return false;
    final label =
        (_orderData!['system_label'] as String? ?? '').toLowerCase().trim();
    return label == 'interested' ||
        label == 'payment requested' ||
        label == 'confirmed' ||
        label == 'event completed' ||
        label == 'event day';
  }

  /// Talent already submitted a customer review (`review_customer_talet`).
  bool _hasTalentReviewedEvent() {
    if (_orderData == null) return false;
    final value = _orderData!['review_customer_talet'];
    if (value == null) return false;
    if (value is Map) return value.isNotEmpty;
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty || trimmed == '{}' || trimmed == 'null') {
        return false;
      }
      try {
        final decoded = jsonDecode(trimmed);
        return decoded is Map && decoded.isNotEmpty;
      } catch (_) {}
    }
    return false;
  }

  Future<void> _openReviewCustomer({bool scrollToPhoto = false}) async {
    if (_orderData == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReviewCustomerScreen(
          orderData: _orderData!,
          scrollToPhoto: scrollToPhoto,
        ),
      ),
    );
    if (!mounted) return;
    await _fetchOrderDetails(showLoader: false);
  }

  bool _isTalentInPrMyTalents(
    Map<String, dynamic> prUser,
    int? talentProductId,
  ) {
    if (talentProductId == null || talentProductId <= 0) return false;
    final myTalents = prUser['my_talents'];
    if (myTalents is List) {
      return myTalents.any((item) {
        if (item is int) return item == talentProductId;
        if (item is Map) {
          return item['talent_id']?.toString() == talentProductId.toString();
        }
        return item?.toString() == talentProductId.toString();
      });
    }
    return false;
  }

  Future<void> _loadAssignedPrProfiles(Map<String, dynamic> order) async {
    final businessType =
        (HiveStorageService.getBusinessType() ?? '').toLowerCase().trim();
    if (businessType != 'talent') return;

    if (mounted) {
      setState(() => _isLoadingPrs = true);
    }

    try {
      final prDetailsValue = order['pr_details'];
      final List<dynamic> prDetails = prDetailsValue is List
          ? prDetailsValue
          : prDetailsValue is Map
              ? [prDetailsValue]
              : const [];

      // Collect order-level active PR statuses (accepted / requested / pending)
      final Map<int, String> orderPrStatuses = {};
      for (final entry in prDetails) {
        if (entry is! Map) continue;
        final id = int.tryParse(entry['id']?.toString() ?? '') ?? 0;
        final status = (entry['status'] ?? '').toString().toLowerCase().trim();
        if (id > 0 &&
            (status == 'accept' ||
                status == 'accepted' ||
                status == 'requested' ||
                status == 'pending')) {
          orderPrStatuses[id] = status;
        }
      }

      final legacyPrId =
          int.tryParse(order['publicrelation_id']?.toString() ?? '') ?? 0;
      if (legacyPrId > 0 && !orderPrStatuses.containsKey(legacyPrId)) {
        orderPrStatuses[legacyPrId] = 'assigned';
      }

      final talentProductId = HiveStorageService.getProductId() ??
          int.tryParse(order['talent_id']?.toString() ?? '');

      final response = await UserServices.getAllPrUsers();
      final decoded = jsonDecode(response.body);
      final List<Map<String, dynamic>> allPrs =
          (decoded['success'] == 1 && decoded['result']?['data'] is List)
              ? List<Map<String, dynamic>>.from(decoded['result']['data'])
              : <Map<String, dynamic>>[];

      final List<Map<String, dynamic>> resolved = [];
      final Set<int> addedIds = {};

      for (final prUser in allPrs) {
        final prId = int.tryParse(
              (prUser['publicrelation_id'] ?? prUser['id']).toString(),
            ) ??
            0;
        final rawId = int.tryParse(prUser['id']?.toString() ?? '') ?? 0;

        String? orderStatus;
        if (prId > 0 && orderPrStatuses.containsKey(prId)) {
          orderStatus = orderPrStatuses[prId];
        } else if (rawId > 0 && orderPrStatuses.containsKey(rawId)) {
          orderStatus = orderPrStatuses[rawId];
        }

        final isAssignedTalentPr =
            _isTalentInPrMyTalents(prUser, talentProductId);

        if (orderStatus != null || isAssignedTalentPr) {
          final uniqueId = prId > 0 ? prId : rawId;
          if (uniqueId > 0 && addedIds.contains(uniqueId)) continue;
          if (uniqueId > 0) addedIds.add(uniqueId);

          final rawCategories =
              prUser['pr_event_categories'] as List<dynamic>? ?? const [];
          final categories = rawCategories
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList();

          final bool isPending =
              orderStatus == 'requested' || orderStatus == 'pending';
          final String statusLabel = isPending ? 'Requested' : 'PR Assigned';

          resolved.add({
            'id': uniqueId,
            'name': (prUser['name'] ?? 'PR Manager').toString().trim(),
            'profile_image':
                (prUser['profile_image'] ?? '').toString().trim(),
            'phone_number': (prUser['phone_number'] ?? '').toString().trim(),
            'subtitle': categories.isNotEmpty
                ? categories.join(' • ')
                : 'Public Relations Manager',
            'statusLabel': statusLabel,
            'isPending': isPending,
          });
        }
      }

      // Fallback if an order-assigned PR id was not returned in getAllPrUsers
      for (final entry in orderPrStatuses.entries) {
        if (!addedIds.contains(entry.key)) {
          final bool isPending =
              entry.value == 'requested' || entry.value == 'pending';
          resolved.add({
            'id': entry.key,
            'name': 'PR Manager',
            'profile_image': '',
            'phone_number': '',
            'subtitle': 'Public Relations Manager',
            'statusLabel': isPending ? 'Requested' : 'PR Assigned',
            'isPending': isPending,
          });
        }
      }

      if (!mounted) return;
      setState(() {
        _assignedPrProfiles = resolved;
        _isLoadingPrs = false;
      });
    } catch (e) {
      debugPrint('Error loading assigned PR profiles: $e');
      if (!mounted) return;
      setState(() => _isLoadingPrs = false);
    }
  }

  bool _shouldShowPrSection() {
    if (_orderData == null) return false;
    if ((HiveStorageService.getBusinessType() ?? '').toLowerCase().trim() !=
        'talent') {
      return false;
    }
    return _shouldShowFindPR() || _assignedPrProfiles.isNotEmpty || _isLoadingPrs;
  }

  bool _shouldShowFindPR() {
    if (_orderData == null) return false;

    if (HiveStorageService.getBusinessType() != 'talent') return false;

    final systemLabel = _orderData!['system_label'] as String? ?? 'Requested';
    final prDetailsValue = _orderData!['pr_details'];
    final List<dynamic> prDetails = prDetailsValue is List
        ? prDetailsValue
        : prDetailsValue is Map
            ? [prDetailsValue]
            : const [];
    final hasAcceptedPr = prDetails.any((entry) {
      if (entry is! Map) return false;
      final status = (entry['status'] ?? '').toString().toLowerCase().trim();
      return status == 'accept' || status == 'accepted';
    });

    final lower = systemLabel.toLowerCase();

    if (lower == 'not interested' ||
        lower == 'event completed' ||
        hasAcceptedPr) {
      return false;
    }

    // Keep legacy orders without pr_details from offering another PR.
    if (prDetails.isEmpty) {
      final prAssigned = _orderData?['publicrelation_id'];
      final prAssignedId = int.tryParse(prAssigned?.toString() ?? '') ?? 0;
      if (prAssignedId > 0) {
        return false;
      }
    }

    return true;
  }

  bool _hasAcceptedPr() {
    if (_orderData == null) return false;
    final value = _orderData!['pr_details'];
    final details = value is List
        ? value
        : value is Map
            ? [value]
            : const [];
    return details.any((entry) {
      if (entry is! Map) return false;
      final status = (entry['status'] ?? '').toString().toLowerCase().trim();
      return status == 'accept' || status == 'accepted';
    });
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  String _formatApiDate(DateTime date) {
    final d = _dateOnly(date);
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }

  DateTime? _tryParseDate(dynamic value) {
    if (value == null) return null;
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  String _previousEventDateString() {
    return (_orderData?['event_date'] ?? '').toString();
  }

  Map<String, dynamic>? _parseRescheduledEvent() {
    final value =
        _orderData?['rescheduled_event'] ?? _orderData?['reschedule_event'];
    if (value == null) return null;
    if (value is Map) {
      if (value.isEmpty) return null;
      return Map<String, dynamic>.from(value);
    }
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty || trimmed == '{}' || trimmed == 'null') {
        return null;
      }
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map && decoded.isNotEmpty) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }
    return null;
  }

  bool _canShowRescheduleButton() {
    if (_orderData == null) return false;
    final systemLabel =
        (_orderData!['system_label'] as String? ?? '').toLowerCase().trim();
    if (systemLabel != 'interested') return false;
    if (EventDateUtils.hasOrderEventEnded(_orderData!)) return false;

    if (!_orderData!.containsKey('rescheduled_event') &&
        !_orderData!.containsKey('reschedule_event')) {
      return true;
    }

    final event = _parseRescheduledEvent();
    if (event == null) return true;
    final status = (event['status'] ?? '').toString().toLowerCase().trim();
    return status == 'pending';
  }

  Future<void> _openReschedulePicker() async {
    if (_orderData == null || _isRescheduling) return;

    final today = _dateOnly(DateTime.now());
    final previousRaw = _previousEventDateString();
    final parsedPrevious = _tryParseDate(previousRaw);
    var initial = parsedPrevious != null ? _dateOnly(parsedPrevious) : today;
    if (initial.isBefore(today)) initial = today;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(today.year + 3),
      cancelText: 'Cancel',
      confirmText: 'Reschedule',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppColors.rainbowAccent,
            onPrimary: Colors.white,
            surface: Color(0xFF202020),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    await _submitReschedule(_dateOnly(picked));
  }

  Future<void> _submitReschedule(DateTime newDate) async {
    if (_orderData == null) return;
    final orderId = _orderData!['id'];
    if (orderId is! int) return;

    final eventName = (_orderData!['user_event_name'] ?? 'Event').toString();
    final previousDate = _previousEventDateString();

    setState(() => _isRescheduling = true);
    try {
      final response = await OrderServices.updateOrderReschedule(
        orderID: orderId,
        rescheduledEvent: {
          'status': 'pending',
          'event_name': eventName,
          'rescheduled_date': _formatApiDate(newDate),
        },
        oldValue: {
          'status': 'pending',
          'event_name': eventName,
          'event_date': previousDate,
        },
      );
      if (!mounted) return;

      final parsed = jsonDecode(response.body);
      final success = parsed is Map && parsed['success'] == 1;
      if (!success) {
        setState(() => _isRescheduling = false);
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Failed to reschedule. Please try again.'),
          ),
        );
        return;
      }

      await _fetchOrderDetails();
      if (!mounted) return;
      setState(() => _isRescheduling = false);
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Event rescheduled successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isRescheduling = false);
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Failed to reschedule. Please try again.'),
        ),
      );
    }
  }

  bool _shouldShowAcceptRejectButtons() {
    if (_orderData == null) return false;
    final systemLabel = _orderData!['system_label'] as String? ?? 'Requested';
    // Show Accept/Reject buttons only if status is "Requested"
    return systemLabel.toLowerCase() == 'requested';
  }

  Future<void> _updateOrderStatus(bool isAccept,
      {bool skipConfirmation = false}) async {
    bool confirmed = true;

    if (!skipConfirmation) {
      confirmed = await showDialog<bool>(
            context: context,
            builder: (BuildContext context) {
              final size = MediaQuery.of(context).size;
              final screenWidth = size.width;
              final isTablet = screenWidth > 600;

              return AlertDialog(
                backgroundColor: const Color(0xFF2A2A2A),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20.r),
                ),
                title: Text(
                  isAccept ? 'Accept Request?' : 'Reject Request?',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                content: Text(
                  isAccept
                      ? 'Are you sure you want to accept this event request?'
                      : 'Are you sure you want to reject this event request?',
                  style: TextStyle(
                    color: Colors.grey[400],
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: isTablet ? 15.0 : screenWidth * 0.04,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isAccept ? const Color(0xFF16A34A) : Colors.red,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                    ),
                    child: Text(
                      'Yes',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isTablet ? 15.0 : screenWidth * 0.04,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ),
                ],
              );
            },
          ) ??
          false;
    }

    if (!confirmed || !mounted) return;

    setState(() {
      _isUpdatingStatus = true;
    });

    try {
      if (_orderData == null) return;

      // Get current status
      final currentStatus = _orderData!['status'] ?? 'Requested';
      final currentSystemLabel = _orderData!['system_label'] ?? 'Requested';

      // Determine new status based on accept/reject
      final String newStatus;
      final String newSystemLabel;
      final int newStatusId;

      if (isAccept) {
        newStatus = 'Interested';
        newSystemLabel = 'Interested';
        newStatusId = 2;
      } else {
        newStatus = 'Not Interested';
        newSystemLabel = 'Not Interested';
        newStatusId = 7;
      }
      if (_orderData == null) return;

      // print('Order Data: $_orderData');
      print('Current Status: $currentStatus');
      print('Current System Label: $currentSystemLabel');
      print('New Status: $newStatus');
      print('New System Label: $newSystemLabel');
      print('New Status ID: $newStatusId');

      // Call update API
      final response = await OrderServices.updateOrderStatus(
        _orderData!['id'],
        currentStatus,
        currentSystemLabel,
        newStatus,
        newSystemLabel,
        newStatusId,
      );
      print("Json Response: ${jsonEncode(response.body)}");
      print('Status Update Response: $response');

      final parsedResponse = jsonDecode(response.body);
      print('Status Update Response: $parsedResponse');

      if (!mounted) return;

      setState(() {
        _isUpdatingStatus = false;
      });

      if (parsedResponse['success'] == 1) {
        final customerId = _orderData!['customer_id'];
        final orderId = _orderData!['id'];
        final eventNameForNotification =
            (_orderData!['user_event_name'] ?? 'Event').toString();
        final int? parsedCustomerId = customerId is int
            ? customerId
            : int.tryParse(customerId?.toString() ?? '');
        final int? parsedOrderId =
            orderId is int ? orderId : int.tryParse(orderId?.toString() ?? '');
        final dynamic eventId = _orderData!['event_id'];
        final int? parsedEventId =
            eventId is int ? eventId : int.tryParse(eventId?.toString() ?? '');

        if (parsedCustomerId != null && parsedOrderId != null) {
          final senderName = ((_orderData!['talent_name'] ??
                      _orderData!['name'] ??
                      HiveStorageService.getName() ??
                      'Talent')
                  .toString())
              .trim();
          final senderImage =
              (_orderData!['talent_profile_image']?.toString() ?? '').trim();
          await EventNotificationService.sendOrderStatusNotificationToCustomer(
            customerId: parsedCustomerId,
            orderId: parsedOrderId,
            eventId: parsedEventId,
            eventName: eventNameForNotification,
            isAccepted: isAccept,
            senderName: senderName,
            senderImage: senderImage,
          );
        } else {
          print(
              "⚠️ Unable to send customer status notification: customer_id/order_id missing.");
        }

        // Also notify assigned PR so PRWorkDetailScreen updates live and unlocks Talent chat
        if (parsedOrderId != null) {
          final prDetailsVal = _orderData!['pr_details'];
          final List<dynamic> prList = prDetailsVal is List
              ? prDetailsVal
              : prDetailsVal is Map
                  ? [prDetailsVal]
                  : const [];
          final Set<int> prIdsToNotify = {};
          for (final entry in prList) {
            if (entry is! Map) continue;
            final status =
                (entry['status'] ?? '').toString().toLowerCase().trim();
            final id = int.tryParse(entry['id']?.toString() ?? '');
            if (id != null &&
                id > 0 &&
                (status == 'accept' ||
                    status == 'accepted' ||
                    status == 'requested' ||
                    status == 'pending')) {
              prIdsToNotify.add(id);
            }
          }
          final legacyPr = int.tryParse(
              _orderData!['publicrelation_id']?.toString() ?? '');
          if (legacyPr != null && legacyPr > 0) {
            prIdsToNotify.add(legacyPr);
          }
          final senderName = ((_orderData!['talent_name'] ??
                      _orderData!['name'] ??
                      HiveStorageService.getName() ??
                      'Talent')
                  .toString())
              .trim();
          final senderImage =
              (_orderData!['talent_profile_image']?.toString() ?? '').trim();
          for (final prId in prIdsToNotify) {
            await EventNotificationService.sendOrderStatusNotificationToPR(
              prId: prId,
              orderId: parsedOrderId,
              eventId: parsedEventId,
              eventName: eventNameForNotification,
              isAccepted: isAccept,
              senderName: senderName,
              senderImage: senderImage,
            );
          }
        }

        // Refresh order data from API
        await _fetchOrderDetails();

        // Show success message
        AppMessenger.showSnackBar(
          context,
          SnackBar(
            content: Text(
              isAccept
                  ? 'Request accepted successfully!'
                  : 'Request rejected successfully!',
            ),
            backgroundColor: isAccept ? Colors.green : Colors.red,
          ),
        );

        // Refresh state to show/hide chat based on new status
        if (mounted) {
          setState(() {
            // State will refresh and chat will show if status is Interested
          });
        }

        // Only go back if rejecting, stay on screen if accepting to show chat
        if (!isAccept) {
          Navigator.of(context).pop();
        }
      } else {
        AppMessenger.showSnackBar(
          context,
          SnackBar(
            content: Text(
              parsedResponse['message'] ?? 'Failed to update status',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Error updating status: $e');
      if (!mounted) return;

      setState(() {
        _isUpdatingStatus = false;
      });

      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text(
            'Could not update request status. Please try again.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final isTablet = screenWidth > 600;
    const contentMaxWidth = 720.0;

    // Show loading indicator
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFF131313),
        body: Container(
          decoration: const BoxDecoration(
            gradient: AppColors.screenScaffoldGradient,
          ),
          child: const Center(
            child: GradientCircularProgressIndicator(),
          ),
        ),
      );
    }

    // Show error state
    if (_hasError || _orderData == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF131313),
        body: Container(
          decoration: const BoxDecoration(
            gradient: AppColors.screenScaffoldGradient,
          ),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF1B1B24),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.08),
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.error_outline_rounded,
                        color: Color(0xFFFE931E),
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Error loading event details',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Please check your connection and try again',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.5),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 20),
                    GradientButton(
                      onPressed: _fetchOrderDetails,
                      borderRadius: 16,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Extract data from order
    final customerName = _orderData!['customer_name'] ?? 'Unknown';
    final customerNumber = _orderData!['customer_number'] ?? '';
    final eventName = _orderData!['user_event_name'] ?? 'Event';
    final eventCategoryName =
        _orderData!['event_categories_name'] ?? 'Event Type';
    final eventNotesForTalent = _orderData!['notes'] ?? '';
    final eventDate = _orderData!['event_date'] ?? '';
    final customerProfileImage =
        (_orderData!['customer_profile_image'] as String?)?.trim();
    final systemLabel =
        (_orderData!['system_label'] as String? ?? 'Requested').trim();
    final statusColor = _getStatusColor(systemLabel);

    // Get details from forms
    String eventTime = '';
    String eventLocation = '';
    String aboutEvent = '';

    if (_orderData!['forms'] != null &&
        _orderData!['forms'] is List &&
        (_orderData!['forms'] as List).isNotEmpty) {
      final forms = _orderData!['forms'][0];
      if (forms is Map) {
        eventTime = forms['event_time'] ?? '';
        aboutEvent = forms['about_event'] ?? '';

        // Get address
        if (forms.containsKey('address')) {
          eventLocation = forms['address'] ?? '';
        }
      }
    }

    // Format date
    String formattedDate = eventDate;
    try {
      final date = DateTime.parse(eventDate);
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      formattedDate = '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      // Keep original format if parsing fails
    }

    return Scaffold(
      backgroundColor: const Color(0xFF131313),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF1B1B24),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withOpacity(0.08),
                  width: 1.0,
                ),
              ),
              child: const Icon(
                Icons.chevron_left_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
          ),
        ),
        title: const Text(
          'EVENT DETAILS',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B1B24),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.08),
                    width: 1.0,
                  ),
                ),
                child: Text(
                  '#${widget.orderId}',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.7),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isTablet ? contentMaxWidth : double.infinity,
              ),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: isTablet ? 24.0 : screenWidth * 0.045,
                        vertical: 12.0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Hero Event & Customer Header Card
                          Container(
                            padding: EdgeInsets.all(isTablet ? 22.0 : 18.0),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B1B24),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.08),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.35),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4.5),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.06),
                                        borderRadius:
                                            BorderRadius.circular(10),
                                        border: Border.all(
                                          color: Colors.white.withOpacity(0.10),
                                          width: 1.0,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.celebration_outlined,
                                            color: Color(0xFFFE931E),
                                            size: 13,
                                          ),
                                          const SizedBox(width: 5),
                                          ConstrainedBox(
                                            constraints: BoxConstraints(
                                                maxWidth: screenWidth * 0.42),
                                            child: Text(
                                              eventCategoryName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 11,
                                                letterSpacing: 0.2,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 9, vertical: 4.5),
                                      decoration: BoxDecoration(
                                        color: statusColor.withOpacity(0.12),
                                        borderRadius:
                                            BorderRadius.circular(10),
                                        border: Border.all(
                                          color: statusColor.withOpacity(0.28),
                                          width: 1.0,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 6,
                                            height: 6,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: statusColor,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: statusColor
                                                      .withOpacity(0.6),
                                                  blurRadius: 4,
                                                  spreadRadius: 1,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            systemLabel,
                                            style: TextStyle(
                                              color: statusColor,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 11,
                                              letterSpacing: 0.2,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  eventName,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: isTablet ? 24.0 : 20.0,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                    height: 1.25,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Container(
                                  height: 1,
                                  color: Colors.white.withOpacity(0.06),
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF14141B),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.05),
                                      width: 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      ProfileImageWidget(
                                        imageUrl:
                                            (customerProfileImage != null &&
                                                    customerProfileImage
                                                        .isNotEmpty)
                                                ? customerProfileImage
                                                : null,
                                        size: 46,
                                        autoTabletAdapt: false,
                                        borderColor: const Color(0xFFFE931E)
                                            .withOpacity(0.4),
                                        borderWidth: 1.5,
                                        placeholderIcon: Icons.person_rounded,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'BOOKED BY',
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withOpacity(0.38),
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              customerName,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            if (customerNumber.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                customerNumber,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withOpacity(0.5),
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // 2. Schedule & Location Card
                          Container(
                            padding: EdgeInsets.all(isTablet ? 20.0 : 16.0),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B1B24),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.08),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.35),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFE931E)
                                            .withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.schedule_rounded,
                                        color: Color(0xFFFE931E),
                                        size: 15,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const Text(
                                      'Schedule & Location',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF14141B),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.05),
                                            width: 1.0,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.calendar_month_rounded,
                                                  color: Color(0xFFFE931E),
                                                  size: 14,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  'DATE',
                                                  style: TextStyle(
                                                    color: Colors.white
                                                        .withOpacity(0.38),
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              formattedDate,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF14141B),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.05),
                                            width: 1.0,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.access_time_rounded,
                                                  color: Color(0xFF00B4D8),
                                                  size: 14,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  'TIME',
                                                  style: TextStyle(
                                                    color: Colors.white
                                                        .withOpacity(0.38),
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              eventTime.isNotEmpty
                                                  ? eventTime
                                                  : 'Flexible slot',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF14141B),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.05),
                                      width: 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        margin: const EdgeInsets.only(top: 2),
                                        child: const Icon(
                                          Icons.location_on_rounded,
                                          color: Color(0xFFFF5E00),
                                          size: 16,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'VENUE / LOCATION',
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withOpacity(0.38),
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              eventLocation.isNotEmpty
                                                  ? eventLocation
                                                  : 'No location details provided',
                                              style: TextStyle(
                                                color: eventLocation.isNotEmpty
                                                    ? Colors.white
                                                    : Colors.white38,
                                                fontSize: 13,
                                                height: 1.35,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_eventLocationCoordinates != null ||
                                    _isLoadingEventMap) ...[
                                  const SizedBox(height: 12),
                                  _buildEventLocationMap(),
                                ],
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // 3. About Event Card
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.all(isTablet ? 20.0 : 16.0),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B1B24),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.08),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.35),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.08),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.info_outline_rounded,
                                        color: Colors.white70,
                                        size: 15,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const Text(
                                      'About the Event',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  aboutEvent.isNotEmpty
                                      ? aboutEvent
                                      : "No description available",
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.72),
                                    fontSize: isTablet ? 15.0 : 13.5,
                                    height: 1.55,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          if (eventNotesForTalent.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            // 4. Note from Customer Card
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(isTablet ? 20.0 : 16.0),
                              decoration: BoxDecoration(
                                color: const Color(0xFF261D12),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFFFE931E)
                                      .withOpacity(0.35),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.35),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 28,
                                        height: 28,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFE931E)
                                              .withOpacity(0.18),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: const Icon(
                                          Icons.sticky_note_2_outlined,
                                          color: Color(0xFFFE931E),
                                          size: 15,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const Text(
                                        'Note from Customer',
                                        style: TextStyle(
                                          color: Color(0xFFFE931E),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14.5,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    eventNotesForTalent,
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.85),
                                      fontSize: isTablet ? 15.0 : 13.5,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          if (_canShowRescheduleButton()) ...[
                            const SizedBox(height: 14),
                            Container(
                              width: double.infinity,
                              height: 50,
                              decoration: BoxDecoration(
                                color: const Color(0xFF1B1B24),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFFE931E)
                                      .withOpacity(0.35),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.25),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: _isRescheduling
                                      ? null
                                      : _openReschedulePicker,
                                  borderRadius: BorderRadius.circular(16),
                                  child: Center(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (_isRescheduling)
                                          const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Color(0xFFFE931E),
                                            ),
                                          )
                                        else
                                          const Icon(
                                            Icons.calendar_today_rounded,
                                            color: Color(0xFFFE931E),
                                            size: 18,
                                          ),
                                        const SizedBox(width: 8),
                                        const Text(
                                          'Reschedule Event',
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],

                          if (_canReviewCustomer()) ...[
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 50,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: GradientButton(
                                      height: 50,
                                      onPressed: () => _openReviewCustomer(),
                                      borderRadius: 16,
                                      child: const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.star_rounded,
                                              color: Colors.white, size: 20),
                                          SizedBox(width: 8),
                                          Flexible(
                                            child: Text(
                                              'Review Customer',
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (!_hasTalentReviewedEvent()) ...[
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Container(
                                        height: 50,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF1B1B24),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.12),
                                            width: 1.0,
                                          ),
                                        ),
                                        child: Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            onTap: () => _openReviewCustomer(
                                                scrollToPhoto: true),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            child: const Center(
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .add_photo_alternate_outlined,
                                                    color: Colors.white,
                                                    size: 18,
                                                  ),
                                                  SizedBox(width: 8),
                                                  Flexible(
                                                    child: Text(
                                                      'Upload photo',
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],

                          if (_shouldShowChat()) ...[
                            const SizedBox(height: 14),
                            // Chat Section
                            Container(
                              padding: EdgeInsets.all(isTablet ? 20.0 : 16.0),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1B1B24),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.08),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.35),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF00B4D8)
                                          .withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      color: Color(0xFF00B4D8),
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          widget.chatNeed
                                              ? 'Chat with Customer'
                                              : 'Customer Name',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          customerName,
                                          style: TextStyle(
                                            color:
                                                Colors.white.withOpacity(0.6),
                                            fontSize: 13,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (widget.chatNeed)
                                    GradientButton(
                                      onPressed: _navigateToChat,
                                      borderRadius: 20,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 10),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.send_rounded,
                                              color: Colors.white, size: 14),
                                          SizedBox(width: 6),
                                          Text(
                                            'Open Chat',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],

                          if (_shouldShowPrSection()) ...[
                            const SizedBox(height: 14),
                            // Public Relations (PR) Section
                            Container(
                              padding: EdgeInsets.all(isTablet ? 20.0 : 16.0),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1B1B24),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: _assignedPrProfiles.isNotEmpty
                                      ? const Color(0xFF22C55E)
                                          .withValues(alpha: 0.28)
                                      : Colors.white.withValues(alpha: 0.08),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFE931E)
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: const Icon(
                                          Icons.supervised_user_circle_rounded,
                                          color: Color(0xFFFE931E),
                                          size: 18,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const Expanded(
                                        child: Text(
                                          'Public Relations (PR)',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                      ),
                                      if (_assignedPrProfiles.isNotEmpty) ...[
                                        Builder(
                                          builder: (_) {
                                            final allPending =
                                                _assignedPrProfiles.every(
                                              (p) => p['isPending'] == true,
                                            );
                                            final badgeColor = allPending
                                                ? const Color(0xFFFE931E)
                                                : const Color(0xFF22C55E);
                                            final badgeText = allPending
                                                ? 'PR Requested'
                                                : 'PR Assigned';
                                            return Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: badgeColor
                                                    .withValues(alpha: 0.15),
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                                border: Border.all(
                                                  color: badgeColor
                                                      .withValues(alpha: 0.45),
                                                  width: 1,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    allPending
                                                        ? Icons
                                                            .schedule_rounded
                                                        : Icons
                                                            .verified_rounded,
                                                    color: badgeColor,
                                                    size: 13,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    badgeText,
                                                    style: TextStyle(
                                                      color: badgeColor,
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (_isLoadingPrs &&
                                      _assignedPrProfiles.isEmpty) ...[
                                    const SizedBox(height: 14),
                                    const Center(
                                      child: SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFFFE931E),
                                        ),
                                      ),
                                    ),
                                  ] else if (_assignedPrProfiles
                                      .isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    ..._assignedPrProfiles.map((pr) {
                                      final prName =
                                          (pr['name'] ?? 'PR Manager')
                                              .toString();
                                      final prImage =
                                          (pr['profile_image'] ?? '')
                                              .toString()
                                              .trim();
                                      final prSubtitle = (pr['subtitle'] ??
                                              'Public Relations Manager')
                                          .toString();
                                      final statusLabel = (pr['statusLabel'] ??
                                              'PR Assigned')
                                          .toString();
                                      final isPending = pr['isPending'] == true;
                                      final statusColor = isPending
                                          ? const Color(0xFFFE931E)
                                          : const Color(0xFF22C55E);

                                      return Container(
                                        margin:
                                            const EdgeInsets.only(bottom: 10),
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF232330),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.08),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            ProfileImageWidget(
                                              imageUrl: prImage.isNotEmpty
                                                  ? prImage
                                                  : null,
                                              size: isTablet ? 52 : 46,
                                              backgroundColor:
                                                  const Color(0xFF17171F),
                                              placeholderIcon: Icons.person,
                                              placeholderIconColor:
                                                  Colors.grey[500],
                                              borderColor:
                                                  AppColors.rainbowAccent,
                                              borderWidth: 1.8,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    prName,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 14.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    prSubtitle,
                                                    style: TextStyle(
                                                      color: Colors.white
                                                          .withValues(
                                                              alpha: 0.6),
                                                      fontSize: 12,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: statusColor
                                                    .withValues(alpha: 0.14),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                statusLabel,
                                                style: TextStyle(
                                                  color: statusColor,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                  ] else ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Assign a PR manager to negotiate and handle this event logistics for you.',
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.65),
                                        fontSize: 13,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                  if (_shouldShowFindPR()) ...[
                                    SizedBox(
                                      height: _assignedPrProfiles.isNotEmpty
                                          ? 4
                                          : 14,
                                    ),
                                    SizedBox(
                                      width: double.infinity,
                                      child: GradientButton(
                                        onPressed: () {
                                          if (_orderData == null) return;
                                          final orderModel =
                                              OrderModel.fromJson(_orderData!);
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  TalentFindNewPrScreen(
                                                orderModel: orderModel,
                                              ),
                                            ),
                                          ).then((_) {
                                            _fetchOrderDetails();
                                          });
                                        },
                                        borderRadius: 16,
                                        height: 48,
                                        child: const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.person_search_rounded,
                                              color: Colors.white,
                                              size: 18,
                                            ),
                                            SizedBox(width: 8),
                                            Text(
                                              'Find a PR Manager',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],

                          SizedBox(height: isTablet ? 32.0 : 24.0),
                        ],
                      ),
                    ),
                  ),

                  // Bottom Accept/Reject Action Bar (when status is Requested)
                  if (_shouldShowAcceptRejectButtons())
                    Container(
                      padding: EdgeInsets.fromLTRB(
                        isTablet ? 24.0 : screenWidth * 0.045,
                        14,
                        isTablet ? 24.0 : screenWidth * 0.045,
                        MediaQuery.of(context).padding.bottom > 0
                            ? MediaQuery.of(context).padding.bottom + 8
                            : 18,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF131313).withOpacity(0.96),
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withOpacity(0.08),
                            width: 1.0,
                          ),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.4),
                            blurRadius: 16,
                            offset: const Offset(0, -4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: OutlinedButton(
                                onPressed: _isUpdatingStatus
                                    ? null
                                    : _showRejectReasonSheet,
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: Colors.white.withOpacity(0.25),
                                    width: 1.2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  backgroundColor:
                                      Colors.white.withOpacity(0.04),
                                ),
                                child: _isUpdatingStatus
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child:
                                            GradientCircularProgressIndicator(
                                                strokeWidth: 2),
                                      )
                                    : const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.close_rounded,
                                              color: Colors.white70,
                                              size: 18),
                                          SizedBox(width: 6),
                                          Text(
                                            'Decline',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: ElevatedButton(
                                onPressed: _isUpdatingStatus
                                    ? null
                                    : () => _updateOrderStatus(true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF16A34A),
                                  elevation: 4,
                                  shadowColor: const Color(0xFF16A34A)
                                      .withOpacity(0.4),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: _isUpdatingStatus
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child:
                                            GradientCircularProgressIndicator(
                                                strokeWidth: 2),
                                      )
                                    : const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.check_rounded,
                                              color: Colors.white, size: 20),
                                          SizedBox(width: 6),
                                          Text(
                                            'Interested',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showRejectReasonSheet() {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;

    final reasons = [
      {
        'label': 'Event date is not suitable',
        'value': 'date_not_suitable',
      },
      {
        'label': 'Event location is too far',
        'value': 'location_far',
      },
      {
        'label': 'Other reason (please specify)',
        'value': 'other',
      },
    ];

    String selectedReason = reasons.last['value']!;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(
        minWidth: isTablet ? 540 : MediaQuery.of(context).size.width,
        maxWidth: isTablet ? 540 : MediaQuery.of(context).size.width,
      ),
      builder: (sheetContext) {
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isTablet ? 540 : double.infinity,
            ),
            child: _RejectEventModal(
              screenWidth: screenWidth,
              screenHeight: screenHeight,
              isTablet: isTablet,
              reasons: reasons,
              selectedReason: selectedReason,
              onReject: () {
                Navigator.of(sheetContext).pop();
                _updateOrderStatus(false, skipConfirmation: true);
              },
            ),
          ),
        );
      },
    );
  }
}

class _RejectEventModal extends StatefulWidget {
  final double screenWidth;
  final double screenHeight;
  final bool isTablet;
  final List<Map<String, String>> reasons;
  final String selectedReason;
  final VoidCallback onReject;

  const _RejectEventModal({
    required this.screenWidth,
    required this.screenHeight,
    this.isTablet = false,
    required this.reasons,
    required this.selectedReason,
    required this.onReject,
  });

  @override
  State<_RejectEventModal> createState() => _RejectEventModalState();
}

class _RejectEventModalState extends State<_RejectEventModal> {
  late TextEditingController _remarksController;
  late String _selectedReason;

  @override
  void initState() {
    super.initState();
    _remarksController = TextEditingController();
    _selectedReason = widget.selectedReason;
  }

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isTablet = widget.isTablet;

    return Padding(
      padding: EdgeInsets.only(
        left: isTablet ? 24.0 : widget.screenWidth * 0.04,
        right: isTablet ? 24.0 : widget.screenWidth * 0.04,
        bottom: MediaQuery.of(context).viewInsets.bottom +
            (isTablet ? 20.0 : widget.screenHeight * 0.02),
        top: isTablet ? 40.0 : widget.screenHeight * 0.08,
      ),
      child: Container(
        padding: EdgeInsets.all(isTablet ? 24.0 : widget.screenWidth * 0.05),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1B24),
          borderRadius: BorderRadius.circular(28.r),
          border: Border.all(
            color: Colors.white.withOpacity(0.08),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.5),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFF14141B),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.08),
                      ),
                    ),
                    child: const Icon(
                      Icons.chevron_left_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Decline Event Request',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isTablet ? 20.0 : 17.0,
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(width: 36),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'Please select a reason for declining this request',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.55),
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 18),
            ...widget.reasons.map(
              (reason) {
                final isSelected = _selectedReason == reason['value'];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedReason = reason['value']!;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFFFE931E).withOpacity(0.08)
                            : const Color(0xFF14141B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFFFE931E).withOpacity(0.5)
                              : Colors.white.withOpacity(0.06),
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFFFE931E)
                                    : Colors.white38,
                                width: 1.5,
                              ),
                            ),
                            child: isSelected
                                ? Center(
                                    child: Container(
                                      width: 10,
                                      height: 10,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Color(0xFFFE931E),
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              reason['label']!,
                              style: TextStyle(
                                color:
                                    isSelected ? Colors.white : Colors.white70,
                                fontSize: 13.5,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            if (_selectedReason == 'other') ...[
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF14141B),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.12),
                  ),
                ),
                child: TextField(
                  controller: _remarksController,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Type your reason here...',
                    hintStyle: TextStyle(
                      color: Colors.white.withOpacity(0.35),
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: Colors.white.withOpacity(0.2),
                          width: 1.2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: widget.onReject,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE53935),
                        elevation: 4,
                        shadowColor: const Color(0xFFE53935).withOpacity(0.4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Decline Event',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
