import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/models/subscription_plan_model.dart';

/// Provider for managing the selected subscription plan throughout the app
/// Stores the subscription plan model with id, value, and description
class SelectedSubscriptionPlanNotifier
    extends StateNotifier<SubscriptionPlanModel?> {
  SelectedSubscriptionPlanNotifier() : super(null);

  /// Set the selected subscription plan from a Map
  void setSelectedPlan(Map<String, dynamic> plan) {
    state = SubscriptionPlanModel.fromJson(plan);
  }

  /// Set the selected subscription plan from a model
  void setSelectedPlanModel(SubscriptionPlanModel plan) {
    state = plan;
  }

  /// Clear the selected subscription plan
  void clearSelectedPlan() {
    state = null;
  }
}

/// Provider instance for selected subscription plan
final selectedSubscriptionPlanProvider = StateNotifierProvider<
    SelectedSubscriptionPlanNotifier, SubscriptionPlanModel?>((ref) {
  return SelectedSubscriptionPlanNotifier();
});
