import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/order_model.dart';
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:http/http.dart' as http;
import 'package:house_of_talent/utils/app_messenger.dart';

class TalentFindNewPrScreen extends StatefulWidget {
  final OrderModel orderModel;

  const TalentFindNewPrScreen({
    super.key,
    required this.orderModel,
  });

  @override
  State<TalentFindNewPrScreen> createState() => _TalentFindNewPrScreenState();
}

class _TalentFindNewPrScreenState extends State<TalentFindNewPrScreen> {
  late Future<List<Map<String, dynamic>>> _futurePrUsers;

  /// True after a successful assign API call (order model from parent is stale).
  bool _prAssignedSuccessfully = false;
  bool _isAssigning = false;
  int _assigningPrId = 0;
  List<Map<String, dynamic>> _prDetails = [];

  String _statusForPr(int prId) {
    for (final entry in _prDetails) {
      if (entry['id'].toString() == prId.toString()) {
        return (entry['status'] ?? '').toString().toLowerCase().trim();
      }
    }
    return '';
  }

  bool get _hasActivePr => _prDetails.any((entry) {
        final status = entry['status'].toString().toLowerCase();
        return status == 'requested' ||
            status == 'pending' ||
            status == 'accept' ||
            status == 'accepted';
      });

  bool get _canTapAssign =>
      !_hasActivePr && !_prAssignedSuccessfully && !_isAssigning;

  bool _isAlreadyAssignedToTalent(Map<String, dynamic> prUser) {
    final talentId =
        HiveStorageService.getProductId() ?? widget.orderModel.talentId;
    if (talentId <= 0) return false;
    final myTalents = prUser['my_talents'];
    if (myTalents is List) {
      return myTalents.any((item) {
        if (item is int) return item == talentId;
        if (item is Map) {
          return item['talent_id']?.toString() == talentId.toString();
        }
        return item?.toString() == talentId.toString();
      });
    }
    return false;
  }

  bool _isAlreadyAssignedPr(Map<String, dynamic> prUser) {
    if (_isAlreadyAssignedToTalent(prUser)) return true;

    final prId = int.tryParse(
          (prUser['publicrelation_id'] ?? prUser['id']).toString(),
        ) ??
        0;
    final rawId = int.tryParse(prUser['id']?.toString() ?? '') ?? 0;

    if (widget.orderModel.prId > 0 &&
        (prId == widget.orderModel.prId || rawId == widget.orderModel.prId)) {
      return true;
    }

    final status = _statusForPr(prId).isNotEmpty
        ? _statusForPr(prId)
        : _statusForPr(rawId);
    if (status == 'requested' ||
        status == 'pending' ||
        status == 'accept' ||
        status == 'accepted') {
      return true;
    }

    return false;
  }

  @override
  void initState() {
    super.initState();
    _prDetails = widget.orderModel.prDetails
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
    _futurePrUsers = fetchPRUsers();
  }

