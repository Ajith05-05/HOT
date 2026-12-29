import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';
import 'package:house_of_talent/providers/selected_subscription_plan_provider.dart';
import 'package:house_of_talent/screens/plans/payment_response_screen.dart';
import 'package:house_of_talent/screens/plans/payment_web_view.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/order_service.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';

class ChoosePlanScreen extends ConsumerStatefulWidget {
  const ChoosePlanScreen({super.key});

  @override
  ConsumerState<ChoosePlanScreen> createState() => _ChoosePlanScreenState();
}

class _ChoosePlanScreenState extends ConsumerState<ChoosePlanScreen> {
  int _selectedPlanIndex = 0;
  final List<Map<String, dynamic>> _plans = [];
  bool _isLoadingPlans = true;
  bool loading = false;

  int userId = 0;
  String userName = '';
  String userEmail = '';
  String userPhone = '';
  String userBusinessType = '';

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    userId = HiveStorageService.getUserId() ?? 000000;
    userName = HiveStorageService.getName() ?? '';
    userEmail = HiveStorageService.getEmail() ?? '';
    userBusinessType = HiveStorageService.getBusinessType() ?? '';
    userPhone = HiveStorageService.getPhoneNumber() ?? '';

    await _fetchPlans();
  }

  Future<void> _fetchPlans() async {
    setState(() {
      _isLoadingPlans = true;
    });

    try {
      final response = await UserServices.getAllCustomerPlans();
      final data = jsonDecode(response.body);

      if (data['success'] == 1 && data['status_code'] == 200) {
        final result = data['result'];
        final List<dynamic> rawPlans = result?['data'] ?? [];

        final List<Map<String, dynamic>> loadedPlans = rawPlans
            .whereType<Map<String, dynamic>>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        if (mounted) {
          setState(() {
            _plans
              ..clear()
              ..addAll(loadedPlans);
            _selectedPlanIndex = _plans.isNotEmpty ? 0 : 0;
            _isLoadingPlans = false;
          });

          // Set the initial selected plan in provider
          if (_plans.isNotEmpty) {
            ref
                .read(selectedSubscriptionPlanProvider.notifier)
                .setSelectedPlan(_plans[0]);
          }
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoadingPlans = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingPlans = false;
        });
      }
    }
  }

  void _selectPlan(int index) {
    if (index == _selectedPlanIndex) return;
    HapticFeedback.lightImpact();
    setState(() {
      _selectedPlanIndex = index;
    });

    if (index >= 0 && index < _plans.length) {
      ref
          .read(selectedSubscriptionPlanProvider.notifier)
          .setSelectedPlan(_plans[index]);
    }
  }

  Future<void> _proceedToPayment() async {
    if (loading) return;

    setState(() {
      loading = true;
    });

    final Map<String, dynamic> payload = {
      "customer_id": userId,
      "status": "Awaiting Payment",
      "status_id": 1,
      "system_label": "Pending",
      "orderConfirmDate": DateTime.now().toIso8601String(),
      "subscription_end_date": "",
      "customer": {
        "customer_id": userId,
        "customer_name": userName,
        "email": userEmail,
        "customer_type": userBusinessType,
        "phone_number": userPhone,
        "address": "",
        "property_size": "",
        "is_email_opt_in": false,
      },
      "shipping": {
        "shipping_address_count": "",
        "fixed_shippping_price": false,
        "pay_to_logistics": "",
        "free_shipping": false,
        "shipped_date": "",
        "items_total": "",
        "items_shipped": "",
        "items_total_quantity": "",
        "shipping_addresses": [
          {
            "customer_id": userId,
            "alias": "",
            "first_name": userName,
            "gst_number": "",
            "last_name": "",
            "company_name": "",
            "entire_location": userEmail,
            "address1": "",
            "landmark": "",
            "city": "",
            "state": "",
            "country": "India",
            "country_code": "104",
            "zipcode": "",
            "email": "",
            "phone_number": "",
            "is_preferred_address": false,
            "address_type": "",
            "latitude": "",
            "longitude": ""
          }
        ],
        "delivery_instructions": "",
        "shipping_method": {
          "name": "",
          "delivery_charge": 0,
          "pay_to_logistics": 0,
          "total_shipping_price": 0
        },
        "shipping_carrier": {
          "shipping_carrier_id": "",
          "shipping_carrier_name": "",
          "api_integration_id": "",
          "api_integration_name": ""
        },
        "deliveries": [],
        "geo_info": {},
        "customer_comment": "",
        "notes": ""
      },
      "payment": {
        "status_flow": {
          "name": "Online Payment",
          "title": "Order - Online Payment",
          "statuses": [
            {
              "name": "",
              "title": "",
              "status_id": 1,
              "status_name": "Pending",
              "status_system_label": "Pending",
              "status_custom_label": "Order Placed",
              "process": "Checkout",
              "sequence": 1,
              "sms_notification": false,
              "email_notification": false,
              "push_notification": false
            },
            {
              "name": "",
              "title": "",
              "status_id": 2,
              "status_name": "Awaiting Payment",
              "status_system_label": "Awaiting Payment",
              "status_custom_label": "Awaiting Payment",
              "process": "Checkout",
              "sequence": 2,
              "sms_notification": false,
              "email_notification": false,
              "push_notification": false
            },
            {
              "name": "",
              "title": "",
              "status_id": 3,
              "status_name": "Confirmed",
              "status_system_label": "Confirmed",
              "status_custom_label": "Order Confirmed",
              "process": "Checkout",
              "sequence": 3,
              "sms_notification": true,
              "email_notification": true,
              "push_notification": true
            },
            {
              "name": "",
              "title": "",
              "status_id": 4,
              "status_name": "Processing",
              "status_system_label": "Processing",
              "status_custom_label": "Being Prepared",
              "process": "Manual",
              "sequence": 4,
              "sms_notification": false,
              "email_notification": false,
              "push_notification": false
            },
            {
              "name": "",
              "title": "",
              "status_id": 5,
              "status_name": "Awaiting Shipment",
              "status_system_label": "Awaiting Shipment",
              "status_custom_label": "Ready for Delivery",
              "process": "Manual",
              "sequence": 5,
              "sms_notification": false,
              "email_notification": false,
              "push_notification": false
            },
            {
              "name": "",
              "title": "",
              "status_id": 6,
              "status_name": "Shipped",
              "status_system_label": "Shipped",
              "status_custom_label": "Out for Delivery",
              "process": "Manual/API",
              "sequence": 6,
              "sms_notification": false,
              "email_notification": false,
              "push_notification": false
            },
            {
              "name": "",
              "title": "",
              "status_id": 7,
              "status_name": "Delivered",
              "status_system_label": "Delivered",
              "status_custom_label": "Delivered",
              "process": "Manual/API",
              "sequence": 7,
              "sms_notification": true,
              "email_notification": true,
              "push_notification": false
            },
            {
              "name": "",
              "title": "",
              "status_id": 8,
              "status_name": "Cancelled",
              "status_system_label": "Cancelled",
              "status_custom_label": "Cancelled",
              "process": "Manual/API",
              "sequence": 8,
              "sms_notification": true,
              "email_notification": true,
              "push_notification": false
            }
          ]
        },
        "payment_date": "",
        "payment_reference_no": "",
        "payment_status": ""
      },
      "delivery": {
        "outlet_id": "1",
        "outlet_name": "HouseOfTalent",
        "email": userEmail,
        "phone_number": userPhone,
        "address": "",
        "is_email_opt_in": false
      },
      "payment_type": "online",
      "payment_for": "subscription",
      "payment_split": {},
      "order_review": {
        "order_summary": {
          "order_total_amount":
              ref.read(selectedSubscriptionPlanProvider)?.value ?? 0
        }
      },
      "subscription_plan_details":
          ref.read(selectedSubscriptionPlanProvider)?.toMap(),
    };

    try {
      final res = await OrderService.orderUpsert(payload: payload);
      final parsed = jsonDecode(res.body);

      if (parsed['success'] == 1 && parsed['status_code'] == 200) {
        final int orderId = parsed['result']['data'][0]['id'];
        final planModel = ref.read(selectedSubscriptionPlanProvider);
        final logData = {
          "name": userId.toString(),
          "amount": (planModel?.value ?? 0.0).toDouble().toString(),
          "email": userEmail,
          "phone": userPhone,
          "productinfo": "Subscription Plan",
          "txnid": orderId.toString(),
          "domain_name": PrimaryConfigData.domainNameForPayment,
        };

        if (!mounted) return;

        Navigator.of(context)
            .push(
          MaterialPageRoute(
            builder: (ctx) => PaymentWebView(
              paymentData: logData,
            ),
          ),
        )
            .then((value) {
          if (mounted) {
            if (value == 'success') {
              ref
                  .read(subscriptionProvider.notifier)
                  .refreshSubscriptionPlan()
                  .then((_) {
                if (mounted) {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (ctx) =>
                          const PaymentResponseScreen(success: true),
                    ),
                  );
                }
              });
            } else if (value == 'failed') {
              Navigator.of(context)
                  .push(
                MaterialPageRoute(
                  builder: (ctx) =>
                      const PaymentResponseScreen(success: false),
                ),
              )
                  .then((_) {
                if (mounted) {
                  setState(() {
                    loading = false;
                  });
                }
              });
            } else {
              setState(() {
                loading = false;
              });
            }
          }
        });
      } else {
        if (mounted) {
          setState(() {
            loading = false;
          });
          AppMessenger.showSnackBar(
            context,
            const SnackBar(
              content: Text('Something went wrong. Please try again.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Order API Exception: $e");
      if (mounted) {
        setState(() {
          loading = false;
        });
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Something went wrong. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;

    final bool hasPlans = _plans.isNotEmpty;
    final Map<String, dynamic>? selectedPlan =
        hasPlans && _selectedPlanIndex < _plans.length
            ? _plans[_selectedPlanIndex]
            : null;
    final bool isPro = (selectedPlan?['isPro'] ?? false) == true;

    final List<String> rawFeatures = (selectedPlan?['features'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList() ??
        [];

    final List<String> effectiveFeatures = rawFeatures.isNotEmpty
        ? rawFeatures
        : [
            'Direct chat & message exchange with talents',
            'Priority submission for open auditions & events',
            'Verified member badge on talent profile',
            'Early access to newly posted live opportunities',
            '24/7 dedicated booking & customer support',
          ];

    final num planPrice = (selectedPlan?['price'] ??
        selectedPlan?['value'] ??
        ref.watch(selectedSubscriptionPlanProvider)?.value ??
        0);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        toolbarHeight:
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.1,
        elevation: 0,
        backgroundColor: Colors.transparent,
        leadingWidth: screenWidth * 0.18,
        centerTitle: true,
        title: const Text(
          'Choose Your Plan',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.2,
          ),
          textScaler: TextScaler.linear(1.0),
        ),
        leading: Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: EdgeInsets.all(screenWidth * 0.026),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E26),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withOpacity(0.08),
                ),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.white,
                size: 19,
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          // 1. Base gradient background
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),

          // 2. Ambient background radial glows
          Positioned(
            top: -40,
            right: -60,
            child: IgnorePointer(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFFE931E).withOpacity(0.14),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 260,
            left: -80,
            child: IgnorePointer(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF3C5BC9).withOpacity(0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. Body Content
          SafeArea(
            child: _isLoadingPlans
                ? const Center(
                    child: GradientCircularProgressIndicator(),
                  )
                : _plans.isEmpty
                    ? _buildEmptyState(context)
                    : Column(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildHeaderSection(screenWidth),
                                  const SizedBox(height: 18),
                                  _buildPlansCarousel(screenWidth),
                                  const SizedBox(height: 14),
                                  _buildCarouselIndicators(),
                                  const SizedBox(height: 20),
                                  _buildPerksSection(
                                    screenWidth,
                                    selectedPlan,
                                    effectiveFeatures,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              ),
                            ),
                          ),
                          _buildBottomAction(
                            context,
                            screenWidth,
                            planPrice,
                            isPro,
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderSection(double screenWidth) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          // Mini Rainbow Pill Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              gradient: AppColors.rainbowGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'MEMBERSHIP TIERS',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
              textScaler: TextScaler.linear(1.0),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Elevate Your Talent Journey',
            style: TextStyle(
              color: Colors.white,
              fontSize: screenWidth * 0.058,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              height: 1.2,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
          const SizedBox(height: 6),
          Text(
            'Unlock direct connections, priority audition bookings, and VIP access with top verified talents.',
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: screenWidth * 0.035,
              height: 1.35,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ],
      ),
    );
  }

  Widget _buildPlansCarousel(double screenWidth) {
    final cardWidth = (screenWidth * 0.80).clamp(270.0, 320.0);
    return SizedBox(
      height: 195,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
        itemCount: _plans.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final plan = _plans[index];
          final isSelected = _selectedPlanIndex == index;
          final bool isPro = (plan['isPro'] ?? false) == true;
          final num price = plan['price'] ?? plan['value'] ?? 0;
          final int reqPerMonth = plan['request_per_month'] ?? 0;
          final String title = plan['title']?.toString() ?? 'Plan';
          final String desc = plan['description']?.toString() ?? '';

          return GestureDetector(
            onTap: () => _selectPlan(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: cardWidth,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? const LinearGradient(
                        colors: [
                          Color(0xFF262633),
                          Color(0xFF171720),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : const LinearGradient(
                        colors: [
                          Color(0xFF1E1E26),
                          Color(0xFF14141A),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected
                      ? (isPro
                          ? const Color(0xFFFE931E)
                          : const Color(0xFFFF6621))
                      : Colors.white.withOpacity(0.08),
                  width: isSelected ? 2.0 : 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isSelected
                        ? const Color(0xFFFE931E).withOpacity(0.24)
                        : Colors.black.withOpacity(0.3),
                    blurRadius: isSelected ? 16 : 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Top Row: Tier Tag + Selection Radio Check
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          gradient: isPro || isSelected
                              ? const LinearGradient(
                                  colors: [
                                    Color(0xFFFE931E),
                                    Color(0xFFFF5E00),
                                  ],
                                )
                              : null,
                          color: isPro || isSelected
                              ? null
                              : const Color(0xFF282834),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isPro
                              ? 'PRO TIER'
                              : (isSelected ? 'SELECTED' : 'STANDARD'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected
                              ? const Color(0xFF22C55E)
                              : Colors.transparent,
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF22C55E)
                                : Colors.white24,
                            width: 1.5,
                          ),
                        ),
                        child: isSelected
                            ? const Center(
                                child: Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              )
                            : null,
                      ),
                    ],
                  ),

                  // Plan Title
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: const TextScaler.linear(1.0),
                  ),

                  // Price Section
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '₹$price',
                        style: TextStyle(
                          color: isSelected
                              ? const Color(0xFFFE931E)
                              : Colors.white,
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '/ month',
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ],
                  ),

                  // Bottom Meta: requests per month or description
                  Row(
                    children: [
                      Icon(
                        reqPerMonth > 0
                            ? Icons.bolt_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 14,
                        color: const Color(0xFFFE931E),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          reqPerMonth > 0
                              ? '$reqPerMonth talent booking requests / mo'
                              : (desc.isNotEmpty
                                  ? desc
                                  : 'Full platform access'),
                          style: TextStyle(
                            color: Colors.grey[300],
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCarouselIndicators() {
    if (_plans.length <= 1) return const SizedBox.shrink();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_plans.length, (index) {
        final isCurrent = index == _selectedPlanIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: isCurrent ? 20 : 6,
          height: 5,
          decoration: BoxDecoration(
            color: isCurrent ? const Color(0xFFFE931E) : Colors.white24,
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }

  Widget _buildPerksSection(
    double screenWidth,
    Map<String, dynamic>? selectedPlan,
    List<String> effectiveFeatures,
  ) {
    final planTitle = selectedPlan?['title']?.toString() ?? 'Selected Plan';

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              Color(0xFF202028),
              Color(0xFF15151B),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withOpacity(0.08),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.25),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.rainbowGradient,
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.stars_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Plan Perks & Privileges',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: TextScaler.linear(1.0),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Included with $planTitle',
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Divider(
              color: Colors.white.withOpacity(0.08),
              height: 1,
              thickness: 1,
            ),
            const SizedBox(height: 14),
            ...effectiveFeatures.map(
              (feature) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF22C55E).withOpacity(0.15),
                        border: Border.all(
                          color: const Color(0xFF22C55E).withOpacity(0.35),
                          width: 1.0,
                        ),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Color(0xFF22C55E),
                        size: 12,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        feature,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomAction(
    BuildContext context,
    double screenWidth,
    num planPrice,
    bool isPro,
  ) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        screenWidth * 0.05,
        12,
        screenWidth * 0.05,
        12,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF131313).withOpacity(0.92),
        border: Border(
          top: BorderSide(
            color: Colors.white.withOpacity(0.06),
            width: 1.0,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: 52,
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFFE931E),
                    Color(0xFFFF5E00),
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFE931E).withOpacity(0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(26),
                  onTap: loading ? null : _proceedToPayment,
                  child: Center(
                    child: loading
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text(
                                'Processing Checkout...',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Continue with ₹$planPrice',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.2,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.all(5),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white24,
                                ),
                                child: const Icon(
                                  Icons.arrow_forward_rounded,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 12,
                color: Colors.white38,
              ),
              const SizedBox(width: 5),
              Text(
                '256-bit SSL encrypted · Cancel anytime',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.4),
                  fontSize: 11,
                ),
                textScaler: const TextScaler.linear(1.0),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.06),
              ),
              child: const Icon(
                Icons.card_membership_rounded,
                color: Colors.white38,
                size: 34,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No Plans Available',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Check back soon or pull down to refresh membership plans.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _fetchPlans,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Refresh'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFE931E),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
