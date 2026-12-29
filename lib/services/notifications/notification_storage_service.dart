import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';

class NotificationStorageService {
  static const String _notificationsKey = 'user_notifications_history';

  static final ValueNotifier<List<Map<String, dynamic>>> notificationsNotifier =
      ValueNotifier<List<Map<String, dynamic>>>([]);

  /// Loads notifications into the notifier on app launch
  static void initialize() {
    notificationsNotifier.value = getNotifications();
  }

  /// Get all stored notifications from Hive, deduplicated by groupKey
  static List<Map<String, dynamic>> getNotifications() {
    try {
      final box = HiveStorageService.box;
      final raw = box.get(_notificationsKey);
      if (raw is List) {
        final list = <Map<String, dynamic>>[];
        final seenKeys = <String>{};

        for (final item in raw) {
          Map<String, dynamic>? map;
          if (item is Map) {
            map = Map<String, dynamic>.from(item);
          } else if (item is String) {
            try {
              map = Map<String, dynamic>.from(jsonDecode(item) as Map);
            } catch (_) {}
          }
          if (map != null && map.isNotEmpty) {
            // Deduplicate cards that share the same groupKey
            final key = map['groupKey']?.toString() ??
                _resolveGroupKey(
                  data: map['data'] is Map ? Map<String, dynamic>.from(map['data'] as Map) : null,
                  resolvedType: map['type']?.toString() ?? 'system',
                  title: map['title']?.toString() ?? '',
                  customerName: map['customerName']?.toString() ?? '',
                );

            if (key.isNotEmpty && !key.startsWith('notif_')) {
              if (seenKeys.contains(key)) {
                // Merge message counts into the first card
                final existingIdx = list.indexWhere((element) {
                  final elKey = element['groupKey']?.toString() ??
                      _resolveGroupKey(
                        data: element['data'] is Map ? Map<String, dynamic>.from(element['data'] as Map) : null,
                        resolvedType: element['type']?.toString() ?? 'system',
                        title: element['title']?.toString() ?? '',
                        customerName: element['customerName']?.toString() ?? '',
                      );
                  return elKey == key;
                });
                if (existingIdx != -1) {
                  final existingCount = (list[existingIdx]['messageCount'] as int?) ?? 1;
                  final addCount = (map['messageCount'] as int?) ?? 1;
                  list[existingIdx]['messageCount'] = existingCount + addCount;
                }
                continue;
              }
              seenKeys.add(key);
            }
            list.add(map);
          }
        }
        return list;
      }
    } catch (e) {
      debugPrint('⚠️ [NotificationStorage] Error reading notifications: $e');
    }
    return [];
  }

  /// Derive stable groupKey to avoid duplicate cards for the same chat/order/event
  static String _resolveGroupKey({
    Map<String, dynamic>? data,
    required String resolvedType,
    required String title,
    required String customerName,
  }) {
    final orderId = data?['order_id']?.toString().trim();
    final eventId = data?['event_id']?.toString().trim();

    if (orderId != null && orderId.isNotEmpty && orderId != '0') {
      return 'order_$orderId';
    } else if (eventId != null && eventId.isNotEmpty && eventId != '0') {
      return 'event_$eventId';
    } else if (customerName.isNotEmpty && customerName != 'Customer') {
      return 'sender_${customerName.toLowerCase().trim()}_$resolvedType';
    } else if (title.isNotEmpty && !title.toLowerCase().contains('house of talent')) {
      return 'title_${title.toLowerCase().trim()}_$resolvedType';
    }
    return 'notif_${DateTime.now().microsecondsSinceEpoch}';
  }

