import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider to track when a chat needs to be refreshed.
/// It stores the orderId of the chat that needs refreshing.
final chatRefreshProvider = StateProvider<int?>((ref) => null);

/// Provider to track the currently open chat's orderId.
final activeChatOrderIdProvider = StateProvider<int?>((ref) => null);