  Future<List<Map<String, dynamic>>> fetchPRUsers() async {
    final response = await http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.customerDetails}"),
      body: jsonEncode({
        "domain_name": PrimaryConfigData.domainName,
        "user_id": 23,
        "extras": {
          "find": {"business_type": "pr"}
        }
      }),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final json = jsonDecode(response.body);
      final data = json['result']['data'] as List<dynamic>;
      // We no longer rely on per-PR pr_status for this order. Just return
      // all PR users; the order itself is the source of truth via
      // publicrelation_id and PRWorkScreen filters by that.
      return List<Map<String, dynamic>>.from(data);
    } else {
      throw Exception('Failed to load PR users');
    }
  }

  Future<void> sendRequestToPR(
    int prUserId, {
    String? prName,
    String? prImage,
  }) async {
    final int orderId = widget.orderModel.orderId;

    // A denied request can be replaced by another PR request.
    if (_hasActivePr || _prAssignedSuccessfully) {
      if (!mounted) return;
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('A PR is already assigned to this event.'),
        ),
      );
      return;
    }

    _assigningPrId = prUserId;
    setState(() => _isAssigning = true);
    try {
      // Directly update the order to include the PR ID
      final updateOrderResponse = await OrderServices.updatePROrder(
        orderId,
        prUserId,
        existingPrDetails: _prDetails,
      );

      print("Order ID AND PR ID: $orderId, $prUserId");
      print("Order Update Response: ${updateOrderResponse.body}");

      if (updateOrderResponse.statusCode == 200 ||
          updateOrderResponse.statusCode == 201) {
        if (!mounted) return;
        setState(() {
          _prAssignedSuccessfully = true;
          _assigningPrId = 0;
          _prDetails = [
            ..._prDetails.where(
              (entry) => entry['id'].toString() != prUserId.toString(),
            ),
            {'id': prUserId, 'status': 'requested'},
          ];
          _isAssigning = false;
        });
        AppMessenger.showSnackBar(
          context,
          const SnackBar(content: Text("Request sent & order updated!")),
        );
        await EventNotificationService.sendPRAssignedNotificationToPR(
          prId: prUserId,
          orderId: orderId,
          eventId: widget.orderModel.eventId,
          eventName: widget.orderModel.name,
          talentProductId: widget.orderModel.talentId,
          senderName: widget.orderModel.talentName,
          senderImage: '',
        );
      } else {
        if (!mounted) return;
        setState(() => _isAssigning = false);
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
              content: Text("PR request sent, but order update failed.")),
        );
      }
    } catch (e) {
      print("Error sending PR request: $e");
      if (!mounted) return;
      setState(() => _isAssigning = false);
      AppMessenger.showSnackBar(
        context,
        const SnackBar(content: Text("An error occurred.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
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
                    SizedBox(width: screenWidth * 0.04),
                    Text(
                      'Find a New PR',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.06,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ],
                ),
              ),

              // Subtitle
              Padding(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Select a PR to send your event request',
                    style: TextStyle(
                      color: Colors.grey[400],
                      fontSize: screenWidth * 0.04,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                ),
              ),

              SizedBox(height: screenHeight * 0.02),

              // PR List
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _futurePrUsers,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: GradientCircularProgressIndicator(),
                      );
                    }

                    if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              "Error: ${snapshot.error}",
                              style: TextStyle(
                                color: Colors.grey[400],
                                fontSize: screenWidth * 0.04,
                              ),
                              textAlign: TextAlign.center,
                              textScaler: const TextScaler.linear(1.0),
                            ),
                            SizedBox(height: screenHeight * 0.02),
                            GradientButton(
                              onPressed: () {
                                setState(() {
                                  _futurePrUsers = fetchPRUsers();
                                });
                              },
                              borderRadius: 20,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      );
                    }

                    final allPrUsers = snapshot.data!;
                    final prUsers = allPrUsers
                        .where((user) => !_isAlreadyAssignedPr(user))
                        .toList();

                    if (prUsers.isEmpty) {
                      return Center(
                        child: Text(
                          allPrUsers.isEmpty
                              ? "No PRs found."
                              : "No remaining PRs available.",
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: screenWidth * 0.04,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.04,
                        vertical: screenHeight * 0.01,
                      ),
                      itemCount: prUsers.length,
                      itemBuilder: (context, index) {
                        final user = prUsers[index];
                        final name = user['name'] ?? 'PR User';
                        final prUserId = int.tryParse(
                              (user['publicrelation_id'] ?? user['id'])
                                  .toString(),
                            ) ??
                            0;
                        final profileImage =
                            (user['profile_image'] as String?)?.trim();

                        // Get event categories from pr_event_categories if available
                        final eventCategories =
                            user['pr_event_categories'] as List<dynamic>? ?? [];
                        final List<String> categories =
                            eventCategories.map((e) => e.toString()).toList();

                        final prStatus = _statusForPr(prUserId);
                        final hasTerminalStatus = prStatus == 'denied' ||
                            prStatus == 'accept' ||
                            prStatus == 'accepted';
                        final isRequested =
                            prStatus == 'requested' || prStatus == 'pending';
                        final showAssignButton =
                            prStatus.isNotEmpty || !_hasActivePr;
                        final assignEnabled = prStatus.isEmpty && _canTapAssign;
                        final assignLabel = _isAssigning &&
                                _assigningPrId == prUserId
                            ? 'Sending...'
                            : hasTerminalStatus
                                ? (prStatus == 'denied' ? 'Denied' : 'Accepted')
                                : isRequested
                                    ? 'Requested'
                                    : 'Send Request';

                        return _buildPRCard(
                          name: name,
                          profileImage: profileImage,
                          categories: categories.isNotEmpty
                              ? categories
                              : ['Shop Opening', 'Product Advertisement'],
                          assignEnabled: assignEnabled,
                          showAssignButton: showAssignButton,
                          assignButtonLabel: assignLabel,
                          onSendRequest: () => sendRequestToPR(
                            prUserId,
                            prName: name,
                            prImage: profileImage,
                          ),
                          screenWidth: screenWidth,
                          screenHeight: screenHeight,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPRCard({
    required String name,
    required String? profileImage,
    required List<String> categories,
    required bool assignEnabled,
    required bool showAssignButton,
    required String assignButtonLabel,
    required VoidCallback onSendRequest,
    required double screenWidth,
    required double screenHeight,
  }) {
    final stringForCategories = categories.join(', ');

    return Container(
      margin: EdgeInsets.only(bottom: screenHeight * 0.015),
      padding: EdgeInsets.all(screenWidth * 0.04),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Profile Image
          ProfileImageWidget(
            imageUrl: profileImage?.isNotEmpty == true ? profileImage : null,
            size: screenWidth * 0.2,
            backgroundColor: Colors.grey[800],
            placeholderIcon: Icons.person,
            placeholderIconColor: Colors.grey[600],
            borderColor: AppColors.rainbowAccent,
            borderWidth: 2,
          ),
          SizedBox(width: screenWidth * 0.03),

          // PR Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: screenWidth * 0.045,
                    fontWeight: FontWeight.w600,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                SizedBox(height: screenHeight * 0.005),
                Text(
                  "Public Relations",
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: screenWidth * 0.035,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                SizedBox(height: screenHeight * 0.01),
                Text(
                  "Available for:",
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontSize: screenWidth * 0.035,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                SizedBox(height: screenHeight * 0.005),
                GradientColorize(
                  child: Text(
                    stringForCategories,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: screenWidth * 0.035,
                      fontWeight: FontWeight.w500,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(height: screenHeight * 0.015),
                if (showAssignButton)
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: assignEnabled
                            ? AppColors.rainbowAccent
                            : Colors.grey[700],
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.grey[800],
                        disabledForegroundColor: Colors.grey[500],
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                          vertical: screenHeight * 0.012,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      onPressed: assignEnabled ? onSendRequest : null,
                      icon: const Icon(Icons.send, size: 18),
                      label: Text(
                        assignButtonLabel,
                        style: TextStyle(
                          fontSize: screenWidth * 0.035,
                          fontWeight: FontWeight.w600,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
