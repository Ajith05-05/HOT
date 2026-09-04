import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';

import 'package:house_of_talent/providers/selected_subscription_plan_provider.dart';
import 'package:house_of_talent/screens/plans/payment_web_view.dart';
import 'package:house_of_talent/screens/plans/payment_response_screen.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/order_service.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class ChoosePlanScreen extends ConsumerStatefulWidget {
  const ChoosePlanScreen({super.key});

  @override
  ConsumerState<ChoosePlanScreen> createState() => _ChoosePlanScreenState();
}

class _ChoosePlanScreenState extends ConsumerState<ChoosePlanScreen> {
  int _selectedPlanIndex = 0;
  final List<Map<String, dynamic>> _plans = [];
  bool _isLoadingPlans = true;
  @override
  void initState() {
    super.initState();

    Future.microtask(() {
      _loadData();
    });
  }

  bool loading = false;
  int userId = 0;
  String userName = '';
  String userEmail = '';
  String userPhone = '';
  String userBusinessType = '';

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

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    final bool hasPlans = _plans.isNotEmpty;
    final Map<String, dynamic>? selectedPlan =
        hasPlans ? _plans[_selectedPlanIndex] : null;
    final bool isPro = (selectedPlan?['isPro'] ?? false) == true;
    final List<String> features = (selectedPlan?['features'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        toolbarHeight:
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
        elevation: 0,
        backgroundColor: Colors.transparent,
        leadingWidth: screenWidth * 0.18,
        leading: Center(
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
      ),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          // Positioned(
          //   top: kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
          //   left: 16,
          //   child: GestureDetector(
          //     behavior: HitTestBehavior.opaque,
          //     onTap: () => Navigator.pop(context),
          //     child: Container(
          //       padding: EdgeInsets.all(screenWidth * 0.03),
          //       decoration: const BoxDecoration(
          //         color: AppColors.notice,
          //         shape: BoxShape.circle,
          //       ),
          //       child: Icon(
          //         Icons.arrow_back_ios_new,
          //         color: Colors.white,
          //         size: screenWidth * 0.05,
          //       ),
          //     ),
          //   ),
          // ),
          SafeArea(
            child: Column(
              children: [
                // Container(
                //   height:
                //       kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
                // ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.04,
                    vertical: screenHeight * 0.02,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      Text(
                        'Choose Your Plan',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.06,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaleFactor: 1.0,
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: screenHeight * 0.01),
                      // Description
                      Text(
                        'Unlock more connections and opportunities with your favorite talents.',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: screenWidth * 0.038,
                          fontWeight: FontWeight.normal,
                        ),
                        textScaleFactor: 1.0,
                        textAlign: TextAlign.start,
                      ),
                    ],
                  ),
                ),

                SizedBox(height: screenHeight * 0.015),

                SizedBox(
                  height: screenHeight * 0.18,
                  child: _isLoadingPlans
                      ? const Center(
                          child: GradientCircularProgressIndicator(),
                        )
                      : _plans.isEmpty
                          ? const Center(
                              child: Text(
                                'No plans available',
                                style: TextStyle(color: Colors.white),
                              ),
                            )
                          : ListView.builder(
                              scrollDirection: Axis.horizontal,
                              padding: EdgeInsets.symmetric(
                                  horizontal: screenWidth * 0.04),
                              itemCount: _plans.length,
                              itemBuilder: (context, index) {
                                final plan = _plans[index];
                                final isSelected = _selectedPlanIndex == index;
                                final bool isPro =
                                    (plan['isPro'] ?? false) == true;

                                return GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedPlanIndex = index;
                                    });
                                    // Update the provider with selected plan
                                    ref
                                        .read(selectedSubscriptionPlanProvider
                                            .notifier)
                                        .setSelectedPlan(plan);
                                  },
                                  child: Container(
                                    width: screenWidth * 0.75,
                                    margin: EdgeInsets.only(
                                        right: screenWidth * 0.04),
                                    decoration: BoxDecoration(
                                      color: const Color(0xff292929),
                                      image: isPro
                                          ? const DecorationImage(
                                              image: AssetImage(
                                                  'assets/images/pro_plan.png'),
                                              fit: BoxFit.cover,
                                            )
                                          : null,
                                      borderRadius: BorderRadius.circular(20),
                                      border: isSelected
                                          ? const Border(
                                              top: BorderSide(
                                                color: AppColors.rainbowAccent,
                                                width: 1,
                                              ),
                                              left: BorderSide(
                                                color: AppColors.rainbowAccent,
                                                width: 1,
                                              ),
                                              right: BorderSide(
                                                color: AppColors.rainbowAccent,
                                                width: 7,
                                              ),
                                              bottom: BorderSide(
                                                color: AppColors.rainbowAccent,
                                                width: 7,
                                              ),
                                            )
                                          : Border(
                                              top: BorderSide(
                                                color: AppColors
                                                    .homeGradientBottom,
                                                width: 1,
                                              ),
                                              left: BorderSide(
                                                color: AppColors
                                                    .homeGradientBottom,
                                                width: 1,
                                              ),
                                              right: BorderSide(
                                                color: AppColors
                                                    .homeGradientBottom,
                                                width: 7,
                                              ),
                                              bottom: BorderSide(
                                                color: AppColors
                                                    .homeGradientBottom,
                                                width: 7,
                                              ),
                                            ),
                                    ),
                                    child: Padding(
                                      padding:
                                          EdgeInsets.all(screenWidth * 0.05),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            plan['title'] ?? '',
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 2,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: screenWidth * 0.035,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            textScaleFactor: 1.0,
                                          ),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.start,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.baseline,
                                            textBaseline:
                                                TextBaseline.alphabetic,
                                            children: [
                                              Text(
                                                '₹${plan['price']}',
                                                style: TextStyle(
                                                  color: (plan['hasGradient'] ==
                                                              true &&
                                                          isSelected)
                                                      ? Colors.white
                                                      : AppColors.rainbowAccent,
                                                  fontSize: screenWidth * 0.08,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                textScaleFactor: 1.0,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                '/ month',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: screenWidth * 0.035,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                textScaleFactor: 1.0,
                                              ),
                                            ],
                                          ),
                                          Text(
                                            plan['description'] ?? '',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: screenWidth * 0.035,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            textScaleFactor: 1.0,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                ),

                SizedBox(height: screenHeight * 0.01),

                // Features List
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Color(0xff292929),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: _isLoadingPlans || selectedPlan == null
                          ? const Center(
                              child: GradientCircularProgressIndicator(),
                            )
                          : ListView.builder(
                              physics: const ClampingScrollPhysics(),
                              padding: EdgeInsets.all(screenHeight * 0.02),
                              itemCount: features.length,
                              itemBuilder: (context, index) {
                                return Padding(
                                  padding: EdgeInsets.only(
                                      bottom: screenHeight * 0.015),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.check,
                                        color: Colors.white,
                                        size: screenWidth * 0.05,
                                      ),
                                      SizedBox(width: screenWidth * 0.04),
                                      Expanded(
                                        child: Text(
                                          features[index],
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: screenWidth * 0.038,
                                            fontWeight: FontWeight.normal,
                                          ),
                                          textScaleFactor: 1.0,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ),

                // Continue Button
                Padding(
                  padding: EdgeInsets.all(screenWidth * 0.04),
                  child: SizedBox(
                    width: double.infinity,
                    height: screenHeight * 0.07,
                    child: ElevatedButton(
                      onPressed: () async {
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
                              "order_total_amount": ref
                                      .read(selectedSubscriptionPlanProvider)
                                      ?.value ??
                                  0
                            }
                          },
                          "subscription_plan_details": ref
                              .read(selectedSubscriptionPlanProvider)
                              ?.toMap(),
                        };
                        try {
                          final res =
                              await OrderService.orderUpsert(payload: payload);

                          final parsed = jsonDecode(res.body);

                          if (parsed['success'] == 1 &&
                              parsed['status_code'] == 200) {
                            final int orderId =
                                parsed['result']['data'][0]['id'];

                            final planModel =
                                ref.read(selectedSubscriptionPlanProvider);
                            final logData = {
                              "name": userId.toString() ?? '',
                              "amount": (planModel?.value ?? 0.0)
                                  .toDouble()
                                  .toString(),
                              "email": userEmail ?? '',
                              "phone": userPhone,
                              "productinfo": "Subscription Plan",
                              "txnid": orderId.toString(),
                              "domain_name":
                                  PrimaryConfigData.domainNameForPayment,
                            };
                            print(logData);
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
                                              const PaymentResponseScreen(
                                                  success: true),
                                        ),
                                      );
                                    }
                                  });
                                } else if (value == 'failed') {
                                  Navigator.of(context)
                                      .push(
                                    MaterialPageRoute(
                                      builder: (ctx) =>
                                          const PaymentResponseScreen(
                                              success: false),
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
                            setState(() {
                              loading = false;
                            });

                            AppMessenger.showSnackBar(context, 
                              SnackBar(
                                content: Text(
                                    'Something went wrong. Please try again.'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        } catch (e) {
                          debugPrint(" Order API Exception: $e");

                          setState(() {
                            loading = false;
                          });

                          AppMessenger.showSnackBar(context, 
                            const SnackBar(
                              content: Text(
                                  'Something went wrong. Please try again.'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      child: Ink(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(30),
                          image: isPro && !loading
                              ? const DecorationImage(
                                  image:
                                      AssetImage('assets/images/pro_plan.png'),
                                  fit: BoxFit.cover,
                                )
                              : null,
                          color: isPro
                              ? null
                              : (loading
                                  ? AppColors.homeGradientBottom
                                  : AppColors.rainbowAccent),
                        ),
                        child: Container(
                          alignment: Alignment.center,
                          child: loading
                              ? const GradientCircularProgressIndicator()
                              : Text(
                                  'Continue with ₹${ref.read(selectedSubscriptionPlanProvider)?.value ?? 0}',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: screenWidth * 0.045,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textScaleFactor: 1.0,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}