  /// Save an incoming or local notification with grouping and deduplication
  static Future<void> saveNotification({
    required String title,
    required String body,
    String? imageUrl,
    String? type,
    Map<String, dynamic>? data,
  }) async {
    try {
      final current = getNotifications();
      final now = DateTime.now();

      final resolvedType = type ??
          data?['notification_type']?.toString() ??
          data?['flow_type']?.toString() ??
          data?['type']?.toString() ??
          'system';

      // 1. Resolve Event Name
      final eventNameRaw = data?['user_event_name'] ??
          data?['order_number'] ??
          data?['event_name'] ??
          (resolvedType.contains('event') && !title.toLowerCase().contains('house of talent')
              ? title
              : null);
      final String? eventName = (eventNameRaw != null && eventNameRaw.toString().trim().isNotEmpty)
          ? eventNameRaw.toString().trim()
          : null;

      // 2. Resolve Customer / Sender Name
      final customerNameRaw = data?['customer_name'] ??
          data?['sender_name'] ??
          data?['name'] ??
          (title.isNotEmpty && !title.toLowerCase().contains('house of talent')
              ? title
              : 'Customer');
      final String customerName = customerNameRaw.toString().trim();

      // 3. Resolve Unique Grouping Key to Avoid Duplicate Cards
      final groupKey = _resolveGroupKey(
        data: data,
        resolvedType: resolvedType,
        title: title,
        customerName: customerName,
      );

      final resolvedImageUrl = imageUrl ??
          data?['sender_image']?.toString() ??
          data?['image']?.toString() ??
          data?['profile_image']?.toString();

      final existingIndex = current.indexWhere((n) => n['groupKey'] == groupKey);

      if (existingIndex != -1) {
        // Update existing card to avoid duplication!
        final existing = current.removeAt(existingIndex);
        final existingCount = (existing['messageCount'] as int?) ?? 1;

        final updatedNotification = <String, dynamic>{
          ...existing,
          'title': title.trim().isNotEmpty ? title : (existing['title'] ?? customerName),
          'body': body.trim().isNotEmpty ? body.trim() : (existing['body'] ?? ''),
          'eventName': eventName ?? existing['eventName'],
          'customerName': customerName != 'Customer' ? customerName : (existing['customerName'] ?? customerName),
          'messageCount': existingCount + 1,
          'timestamp': 'Just now',
          'dateTime': now.toIso8601String(),
          'isRead': false,
          'imageUrl': resolvedImageUrl ?? existing['imageUrl'],
          'data': data != null ? Map<String, dynamic>.from(data) : (existing['data'] ?? {}),
        };

        current.insert(0, updatedNotification);
      } else {
        // Create new card
        final newNotification = <String, dynamic>{
          'id': 'notif_${now.microsecondsSinceEpoch}',
          'groupKey': groupKey,
          'title': title.trim().isNotEmpty ? title : customerName,
          'body': body.trim(),
          'eventName': eventName,
          'customerName': customerName,
          'messageCount': 1,
          'imageUrl': resolvedImageUrl,
          'type': resolvedType,
          'timestamp': _formatTimeAgo(now),
          'dateTime': now.toIso8601String(),
          'isRead': false,
          'data': data != null ? Map<String, dynamic>.from(data) : <String, dynamic>{},
        };

        current.insert(0, newNotification);
      }

      // Cap at 60 notifications max to keep storage lean
      if (current.length > 60) {
        current.removeRange(60, current.length);
      }

      final box = HiveStorageService.box;
      await box.put(_notificationsKey, current);
      notificationsNotifier.value = List<Map<String, dynamic>>.from(current);
    } catch (e) {
      debugPrint('⚠️ [NotificationStorage] Error saving notification: $e');
    }
  }

  /// Mark a specific notification as read
  static Future<void> markAsRead(String id) async {
    try {
      final current = getNotifications();
      final index = current.indexWhere((n) => n['id'] == id);
      if (index != -1) {
        current[index]['isRead'] = true;
        final box = HiveStorageService.box;
        await box.put(_notificationsKey, current);
        notificationsNotifier.value = List<Map<String, dynamic>>.from(current);
      }
    } catch (e) {
      debugPrint('⚠️ [NotificationStorage] Error marking as read: $e');
    }
  }

  /// Mark all notifications as read
  static Future<void> markAllAsRead() async {
    try {
      final current = getNotifications();
      for (final n in current) {
        n['isRead'] = true;
      }
      final box = HiveStorageService.box;
      await box.put(_notificationsKey, current);
      notificationsNotifier.value = List<Map<String, dynamic>>.from(current);
    } catch (e) {
      debugPrint('⚠️ [NotificationStorage] Error marking all as read: $e');
    }
  }

  /// Delete a single notification by id
  static Future<void> deleteNotification(String id) async {
    try {
      final current = getNotifications();
      current.removeWhere((n) => n['id'] == id);
      final box = HiveStorageService.box;
      await box.put(_notificationsKey, current);
      notificationsNotifier.value = List<Map<String, dynamic>>.from(current);
    } catch (e) {
      debugPrint('⚠️ [NotificationStorage] Error deleting notification: $e');
    }
  }

  /// Clear all notifications
  static Future<void> clearAll() async {
    try {
      final box = HiveStorageService.box;
      await box.delete(_notificationsKey);
      notificationsNotifier.value = [];
    } catch (e) {
      debugPrint('⚠️ [NotificationStorage] Error clearing notifications: $e');
    }
  }

  /// Count of unread notifications
  static int getUnreadCount() {
    return getNotifications().where((n) => n['isRead'] != true).length;
  }

  static String _formatTimeAgo(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}
