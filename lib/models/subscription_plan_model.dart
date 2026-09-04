// ignore_for_file: public_member_api_docs, sort_constructors_first

import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';

/// Model for subscription plan with id, value (paid amount), and description
class SubscriptionPlanModel {
  final String title;
  final int id;
  final num value;
  final int reqPerMonth;
  final int validity;
  final String description;
  final bool isPro;

  SubscriptionPlanModel({
    required this.id,
    required this.title,
    required this.validity,
    required this.reqPerMonth,
    required this.value,
    required this.isPro,
    required this.description,
  });

  factory SubscriptionPlanModel.fromJson(Map<String, dynamic> json) {
    int parseId(dynamic idValue) {
      if (idValue is int) return idValue;
      if (idValue is String) {
        return int.tryParse(idValue) ?? 0;
      }
      return 0;
    }

    return SubscriptionPlanModel(
      id: parseId(json['id'] ?? 0),
      isPro: json['isPro'] ?? false,
      validity: json['validity'] ?? 0,
      reqPerMonth: json['request_per_month'] ?? 0,
      title: json['title']?.toString() ?? '',
      value: json['price'] ?? json['value'] ?? 0,
      description: json['description']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    final DateTime subscriptionEndDate =
        DateTime.now().add(Duration(days: validity));
    final DateTime subscriptionStartDate = DateTime.now();

    return {
      'id': id,
      'title': title,
      'value': value,
      'description': description,
      'isPro': isPro,
      'request_per_month': reqPerMonth,
      'subscription_end_date': subscriptionEndDate.toIso8601String(),
      'subscription_start_date': subscriptionStartDate.toIso8601String(),
    };
  }
}

class SubscriptionPlan {
  final int id;
  final String title;
  final int value;
  final String description;
  final bool isPro;
  final int requestPerMonth;
  final String subscriptionEndDate;
  final String subscriptionStartDate;

  SubscriptionPlan({
    required this.id,
    required this.title,
    required this.value,
    required this.description,
    required this.isPro,
    required this.requestPerMonth,
    required this.subscriptionStartDate,
    required this.subscriptionEndDate,
  });

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) {
    int parseInt(dynamic value) {
      if (value is int) return value;
      if (value is String) return int.tryParse(value) ?? 0;
      if (value is Map && value.containsKey('\$numberInt')) {
        return int.tryParse(value['\$numberInt'].toString()) ?? 0;
      }
      return 0;
    }

    final startRaw = json['subscription_start_date'] ?? '';

    return SubscriptionPlan(
      id: parseInt(json['id']),
      title: json['title']?.toString() ?? '',
      value: parseInt(json['value']),
      description: json['description']?.toString() ?? '',
      isPro: json['isPro'] ?? false,
      requestPerMonth: parseInt(json['request_per_month']),
      subscriptionEndDate: json['subscription_end_date']?.toString() ?? '',
      subscriptionStartDate: startRaw,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'value': value,
      'description': description,
      'isPro': isPro,
      'request_per_month': requestPerMonth,
      'subscription_end_date': subscriptionEndDate,
      'subscription_start_date': subscriptionStartDate,
    };
  }
}

class SubscriptionState {
  final bool isLoading;
  final SubscriptionPlan? plan;

  const SubscriptionState({
    required this.isLoading,
    required this.plan,
  });

  bool get noPlan => plan == null;

  bool get hasActivePlan {
    final p = plan;
    if (p == null) return false;

    if (p.subscriptionEndDate.isEmpty) return false;

    DateTime end;
    try {
      end = DateTime.parse(p.subscriptionEndDate);
    } catch (_) {
      return false;
    }

    if (!end.isAfter(DateTime.now())) return false;

    if (p.isPro) return true;

    return p.requestPerMonth > 0;
  }

  factory SubscriptionState.initial() {
    return const SubscriptionState(
      isLoading: false,
      plan: null,
    );
  }

  SubscriptionState copyWith({
    bool? isLoading,
    SubscriptionPlan? plan,
  }) {
    return SubscriptionState(
      isLoading: isLoading ?? this.isLoading,
      plan: plan,
    );
  }
}

class SubscriptionNotifier extends StateNotifier<SubscriptionState> {
  SubscriptionNotifier() : super(SubscriptionState.initial());

  void setLoading() {
    state = state.copyWith(isLoading: true);
  }

  void setPlan(SubscriptionPlan plan) {
    state = SubscriptionState(
      isLoading: false,
      plan: plan,
    );
    print('existing plan ${plan.toMap()}');
  }

  SubscriptionPlan? getPlan() {
    return state.plan;
  }

  void clearPlan() {
    state = SubscriptionState(
      isLoading: false,
      plan: null,
    );
  }

  Future<void> refreshSubscriptionPlan() async {
    setLoading();

    try {
      // Get phone number from Hive storage
      final phoneNumber = HiveStorageService.getPhoneNumber();

      if (phoneNumber == null || phoneNumber.isEmpty) {
        clearPlan();
        return;
      }

      // Fetch user details
      final response =
          await UserServices.getUserDetailsByPhoneNumber(phoneNumber);
      final responseData = jsonDecode(response.body);

      if (responseData['success'] == 1 &&
          responseData['status_code'] == 200 &&
          responseData['result'] != null) {
        final result = responseData['result'];
        final data = result['data'];

        if (data is List && data.isNotEmpty) {
          final userData = data[0] as Map<String, dynamic>;

          // Extract subscription plan details
          if (userData['subscription_plan_details'] != null) {
            final subscriptionPlanData =
                userData['subscription_plan_details'] as Map<String, dynamic>;
            final subscriptionPlan =
                SubscriptionPlan.fromJson(subscriptionPlanData);

            // If subscription already expired, treat as no plan
            final endRaw = subscriptionPlan.subscriptionEndDate;
            bool isExpired = false;
            if (endRaw.isNotEmpty) {
              try {
                final end = DateTime.parse(endRaw);
                isExpired = end.isBefore(DateTime.now());
              } catch (_) {
                isExpired = false;
              }
            }

            if (isExpired) {
              clearPlan();
            } else {
              setPlan(subscriptionPlan);
            }
          } else {
            clearPlan();
          }
        } else {
          clearPlan();
        }
      } else {
        clearPlan();
      }
    } catch (e) {
      // On error, keep current state but set loading to false
      state = state.copyWith(isLoading: false);
    }
  }
}

final subscriptionProvider =
    StateNotifierProvider<SubscriptionNotifier, SubscriptionState>(
  (ref) => SubscriptionNotifier(),
);

/// A provider to manually override the active plan status for optimistic UI updates
final hasActivePlanOverrideProvider = StateProvider<bool>((ref) => false);
