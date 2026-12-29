// Chat screen
import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/screens/plans/payment_web_view.dart';
import 'package:house_of_talent/screens/plans/payment_response_screen.dart';
import 'package:house_of_talent/services/order_service.dart';
import 'package:http/http.dart' as http;
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/local_storage_service.dart';
import 'package:house_of_talent/services/chat_services.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/services/talent_service.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/widgets/shimmer_widgets.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/global_variables.dart' as globals;
import 'package:house_of_talent/services/chatnotification_service.dart';
import 'package:house_of_talent/providers/chat_refresh_provider.dart';
import 'dart:io';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/utils/app_messenger.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:house_of_talent/services/notifications/notification_service.dart';
import 'package:house_of_talent/services/chat_attachment_service.dart';
import 'package:house_of_talent/widgets/chat/chat_attachment_widgets.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final int orderId;
  final String contactName;
  final String? contactImage;
  final Map<String, dynamic>? orderData; // For showing event card and payment
  final String?
      senderType; // Explicitly specify sender type: 'customer', 'talent', or 'pr'
  final String?
      chatType; // 'customer_talent', 'customer_pr', or 'talent_pr' - determines which chat to load
  final bool
      isPrivateChat; // If true, shows only talent_pr messages (private PR-Talent chat)
  final bool openPaymentOnLaunch;
  final bool? isGroupChat;

  const ChatScreen({
    super.key,
    required this.orderId,
    required this.contactName,
    this.contactImage,
    this.orderData,
    this.senderType, // Optional: if not provided, falls back to HiveStorageService
    this.chatType, // Optional: if not provided, will be determined based on senderType
    this.isPrivateChat =
        false, // Default to false (show all messages except talent_pr for customer)
    this.openPaymentOnLaunch = false,
    this.isGroupChat,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ChatServices _chatServices = ChatServices();
  final Set<String> _knownMessageKeys = <String>{};
  bool _hasCompletedInitialLoad = false;
  bool _isLoadingMessages = true;
  List<Map<String, dynamic>> _messages = [];
  bool _isSelectionMode = false;
  final Set<int> _selectedMessageIndices = <int>{};
  final Set<int> _deletingMessageIndices = <int>{};
  bool _isDeletingMessages = false;
  int? _currentUserId;
  int? _currentPRId;
  String? _businessType;
  bool _paymentInitiated = false;
  bool _paymentInitiatedLocally = false;
  int? _talentPrice;
  String? _currentStatus;
  String? _currentSystemLabel;
  String? _currentUserName; // Store current user's name
  String? _currentUserImage; // Store current user's profile image
  String? _chatType; // Determined chat type for this conversation
  Map<String, dynamic>? _fetchedOrderData;
  late String _displayContactName; // Local display name that can be updated
  final ValueNotifier<bool> _hasText = ValueNotifier<bool>(false);
  Timer? _chatPollingTimer;
  bool _isPollingChat = false;
  bool _isMarkingAsSeen = false;
  bool _isRecordingVoice = false;
  bool _showAddressSheet = false;

  bool get _isPrAllowedInCustomerChat {
    if (widget.isPrivateChat) return false;
    final order = _fetchedOrderData ?? widget.orderData;
    return order?['allow_pr_chat'] == true;
  }

  String _resolveAssignedPrName(Map<String, dynamic>? order) {
    if (order == null) return '';

    final prDetailsValue = order['pr_details'];
    final List<Map<String, dynamic>> prDetails = prDetailsValue is List
        ? prDetailsValue
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList()
        : prDetailsValue is Map
            ? [Map<String, dynamic>.from(prDetailsValue)]
            : const [];

    String fallbackName = '';
    for (final entry in prDetails) {
      final candidate = (entry['name'] ??
              entry['pr_name'] ??
              entry['publicrelation_name'] ??
              entry['username'] ??
              '')
          .toString()
          .trim();
      if (candidate.isEmpty) continue;
      final lower = candidate.toLowerCase();
      if (lower == 'pr' || lower == 'talent manager') continue;
      final status = (entry['status'] ?? '').toString().toLowerCase().trim();
      if (status == 'accept' || status == 'accepted') return candidate;
      if (fallbackName.isEmpty) fallbackName = candidate;
    }
    if (fallbackName.isNotEmpty) return fallbackName;

    final topLevel = (order['pr_name'] ??
            order['publicrelation_name'] ??
            order['pr_user_name'] ??
            '')
        .toString()
        .trim();
    final lowerTop = topLevel.toLowerCase();
    if (topLevel.isNotEmpty &&
        lowerTop != 'pr' &&
        lowerTop != 'talent manager') {
      return topLevel;
    }
    return '';
  }

  bool get _isGroupChat {
    if (widget.isGroupChat != null) return widget.isGroupChat!;
    if (widget.chatType == 'group') return true;
    if (widget.isPrivateChat) return false;

    // When Talent enables PR access in Customer chat, Customer sees both Talent & PR
    if (_businessType == 'customer' && _isPrAllowedInCustomerChat) {
      return true;
    }

    // Explicit 1-on-1 chat types are never group chats
    if (widget.chatType == 'customer_talent' ||
        widget.chatType == 'customer_pr' ||
        widget.chatType == 'talent_pr') {
      return false;
    }

    // Check if received messages come from more than one distinct sender
    final receivedSenders = _messages
        .where((m) => m['isSent'] != true)
        .map((m) =>
            (m['senderName'] ?? m['senderType'] ?? '').toString().trim())
        .where((s) => s.isNotEmpty && s != 'null')
        .toSet();
    if (receivedSenders.length > 1) return true;

    // If order has PR, Talent, and Customer, and no 1-to-1 chatType was specified,
    // it functions as a multi-party group chat
    final order = _fetchedOrderData ?? widget.orderData;
    if (order != null) {
      final hasPr = (_resolveAssignedPrId(order) != null ||
          order['pr_name'] != null);
      final hasTalent = (order['talent_id'] != null ||
          order['product_id'] != null ||
          order['talent_name'] != null);
      final hasCustomer = (order['customer_id'] != null ||
          order['user_id'] != null ||
          order['customer_name'] != null);
      if (hasPr && hasTalent && hasCustomer && widget.chatType == null) {
        return true;
      }
    }
    return false;
  }

  /// Resolves the assigned PR ID for an order by checking `pr_details`
  /// (prioritizing accepted PRs, then requested/pending PRs) and falling
  /// back to legacy `publicrelation_id` / `pr_id` fields.
  int? _resolveAssignedPrId(Map<String, dynamic>? order) {
    if (order == null) return null;

    final prDetailsValue = order['pr_details'];
    final List<Map<String, dynamic>> prDetails = prDetailsValue is List
        ? prDetailsValue
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList()
        : prDetailsValue is Map
            ? [Map<String, dynamic>.from(prDetailsValue)]
            : const [];

    int? pendingPrId;
    for (final entry in prDetails) {
      final id = int.tryParse(entry['id']?.toString() ?? '');
      if (id == null || id <= 0) continue;
      final status = (entry['status'] ?? '').toString().toLowerCase().trim();
      if (status == 'accept' || status == 'accepted') {
        return id;
      }
      if (status == 'requested' || status == 'pending') {
        pendingPrId ??= id;
      }
    }
    if (pendingPrId != null) return pendingPrId;

    final legacyRaw = order['publicrelation_id'] ?? order['pr_id'];
    final legacyId = int.tryParse(legacyRaw?.toString() ?? '');
    if (legacyId != null && legacyId > 0) {
      return legacyId;
    }

    return null;
  }

  StreamSubscription<int>? _orderRefreshSub;

  @override
  void initState() {
    super.initState();
    _displayContactName = widget.contactName;
    PushNotificationService.clearChatNotifications(
      orderId: widget.orderId,
      contactName: widget.contactName,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      globals.currentlyOpenOrderId = widget.orderId;
      globals.currentlyIsPrivate = widget.isPrivateChat;
      ref.read(activeChatOrderIdProvider.notifier).state = widget.orderId;
    });
    _initializeUserData();
    _loadChatMessages(initialLoad: true);
    _fetchOrderDetails();
    _orderRefreshSub =
        PushNotificationService.orderRefreshStream.listen((affectedId) {
      if (!mounted) return;
      final currentEventId = int.tryParse(
          (_fetchedOrderData?['event_id'] ?? widget.orderData?['event_id'])
                  ?.toString() ??
              '');
      if (affectedId == widget.orderId ||
          (currentEventId != null && affectedId == currentEventId)) {
        _refreshChatWhileOpen();
      }
    });
    _chatPollingTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _refreshChatWhileOpen(),
    );
    _messageController.addListener(() {
      _hasText.value = _messageController.text.trim().isNotEmpty;
    });
    ChatAudioController.instance.onAudioCompleted = _handleAudioCompleted;
  }

  @override
  void dispose() {
    _orderRefreshSub?.cancel();
    _orderRefreshSub = null;
    if (ChatAudioController.instance.onAudioCompleted == _handleAudioCompleted) {
      ChatAudioController.instance.onAudioCompleted = null;
    }
    ChatAudioController.instance.stop();
    _chatPollingTimer?.cancel();
    _chatPollingTimer = null;
    globals.currentlyOpenOrderId = null;
    globals.currentlyIsPrivate = false;
    _hasText.dispose();
    // Reset active chat ID synchronously BEFORE super.dispose() so that
    // `ref` is still valid. Using Future.microtask causes it to run after
    // the widget is disposed, which throws a "Cannot use ref" error.
    try {
      if (ref.read(activeChatOrderIdProvider) == widget.orderId) {
        ref.read(activeChatOrderIdProvider.notifier).state = null;
      }
    } catch (e) {
      // If ref is already disposed, we can ignore this error as the provider
      // state will be handled by other parts of the system or the app is closing.
    }
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _refreshChatWhileOpen() async {
    if (!mounted || _isPollingChat || _isSelectionMode || _isDeletingMessages) return;
    _isPollingChat = true;
    try {
      await Future.wait([
        _loadChatMessages(initialLoad: false),
        _fetchOrderDetails(),
      ]);
    } finally {
      _isPollingChat = false;
    }
  }

  void _onMessageLongPress(int messageIndex) {
    if (_isDeletingMessages) return;
    HapticFeedback.mediumImpact();
    if (_isSelectionMode) {
      _toggleSelection(messageIndex);
      return;
    }

    // Directly enter selection mode on long press (no bottom sheet)
    setState(() {
      _isSelectionMode = true;
      _selectedMessageIndices.clear();
      _selectedMessageIndices.add(messageIndex);
    });
  }

  void _showMessageActionSheet(int messageIndex) {
    if (messageIndex < 0 || messageIndex >= _messages.length) return;
    final message = _messages[messageIndex];
    final bool isSent = message['isSent'] == true;
    final String msgText = (message['message'] ?? '').toString().trim();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E22),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white10),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.4),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 12),
                if (isSent) ...[
                  ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.redAccent,
                        size: 22,
                      ),
                    ),
                    title: const Text(
                      'Delete Message',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.redAccent,
                      ),
                    ),
                    subtitle: const Text(
                      'Delete this chat message',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: Colors.white54,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _confirmDeleteSingle(messageIndex);
                    },
                  ),
                  Divider(height: 1, color: Colors.white.withOpacity(0.08)),
                  ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFAC8E3F).withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.checklist_rounded,
                        color: Color(0xFFAC8E3F),
                        size: 22,
                      ),
                    ),
                    title: const Text(
                      'Select Multiple',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    subtitle: const Text(
                      'Select multiple messages to delete',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: Colors.white54,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      setState(() {
                        _isSelectionMode = true;
                        _selectedMessageIndices.add(messageIndex);
                      });
                    },
                  ),
                ],
                if (msgText.isNotEmpty) ...[
                  if (isSent)
                    Divider(height: 1, color: Colors.white.withOpacity(0.08)),
                  ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.08),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.copy_rounded,
                        color: Colors.white70,
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      'Copy Text',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      Clipboard.setData(ClipboardData(text: msgText));
                      AppMessenger.showSnackBar(
                        context,
                        const SnackBar(
                          content: Text('Message copied to clipboard'),
                          duration: Duration(seconds: 2),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  void _toggleSelection(int messageIndex) {
    if (_isDeletingMessages) return;
    if (messageIndex < 0 || messageIndex >= _messages.length) return;
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedMessageIndices.contains(messageIndex)) {
        _selectedMessageIndices.remove(messageIndex);
        if (_selectedMessageIndices.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedMessageIndices.add(messageIndex);
      }
    });
  }

  void _toggleSelectAll() {
    if (_isDeletingMessages || _messages.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() {
      if (_selectedMessageIndices.length == _messages.length) {
        _selectedMessageIndices.clear();
        _isSelectionMode = false;
      } else {
        _selectedMessageIndices.clear();
        for (int i = 0; i < _messages.length; i++) {
          _selectedMessageIndices.add(i);
        }
      }
    });
  }

  void _exitSelectionMode() {
    if (_isDeletingMessages) return;
    setState(() {
      _isSelectionMode = false;
      _selectedMessageIndices.clear();
    });
  }

  Future<void> _confirmDeleteSingle(int messageIndex) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E22),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Colors.white10),
        ),
        title: const Text(
          'Delete Message?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        content: const Text(
          'Are you sure you want to delete this message? This action cannot be undone.',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: Colors.white70,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.white60,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text(
              'Delete',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.redAccent,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _deleteMessages([messageIndex]);
    }
  }

  Future<void> _confirmDeleteSelected() async {
    if (_selectedMessageIndices.isEmpty || _isDeletingMessages) return;

    final count = _selectedMessageIndices.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E22),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Colors.white10),
          ),
          title: Text(
            count == 1 ? 'Delete message?' : 'Delete $count messages?',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          content: Text(
            count == 1
                ? 'Are you sure you want to delete this message? This action cannot be undone.'
                : 'Are you sure you want to delete these $count messages? This action cannot be undone.',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Colors.white70,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text(
                'Cancel',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.white60,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              style: TextButton.styleFrom(
                foregroundColor: Colors.redAccent,
              ),
              child: const Text(
                'Delete',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.redAccent,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      await _deleteMessages(_selectedMessageIndices.toList());
    }
  }

  Future<void> _deleteMessages(List<int> indicesToDelete) async {
    final validIndices = indicesToDelete
        .where((idx) => idx >= 0 && idx < _messages.length)
        .toList();
    if (validIndices.isEmpty || _isDeletingMessages) return;

    final targetIndices = Set<int>.from(validIndices);

    setState(() {
      _isDeletingMessages = true;
      _deletingMessageIndices.addAll(targetIndices);
    });

    final mySentMessages = <Map<String, dynamic>>[];
    final mySentMessageIds = <dynamic>[];
    final mySentTimestamps = <String>[];
    final receivedKeysToHide = <String>[];

    for (final index in targetIndices) {
      if (index >= 0 && index < _messages.length) {
        final msg = _messages[index];
        final bool isSent = msg['isSent'] == true;
        final id = msg['messageId']?.toString();
        final rawApiTs = msg['rawApiTimestamp']?.toString();
        final rawTs = msg['rawTimestamp'] is DateTime
            ? (msg['rawTimestamp'] as DateTime).toIso8601String()
            : msg['rawTimestamp']?.toString();
        final text = (msg['message'] ?? '').toString().trim();
        final sType = msg['senderType']?.toString();
        final sName = msg['senderName']?.toString();

        if (isSent) {
          // My sent message: delete from backend so it deletes for both me and chat person
          if (id != null && id.isNotEmpty) mySentMessageIds.add(id);
          if (rawApiTs != null && rawApiTs.isNotEmpty) mySentTimestamps.add(rawApiTs);
          if (rawTs != null && rawTs.isNotEmpty) mySentTimestamps.add(rawTs);

          mySentMessages.add({
            'messageId': id,
            'rawApiTimestamp': rawApiTs,
            'rawTimestamp': rawTs,
            'message': text,
            'senderType': sType,
            'senderName': sName,
          });
        } else {
          // Received message (sent by chat person):
          // Hide locally for me so it is deleted on my screen,
          // but DO NOT delete from backend so chat person still sees their own message!
          if (id != null && id.isNotEmpty) receivedKeysToHide.add(id);
          if (rawApiTs != null && rawApiTs.isNotEmpty) receivedKeysToHide.add(rawApiTs);
          if (rawTs != null && rawTs.isNotEmpty) receivedKeysToHide.add(rawTs);
        }
      }
    }

    try {
      // 1. Hide received messages locally on this device
      if (receivedKeysToHide.isNotEmpty) {
        final effectiveUserId =
            _currentUserId ?? HiveStorageService.getUserId() ?? 0;
        await HiveStorageService.addDeletedMessageKeys(
          widget.orderId,
          effectiveUserId,
          receivedKeysToHide,
        );
      }

      // 2. Delete my sent messages from backend (deletes for everyone)
      if (mySentMessages.isNotEmpty) {
        debugPrint('========================================');
        debugPrint('🌐 [CHAT SCREEN] DELETE SENT MESSAGES - REQUEST:');
        debugPrint('Order ID: ${widget.orderId}');
        debugPrint('Message IDs: $mySentMessageIds');
        debugPrint('Timestamps: $mySentTimestamps');
        debugPrint('Target Messages Count: ${mySentMessages.length}');
        debugPrint('========================================');

        final response = await _chatServices.deleteIndividualChatMessages(
          orderId: widget.orderId,
          targetMessages: mySentMessages,
          messageIdsToDelete: mySentMessageIds,
          timestampsToDelete: mySentTimestamps,
        );

        debugPrint('========================================');
        debugPrint('📥 [CHAT SCREEN] DELETE SENT MESSAGES - RESPONSE:');
        debugPrint('Order ID: ${widget.orderId}');
        debugPrint('Status Code: ${response.statusCode}');
        debugPrint('Body: ${response.body}');
        debugPrint('========================================');

        final dynamic decoded = response.statusCode == 200 || response.statusCode == 201
            ? jsonDecode(response.body)
            : null;
        final bool isSuccess = decoded is Map
            ? (decoded['success'] == 1 || decoded['success'] == true || decoded['status'] == true)
            : (response.statusCode == 200 || response.statusCode == 201);

        if (!isSuccess) {
          throw Exception(decoded is Map
              ? (decoded['message'] ?? 'Failed to delete message')
              : 'Failed to delete message');
        }
      }

      // Allow the 280ms collapse animation to finish smoothly
      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;

      setState(() {
        final sortedIndices = targetIndices.toList()..sort((a, b) => b.compareTo(a));
        for (final idx in sortedIndices) {
          if (idx >= 0 && idx < _messages.length) {
            _messages.removeAt(idx);
          }
        }
        _selectedMessageIndices.clear();
        _deletingMessageIndices.clear();
        _isSelectionMode = false;
        _isDeletingMessages = false;
      });

      AppMessenger.showSnackBar(
        context,
        SnackBar(
          content: Text(
            targetIndices.length == 1
                ? 'Message deleted'
                : '${targetIndices.length} messages deleted',
          ),
          backgroundColor: const Color(0xFF1E1E22),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _deletingMessageIndices.clear();
        _isDeletingMessages = false;
      });
      AppMessenger.showSnackBar(
        context,
        SnackBar(
          content: Text('Error deleting message: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _initializeUserData() async {
    _currentUserId = await LocalStorageService.getCurrentUserID();
    _currentPRId = await LocalStorageService.getCurrentPRID();
    _currentUserName = await LocalStorageService.getCurrentUsername();
    if (_currentUserName == null || _currentUserName!.isEmpty) {
      _currentUserName = HiveStorageService.getAlias();
    }
    _currentUserImage = await LocalStorageService.getProfileImageForUser();
    print(
        "👤 Current user: ID=$_currentUserId, Name=$_currentUserName, Type=$_businessType");

    // Use explicit senderType if provided, otherwise fall back to business type from storage
    _businessType = widget.senderType ?? HiveStorageService.getBusinessType();

    // Fallback: If businessType is null, try to infer it from other storage fields
    if (_businessType == null) {
      if (HiveStorageService.getProductId() != null) {
        _businessType = 'talent';
      } else if (HiveStorageService.getPRId() != null) {
        _businessType = 'pr';
      } else {
        _businessType = 'customer'; // Default fallback
      }
      print("⚠️ Business type was null, inferred: $_businessType");
    }

    // Determine chatType if not provided
    if (widget.chatType != null) {
      _chatType = widget.chatType;
    } else if (widget.isPrivateChat) {
      // Private chat between PR and Talent
      _chatType = 'talent_pr';
    } else {
      // Auto-determine chatType based on businessType
      // For customer: default to customer_talent (shows both talent and PR messages)
      // For talent: default to customer_talent (chat with customer)
      // For PR: default to customer_pr (chat with customer)
      if (_businessType == 'customer') {
        _chatType =
            'customer_talent'; // Customer sees both talent and PR in one window
      } else if (_businessType == 'talent') {
        _chatType = 'customer_talent'; // Talent chats with customer by default
      } else if (_businessType == 'pr') {
        _chatType = 'customer_pr'; // PR chats with customer by default
      }
    }

    // Check if order data is provided and get payment status and price
    if (widget.orderData != null) {
      _talentPrice = _parsePriceToInt(widget.orderData!['talent_price']);
      if (!_paymentInitiatedLocally) {
        _currentStatus = widget.orderData!['status'] as String?;
        _currentSystemLabel = widget.orderData!['system_label'] as String?;
      }
      // Treat "payment initiated" as active only while the order is still
      // in Payment Requested state; once confirmed, consider it completed.
      _paymentInitiated = _paymentInitiatedLocally ||
          (widget.orderData!['payment_initiated'] == true &&
              _currentSystemLabel == 'Payment Requested');
    }
  }

  double finalPay = 0.0;
  bool payNeed = false;
  bool loadingEventData = true;
  bool _didLaunchPayment = false;
  int? _parsePriceToInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.round();
    if (value is String) {
      final cleaned = value.replaceAll(',', '').replaceAll('₹', '').trim();
      if (cleaned.isEmpty) return null;
      final asInt = int.tryParse(cleaned);
      if (asInt != null) return asInt;
      final asDouble = double.tryParse(cleaned);
      if (asDouble != null) return asDouble.round();
    }
    return null;
  }

  Future<int?> _resolveTalentPriceFromOrder(
      Map<String, dynamic> orderData) async {
    final direct =
        _parsePriceToInt(orderData['talent_price'] ?? orderData['price']);
    if (direct != null && direct > 0) return direct;

    final int? chosenFromForm = _extractChosenPriceFromOrderForm(orderData);
    if (chosenFromForm != null && chosenFromForm > 0) return chosenFromForm;

    final dynamic talentIdRaw =
        orderData['talent_id'] ?? orderData['product_id'];
    final int? talentId = talentIdRaw is int
        ? talentIdRaw
        : int.tryParse(talentIdRaw?.toString() ?? '');
    if (talentId == null) return null;

    try {
      final res = await TalentService.getTalentById(talentId);
      final parsed = jsonDecode(res.body);
      final data = parsed['result']?['data'];
      if (data is! List || data.isEmpty || data.first is! Map) return null;
      final talent = Map<String, dynamic>.from(data.first as Map);
      final availableEvents = talent['available_events'];
      if (availableEvents is! List) return null;

      final int? orderEventId = _parsePriceToInt(orderData['event_id']);
      final String orderEventName = (orderData['event_categories_name'] ?? '')
          .toString()
          .trim()
          .toLowerCase();

      int? fallbackPrice;
      for (final item in availableEvents) {
        if (item is! Map) continue;
        final event = Map<String, dynamic>.from(item);
        final int? eventId = _parsePriceToInt(event['id'] ?? event['event_id']);
        final String eventName =
            (event['name'] ?? '').toString().trim().toLowerCase();
        final dynamic details = event['details'];
        final int? eventPrice = _parsePriceToInt(
          (details is Map) ? details['price'] : event['price'],
        );

        fallbackPrice ??= eventPrice;
        if (eventPrice == null) continue;

        final bool idMatch = orderEventId != null && eventId == orderEventId;
        final bool nameMatch =
            orderEventName.isNotEmpty && eventName == orderEventName;
        if (idMatch || nameMatch) return eventPrice;
      }

      return fallbackPrice;
    } catch (_) {
      return null;
    }
  }

  int? _extractChosenPriceFromOrderForm(Map<String, dynamic> orderData) {
    final forms = orderData['forms'];
    if (forms is! List || forms.isEmpty || forms.first is! Map) return null;
    final form = Map<String, dynamic>.from(forms.first as Map);
    final selectedPrices = form['selected_talent_prices'];

    final int? currentTalentId = _parsePriceToInt(
      orderData['talent_id'] ?? orderData['product_id'],
    );
    if (currentTalentId == null) return null;

    if (selectedPrices is List) {
      for (final item in selectedPrices) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final int? talentId = _parsePriceToInt(
          map['talent_id'] ?? map['product_id'] ?? map['id'],
        );
        if (talentId != currentTalentId) continue;
        final int? price = _parsePriceToInt(map['price']);
        if (price != null && price > 0) return price;
      }
    } else if (selectedPrices is Map) {
      final keyPrice = selectedPrices[currentTalentId.toString()];
      final int? price = _parsePriceToInt(keyPrice);
      if (price != null && price > 0) return price;
    }

    return null;
  }

  Future<void> _fetchOrderDetails() async {
    if (!mounted) return;

    try {
      debugPrint('========================================');
      debugPrint('🌐 [CHAT SCREEN] FETCH ORDER DETAILS - REQUEST:');
      debugPrint('Order ID: ${widget.orderId}');
      debugPrint('========================================');

      final response = await OrderServices.getOrderById(widget.orderId);

      debugPrint('========================================');
      debugPrint('📥 [CHAT SCREEN] FETCH ORDER DETAILS - RESPONSE:');
      debugPrint('Order ID: ${widget.orderId}');
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Body: ${response.body}');
      debugPrint('========================================');

      final data = jsonDecode(response.body);

      if (!mounted) return;

      if (data['success'] == 1 && data['result']?['data'] != null) {
        final List<dynamic> orders = data['result']['data'];
        if (orders.isNotEmpty) {
          final orderData = Map<String, dynamic>.from(orders[0]);
          final resolvedPrice = await _resolveTalentPriceFromOrder(orderData);
          final userIdFromHive = HiveStorageService.getUserId();

          setState(() {
            _fetchedOrderData = orderData;
            _talentPrice = resolvedPrice;
            _currentStatus = orderData['status']?.toString();
            _currentSystemLabel = orderData['system_label']?.toString();
            final systemLower =
                (_currentSystemLabel ?? '').toLowerCase().trim();
            final orderCustomerId = _parsePriceToInt(orderData['customer_id']);
            // Active payment initiation only while still in Payment Requested.
            _paymentInitiated = _paymentInitiatedLocally ||
                (orderData['payment_initiated'] == true &&
                    systemLower == 'payment requested');
            payNeed = userIdFromHive != null &&
                orderCustomerId != null &&
                userIdFromHive == orderCustomerId &&
                systemLower == 'payment requested';

            finalPay = (resolvedPrice ?? 0).toDouble();
            loadingEventData = false;
          });
          _scheduleOpenPaymentIfNeeded();
        }
      }
    } catch (e) {
      debugPrint('❌ [CHAT SCREEN] Error fetching order details: $e');
    }
  }

  /// Wait until ChatScreen has attached before pushing PaymentWebView.
  /// Opening both in the same frame crashes Android HWUI (surface=NULL).
  void _scheduleOpenPaymentIfNeeded() {
    if (!widget.openPaymentOnLaunch ||
        _didLaunchPayment ||
        !payNeed ||
        !mounted) {
      return;
    }
    _didLaunchPayment = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;
      await _handlePayNow();
    });
  }

  bool _isMessageSentByMe(dynamic msg) {
    if (msg is! Map) return false;
    final messageSenderType = msg['sender_type']?.toString();
    final messagePRId = msg['publicrelation_id'] is int
        ? msg['publicrelation_id']
        : int.tryParse(msg['publicrelation_id']?.toString() ?? '');
    final messageProductId = msg['product_id'] is int
        ? msg['product_id']
        : int.tryParse(msg['product_id']?.toString() ?? '');
    final messageCustomerId = msg['id'] is int
        ? msg['id']
        : int.tryParse(msg['id']?.toString() ?? '');

    String? actualSenderType = messageSenderType;
    if (actualSenderType == null) {
      if (messagePRId != null) {
        actualSenderType = 'pr';
      } else if (messageProductId != null) {
        actualSenderType = 'talent';
      } else if (messageCustomerId != null) {
        actualSenderType = 'customer';
      }
    }

    final effectiveBusinessType = _businessType ??
        widget.senderType ??
        HiveStorageService.getBusinessType();

    if (effectiveBusinessType == 'customer') {
      if (actualSenderType == 'customer') {
        final myId = _currentUserId ?? HiveStorageService.getUserId();
        return myId != null && messageCustomerId == myId;
      }
      return false;
    } else if (effectiveBusinessType == 'talent') {
      final currentProductId = HiveStorageService.getProductId();
      if (actualSenderType == 'talent') {
        return currentProductId != null && messageProductId == currentProductId;
      }
      return false;
    } else if (effectiveBusinessType == 'pr') {
      final myPRId = _currentPRId ?? HiveStorageService.getPRId();
      if (actualSenderType == 'pr') {
        return myPRId != null && messagePRId == myPRId;
      }
      return false;
    }
    return false;
  }

  Future<void> _loadChatMessages({bool initialLoad = false}) async {
    if (!mounted) return;

    if (initialLoad) {
      setState(() {
        _isLoadingMessages = true;
      });
    }

    try {
      debugPrint('========================================');
      debugPrint('🌐 [CHAT SCREEN] LOAD CHAT MESSAGES - REQUEST:');
      debugPrint('Order ID: ${widget.orderId}');
      debugPrint('Initial Load: $initialLoad');
      debugPrint('Is Private Chat: ${widget.isPrivateChat}');
      debugPrint('Chat Type: $_chatType / ${widget.chatType}');
      debugPrint('========================================');

      // Fetch all messages
      final response = await _chatServices.fetchChatByOrderId(widget.orderId);

      debugPrint('========================================');
      debugPrint('📥 [CHAT SCREEN] LOAD CHAT MESSAGES - RESPONSE:');
      debugPrint('Order ID: ${widget.orderId}');
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Body Length: ${response.body.length} characters');
      debugPrint('========================================');

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);

        if (data['success'] == 1 && data['result'] != null) {
          final result = data['result'];
          final List<dynamic> chatData = result['data'] ?? [];

          if (chatData.isNotEmpty) {
            final chatHistory = chatData[0];
            final List<dynamic> allChats = chatHistory['individual_chat'] ?? [];

            // Mark unseen incoming messages for this chat as seen
            bool hasUnseenUpdated = false;
            for (final dynamic rawMsg in allChats) {
              if (rawMsg is Map<String, dynamic>) {
                final isPrivate = rawMsg['is_private_chat'] as bool?;
                final bool belongsToCurrentChat = widget.isPrivateChat
                    ? (isPrivate == true)
                    : (isPrivate != true);

                if (belongsToCurrentChat && !_isMessageSentByMe(rawMsg)) {
                  final bool isAlreadySeen = rawMsg['seen'] == true ||
                      rawMsg['is_seen'] == true ||
                      rawMsg['read'] == true ||
                      rawMsg['is_read'] == true ||
                      rawMsg['status']?.toString().toLowerCase() == 'seen' ||
                      rawMsg['status']?.toString().toLowerCase() == 'read';

                  if (!isAlreadySeen) {
                    rawMsg['status'] = 'seen';
                    rawMsg['seen'] = true;
                    rawMsg['is_seen'] = true;
                    rawMsg['seen_at'] = DateTime.now().toIso8601String();
                    hasUnseenUpdated = true;
                  }
                }
              }
            }

            if (hasUnseenUpdated && !_isMarkingAsSeen) {
              _isMarkingAsSeen = true;
              unawaited(_chatServices
                  .markMessagesAsSeen(
                orderId: widget.orderId,
                updatedChatList: allChats,
              )
                  .then((res) {
                debugPrint("✅ [CHAT] Messages marked as seen: ${res?.statusCode}");
              }).catchError((e) {
                debugPrint("❌ [CHAT] Failed to mark messages as seen: $e");
              }).whenComplete(() {
                _isMarkingAsSeen = false;
              }));
            }

            // Filter messages based on is_private_chat flag
            final List<dynamic> individualChat;
            if (widget.isPrivateChat) {
              individualChat = allChats.where((msg) {
                final isPrivate = msg['is_private_chat'] as bool?;
                return isPrivate == true;
              }).toList();
            } else {
              individualChat = allChats.where((msg) {
                final isPrivate = msg['is_private_chat'] as bool?;
                return isPrivate != true;
              }).toList();
            }

            final int previousMessageCount = _messages.length;
            final dynamic previousLastMessageId = _messages.isNotEmpty
                ? (_messages.last['messageId'] ?? _messages.last['timestamp'])
                : null;

            final List<Map<String, dynamic>> apiMessages =
                individualChat.map((message) {
              return _mapApiMessageToUIMessage(message);
            }).toList();

            final hiddenKeys = HiveStorageService.getDeletedMessageKeys(
              widget.orderId,
              _currentUserId ?? HiveStorageService.getUserId(),
            ).toSet();
            if (hiddenKeys.isNotEmpty) {
              apiMessages.removeWhere((msg) {
                final id = msg['messageId']?.toString();
                final rawApiTs = msg['rawApiTimestamp']?.toString();
                final rawTs = msg['rawTimestamp'] is DateTime
                    ? (msg['rawTimestamp'] as DateTime).toIso8601String()
                    : msg['rawTimestamp']?.toString();
                return (id != null && id.isNotEmpty && hiddenKeys.contains(id)) ||
                    (rawApiTs != null && rawApiTs.isNotEmpty && hiddenKeys.contains(rawApiTs)) ||
                    (rawTs != null && rawTs.isNotEmpty && hiddenKeys.contains(rawTs));
              });
            }

            // Find pending local messages that are in-flight or failed
            final pendingMessages = _messages.where((m) =>
                m['isSending'] == true ||
                m['isFailed'] == true ||
                (m['localId'] != null &&
                    m['isSent'] == true &&
                    m['status'] == 'sending')
            ).toList();

            final unresolvedPending = <Map<String, dynamic>>[];
            for (final pending in pendingMessages) {
              bool matched = false;
              for (final apiMsg in apiMessages) {
                if (apiMsg['isSent'] == true) {
                  if (pending['type'] == 'text' && apiMsg['type'] == 'text') {
                    if (pending['message'] == apiMsg['message']) {
                      apiMsg['localId'] = pending['localId'];
                      apiMsg['isSending'] = false;
                      apiMsg['isFailed'] = false;
                      apiMsg['status'] = (apiMsg['status'] == 'seen' || apiMsg['status'] == 'read') ? apiMsg['status'] : 'sent';
                      matched = true;
                      break;
                    }
                  } else if (pending['type'] == 'attachment' &&
                      apiMsg['type'] == 'attachment') {
                    final pendingAtts = pending['attachments'] as List?;
                    final apiAtts = apiMsg['attachments'] as List?;
                    if (pendingAtts != null &&
                        apiAtts != null &&
                        pendingAtts.isNotEmpty &&
                        apiAtts.isNotEmpty) {
                      final pFirst = pendingAtts.first;
                      final aFirst = apiAtts.first;
                      final pName = pFirst is Map
                          ? pFirst['filename']
                          : (pFirst is ChatAttachment ? pFirst.filename : null);
                      final aName = aFirst is Map
                          ? aFirst['filename']
                          : (aFirst is ChatAttachment ? aFirst.filename : null);
                      if (pName != null && aName != null && pName == aName) {
                        apiMsg['localId'] = pending['localId'];
                        apiMsg['isSending'] = false;
                        apiMsg['isFailed'] = false;
                        apiMsg['status'] = (apiMsg['status'] == 'seen' || apiMsg['status'] == 'read') ? apiMsg['status'] : 'sent';
                        matched = true;
                        break;
                      }
                    }
                  }
                }
              }
              if (!matched) {
                unresolvedPending.add(pending);
              }
            }

            final reconciledList = [...apiMessages, ...unresolvedPending];

            setState(() {
              _messages = reconciledList;

              // Dynamic title resolution: If the current title is generic ("PR", "Talent", etc.)
              // try to find a real name from the message sender names
              if (_displayContactName == 'PR' ||
                  _displayContactName == 'Talent' ||
                  _displayContactName == 'Customer' ||
                  _displayContactName == 'Chat' ||
                  _displayContactName.contains(' (PR)') ||
                  _displayContactName.contains(' (Talent)')) {
                for (var msg in individualChat) {
                  final sName = msg['sender_name'] as String?;
                  final sId = msg['id'] ??
                      msg['product_id'] ??
                      msg['publicrelation_id'];

                  // If this message is from the OTHER person (different ID) and has a real name
                  if (sName != null &&
                      sName.isNotEmpty &&
                      sName != 'PR' &&
                      sName != 'Talent' &&
                      sName != 'Customer') {
                    if (sId != _currentUserId &&
                        sId != _currentPRId &&
                        sId != HiveStorageService.getProductId()) {
                      _displayContactName = sName;
                      break;
                    }
                  }
                }
              }

              _isLoadingMessages = false;
            });

            if (initialLoad) {
              for (final m in _messages) {
                if (m['localId'] != null) {
                  _knownMessageKeys.add(m['localId'].toString());
                }
                if (m['messageId'] != null) {
                  _knownMessageKeys.add(m['messageId'].toString());
                }
                if (m['timestamp'] != null) {
                  _knownMessageKeys.add(m['timestamp'].toString());
                }
              }
              _hasCompletedInitialLoad = true;
            }

            final bool hasNewChat = _messages.length > previousMessageCount ||
                (_messages.isNotEmpty &&
                    (_messages.last['messageId'] ??
                            _messages.last['timestamp']) !=
                        previousLastMessageId);

            // Scroll optimization: jump to bottom on initial load, only scroll if NEW chat arrived
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_scrollController.hasClients) {
                if (initialLoad) {
                  _scrollController
                      .jumpTo(_scrollController.position.maxScrollExtent);
                } else if (hasNewChat) {
                  _scrollController.animateTo(
                    _scrollController.position.maxScrollExtent,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  );
                }
              }
            });
          } else {
            setState(() {
              _messages = [];
              _isLoadingMessages = false;
            });
            if (initialLoad) _hasCompletedInitialLoad = true;
          }
        } else {
          setState(() {
            _messages = [];
            _isLoadingMessages = false;
          });
          if (initialLoad) _hasCompletedInitialLoad = true;
        }
      }
    } catch (e) {
      debugPrint('❌ [CHAT SCREEN] Error loading chat messages: $e');
      if (mounted) {
        setState(() {
          _messages = [];
          _isLoadingMessages = false;
        });
        if (initialLoad) _hasCompletedInitialLoad = true;
      }
    }
  }

  Map<String, dynamic> _mapApiMessageToUIMessage(
      Map<String, dynamic> apiMessage) {
    // Format timestamp
    String formattedTimestamp = 'Just now';
    DateTime? rawDateTime;
    if (apiMessage['timestamp'] != null) {
      try {
        rawDateTime = DateTime.parse(apiMessage['timestamp']);
        formattedTimestamp = _formatMessageTimestamp(rawDateTime);
      } catch (e) {
        formattedTimestamp = 'Just now';
      }
    }

    // Get sender type and name from API message (new fields)
    final messageSenderType = apiMessage['sender_type'] as String?;
    final messageSenderName = apiMessage['sender_name'] as String?;

    // Fallback: Determine sender type from ID fields if sender_type is not present
    final messagePRId = apiMessage['publicrelation_id'] as int?;
    final messageProductId = apiMessage['product_id'] as int?;
    final messageCustomerId = apiMessage['id'] as int?;

    // Determine the actual sender type
    String? actualSenderType = messageSenderType;
    if (actualSenderType == null) {
      if (messagePRId != null) {
        actualSenderType = 'pr';
      } else if (messageProductId != null) {
        actualSenderType = 'talent';
      } else if (messageCustomerId != null) {
        actualSenderType = 'customer';
      }
    }

    bool isSent = false;

    // Logic for 3-person chat:
    // - For Customer: Own messages on right (sent), Talent/PR messages on left (received)
    // - For Talent/PR: Their own messages + each other's messages appear on right (sent), Customer messages on left (received)
    if (_businessType == 'customer') {
      // Customer view: Own messages on right (sent), Talent/PR messages on left (received)
      if (actualSenderType == 'customer') {
        isSent = _currentUserId != null && messageCustomerId == _currentUserId;
      } else {
        // Messages from Talent or PR appear on left (received)
        isSent = false;
      }
    } else if (_businessType == 'talent') {
      // Talent view
      if (widget.isPrivateChat) {
        // Private PR–Talent chat:
        // - Own (talent) messages: right
        // - PR messages: left
        if (actualSenderType == 'talent') {
          final currentProductId = HiveStorageService.getProductId();
          isSent =
              currentProductId != null && messageProductId == currentProductId;
        } else if (actualSenderType == 'pr') {
          isSent = false;
        }
      } else {
        // Regular 3-person view:
        // - Own messages: sent (right)
        // - PR messages: sent (right) - same side (from any chat_type)
        // - Customer messages: received (left)
        if (actualSenderType == 'talent') {
          final currentProductId = HiveStorageService.getProductId();
          isSent =
              currentProductId != null && messageProductId == currentProductId;
        } else if (actualSenderType == 'pr') {
          // PR messages appear on same side as Talent (right) - from customer_pr or talent_pr
          isSent = true;
        } else if (actualSenderType == 'customer') {
          // Customer messages appear on left
          isSent = false;
        }
      }
    } else if (_businessType == 'pr') {
      // PR view
      if (widget.isPrivateChat) {
        // Private PR–Talent chat:
        // - Own (PR) messages: right
        // - Talent messages: left
        if (actualSenderType == 'pr') {
          isSent = _currentPRId != null && messagePRId == _currentPRId;
        } else if (actualSenderType == 'talent') {
          isSent = false;
        }
      } else {
        // Regular 3-person view:
        // - Own messages: sent (right)
        // - Talent messages: sent (right) - same side (from any chat_type)
        // - Customer messages: received (left)
        if (actualSenderType == 'pr') {
          isSent = _currentPRId != null && messagePRId == _currentPRId;
        } else if (actualSenderType == 'talent') {
          // Talent messages appear on same side as PR (right) - from customer_talent or talent_pr
          isSent = true;
        } else if (actualSenderType == 'customer') {
          // Customer messages appear on left
          isSent = false;
        }
      }
    }

    // Decide which profile image to show
    final senderImgFromApi = apiMessage['sender_image'] as String?;
    String profileImageToUse;

    if (senderImgFromApi != null && senderImgFromApi.isNotEmpty) {
      profileImageToUse = senderImgFromApi;
    } else {
      if (isSent) {
        // Determine if this message is from "ME" or my partner on the same side
        bool isReallyMe = false;
        if (actualSenderType == 'customer') {
          isReallyMe =
              _currentUserId != null && messageCustomerId == _currentUserId;
        } else if (actualSenderType == 'talent') {
          final currentProductId = HiveStorageService.getProductId();
          isReallyMe =
              currentProductId != null && messageProductId == currentProductId;
        } else if (actualSenderType == 'pr') {
          isReallyMe = _currentPRId != null && messagePRId == _currentPRId;
        }

        if (isReallyMe) {
          profileImageToUse =
              _currentUserImage ?? 'assets/images/placeholder.png';
        } else {
          // It's the partner (e.g. Talent in PR view) but image is null
          profileImageToUse = 'assets/images/placeholder.png';
        }
      } else {
        // Received side
        profileImageToUse =
            widget.contactImage ?? 'assets/images/placeholder.png';
      }
    }

    List<Map<String, dynamic>> attachmentsList = [];
    if (apiMessage['attachments'] is List) {
      attachmentsList = List<Map<String, dynamic>>.from(
        (apiMessage['attachments'] as List).whereType<Map>(),
      );
    }

    final String msgText =
        (apiMessage['message'] ?? apiMessage['text'] ?? '').toString();

    final bool isMsgSeen = apiMessage['seen'] == true ||
        apiMessage['is_seen'] == true ||
        apiMessage['read'] == true ||
        apiMessage['is_read'] == true ||
        apiMessage['status']?.toString().toLowerCase() == 'seen' ||
        apiMessage['status']?.toString().toLowerCase() == 'read';

    final String finalStatus = isMsgSeen
        ? 'seen'
        : (apiMessage['status']?.toString() ?? 'sent');

    return {
      'message': msgText,
      'timestamp': formattedTimestamp,
      'rawTimestamp': rawDateTime, // Added for date grouping
      'rawApiTimestamp': apiMessage['timestamp']?.toString(), // Exact API timestamp for deletion matching
      'isSent': isSent,
      'profileImage': profileImageToUse,
      'type': apiMessage['type'] ??
          (attachmentsList.isNotEmpty ? 'attachment' : 'text'),
      'imageUrl': apiMessage['image_url'],
      'attachments': attachmentsList,
      'messageId': apiMessage['message_id']?.toString(),
      'senderType': actualSenderType, // Add sender type for UI display
      'senderName': messageSenderName, // Add sender name for UI display
      'status': finalStatus,
      'isSeen': isMsgSeen,
    };
  }

  String _getGroupDateLabel(DateTime dateTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final messageDate = DateTime(dateTime.year, dateTime.month, dateTime.day);

    if (messageDate == today) {
      return 'Today';
    } else if (messageDate == yesterday) {
      return 'Yesterday';
    } else {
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
      return '${dateTime.day} ${months[dateTime.month - 1]} ${dateTime.year}';
    }
  }

  Widget _buildDateSeparator(String label, double screenWidth,
      {bool isTablet = false}) {
    final isTab = isTablet || MediaQuery.of(context).size.width > 600;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: isTab ? 16.0 : 20.h),
      child: Row(
        children: [
          Expanded(child: Divider(color: Colors.grey[800], thickness: 0.5)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: isTab ? 16.0 : 16.w),
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey[500],
                fontSize: isTab ? 13.0 : screenWidth * 0.035,
                fontWeight: FontWeight.w500,
              ),
              textScaler: const TextScaler.linear(1.0),
            ),
          ),
          Expanded(child: Divider(color: Colors.grey[800], thickness: 0.5)),
        ],
      ),
    );
  }

  static const String _kSystemPrAddedPrefix = '[SYSTEM_PR_ADDED]';
  static const String _kSystemPrRemovedPrefix = '[SYSTEM_PR_REMOVED]';

  bool _isPrSystemMessage(String text) {
    final trimmed = text.trim();
    return trimmed.startsWith(_kSystemPrAddedPrefix) ||
        trimmed.startsWith(_kSystemPrRemovedPrefix);
  }

  Widget _buildPrSystemLabel(
    String rawText,
    String timestamp,
    double screenWidth, {
    bool isTablet = false,
  }) {
    final trimmed = rawText.trim();
    final bool isAdded = trimmed.startsWith(_kSystemPrAddedPrefix);
    final String labelText = isAdded
        ? trimmed.substring(_kSystemPrAddedPrefix.length).trim()
        : trimmed.substring(_kSystemPrRemovedPrefix.length).trim();

    final Color accentColor =
        isAdded ? const Color(0xFF22C55E) : const Color(0xFFEF4444);

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: isTablet ? 10.0 : 10.h,
        horizontal: isTablet ? 20.0 : 12.w,
      ),
      child: Center(
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isTablet ? 14.0 : 12.w,
            vertical: isTablet ? 7.0 : 6.h,
          ),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isAdded
                    ? Icons.person_add_alt_1_rounded
                    : Icons.person_remove_rounded,
                color: accentColor,
                size: isTablet ? 16.0 : 15.0,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  labelText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontSize: isTablet ? 13.0 : 12.0,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
              ),
              if (timestamp.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  timestamp,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: isTablet ? 11.0 : 10.0,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatMessageTimestamp(DateTime dateTime) {
    final hour = dateTime.hour;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'pm' : 'am';
    final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    return '$displayHour.$minute $period';
  }

  bool _isSameSender(Map<String, dynamic> m1, Map<String, dynamic> m2) {
    // Never cluster system PR add/remove banners with regular chat bubbles
    if (_isPrSystemMessage((m1['message'] ?? '').toString()) ||
        _isPrSystemMessage((m2['message'] ?? '').toString())) {
      return false;
    }

    // 1. Must have same sent direction
    final bool isSent1 = m1['isSent'] == true;
    final bool isSent2 = m2['isSent'] == true;
    if (isSent1 != isSent2) return false;

    // 2. Compare senderType if both have it
    final sType1 = m1['senderType']?.toString().trim().toLowerCase();
    final sType2 = m2['senderType']?.toString().trim().toLowerCase();
    if (sType1 != null &&
        sType2 != null &&
        sType1.isNotEmpty &&
        sType2.isNotEmpty &&
        sType1 != 'null' &&
        sType2 != 'null') {
      if (sType1 != sType2) return false;
    }

    // 3. Compare senderName if both have it
    final sName1 = m1['senderName']?.toString().trim().toLowerCase();
    final sName2 = m2['senderName']?.toString().trim().toLowerCase();
    if (sName1 != null &&
        sName2 != null &&
        sName1.isNotEmpty &&
        sName2.isNotEmpty &&
        sName1 != 'null' &&
        sName2 != 'null') {
      if (sName1 != sName2) return false;
    }

    // 4. Compare profile image for received messages if senderName is absent
    if (!isSent1) {
      final pImg1 = m1['profileImage']?.toString().trim();
      final pImg2 = m2['profileImage']?.toString().trim();
      if (pImg1 != null &&
          pImg2 != null &&
          pImg1.isNotEmpty &&
          pImg2.isNotEmpty &&
          pImg1 != 'null' &&
          pImg2 != 'null' &&
          pImg1 != pImg2) {
        return false;
      }
    }

    return true;
  }

  Future<void> _sendMessage({bool sendPushNotification = true}) async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;

    // Clear input immediately for better UX
    _messageController.clear();

    final localId = 'temp_${DateTime.now().microsecondsSinceEpoch}';

    // Add message to UI optimistically
    final optimisticMessage = {
      'localId': localId,
      'message': message,
      'timestamp': _formatMessageTimestamp(DateTime.now()),
      'rawTimestamp': DateTime.now(),
      'isSent': true,
      'isSending': true,
      'isFailed': false,
      'status': 'sending',
      'profileImage':
          HiveStorageService.getProfileImage() ?? 'assets/images/profile.png',
      'type': 'text',
      'messageId': localId,
      'senderType': _businessType,
      'senderName': _currentUserName,
    };

    setState(() {
      _messages.add(optimisticMessage);
    });

    // Scroll to bottom
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });

    // Send message via API based on business type
    try {
      debugPrint('========================================');
      debugPrint('🌐 [CHAT SCREEN] SEND TEXT MESSAGE - REQUEST:');
      debugPrint('Order ID: ${widget.orderId}');
      debugPrint('Sender: $_businessType (Name: $_currentUserName, UserID: $_currentUserId, PRID: $_currentPRId)');
      debugPrint('Chat Type: $_chatType / ${widget.chatType}');
      debugPrint('Is Private: ${widget.isPrivateChat}');
      debugPrint('Message: "$message"');
      debugPrint('========================================');

      http.Response? response;

      if (_businessType == 'pr' && _currentPRId != null) {
        response = await _chatServices.sendPRChatMessage(
          orderId: widget.orderId,
          message: message,
          prId: _currentPRId!,
          prName: _currentUserName ?? 'PR',
          chatType:
              widget.isPrivateChat ? 'talent_pr' : (_chatType ?? 'customer_pr'),
          isPrivateChat: widget.isPrivateChat,
          senderImage: _currentUserImage,
        );
      } else if (_businessType == 'talent') {
        final talentId = HiveStorageService.getProductId();
        if (talentId != null) {
          response = await _chatServices.sendTalentChatMessage(
            orderId: widget.orderId,
            message: message,
            talentId: talentId,
            talentName: _currentUserName ?? 'Talent',
            chatType: widget.isPrivateChat
                ? 'talent_pr'
                : (_chatType ?? 'customer_talent'),
            isPrivateChat: widget.isPrivateChat,
            senderImage: _currentUserImage,
          );
        }
      } else if (_businessType == 'customer' && _currentUserId != null) {
        // Customer sends to both Talent and PR - use customer_talent as default
        response = await _chatServices.sendCustomerChatMessage(
          orderId: widget.orderId,
          message: message,
          customerId: _currentUserId!,
          customerName: _currentUserName ?? 'Customer',
          chatType:
              'customer_talent',
          senderImage: _currentUserImage,
        );
      }

      debugPrint('========================================');
      debugPrint('📥 [CHAT SCREEN] SEND TEXT MESSAGE - RESPONSE:');
      debugPrint('Order ID: ${widget.orderId}');
      debugPrint('Status Code: ${response?.statusCode}');
      debugPrint('Body: ${response?.body}');
      debugPrint('========================================');

      if (response != null) {
        if (response.statusCode == 200 || response.statusCode == 201) {
          if (mounted) {
            setState(() {
              optimisticMessage['isSending'] = false;
              optimisticMessage['status'] = 'sent';
            });
          }

          if (sendPushNotification) {
            _triggerPushNotification(message);
          }

          // Refresh messages to get the latest from API without showing shimmer
          await _loadChatMessages(initialLoad: false);
        } else {
          throw Exception('Failed to send message: ${response.statusCode}');
        }
      }
    } catch (e) {
      debugPrint('❌ [CHAT SCREEN] Error sending message: $e');

      // Preserve the message and mark as failed
      if (mounted) {
        setState(() {
          optimisticMessage['isSending'] = false;
          optimisticMessage['isFailed'] = true;
          optimisticMessage['status'] = 'error';
        });
      }
    }
  }

  void _triggerPushNotification(String messageText) {
    try {
      final order = _fetchedOrderData ?? widget.orderData;
      final String eventName = (order?['user_event_name'] ??
              widget.orderData?['user_event_name'] ??
              'Chat Message')
          .toString();
      final int? prId =
          _resolveAssignedPrId(_fetchedOrderData) ??
              _resolveAssignedPrId(widget.orderData);
      final dynamic rawCustomerId =
          order?['customer_id'] ?? widget.orderData?['customer_id'];
      final int? customerId = rawCustomerId != null
          ? int.tryParse(rawCustomerId.toString())
          : null;
      final dynamic rawTalentId = order?['product_id'] ??
          order?['talent_id'] ??
          widget.orderData?['product_id'] ??
          widget.orderData?['talent_id'];
      final int? orderTalentId = rawTalentId != null
          ? int.tryParse(rawTalentId.toString())
          : null;
      final String timestamp = DateTime.now().toIso8601String();
      final orderForms =
          _fetchedOrderData?['forms'] ?? widget.orderData?['forms'];
      final orderFormMap =
          (orderForms is List && orderForms.isNotEmpty && orderForms.first is Map)
              ? Map<String, dynamic>.from(orderForms.first as Map)
              : (orderForms is Map
                  ? Map<String, dynamic>.from(orderForms)
                  : null);
      final bool isTwoWayPrOrder = (customerId != null &&
              prId != null &&
              customerId.toString() == prId.toString()) ||
          orderFormMap?['created_by_pr'] == true ||
          orderFormMap?['is_two_way_communication'] == true;

      debugPrint(
        '🔔 [CHAT NOTIF] businessType=$_businessType, isPrivate=${widget.isPrivateChat}, '
        'isTwoWayPr=$isTwoWayPrOrder, prId=$prId, customerId=$customerId, '
        'talentId=$orderTalentId, orderId=${widget.orderId}',
      );

      if (_businessType == 'talent') {
        if (widget.isPrivateChat) {
          if (prId != null) {
            TalentChatNotificationService.sendNotificationToPR(
              prId: prId,
              message: messageText,
              timestamp: timestamp,
              orderId: widget.orderId,
              eventName: eventName,
              senderName: (_currentUserName != null &&
                      _currentUserName!.isNotEmpty)
                  ? _currentUserName!
                  : 'Talent',
              senderImage: _currentUserImage ?? '',
            );
          }
        } else if (isTwoWayPrOrder) {
          // 2-way communication: notify the PR/Customer once
          if (customerId != null) {
            TalentChatNotificationService.sendNotificationToCustomer(
              customerId: customerId,
              message: messageText,
              timestamp: timestamp,
              orderId: widget.orderId,
              eventName: eventName,
              senderName: (_currentUserName != null &&
                      _currentUserName!.isNotEmpty)
                  ? _currentUserName!
                  : 'Talent',
              senderImage: _currentUserImage ?? '',
            );
          } else if (prId != null) {
            TalentChatNotificationService.sendNotificationToPR(
              prId: prId,
              message: messageText,
              timestamp: timestamp,
              orderId: widget.orderId,
              eventName: eventName,
              senderName: (_currentUserName != null &&
                      _currentUserName!.isNotEmpty)
                  ? _currentUserName!
                  : 'Talent',
              senderImage: _currentUserImage ?? '',
            );
          }
        } else {
          if (prId != null && customerId != null) {
            TalentChatNotificationService.sendGroupNotificationToPR(
              prId: prId,
              customerId: customerId,
              message: messageText,
              timestamp: timestamp,
              orderId: widget.orderId,
              eventName: eventName,
              senderName: (_currentUserName != null &&
                      _currentUserName!.isNotEmpty)
                  ? _currentUserName!
                  : 'Talent',
              senderImage: _currentUserImage ?? '',
            );
          } else if (customerId != null) {
            TalentChatNotificationService.sendNotificationToCustomer(
              customerId: customerId,
              message: messageText,
              timestamp: timestamp,
              orderId: widget.orderId,
              eventName: eventName,
              senderName: (_currentUserName != null &&
                      _currentUserName!.isNotEmpty)
                  ? _currentUserName!
                  : 'Talent',
              senderImage: _currentUserImage ?? '',
            );
          } else if (prId != null) {
            TalentChatNotificationService.sendNotificationToPR(
              prId: prId,
              message: messageText,
              timestamp: timestamp,
              orderId: widget.orderId,
              eventName: eventName,
              senderName: (_currentUserName != null &&
                      _currentUserName!.isNotEmpty)
                  ? _currentUserName!
                  : 'Talent',
              senderImage: _currentUserImage ?? '',
            );
          }
        }
      } else if (_businessType == 'pr') {
        if (widget.isPrivateChat || isTwoWayPrOrder) {
          if (orderTalentId != null) {
            PRNotificationService.sendNotificationToTalent(
              talentId: orderTalentId,
              message: messageText,
              timestamp: timestamp,
              orderId: widget.orderId,
              eventName: eventName,
              senderName: (_currentUserName != null &&
                      _currentUserName!.isNotEmpty)
                  ? _currentUserName!
                  : 'PR',
              senderImage: _currentUserImage ?? '',
            );
          }
        } else {
          if (orderTalentId != null && customerId != null) {
            final String senderNameForNotification =
                (_currentUserName != null && _currentUserName!.isNotEmpty)
                    ? _currentUserName!
                    : 'PR';

            PRNotificationService.sendGroupNotificationToTalent(
              talentId: orderTalentId,
              customerId: customerId,
              message: messageText,
              timestamp: timestamp,
              orderId: widget.orderId,
              eventName: eventName,
              senderName: senderNameForNotification,
              senderImage: _currentUserImage ?? '',
            );
          } else if (customerId != null) {
            final String talentSenderName =
                (_fetchedOrderData?['talent_name']?.toString() ?? '')
                        .isNotEmpty
                    ? _fetchedOrderData!['talent_name'].toString()
                    : 'Talent';

            PRNotificationService.sendNotificationToCustomer(
              customerId: customerId,
              message: messageText,
              timestamp: timestamp,
              orderId: widget.orderId,
              eventName: eventName,
              senderName: talentSenderName,
              senderImage: _currentUserImage ?? '',
            );
          }
        }
      } else if (_businessType == 'customer') {
        if (prId != null && !isTwoWayPrOrder) {
          if (orderTalentId != null) {
            CustomerNotificationService.sendNotificationToCustomer(
              talentID: orderTalentId,
              prId: prId,
              message: messageText,
              timestamp: timestamp,
              orderId: widget.orderId,
              eventName: eventName,
              senderName: (_currentUserName != null &&
                      _currentUserName!.isNotEmpty)
                  ? _currentUserName!
                  : 'Customer',
              senderImage: _currentUserImage ?? '',
            );
          }
        } else {
          if (orderTalentId != null) {
            CustomerNotificationService
                .sendIndividualNotificationToTalent(
              talentID: orderTalentId,
              message: messageText,
              timestamp: timestamp,
              orderId: widget.orderId,
              eventName: eventName,
              senderName: (_currentUserName != null &&
                      _currentUserName!.isNotEmpty)
                  ? _currentUserName!
                  : 'Customer',
              senderImage: _currentUserImage ?? '',
            );
          }
        }
      }
    } catch (e) {
      debugPrint('❌ [CHAT SCREEN] Error sending push notification: $e');
    }
  }

  List<ChatAttachment> _extractAttachments(dynamic attachments) {
    final List<ChatAttachment> result = [];
    if (attachments == null) return result;
    if (attachments is List) {
      for (final item in attachments) {
        if (item is ChatAttachment) {
          result.add(item);
        } else if (item is Map<String, dynamic>) {
          result.add(ChatAttachment.fromJson(item));
        } else if (item is Map) {
          result.add(
            ChatAttachment.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    return result;
  }

  void _handleAudioCompleted(int messageIndex, String currentAttachmentId) {
    if (!mounted) return;

    // 1. If the current message has another audio attachment after currentAttachmentId, play it
    if (messageIndex >= 0 && messageIndex < _messages.length) {
      final currentMsg = _messages[messageIndex];
      final currentAttachments =
          _extractAttachments(currentMsg['attachments']);
      final currentAudios = currentAttachments.where((a) => a.isAudio).toList();
      final currentPos = currentAudios.indexWhere(
        (a) => a.id == currentAttachmentId || a.url == currentAttachmentId,
      );
      if (currentPos != -1 && currentPos + 1 < currentAudios.length) {
        final nextAudioInSameMsg = currentAudios[currentPos + 1];
        ChatAudioController.instance.play(
          nextAudioInSameMsg,
          messageIndex: messageIndex,
        );
        return;
      }
    }

    // 2. Check the immediately next message (messageIndex + 1)
    final nextMessageIndex = messageIndex + 1;
    if (nextMessageIndex < _messages.length) {
      final nextMsg = _messages[nextMessageIndex];
      final nextAttachments = _extractAttachments(nextMsg['attachments']);
      final nextAudios = nextAttachments.where((a) => a.isAudio).toList();
      if (nextAudios.isNotEmpty) {
        // The next message IS an audio message! Play it automatically!
        final nextAudio = nextAudios.first;
        ChatAudioController.instance.play(
          nextAudio,
          messageIndex: nextMessageIndex,
        );
        return;
      }
    }

    // 3. The next message is NOT an audio message (text, photo, doc, or end of chat) -> Stop!
    ChatAudioController.instance.stop();
  }

  Future<void> _handleMicPress() async {
    FocusScope.of(context).unfocus();
    ChatAudioController.instance.stop();
    final status = await Permission.microphone.status;
    if (status.isGranted) {
      if (!mounted) return;
      setState(() {
        _isRecordingVoice = true;
      });
    } else {
      final req = await Permission.microphone.request();
      if (req.isGranted) {
        if (!mounted) return;
        setState(() {
          _isRecordingVoice = true;
        });
      } else if (req.isPermanentlyDenied) {
        if (!mounted) return;
        AppMessenger.showSnackBar(
          context,
          SnackBar(
            content: const Text(
                'Microphone permission is required to record voice notes.'),
            action: SnackBarAction(
              label: 'Settings',
              textColor: Colors.amber,
              onPressed: () => openAppSettings(),
            ),
          ),
        );
      } else {
        if (!mounted) return;
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text(
                'Microphone permission is required to record voice notes.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _sendVoiceNote(File audioFile, {Duration? voiceDuration}) async {
    await _sendAttachments([audioFile], voiceDuration: voiceDuration);
  }

  Future<void> _sendAttachments(List<File> files,
      {Duration? voiceDuration}) async {
    if (files.isEmpty) return;

    final localId = 'temp_${DateTime.now().microsecondsSinceEpoch}';

    // Create optimistic ChatAttachment representations pointing to the local files
    final optimisticAttachments = files.map((file) {
      final ext = file.path.split('.').last.toLowerCase();
      String contentType = 'application/octet-stream';
      if (['jpg', 'jpeg', 'png', 'webp', 'gif'].contains(ext)) {
        contentType = 'image/$ext';
      } else if (['mp3', 'm4a', 'wav', 'aac', 'ogg'].contains(ext)) {
        contentType = 'audio/$ext';
      } else if (ext == 'pdf') {
        contentType = 'application/pdf';
      }

      final attId =
          'local_${DateTime.now().millisecondsSinceEpoch}_${file.path.split(Platform.pathSeparator).last}';
      if (voiceDuration != null) {
        ChatAudioPlayerWidget.cacheDuration(attId, voiceDuration);
      }

      return ChatAttachment(
        id: attId,
        chatId: widget.orderId.toString(),
        filename: file.path.split(Platform.pathSeparator).last,
        contentType: contentType,
        size: file.existsSync() ? file.lengthSync() : 0,
        url: file.path,
      );
    }).toList();

    final optimisticPayload =
        optimisticAttachments.map((a) => a.toJson()).toList();

    final optimisticMessage = {
      'localId': localId,
      'message': '',
      'timestamp': _formatMessageTimestamp(DateTime.now()),
      'rawTimestamp': DateTime.now(),
      'isSent': true,
      'isSending': true,
      'isFailed': false,
      'status': 'sending',
      'profileImage': _currentUserImage ??
          HiveStorageService.getProfileImage() ??
          'assets/images/profile.png',
      'type': 'attachment',
      'attachments': optimisticPayload,
      'messageId': localId,
      'senderType': _businessType,
      'senderName': _currentUserName,
    };

    setState(() {
      _messages.add(optimisticMessage);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });

    try {
      debugPrint('========================================');
      debugPrint('🌐 [CHAT SCREEN] SEND ATTACHMENTS - UPLOADING:');
      debugPrint('Order ID: ${widget.orderId}');
      debugPrint('Files Count: ${files.length}');
      for (int i = 0; i < files.length; i++) {
        debugPrint('  File $i: ${files[i].path} (${files[i].existsSync() ? files[i].lengthSync() : 0} bytes)');
      }
      debugPrint('========================================');

      final uploadedAttachments =
          await ChatAttachmentService.uploadAttachments(
        chatId: widget.orderId.toString(),
        files: files,
      );

      debugPrint('========================================');
      debugPrint('📥 [CHAT SCREEN] ATTACHMENTS UPLOADED:');
      debugPrint('Uploaded Count: ${uploadedAttachments.length}');
      for (final a in uploadedAttachments) {
        debugPrint('  Attachment ID: ${a.id}, URL: ${a.url}, File: ${a.filename}');
      }
      debugPrint('========================================');

      if (uploadedAttachments.isEmpty) {
        throw Exception('Failed to upload attachments');
      }

      // If voice note, cache duration for uploaded attachment IDs
      if (voiceDuration != null) {
        for (final att in uploadedAttachments) {
          ChatAudioPlayerWidget.cacheDuration(att.id, voiceDuration);
        }
      }

      final uploadedPayload =
          uploadedAttachments.map((a) => a.toJson()).toList();

      debugPrint('========================================');
      debugPrint('🌐 [CHAT SCREEN] SEND ATTACHMENT MESSAGE - REQUEST:');
      debugPrint('Order ID: ${widget.orderId}');
      debugPrint('Sender: $_businessType (Name: $_currentUserName, UserID: $_currentUserId)');
      debugPrint('Chat Type: $_chatType / ${widget.chatType}');
      debugPrint('Attachments Count: ${uploadedPayload.length}');
      debugPrint('========================================');

      http.Response? response;

      if (_businessType == 'pr' && _currentPRId != null) {
        response = await _chatServices.sendPRChatMessage(
          orderId: widget.orderId,
          message: '',
          prId: _currentPRId!,
          prName: _currentUserName ?? 'PR',
          chatType:
              widget.isPrivateChat ? 'talent_pr' : (_chatType ?? 'customer_pr'),
          isPrivateChat: widget.isPrivateChat,
          senderImage: _currentUserImage,
          attachments: uploadedPayload,
        );
      } else if (_businessType == 'talent') {
        final talentId = HiveStorageService.getProductId();
        if (talentId != null) {
          response = await _chatServices.sendTalentChatMessage(
            orderId: widget.orderId,
            message: '',
            talentId: talentId,
            talentName: _currentUserName ?? 'Talent',
            chatType: widget.isPrivateChat
                ? 'talent_pr'
                : (_chatType ?? 'customer_talent'),
            isPrivateChat: widget.isPrivateChat,
            senderImage: _currentUserImage,
            attachments: uploadedPayload,
          );
        }
      } else if (_businessType == 'customer' && _currentUserId != null) {
        response = await _chatServices.sendCustomerChatMessage(
          orderId: widget.orderId,
          message: '',
          customerId: _currentUserId!,
          customerName: _currentUserName ?? 'Customer',
          chatType: 'customer_talent',
          senderImage: _currentUserImage,
          attachments: uploadedPayload,
        );
      }

      debugPrint('========================================');
      debugPrint('📥 [CHAT SCREEN] SEND ATTACHMENT MESSAGE - RESPONSE:');
      debugPrint('Status Code: ${response?.statusCode}');
      debugPrint('Body: ${response?.body}');
      debugPrint('========================================');

      if (response != null &&
          (response.statusCode == 200 || response.statusCode == 201)) {
        if (mounted) {
          setState(() {
            optimisticMessage['isSending'] = false;
            optimisticMessage['status'] = 'sent';
            optimisticMessage['attachments'] = uploadedPayload;
          });
        }
        final notifMessage = files.any(
                (f) => f.path.endsWith('.m4a') || f.path.endsWith('.mp3'))
            ? 'Sent a voice note'
            : (files.any(
                    (f) => f.path.endsWith('.jpg') || f.path.endsWith('.png'))
                ? 'Sent a photo'
                : 'Sent an attachment');
        _triggerPushNotification(notifMessage);
        await _loadChatMessages(initialLoad: false);
      } else {
        throw Exception('Failed to send attachment message');
      }
    } catch (e) {
      debugPrint('❌ [CHAT SCREEN] Error sending attachments: $e');
      if (mounted) {
        setState(() {
          optimisticMessage['isSending'] = false;
          optimisticMessage['isFailed'] = true;
          optimisticMessage['status'] = 'error';
        });
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;

    // Listen for chat refreshes from Riverpod
    ref.listen(chatRefreshProvider, (previous, next) {
      if (next == widget.orderId) {
        print("🔄 Refreshing chat for order ${widget.orderId}");
        _loadChatMessages(initialLoad: false);
        _fetchOrderDetails();
        // Clear the refresh request once handled
        Future.microtask(() {
          ref.read(chatRefreshProvider.notifier).state = null;
        });
      }
    });

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          top: true,
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isTablet ? 760.0 : double.infinity,
              ),
              child: Column(
                children: [
                  // Header
                  if (_isSelectionMode)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isTablet ? 16.0 : screenWidth * 0.04,
                        vertical: isTablet ? 12.0 : screenHeight * 0.012,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E22),
                        border: Border(
                          bottom:
                              BorderSide(color: Colors.white.withOpacity(0.08)),
                        ),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.close_rounded,
                                color: Colors.white),
                            onPressed: _exitSelectionMode,
                            tooltip: 'Cancel',
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${_selectedMessageIndices.length} selected',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isTablet ? 16.0 : screenWidth * 0.045,
                                fontWeight: FontWeight.w600,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                          ),
                          if (_selectedMessageIndices.length == 1) ...[
                            Builder(
                              builder: (context) {
                                final singleIndex =
                                    _selectedMessageIndices.first;
                                final singleMsg = _messages[singleIndex];
                                final text = (singleMsg['message'] ?? '')
                                    .toString()
                                    .trim();
                                if (text.isEmpty)
                                  return const SizedBox.shrink();
                                return IconButton(
                                  icon: const Icon(Icons.copy_rounded,
                                      color: Colors.white70),
                                  tooltip: 'Copy',
                                  onPressed: () {
                                    Clipboard.setData(
                                        ClipboardData(text: text));
                                    _exitSelectionMode();
                                    AppMessenger.showSnackBar(
                                      context,
                                      const SnackBar(
                                        content:
                                            Text('Message copied to clipboard'),
                                        duration: Duration(seconds: 2),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          ],
                          IconButton(
                            icon: Icon(
                              _selectedMessageIndices.length ==
                                          _messages.length &&
                                      _messages.isNotEmpty
                                  ? Icons.deselect_rounded
                                  : Icons.select_all_rounded,
                              color: const Color(0xFFAC8E3F),
                            ),
                            onPressed: _toggleSelectAll,
                            tooltip: _selectedMessageIndices.length ==
                                    _messages.length
                                ? 'Deselect All'
                                : 'Select All',
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.redAccent,
                            ),
                            onPressed: _selectedMessageIndices.isNotEmpty
                                ? _confirmDeleteSelected
                                : null,
                            tooltip: 'Delete selected',
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isTablet ? 16.0 : screenWidth * 0.04,
                        vertical: isTablet ? 12.0 : screenHeight * 0.015,
                      ),
                      child: Row(
                        children: [
                          AppBarCircularBackLeading(
                            onTap: () => Navigator.pop(context),
                            leftInset: 0,
                          ),
                          SizedBox(width: isTablet ? 14.0 : screenWidth * 0.04),
                          // Contact profile image
                          ProfileImageWidget(
                            imageUrl: widget.contactImage ?? '',
                            assetPath: 'assets/images/profile.png',
                            size: isTablet ? 44.0 : screenWidth * 0.12,
                          ),
                          SizedBox(width: isTablet ? 12.0 : screenWidth * 0.03),
                          // Contact name & live PR Assigned badge (Customer flow)
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _displayContactName,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize:
                                        isTablet ? 18.0 : screenWidth * 0.05,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                                if (_businessType == 'customer' &&
                                    !widget.isPrivateChat &&
                                    _isPrAllowedInCustomerChat) ...[
                                  const SizedBox(height: 3),
                                  Builder(
                                    builder: (_) {
                                      final prName = _resolveAssignedPrName(
                                        _fetchedOrderData ?? widget.orderData,
                                      );
                                      final badgeLabel = prName.isNotEmpty
                                          ? 'PR Assigned • $prName'
                                          : 'PR Assigned';
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFAC8E3F)
                                              .withValues(alpha: 0.18),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: const Color(0xFFAC8E3F)
                                                .withValues(alpha: 0.55),
                                            width: 0.9,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.support_agent_rounded,
                                              color: Color(0xFFD9B65B),
                                              size: 12,
                                            ),
                                            const SizedBox(width: 4),
                                            Flexible(
                                              child: Text(
                                                badgeLabel,
                                                style: TextStyle(
                                                  color:
                                                      const Color(0xFFF3D78B),
                                                  fontSize: isTablet
                                                      ? 11.5
                                                      : 10.5.sp,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textScaler:
                                                    const TextScaler.linear(
                                                        1.0),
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
                          ),
                        ],
                      ),
                    ),
                  // Sticky compact Event & Payment Card (always visible at top)
                  _buildEventCard(screenWidth, screenHeight,
                      isTablet: isTablet),
                  // Messages area (chat container stays full height & visible;
                  // address sheet slides up stuck right on top of the chat input box)
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Container(
                            decoration: const BoxDecoration(
                              color: AppColors.homeGradientBottom,
                            ),
                            child: _isLoadingMessages
                          ? _buildMessagesShimmer(screenWidth, screenHeight,
                              isTablet: isTablet)
                          : _messages.isEmpty
                              ? _buildEmptyState(screenWidth, screenHeight,
                                  isTablet: isTablet)
                              : ListView.builder(
                                  controller: _scrollController,
                                  padding: EdgeInsets.symmetric(
                                    horizontal:
                                        isTablet ? 16.0 : screenWidth * 0.04,
                                    vertical:
                                        isTablet ? 12.0 : screenWidth * 0.04,
                                  ),
                                  itemCount: _messages.length,
                              itemBuilder: (context, index) {
                                final message = _messages[index];
                                final isSelected =
                                    _selectedMessageIndices.contains(index);
                                final isDeleting =
                                    _deletingMessageIndices.contains(index);

                                // Date grouping logic
                                final DateTime? currentRawDate =
                                    message['rawTimestamp'];
                                bool showDateLabel = false;
                                String dateLabel = "";

                                if (index == 0) {
                                  showDateLabel = true;
                                } else {
                                  final previousMessage = _messages[index - 1];
                                  final DateTime? previousRawDate =
                                      previousMessage['rawTimestamp'];
                                  if (currentRawDate != null &&
                                      previousRawDate != null) {
                                    if (currentRawDate.year !=
                                            previousRawDate.year ||
                                        currentRawDate.month !=
                                            previousRawDate.month ||
                                        currentRawDate.day !=
                                            previousRawDate.day) {
                                      showDateLabel = true;
                                    }
                                  }
                                }

                                if (showDateLabel && currentRawDate != null) {
                                  dateLabel =
                                      _getGroupDateLabel(currentRawDate);
                                }

                                final String msgKey = (message['localId'] ??
                                        message['messageId'] ??
                                        message['timestamp'] ??
                                        index)
                                    .toString();
                                final bool isNew = _hasCompletedInitialLoad &&
                                    !_knownMessageKeys.contains(msgKey);
                                if (isNew) {
                                  _knownMessageKeys.add(msgKey);
                                }

                                // Cluster calculation for clean grouping:
                                // 1. Sender name only on first message of consecutive sequence
                                bool isFirstInSenderCluster = true;
                                if (index > 0 && !showDateLabel) {
                                  final prevMessage = _messages[index - 1];
                                  if (_isSameSender(prevMessage, message)) {
                                    isFirstInSenderCluster = false;
                                  }
                                }

                                // 2. Timestamp & avatar on last message of same-time/same-sender cluster
                                bool isLastInSenderTimeCluster = true;
                                bool isLastInSenderCluster = true;

                                if (index < _messages.length - 1) {
                                  final nextMessage = _messages[index + 1];
                                  final DateTime? nextRawDate =
                                      nextMessage['rawTimestamp'];

                                  bool nextHasDateLabel = false;
                                  if (currentRawDate != null &&
                                      nextRawDate != null) {
                                    if (nextRawDate.year !=
                                            currentRawDate.year ||
                                        nextRawDate.month !=
                                            currentRawDate.month ||
                                        nextRawDate.day !=
                                            currentRawDate.day) {
                                      nextHasDateLabel = true;
                                    }
                                  }

                                  if (!nextHasDateLabel &&
                                      _isSameSender(message, nextMessage)) {
                                    isLastInSenderCluster = false;

                                    final currentTs = (message['timestamp'] ?? '')
                                        .toString()
                                        .trim();
                                    final nextTs = (nextMessage['timestamp'] ?? '')
                                        .toString()
                                        .trim();

                                    final bool isSameTime;
                                    if (currentRawDate != null &&
                                        nextRawDate != null) {
                                      isSameTime = currentRawDate.year ==
                                              nextRawDate.year &&
                                          currentRawDate.month ==
                                              nextRawDate.month &&
                                          currentRawDate.day ==
                                              nextRawDate.day &&
                                          currentRawDate.hour ==
                                              nextRawDate.hour &&
                                          currentRawDate.minute ==
                                              nextRawDate.minute;
                                    } else {
                                      isSameTime = currentTs.isNotEmpty &&
                                          currentTs == nextTs;
                                    }

                                    final bool isPendingOrFailed =
                                        message['isSending'] == true ||
                                            message['isFailed'] == true;

                                    if (isSameTime && !isPendingOrFailed) {
                                      isLastInSenderTimeCluster = false;
                                    }
                                  }
                                }

                                return AnimatedSize(
                                  key: ValueKey(
                                      'anim_${message['localId']?.toString() ?? message['messageId']?.toString() ?? index.toString()}'),
                                  duration: const Duration(milliseconds: 280),
                                  curve: Curves.easeInOutCubic,
                                  child: AnimatedOpacity(
                                    duration:
                                        const Duration(milliseconds: 220),
                                    curve: Curves.easeOut,
                                    opacity: isDeleting ? 0.0 : 1.0,
                                    child: isDeleting
                                        ? const SizedBox(
                                            width: double.infinity, height: 0)
                                        : Column(
                                            key: ValueKey(
                                                'col_${message['localId']?.toString() ?? message['messageId']?.toString() ?? index.toString()}'),
                                            children: [
                                              if (showDateLabel)
                                                _buildDateSeparator(
                                                    dateLabel, screenWidth),
                                              if (_isPrSystemMessage(
                                                  (message['message'] ?? '')
                                                      .toString()))
                                                _buildPrSystemLabel(
                                                  (message['message'] ?? '')
                                                      .toString(),
                                                  (message['timestamp'] ?? '')
                                                      .toString(),
                                                  screenWidth,
                                                  isTablet: isTablet,
                                                )
                                              else
                                                _ChatBubbleAnimation(
                                                  key: ValueKey(
                                                      'bubble_anim_$msgKey'),
                                                  isSent:
                                                      message['isSent'] == true,
                                                  animate: isNew,
                                                  child: _buildMessageBubble(
                                                    messageIndex: index,
                                                    isSelected: isSelected,
                                                    message:
                                                        message['message'] ??
                                                            '',
                                                    timestamp:
                                                        message['timestamp'] ??
                                                            'Just now',
                                                    isSent:
                                                        message['isSent'] ==
                                                            true,
                                                    isSending:
                                                        message['isSending'] ==
                                                            true,
                                                    isFailed:
                                                        message['isFailed'] ==
                                                            true,
                                                    status: message['status']
                                                        as String?,
                                                    profileImage: message[
                                                            'profileImage'] ??
                                                        'assets/images/profile.png',
                                                    messageType:
                                                        message['type'] ??
                                                            'text',
                                                    imageUrl:
                                                        message['imageUrl'],
                                                    senderType:
                                                        message['senderType'],
                                                    senderName:
                                                        message['senderName'],
                                                    attachments:
                                                        message['attachments'],
                                                    screenWidth: screenWidth,
                                                    screenHeight: screenHeight,
                                                    isTablet: isTablet,
                                                    showSenderName:
                                                        isFirstInSenderCluster,
                                                    showTimestamp:
                                                        isLastInSenderTimeCluster,
                                                    isLastInCluster:
                                                        isLastInSenderCluster,
                                                  ),
                                                ),
                                            ],
                                          ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: _buildStickyAddressSheet(
                            screenWidth,
                            isTablet: isTablet,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Message input area
                  if (!_isSelectionMode)
                    Builder(
                      builder: (_) {
                        final bool isPrCustomerChatDisabled =
                            _businessType == 'pr' &&
                                !widget.isPrivateChat &&
                                _fetchedOrderData != null &&
                                _fetchedOrderData!['allow_pr_chat'] != true;

                        if (isPrCustomerChatDisabled) {
                          return Container(
                            width: double.infinity,
                            padding: EdgeInsets.fromLTRB(
                              isTablet ? 18.0 : screenWidth * 0.04,
                              14,
                              isTablet ? 18.0 : screenWidth * 0.04,
                              isTablet ? 20.0 : 24.h,
                            ),
                            decoration: const BoxDecoration(
                              color: Color(0xFF1A1A1A),
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444)
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFEF4444)
                                      .withValues(alpha: 0.35),
                                ),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.block_rounded,
                                    color: Color(0xFFEF4444),
                                    size: 18,
                                  ),
                                  SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      'Talent has disabled PR access to customer chat.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        return Container(
                          padding: EdgeInsets.all(
                              isTablet ? 14.0 : screenWidth * 0.04),
                          decoration: const BoxDecoration(
                            color: Color(0xFF1A1A1A),
                          ),
                          child: Padding(
                            padding: EdgeInsets.only(
                                bottom: isTablet ? 10.0 : 16.h),
                            child: _isRecordingVoice
                                ? WhatsAppVoiceRecordBar(
                                    onCancel: () {
                                      if (mounted) {
                                        setState(
                                            () => _isRecordingVoice = false);
                                      }
                                    },
                                onSend: (audioFile, duration) {
                                  if (mounted) {
                                    setState(() => _isRecordingVoice = false);
                                  }
                                  _sendVoiceNote(audioFile,
                                      voiceDuration: duration);
                                },
                              )
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  // Text input
                                  Expanded(
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isTablet
                                            ? 16.0
                                            : screenWidth * 0.04,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF2A2A2A),
                                        borderRadius:
                                            BorderRadius.circular(25.r),
                                      ),
                                      child: TextField(
                                        controller: _messageController,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: isTablet ? 15.0 : null,
                                        ),
                                        keyboardType: TextInputType.multiline,
                                        minLines: 1,
                                        maxLines: 5,
                                        textInputAction:
                                            TextInputAction.newline,
                                        decoration: InputDecoration(
                                          hintText: 'Message...',
                                          hintStyle: TextStyle(
                                            color: Colors.grey[600],
                                            fontSize: isTablet
                                                ? 15.0
                                                : screenWidth * 0.04,
                                          ),
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.symmetric(
                                            vertical: isTablet
                                                ? 12.0
                                                : screenHeight * 0.015,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                      width: isTablet
                                          ? 10.0
                                          : screenWidth * 0.025),
                                  // Paperclip attachment button
                                  GestureDetector(
                                    onTap: () {
                                      ChatAttachmentBottomSheet.show(
                                        context,
                                        onFilesSelected: (files) {
                                          _sendAttachments(files);
                                        },
                                      );
                                    },
                                    child: Container(
                                      width:
                                          isTablet ? 46.0 : screenWidth * 0.12,
                                      height:
                                          isTablet ? 46.0 : screenWidth * 0.12,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF2A2A2A),
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: Transform.rotate(
                                        angle:
                                            -0.785398, // -45 degrees tilt for paperclip
                                        child: Icon(
                                          Icons.attach_file,
                                          color: Colors.white,
                                          size: isTablet
                                              ? 22.0
                                              : screenWidth * 0.06,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                      width: isTablet
                                          ? 10.0
                                          : screenWidth * 0.025),
                                  // Mic / Rainbow Send button
                                  ValueListenableBuilder<bool>(
                                    valueListenable: _hasText,
                                    builder: (context, hasText, _) {
                                      if (hasText) {
                                        return GestureDetector(
                                          onTap: _sendMessage,
                                          child: Container(
                                            width: isTablet
                                                ? 46.0
                                                : screenWidth * 0.12,
                                            height: isTablet
                                                ? 46.0
                                                : screenWidth * 0.12,
                                            decoration: BoxDecoration(
                                              color: AppColors.rainbowAccent,
                                              shape: BoxShape.circle,
                                            ),
                                            alignment: Alignment.center,
                                            child: CustomPaint(
                                              size: Size(
                                                isTablet
                                                    ? 20.0
                                                    : screenWidth * 0.055,
                                                isTablet
                                                    ? 20.0
                                                    : screenWidth * 0.055,
                                              ),
                                              painter: _OutlinedSendIconPainter(
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        );
                                      } else {
                                        return GestureDetector(
                                          onTap: _handleMicPress,
                                          child: Container(
                                            width: isTablet
                                                ? 46.0
                                                : screenWidth * 0.12,
                                            height: isTablet
                                                ? 46.0
                                                : screenWidth * 0.12,
                                            decoration: const BoxDecoration(
                                              color: Color(0xFF2A2A2A),
                                              shape: BoxShape.circle,
                                            ),
                                            alignment: Alignment.center,
                                            child: Icon(
                                              Icons.mic,
                                              color: Colors.white,
                                              size: isTablet
                                                  ? 22.0
                                                  : screenWidth * 0.06,
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                      ),
                    );
                  },
                ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(double screenWidth, double screenHeight,
      {bool isTablet = false}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isTablet ? 32.0 : 24.w,
                  vertical: isTablet ? 24.0 : 16.h,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      color: Colors.grey[600],
                      size: isTablet
                          ? 64.0
                          : (screenWidth * 0.2).clamp(48.0, 88.0),
                    ),
                    SizedBox(height: isTablet ? 16.0 : 12.h),
                    Text(
                      'Say something to get the conversation going',
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: isTablet ? 15.0 : screenWidth * 0.045,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMessageBubble({
    required int messageIndex,
    bool isSelected = false,
    required String message,
    required String timestamp,
    required bool isSent,
    bool isSending = false,
    bool isFailed = false,
    String? status,
    required String profileImage,
    required String messageType,
    String? imageUrl,
    String? senderType,
    String? senderName,
    List<dynamic>? attachments,
    required double screenWidth,
    required double screenHeight,
    bool isTablet = false,
    bool showSenderName = true,
    bool showTimestamp = true,
    bool isLastInCluster = true,
  }) {
    // For Talent/PR regular view, show sender name when viewing messages
    // from the other party on the same side. For private PR–Talent chat
    // and customer view, don't show sender names.
    final bool canShowSenderNameInSent = !widget.isPrivateChat &&
        (_businessType == 'talent' || _businessType == 'pr') &&
        isSent &&
        senderType != null &&
        ((_businessType == 'talent' && senderType == 'pr') ||
            (_businessType == 'pr' && senderType == 'talent'));

    final List<ChatAttachment> parsedAttachments = [];
    if (attachments != null) {
      for (final item in attachments) {
        if (item is ChatAttachment) {
          parsedAttachments.add(item);
        } else if (item is Map<String, dynamic>) {
          parsedAttachments.add(ChatAttachment.fromJson(item));
        } else if (item is Map) {
          parsedAttachments.add(
            ChatAttachment.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    final bool hasAudio = parsedAttachments.any((a) => a.isAudio);

    final double bottomPadding = showTimestamp
        ? (isTablet ? 12.0 : screenHeight * 0.016)
        : (isTablet ? 4.0 : 3.5.h);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: GestureDetector(
        onLongPress: () => _onMessageLongPress(messageIndex),
        onTap: () {
          if (_isSelectionMode) {
            _toggleSelection(messageIndex);
          }
        },
        behavior: HitTestBehavior.opaque,
        child: Row(
          mainAxisAlignment:
              isSent ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (_isSelectionMode)
              Padding(
                padding: EdgeInsets.only(
                  right: isTablet ? 8.0 : screenWidth * 0.02,
                  bottom: isTablet ? 8.0 : screenHeight * 0.015,
                ),
                child: Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: isSelected ? const Color(0xFFAC8E3F) : Colors.white38,
                  size: isTablet ? 22.0 : screenWidth * 0.06,
                ),
              ),
            // Profile image for received messages (Only in Group Chat)
            if (!isSent && _isGroupChat) ...[
              if (isLastInCluster)
                ProfileImageWidget(
                  imageUrl: profileImage.startsWith('http') ? profileImage : null,
                  assetPath: profileImage.startsWith('http') ? null : profileImage,
                  size: isTablet ? 34.0 : screenWidth * 0.08,
                )
              else
                SizedBox(
                  width: isTablet ? 34.0 : screenWidth * 0.08,
                ),
              SizedBox(width: isTablet ? 8.0 : screenWidth * 0.02),
            ],

            // Message bubble
            Column(
              crossAxisAlignment:
                  isSent ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                // Show sender name & role badge on received messages in group / PR-assigned chat
                if (!isSent &&
                    showSenderName &&
                    (_isGroupChat ||
                        (_businessType == 'customer' &&
                            (_isPrAllowedInCustomerChat ||
                                senderType == 'pr')))) ...[
                  Builder(
                    builder: (_) {
                      final bool isCustomerViewing =
                          _businessType == 'customer';
                      final bool isPrMsg = senderType == 'pr';
                      final bool isTalentMsg = senderType == 'talent';
                      final String resolvedName =
                          (senderName != null && senderName.trim().isNotEmpty)
                              ? senderName.trim()
                              : (isPrMsg
                                  ? (_resolveAssignedPrName(
                                          _fetchedOrderData ?? widget.orderData)
                                      .isNotEmpty
                                      ? _resolveAssignedPrName(
                                          _fetchedOrderData ?? widget.orderData)
                                      : 'PR')
                                  : (isTalentMsg
                                      ? (_displayContactName.isNotEmpty
                                          ? _displayContactName
                                          : 'Talent')
                                      : ''));
                      if (resolvedName.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      final Color nameColor = isTalentMsg
                          ? const Color(0xFF5B86E5)
                          : (isPrMsg
                              ? const Color(0xFFD9B65B)
                              : const Color(0xFF48BB78));
                      final String? roleTag = isCustomerViewing &&
                              (_isPrAllowedInCustomerChat || isPrMsg)
                          ? (isPrMsg
                              ? 'PR Assigned'
                              : (isTalentMsg ? 'Talent' : null))
                          : null;

                      return Padding(
                        padding: EdgeInsets.only(
                            left: 4.w,
                            bottom: isTablet ? 4.0 : screenHeight * 0.005),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                resolvedName,
                                style: TextStyle(
                                  color: nameColor,
                                  fontSize: isTablet ? 13.0 : 12.sp,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.2,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ),
                            if (roleTag != null) ...[
                              SizedBox(width: 6.w),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: nameColor.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: nameColor.withValues(alpha: 0.45),
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  roleTag,
                                  style: TextStyle(
                                    color: nameColor,
                                    fontSize: isTablet ? 10.5 : 9.5.sp,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.15,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ] else if (canShowSenderNameInSent &&
                    showSenderName &&
                    senderName != null &&
                    senderName.isNotEmpty) ...[
                  Padding(
                    padding: EdgeInsets.only(
                        bottom: isTablet ? 4.0 : screenHeight * 0.005),
                    child: Text(
                      senderName,
                      style: TextStyle(
                        color: senderType == 'talent'
                            ? const Color(0xFF4567D4)
                            : const Color(0xFFAC8E3F),
                        fontSize: isTablet ? 13.0 : screenWidth * 0.032,
                        fontWeight: FontWeight.w600,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                  ),
                ],
                Container(
                  constraints: BoxConstraints(
                    maxWidth: isTablet ? 480.0 : screenWidth * 0.78,
                  ),
                  padding: parsedAttachments.isNotEmpty && hasAudio
                      ? EdgeInsets.symmetric(
                          horizontal: isTablet ? 12.0 : 10.w,
                          vertical: isTablet ? 8.0 : 8.h,
                        )
                      : EdgeInsets.symmetric(
                          horizontal: isTablet ? 15.0 : 13.w,
                          vertical: isTablet ? 10.0 : 9.h,
                        ),
                  decoration: BoxDecoration(
                    gradient: isSelected
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              const Color(0xFFAC8E3F).withOpacity(0.35),
                              const Color(0xFFAC8E3F).withOpacity(0.18),
                            ],
                          )
                        : (isSent
                            ? const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF2C2417),
                                  Color(0xFF1E180E),
                                ],
                              )
                            : const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF202025),
                                  Color(0xFF151518),
                                ],
                              )),
                    border: isSelected
                        ? Border.all(
                            color: const Color(0xFFAC8E3F),
                            width: 1.6,
                          )
                        : Border.all(
                            color: isSent
                                ? const Color(0xFFAC8E3F).withOpacity(0.30)
                                : Colors.white.withOpacity(0.08),
                            width: 1.0,
                          ),
                    boxShadow: [
                      BoxShadow(
                        color: isSent
                            ? const Color(0xFFAC8E3F).withOpacity(0.08)
                            : Colors.black.withOpacity(0.22),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(18.r),
                      topRight: Radius.circular(18.r),
                      bottomLeft: Radius.circular(
                          isSent ? 18.r : (isLastInCluster ? 4.r : 18.r)),
                      bottomRight: Radius.circular(
                          isSent ? (isLastInCluster ? 4.r : 18.r) : 18.r),
                    ),
                  ),
                  child: parsedAttachments.isNotEmpty
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ...parsedAttachments.map((att) {
                              if (att.isAudio) {
                                return ChatAudioPlayerWidget(
                                  attachment: att,
                                  isSent: isSent,
                                  messageIndex: messageIndex,
                                );
                              } else if (att.isImage) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: ChatImageAttachmentWidget(
                                    attachment: att,
                                    isSent: isSent,
                                    onLongPress: () =>
                                        _onMessageLongPress(messageIndex),
                                    isSelectionMode: _isSelectionMode,
                                    onToggleSelection: () =>
                                        _toggleSelection(messageIndex),
                                  ),
                                );
                              } else {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: ChatDocumentAttachmentWidget(
                                    attachment: att,
                                    isSent: isSent,
                                    onLongPress: () =>
                                        _onMessageLongPress(messageIndex),
                                    isSelectionMode: _isSelectionMode,
                                    onToggleSelection: () =>
                                        _toggleSelection(messageIndex),
                                  ),
                                );
                              }
                            }),
                            if (message.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(
                                    top: 6, left: 4, right: 4),
                                child: Text(
                                  message,
                                  style: TextStyle(
                                    color: isSent
                                        ? const Color(0xFFF9F9FB)
                                        : const Color(0xFFEBEBEF),
                                    fontSize:
                                        isTablet ? 15.0 : 14.5.sp,
                                    fontWeight: FontWeight.w400,
                                    height: 1.42,
                                    letterSpacing: 0.1,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ),
                          ],
                        )
                      : messageType == 'image' && imageUrl != null
                          ? GestureDetector(
                              onTap: () {
                                if (_isSelectionMode) {
                                  _toggleSelection(messageIndex);
                                  return;
                                }
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ChatImageViewerScreen(
                                      imageUrl: imageUrl,
                                      title: 'Photo',
                                      isSent: isSent,
                                    ),
                                  ),
                                );
                              },
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10.r),
                                child: Image.network(
                                  imageUrl,
                                  width:
                                      isTablet ? 260.0 : screenWidth * 0.5,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      padding: EdgeInsets.all(isTablet
                                          ? 16.0
                                          : screenWidth * 0.04),
                                      child: Icon(
                                        Icons.image_not_supported,
                                        color: Colors.white,
                                        size: isTablet
                                            ? 36.0
                                            : screenWidth * 0.1,
                                      ),
                                    );
                                  },
                                  loadingBuilder:
                                      (context, child, loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return SizedBox(
                                      width: isTablet
                                          ? 260.0
                                          : screenWidth * 0.5,
                                      height: isTablet
                                          ? 260.0
                                          : screenWidth * 0.5,
                                      child: Center(
                                        child:
                                            GradientCircularProgressIndicator(
                                                value: loadingProgress
                                                            .expectedTotalBytes !=
                                                        null
                                                    ? loadingProgress
                                                            .cumulativeBytesLoaded /
                                                        loadingProgress
                                                            .expectedTotalBytes!
                                                    : null),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            )
                          : Text(
                              message,
                              style: TextStyle(
                                color: isSent
                                    ? const Color(0xFFF9F9FB)
                                    : const Color(0xFFEBEBEF),
                                fontSize: isTablet ? 15.0 : 14.5.sp,
                                fontWeight: FontWeight.w400,
                                height: 1.42,
                                letterSpacing: 0.1,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                ),
                if (showTimestamp) ...[
                  SizedBox(height: isTablet ? 4.0 : 3.h),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        timestamp,
                        style: TextStyle(
                          color: isSent
                              ? const Color(0xFFC7B280).withOpacity(0.70)
                              : Colors.grey[500],
                          fontSize: isTablet ? 11.0 : 10.5.sp,
                          fontWeight: FontWeight.w400,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                      if (isSent) ...[
                        SizedBox(width: isTablet ? 4.0 : 4.w),
                        if (isSending) ...[
                          SizedBox(
                            width: isTablet ? 10.0 : 9.sp,
                            height: isTablet ? 10.0 : 9.sp,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.5,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.grey[400]!,
                              ),
                            ),
                          ),
                          SizedBox(width: isTablet ? 3.0 : 3.w),
                          Icon(
                            Icons.access_time_rounded,
                            size: isTablet ? 13.0 : 12.sp,
                            color: Colors.grey[500],
                          ),
                        ] else if (isFailed) ...[
                          Icon(
                            Icons.error_outline_rounded,
                            size: isTablet ? 14.0 : 13.sp,
                            color: Colors.redAccent,
                          ),
                        ] else ...[
                          Icon(
                            Icons.done_all_rounded,
                            size: isTablet ? 15.0 : 14.sp,
                            color: (status?.toLowerCase() == 'read' ||
                                    status?.toLowerCase() == 'seen')
                                ? AppColors.notice
                                : Colors.grey[500],
                          ),
                        ],
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessagesShimmer(double screenWidth, double screenHeight,
      {bool isTablet = false}) {
    return ListView.builder(
      padding: EdgeInsets.symmetric(
        horizontal: isTablet ? 16.0 : screenWidth * 0.04,
        vertical: isTablet ? 12.0 : screenWidth * 0.04,
      ),
      itemCount: 5,
      itemBuilder: (context, index) {
        final isSent = index % 2 == 0;
        return Padding(
          padding:
              EdgeInsets.only(bottom: isTablet ? 12.0 : screenHeight * 0.02),
          child: Row(
            mainAxisAlignment:
                isSent ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Profile shimmer for received messages (Only in Group Chat)
              if (!isSent && _isGroupChat) ...[
                ShimmerWidget.rectangular(
                  height: isTablet ? 34.0 : screenWidth * 0.08,
                  width: isTablet ? 34.0 : screenWidth * 0.08,
                  borderRadius: isTablet ? 17.0 : screenWidth * 0.04,
                ),
                SizedBox(width: isTablet ? 8.0 : screenWidth * 0.02),
              ],

              // Message bubble shimmer
              Column(
                crossAxisAlignment:
                    isSent ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  ShimmerWidget.rectangular(
                    height: isTablet ? 56.0 : screenHeight * 0.08,
                    width: isTablet ? 260.0 : screenWidth * 0.5,
                    borderRadius: 18,
                  ),
                  SizedBox(height: isTablet ? 4.0 : screenHeight * 0.005),
                  ShimmerWidget.rectangular(
                    height: isTablet ? 12.0 : screenHeight * 0.015,
                    width: isTablet ? 60.0 : screenWidth * 0.15,
                    borderRadius: 4,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEventCard(double screenWidth, double screenHeight,
      {bool isTablet = false}) {
    final orderData = _fetchedOrderData ?? widget.orderData;
    if (orderData == null) return SizedBox.shrink();

    final eventName = orderData['user_event_name'] ?? 'Event';
    final eventDate = orderData['event_date'] ?? '';
    final forms = orderData['forms'] as List?;
    final eventTime =
        forms != null && forms.isNotEmpty ? forms[0]['event_time'] ?? '' : '';

    String formattedDate = eventDate;
    try {
      final date = DateTime.parse(eventDate);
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
      formattedDate = '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      // Keep original date if parsing fails
    }

    final dateTimeParts = <String>[
      if (formattedDate.toString().trim().isNotEmpty)
        formattedDate.toString().trim(),
      if (eventTime.toString().trim().isNotEmpty) eventTime.toString().trim(),
    ];
    final dateTimeText = dateTimeParts.join(' | ');

    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isTablet ? 16.0 : screenWidth * 0.03,
        vertical: isTablet ? 6.0 : 4.h,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isTablet ? 14.0 : 12.w,
        vertical: isTablet ? 9.0 : 8.h,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F5DC),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left side: Event name & date/time only (address shown via location icon sheet)
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eventName.toString(),
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: isTablet
                        ? 13.5
                        : (screenWidth * 0.034).clamp(12.0, 14.0),
                    fontWeight: FontWeight.bold,
                    height: 1.2,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                  softWrap: true,
                ),
                if (dateTimeText.isNotEmpty) ...[
                  SizedBox(height: isTablet ? 3.0 : 2.h),
                  Text(
                    dateTimeText,
                    style: TextStyle(
                      color: Colors.black87,
                      fontSize: isTablet
                          ? 11.5
                          : (screenWidth * 0.028).clamp(10.0, 11.5),
                      height: 1.2,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                    softWrap: true,
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: isTablet ? 10.0 : 8.w),
          Tooltip(
            message: 'Event Info & Address',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                setState(() {
                  _showAddressSheet = !_showAddressSheet;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: isTablet ? 34.0 : 30.w,
                height: isTablet ? 34.0 : 30.w,
                decoration: BoxDecoration(
                  color: _showAddressSheet
                      ? AppColors.rainbowAccent
                      : AppColors.rainbowAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9.r),
                  border: Border.all(
                    color: AppColors.rainbowAccent.withValues(alpha: 0.55),
                    width: 1,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  _showAddressSheet
                      ? Icons.info_rounded
                      : Icons.info_outline_rounded,
                  color: _showAddressSheet
                      ? Colors.white
                      : AppColors.rainbowAccent,
                  size: isTablet ? 18.0 : 16.sp,
                ),
              ),
            ),
          ),
          SizedBox(width: isTablet ? 10.0 : 8.w),
          // Right side: Action / payment status button sized to content
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isTablet ? 190.0 : screenWidth * 0.38,
            ),
            child: _buildPaymentButton(
              screenWidth,
              screenHeight,
              isTablet: isTablet,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStickyAddressSheet(double screenWidth, {bool isTablet = false}) {
    final orderData = _fetchedOrderData ?? widget.orderData;
    if (orderData == null) return const SizedBox.shrink();

    final eventName = (orderData['user_event_name'] ?? 'Event').toString();
    final eventDate = (orderData['event_date'] ?? '').toString();
    final forms = orderData['forms'] as List?;
    final eventTime = (forms != null && forms.isNotEmpty && forms[0] is Map
            ? forms[0]['event_time'] ?? ''
            : '')
        .toString()
        .trim();

    String formattedDate = eventDate;
    try {
      final date = DateTime.parse(eventDate);
      const months = [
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
      formattedDate = '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (_) {}

    final dateTimeParts = <String>[
      if (formattedDate.trim().isNotEmpty) formattedDate.trim(),
      if (eventTime.isNotEmpty) eventTime,
    ];
    final dateTimeText = dateTimeParts.join(' | ');
    final resolvedAddress = _eventLocationText().trim();
    final displayAddress =
        resolvedAddress.isNotEmpty ? resolvedAddress : 'Address not provided';

    return ClipRect(
      child: IgnorePointer(
        ignoring: !_showAddressSheet,
        child: AnimatedSlide(
          offset: _showAddressSheet ? Offset.zero : const Offset(0, 1.05),
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOutCubic,
          child: AnimatedOpacity(
            opacity: _showAddressSheet ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isTablet ? 560.0 : double.infinity,
                ),
                child: Container(
                  width: double.infinity,
                  margin: EdgeInsets.symmetric(
                    horizontal: isTablet ? 16.0 : screenWidth * 0.03,
                  ),
                  padding: EdgeInsets.fromLTRB(
                    isTablet ? 16.0 : 14.w,
                    isTablet ? 12.0 : 10.h,
                    isTablet ? 16.0 : 14.w,
                    isTablet ? 14.0 : 12.h,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF22222C),
                        Color(0xFF17171E),
                      ],
                    ),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(18.r),
                      topRight: Radius.circular(18.r),
                    ),
                    border: Border.all(
                      color: AppColors.rainbowAccent.withValues(alpha: 0.45),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 18,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_rounded,
                            color: AppColors.rainbowAccent,
                            size: isTablet ? 18.0 : 16.sp,
                          ),
                          SizedBox(width: 6.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Event Address • $eventName',
                                  style: AppFonts.boldStyle(
                                    color: Colors.white,
                                    fontSize: isTablet ? 13.5 : 12.5.sp,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                                if (dateTimeText.isNotEmpty)
                                  Text(
                                    dateTimeText,
                                    style: AppFonts.regularStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.62),
                                      fontSize: isTablet ? 11.5 : 10.5.sp,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                              ],
                            ),
                          ),
                          SizedBox(width: 8.w),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              setState(() {
                                _showAddressSheet = false;
                              });
                            },
                            child: Container(
                              width: isTablet ? 28.0 : 26.w,
                              height: isTablet ? 28.0 : 26.w,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: isTablet ? 16.0 : 15.sp,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 9.h,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF14141A),
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Text(
                          displayAddress,
                          style: AppFonts.regularStyle(
                            color: Colors.white.withValues(alpha: 0.90),
                            fontSize: isTablet ? 13.0 : 12.5.sp,
                            height: 1.4,
                          ),
                          softWrap: true,
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentButton(
    double screenWidth,
    double screenHeight, {
    bool isTablet = false,
  }) {
    final bool isTalent = _businessType == 'talent';
    final bool isPrPrivate = _businessType == 'pr' && widget.isPrivateChat;
    final bool isCustomer = _businessType == 'customer';
    final String statusLabel =
        (_currentSystemLabel ?? _currentStatus ?? '').toString();
    final String statusLower = statusLabel.toLowerCase();

    // CUSTOMER VIEW
    // - When payment is requested for this customer: show Pay Now
    if (payNeed) {
      return _paymentButton(
        text: 'Pay Now',
        color: const Color(0xFF16A34A),
        onPressed: _handlePayNow,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
        isTablet: isTablet,
      );
    }

    // TALENT VIEW
    if (isTalent) {
      if (_paymentInitiated) {
        return _paymentButton(
          text: 'Payment Initiated',
          gradient: AppColors.rainbowGradient,
          onPressed: null,
          screenWidth: screenWidth,
          screenHeight: screenHeight,
          isTablet: isTablet,
        );
      }

      // 1) Confirmed → show Paid (read-only)
      if (statusLower == 'confirmed') {
        return _paymentButton(
          text: 'Paid',
          color: const Color(0xFF16A34A),
          onPressed: null,
          screenWidth: screenWidth,
          screenHeight: screenHeight,
          isTablet: isTablet,
        );
      }

      // 2) Payment Requested → show Payment Initiated (read-only)
      if (statusLower == 'payment requested') {
        return _paymentButton(
          text: 'Payment Initiated',
          gradient: AppColors.rainbowGradient,
          onPressed: null,
          screenWidth: screenWidth,
          screenHeight: screenHeight,
          isTablet: isTablet,
        );
      }

      // 3) Interested / other → allow Initiate Payment
      return _paymentButton(
        text: 'Initiate Payment',
        gradient: AppColors.rainbowGradient,
        onPressed: _showPaymentDialog,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
        isTablet: isTablet,
      );
    }

    // PR VIEW (in private chat) – cannot initiate payment, only see status
    if (isPrPrivate) {
      if (statusLower == 'confirmed') {
        return _paymentButton(
          text: 'Paid',
          color: const Color(0xFF16A34A),
          onPressed: null,
          screenWidth: screenWidth,
          screenHeight: screenHeight,
          isTablet: isTablet,
        );
      }

      if (statusLower == 'payment requested') {
        return _paymentButton(
          text: 'Payment Initiated',
          gradient: AppColors.rainbowGradient,
          onPressed: null,
          screenWidth: screenWidth,
          screenHeight: screenHeight,
          isTablet: isTablet,
        );
      }

      return _paymentButton(
        text: 'Payment Not Yet Initiated',
        color: Colors.grey[600]!,
        onPressed: null,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
        isTablet: isTablet,
      );
    }

    // CUSTOMER VIEW: Confirmed → show Paid
    if (isCustomer && statusLower == 'confirmed') {
      return _paymentButton(
        text: 'Paid',
        color: const Color(0xFF16A34A),
        onPressed: null,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
        isTablet: isTablet,
      );
    }

    // CUSTOMER VIEW: waiting for talent to initiate / request payment
    if (isCustomer) {
      return _paymentButton(
        text: 'Payment Not Yet Initiated',
        color: Colors.grey[600]!,
        onPressed: null,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
        isTablet: isTablet,
      );
    }

    return const SizedBox.shrink();
  }

  Widget _paymentButton({
    required String text,
    Color? color,
    Gradient? gradient,
    required VoidCallback? onPressed,
    required double screenWidth,
    required double screenHeight,
    bool isTablet = false,
  }) {
    final isDisabled = onPressed == null;
    final fillColor = color ?? AppColors.rainbowAccent;
    final labelColor = Colors.white;

    return GestureDetector(
      onTap: onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(
          horizontal: isTablet ? 12.0 : 10.w,
          vertical: isTablet ? 8.0 : 7.h,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10.r),
          color: fillColor,
          boxShadow: isDisabled || color == null
              ? []
              : [
                  BoxShadow(
                    color: color.withValues(alpha: 0.35),
                    blurRadius: 8.r,
                    offset: Offset(0, 3.h),
                  ),
                ],
        ),
        child: Text(
          text,
          style: TextStyle(
            color: labelColor,
            fontSize: isTablet
                ? 11.5
                : (screenWidth * 0.029).clamp(10.0, 12.0),
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textScaler: const TextScaler.linear(1.0),
        ),
      ),
    );
  }

  void _showPaymentDialog() {
    final originalPrice = _talentPrice ??
        _parsePriceToInt(
            (_fetchedOrderData ?? widget.orderData)?['talent_price']) ??
        0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(
        minWidth: MediaQuery.of(context).size.width,
        maxWidth: MediaQuery.of(context).size.width,
      ),
      isDismissible: false,
      enableDrag: false,
      builder: (BuildContext context) {
        return _PaymentBottomSheet(
          orderId: widget.orderId,
          originalPrice: originalPrice,
          orderData: widget.orderData,
          onPaymentInitiated: (newPrice) async {
            setState(() {
              _paymentInitiatedLocally = true;
              _paymentInitiated = true;
              _talentPrice = newPrice;
              _currentStatus = 'Payment Requested';
              _currentSystemLabel = 'Payment Requested';
            });
            Navigator.of(context).pop();
            // Send a message to chat indicating payment was initiated
            await _sendPaymentInitiatedMessage(newPrice);
            await _sendPaymentInitiatedNotification(newPrice);
            _fetchOrderDetails();
          },
        );
      },
    );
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
  }

  Future<String?> paymentProcess({required double amount}) async {
    await _loadData();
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
      "payment_for": "event",
      "payment_split": {},
      "order_review": {
        "order_summary": {"order_total_amount": amount}
      },
    };
    try {
      final res = await OrderService.orderUpsert(payload: payload);

      final parsed = jsonDecode(res.body);

      if (parsed['success'] == 1 && parsed['status_code'] == 200) {
        final payOrderId = _parsePriceToInt(parsed['result']['data'][0]['id']);
        if (payOrderId == null) {
          if (mounted) {
            setState(() => loading = false);
            AppMessenger.showSnackBar(
              context,
              const SnackBar(
                content: Text('Something went wrong. Please try again.'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return null;
        }
        if (!mounted) return null;
        final result = await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (ctx) => PaymentWebView(
              paymentData: {
                "name": userId.toString(),
                "amount": amount.toString(),
                "email": userEmail.toString(),
                "phone": userPhone.toString(),
                "productinfo": "Event Booking",
                "txnid": payOrderId.toString(),
                "domain_name": PrimaryConfigData.domainNameForPayment,
              },
            ),
          ),
        );
        if (mounted) {
          setState(() {
            loading = false;
          });
        }
        return result?.toString();
      } else {
        setState(() {
          loading = false;
        });

        AppMessenger.showSnackBar(
          context,
          SnackBar(
            content: Text('Something went wrong. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
        return null;
      }
    } catch (e) {
      debugPrint(" Order API Exception: $e");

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
      return null;
    }
  }

  Future<void> _handlePayNow() async {
    // The actual payer is the event's customer for this order,
    // regardless of their global business type (talent can also
    // create events and act as customer).
    final userIdFromHive = HiveStorageService.getUserId();
    if (userIdFromHive == null) {
      return;
    }

    // Always refresh and read latest requested amount from order data
    // (talent may have updated discount just before customer pays).
    await _fetchOrderDetails();
    final latestOrderData = _fetchedOrderData ?? widget.orderData;

    // Verify that the current user is indeed the customer for this order.
    final int? orderCustomerId = latestOrderData?['customer_id'] != null
        ? int.tryParse(latestOrderData!['customer_id'].toString())
        : null;
    final bool isPayer =
        orderCustomerId != null && orderCustomerId == userIdFromHive;

    if (!isPayer) {
      if (mounted) {
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Only the event owner can complete this payment'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final latestPrice = _parsePriceToInt(
        latestOrderData?['talent_price'] ?? latestOrderData?['price']);
    final amount = (latestPrice ?? _talentPrice ?? 0).toDouble();
    if (amount <= 0) {
      if (mounted) {
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text('Invalid payment amount'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final paymentResult = await paymentProcess(amount: amount);
    debugPrint('status of payment: $paymentResult');

    if (paymentResult == 'success') {
      try {
        final response = await OrderServices.updateOrderStatus(
          widget.orderId,
          _currentStatus ?? 'Payment Requested',
          _currentSystemLabel ?? 'Payment Requested',
          'Confirmed',
          'Confirmed',
          4,
        );
        final parsed = jsonDecode(response.body);

        if (parsed['success'] == 1 && parsed['status_code'] == 200) {
          await _sendPaymentCompletedMessage(amount);
          await _sendEventLocationMessage();
          await _fetchOrderDetails();
        }
      } catch (e) {
        debugPrint('Error updating order status after payment: $e');
      }

      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (ctx) => const PaymentResponseScreen(success: true),
          ),
        );
      }
    } else if (paymentResult == 'failed') {
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (ctx) => const PaymentResponseScreen(success: false),
          ),
        );
      }
    }
  }

  Future<void> _sendPaymentInitiatedMessage(int finalPrice) async {
    final message =
        "Payment initiated: advance amount requested. Please tap Pay Now to continue.";
    _messageController.text = message;
    await _sendMessage(sendPushNotification: false);
  }

  Future<void> _sendPaymentCompletedMessage(double amount) async {
    final formattedAmount = amount.toStringAsFixed(2);
    final message =
        "Payment completed: ₹$formattedAmount has been paid successfully.";
    _messageController.text = message;
    await _sendMessage(sendPushNotification: true);
  }

  String _eventLocationText() {
    final orderData = _fetchedOrderData ?? widget.orderData;
    if (orderData == null) return '';

    final forms = orderData['forms'];
    if (forms is List && forms.isNotEmpty && forms[0] is Map) {
      final form = Map<String, dynamic>.from(forms[0] as Map);
      final fromForm =
          (form['address'] ?? form['event_location'] ?? '').toString().trim();
      if (fromForm.isNotEmpty) return fromForm;
    }

    final location = orderData['event_location'];
    if (location is Map) {
      final parts = [
        location['address'],
        location['city'],
        location['state'],
        location['zip'] ?? location['pincode'],
      ]
          .map((e) => (e ?? '').toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (parts.isNotEmpty) return parts.join(', ');
    }

    final topLevel =
        (orderData['address'] ?? orderData['location'] ?? '').toString().trim();
    return topLevel;
  }

  Future<void> _sendEventLocationMessage() async {
    final location = _eventLocationText();
    final message = location.isNotEmpty
        ? 'Event location: $location'
        : 'Event location: not available';
    _messageController.text = message;
    await _sendMessage(sendPushNotification: false);
  }

  Future<void> _sendPaymentInitiatedNotification(int finalPrice) async {
    if (_businessType != 'talent' || widget.isPrivateChat) return;

    final orderData = _fetchedOrderData ?? widget.orderData;
    final int? customerId = orderData?['customer_id'] != null
        ? int.tryParse(orderData!['customer_id'].toString())
        : null;
    if (customerId == null || orderData == null) return;

    final eventName =
        (orderData['user_event_name']?.toString() ?? '').isNotEmpty
            ? orderData['user_event_name'].toString()
            : 'Event';

    final message =
        "Payment initiated for $eventName. Tap to open chat and complete payment.";

    await TalentChatNotificationService.sendNotificationToCustomer(
      customerId: customerId,
      message: message,
      timestamp: DateTime.now().toIso8601String(),
      orderId: widget.orderId,
      eventName: eventName,
      senderName: (_currentUserName != null && _currentUserName!.isNotEmpty)
          ? _currentUserName!
          : 'Talent',
      senderImage: _currentUserImage ?? '',
    );
  }
}

class _PaymentBottomSheet extends StatefulWidget {
  final int orderId;
  final int originalPrice;
  final Map<String, dynamic>? orderData;
  final Function(int) onPaymentInitiated;

  const _PaymentBottomSheet({
    required this.orderId,
    required this.originalPrice,
    required this.orderData,
    required this.onPaymentInitiated,
  });

  @override
  State<_PaymentBottomSheet> createState() => _PaymentBottomSheetState();
}

class _PaymentBottomSheetState extends State<_PaymentBottomSheet> {
  final TextEditingController _discountPercentController =
      TextEditingController();
  final TextEditingController _discountAmountController =
      TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _discountPercentController.dispose();
    _discountAmountController.dispose();
    super.dispose();
  }

  int _calculateFinalPrice() {
    if (_discountAmountController.text.isNotEmpty) {
      final discountAmount = int.tryParse(_discountAmountController.text) ?? 0;
      return widget.originalPrice - discountAmount;
    } else if (_discountPercentController.text.isNotEmpty) {
      final discountPercent =
          double.tryParse(_discountPercentController.text) ?? 0;
      final discountAmount =
          (widget.originalPrice * discountPercent / 100).round();
      return widget.originalPrice - discountAmount;
    }
    return widget.originalPrice;
  }

  void _onDiscountPercentChanged(String value) {
    setState(() {
      _errorMessage = null; // Clear previous error
    });

    if (value.isNotEmpty) {
      final percent = double.tryParse(value) ?? 0;
      if (percent > 0 && percent <= 100) {
        final discountAmount = (widget.originalPrice * percent / 100).round();
        final finalPrice = widget.originalPrice - discountAmount;

        if (finalPrice < 0) {
          setState(() {
            _errorMessage = 'Final price cannot be less than 0';
          });
        } else {
          _discountAmountController.text = discountAmount.toString();
        }
      }
    } else {
      _discountAmountController.clear();
    }
    setState(() {});
  }

  void _onDiscountAmountChanged(String value) {
    setState(() {
      _errorMessage = null; // Clear previous error
    });

    if (value.isNotEmpty) {
      final amount = int.tryParse(value) ?? 0;
      final finalPrice = widget.originalPrice - amount;

      if (finalPrice < 0) {
        setState(() {
          _errorMessage = 'Final price cannot be less than 0';
        });
        return;
      }

      if (amount > 0 && amount <= widget.originalPrice) {
        final percent = (amount / widget.originalPrice * 100);
        _discountPercentController.text = percent.toStringAsFixed(1);
      }
    } else {
      _discountPercentController.clear();
    }
    setState(() {});
  }

  Future<void> _confirmPayment() async {
    if (_isSubmitting) return;

    // Validate final price
    final finalPrice = _calculateFinalPrice();
    if (finalPrice < 0) {
      setState(() {
        _errorMessage = 'Final price cannot be less than 0';
      });
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Final price cannot be less than 0'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      print('========================================');
      print('UPDATE ORDER DISCOUNT - REQUEST:');
      print('Order ID: ${widget.orderId}');
      print('Original Price: ${widget.originalPrice}');
      print('Final Price: $finalPrice');
      print('Payment Initiated: true');
      print('========================================');

      final response = await OrderServices.updateOrderDiscount(
        widget.orderId,
        finalPrice,
        paymentInitiated: true,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = jsonDecode(response.body);
        print('Update Order Response: ${jsonEncode(responseData)}');

        // Update the open chat immediately after the payment request is
        // accepted by the discount API; the status API can finish afterward.
        widget.onPaymentInitiated(finalPrice);

        // Now update the order status to "Payment Requested"
        final currentStatus =
            widget.orderData?['status'] as String? ?? 'Interested';
        final currentSystemLabel =
            widget.orderData?['system_label'] as String? ?? 'Interested';

        print('========================================');
        print('UPDATE ORDER STATUS - PAYMENT REQUESTED:');
        print('Order ID: ${widget.orderId}');
        print('Old Status: $currentStatus');
        print('New Status: Payment Requested');
        print('========================================');

        final statusResponse = await OrderServices.updateOrderStatus(
          widget.orderId,
          currentStatus,
          currentSystemLabel,
          'Payment Requested',
          'Payment Requested',
          3,
        );

        if (statusResponse.statusCode == 200 ||
            statusResponse.statusCode == 201) {
          final statusResponseData = jsonDecode(statusResponse.body);
          print('Update Status Response: ${jsonEncode(statusResponseData)}');

          if (mounted) {
            AppMessenger.showSnackBar(
              context,
              const SnackBar(
                content: Text('Payment request initiated successfully!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        } else {
          print('Failed to update status: ${statusResponse.statusCode}');
          // Still call onPaymentInitiated even if status update fails
          if (mounted) {
            AppMessenger.showSnackBar(
              context,
              const SnackBar(
                content: Text('Payment initiated but status update failed'),
                backgroundColor: Colors.orange,
              ),
            );
          }
        }
      } else {
        throw Exception('Failed to update order: ${response.statusCode}');
      }
    } catch (e) {
      print('Error initiating payment in bottom sheet: $e');
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
        AppMessenger.showSnackBar(
          context,
          const SnackBar(
            content: Text(
              'Could not start payment. Please try again.',
            ),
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
    final screenHeight = size.height;
    final isTablet = screenWidth > 600;

    final finalPrice = _calculateFinalPrice();
    final discountedAmount = finalPrice < 0 ? 0 : finalPrice;
    final gstPercent = 18;
    final platformFeePercent = 10;
    // Platform fee and GST are both calculated on the discounted amount.
    final platformFee = (discountedAmount * platformFeePercent / 100).round();
    final gstAmount = (discountedAmount * gstPercent / 100).round();
    final totalAmount = discountedAmount + platformFee + gstAmount;

    final contentWidth = isTablet ? 520.0 : screenWidth;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isTablet ? 600.0 : double.infinity,
          ),
          child: Container(
            height: screenHeight * 0.9,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF1D1D24),
                  Color(0xFF131317),
                ],
              ),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(28.r),
                topRight: Radius.circular(28.r),
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.55),
                  blurRadius: 28,
                  offset: const Offset(0, -6),
                ),
              ],
            ),
            child: Column(
              children: [
                // Drag handle
                Container(
                  margin: EdgeInsets.only(
                    top: screenHeight * 0.014,
                    bottom: screenHeight * 0.012,
                  ),
                  width: 44.w,
                  height: 4.5.h,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                ),

                // Header
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: contentWidth * 0.05),
                  child: Row(
                    children: [
                      Center(
                        child: AppBarCircularBackLeading(
                          onTap: () => Navigator.of(context).pop(),
                          leftInset: 0,
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            'Confirm Final Amount',
                            style: AppFonts.boldStyle(
                              color: Colors.white,
                              fontSize: (contentWidth * 0.048).clamp(17.0, 22.0),
                              letterSpacing: -0.2,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ),
                      ),
                      SizedBox(width: 40.w),
                    ],
                  ),
                ),
                SizedBox(height: screenHeight * 0.016),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                SizedBox(height: screenHeight * 0.018),

                // Scrollable content
                Expanded(
                  child: SingleChildScrollView(
                    padding:
                        EdgeInsets.symmetric(horizontal: contentWidth * 0.05),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Your Event Price
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: contentWidth * 0.042,
                            vertical: screenHeight * 0.016,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E1E26),
                            borderRadius: BorderRadius.circular(16.r),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.08),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Your Event Price',
                                style: AppFonts.regularStyle(
                                  color: Colors.white.withValues(alpha: 0.78),
                                  fontSize:
                                      (contentWidth * 0.038).clamp(14.0, 17.0),
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                              ShaderMask(
                                shaderCallback: (bounds) => const LinearGradient(
                                  colors: [
                                    Color(0xFFFFB74D),
                                    AppColors.rainbowAccent,
                                  ],
                                ).createShader(bounds),
                                child: Text(
                                  '₹${_formatCurrency(widget.originalPrice)}',
                                  style: AppFonts.boldStyle(
                                    color: Colors.white,
                                    fontSize: (contentWidth * 0.046)
                                        .clamp(16.0, 21.0),
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.022),

                        // Add Your Discount
                        Text(
                          'Add Your Discount %:',
                          style: AppFonts.boldStyle(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: (contentWidth * 0.036).clamp(13.5, 16.0),
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                        SizedBox(height: screenHeight * 0.012),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _discountPercentController,
                                keyboardType: TextInputType.number,
                                cursorColor: AppColors.rainbowAccent,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d+\.?\d{0,2}')),
                                ],
                                onChanged: _onDiscountPercentChanged,
                                decoration: InputDecoration(
                                  hintText: '10%',
                                  hintStyle: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.34),
                                    fontSize:
                                        (contentWidth * 0.038).clamp(14.0, 16.0),
                                  ),
                                  suffixText: '%',
                                  suffixStyle: TextStyle(
                                    color: AppColors.rainbowAccent
                                        .withValues(alpha: 0.9),
                                    fontWeight: FontWeight.w600,
                                    fontSize:
                                        (contentWidth * 0.038).clamp(14.0, 16.0),
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFF15151C),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14.r),
                                    borderSide: BorderSide(
                                      color:
                                          Colors.white.withValues(alpha: 0.12),
                                      width: 1,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14.r),
                                    borderSide: const BorderSide(
                                      color: AppColors.rainbowAccent,
                                      width: 1.5,
                                    ),
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14.r),
                                  ),
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: contentWidth * 0.036,
                                    vertical: screenHeight * 0.016,
                                  ),
                                ),
                                style: AppFonts.boldStyle(
                                  color: Colors.white,
                                  fontSize:
                                      (contentWidth * 0.04).clamp(14.5, 17.0),
                                ),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: contentWidth * 0.025),
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10.w,
                                  vertical: 6.h,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF23232D),
                                  borderRadius: BorderRadius.circular(20.r),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.1),
                                  ),
                                ),
                                child: Text(
                                  'or',
                                  style: AppFonts.regularStyle(
                                    color: Colors.white.withValues(alpha: 0.65),
                                    fontSize:
                                        (contentWidth * 0.032).clamp(12.0, 14.0),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _discountAmountController,
                                keyboardType: TextInputType.number,
                                cursorColor: AppColors.rainbowAccent,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                onChanged: _onDiscountAmountChanged,
                                decoration: InputDecoration(
                                  hintText: '8000',
                                  hintStyle: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.34),
                                    fontSize:
                                        (contentWidth * 0.038).clamp(14.0, 16.0),
                                  ),
                                  prefixText: '₹ ',
                                  prefixStyle: TextStyle(
                                    color: AppColors.rainbowAccent
                                        .withValues(alpha: 0.9),
                                    fontWeight: FontWeight.w600,
                                    fontSize:
                                        (contentWidth * 0.038).clamp(14.0, 16.0),
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFF15151C),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14.r),
                                    borderSide: BorderSide(
                                      color:
                                          Colors.white.withValues(alpha: 0.12),
                                      width: 1,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14.r),
                                    borderSide: const BorderSide(
                                      color: AppColors.rainbowAccent,
                                      width: 1.5,
                                    ),
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14.r),
                                  ),
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: contentWidth * 0.036,
                                    vertical: screenHeight * 0.016,
                                  ),
                                ),
                                style: AppFonts.boldStyle(
                                  color: Colors.white,
                                  fontSize:
                                      (contentWidth * 0.04).clamp(14.5, 17.0),
                                ),
                              ),
                            ),
                          ],
                        ),

                        // Error message display
                        if (_errorMessage != null) ...[
                          SizedBox(height: screenHeight * 0.012),
                          Container(
                            padding: EdgeInsets.all(contentWidth * 0.032),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12.r),
                              border: Border.all(
                                color: const Color(0xFFEF4444)
                                    .withValues(alpha: 0.45),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.error_outline_rounded,
                                  color: const Color(0xFFF87171),
                                  size: (contentWidth * 0.048).clamp(18.0, 22.0),
                                ),
                                SizedBox(width: contentWidth * 0.025),
                                Expanded(
                                  child: Text(
                                    _errorMessage!,
                                    style: AppFonts.regularStyle(
                                      color: const Color(0xFFFCA5A5),
                                      fontSize: (contentWidth * 0.034)
                                          .clamp(12.5, 15.0),
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        SizedBox(height: screenHeight * 0.022),

                        // Final Discount Amount
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(1.5),
                          decoration: BoxDecoration(
                            gradient: AppColors.rainbowGradient,
                            borderRadius: BorderRadius.circular(18.r),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.rainbowAccent
                                    .withValues(alpha: 0.18),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Container(
                            width: double.infinity,
                            padding: EdgeInsets.symmetric(
                              horizontal: contentWidth * 0.045,
                              vertical: screenHeight * 0.02,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF252330),
                                  Color(0xFF191922),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(16.5.r),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '₹${_formatCurrency(finalPrice)}',
                                  style: AppFonts.boldStyle(
                                    color: Colors.white,
                                    fontSize:
                                        (contentWidth * 0.068).clamp(24.0, 32.0),
                                    letterSpacing: -0.5,
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                                SizedBox(height: screenHeight * 0.006),
                                Text(
                                  'This is the final agreed price for the booking.',
                                  style: AppFonts.regularStyle(
                                    color: Colors.white.withValues(alpha: 0.68),
                                    fontSize:
                                        (contentWidth * 0.033).clamp(12.5, 14.5),
                                  ),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.022),

                        // Price Breakdown
                        Container(
                          padding: EdgeInsets.all(contentWidth * 0.045),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E1E26),
                            borderRadius: BorderRadius.circular(18.r),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.08),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.22),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              _buildBreakdownRow(
                                'Amount',
                                '₹${_formatCurrency(discountedAmount)}',
                                contentWidth,
                              ),
                              SizedBox(height: screenHeight * 0.012),
                              _buildBreakdownRow(
                                'GST $gstPercent%',
                                '₹${_formatCurrency(gstAmount)}',
                                contentWidth,
                              ),
                              SizedBox(height: screenHeight * 0.012),
                              _buildBreakdownRow(
                                'Platform Fee 10%',
                                '₹${_formatCurrency(platformFee)}',
                                contentWidth,
                              ),
                              SizedBox(height: screenHeight * 0.014),
                              Divider(
                                height: 1,
                                color: Colors.white.withValues(alpha: 0.10),
                              ),
                              SizedBox(height: screenHeight * 0.014),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Total',
                                    style: AppFonts.boldStyle(
                                      color: Colors.white,
                                      fontSize: (contentWidth * 0.044)
                                          .clamp(16.0, 20.0),
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                  ShaderMask(
                                    shaderCallback: (bounds) =>
                                        const LinearGradient(
                                      colors: [
                                        Color(0xFFFFC168),
                                        AppColors.rainbowAccent,
                                      ],
                                    ).createShader(bounds),
                                    child: Text(
                                      '₹${_formatCurrency(totalAmount)}',
                                      style: AppFonts.boldStyle(
                                        color: Colors.white,
                                        fontSize: (contentWidth * 0.052)
                                            .clamp(18.0, 24.0),
                                      ),
                                      textScaler: const TextScaler.linear(1.0),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.018),

                        // Important Note
                        Container(
                          padding: EdgeInsets.all(contentWidth * 0.036),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF9F1C)
                                .withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(14.r),
                            border: Border.all(
                              color: const Color(0xFFFF9F1C)
                                  .withValues(alpha: 0.30),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Icon(
                                  Icons.info_outline_rounded,
                                  color: const Color(0xFFFFB74D),
                                  size: (contentWidth * 0.046).clamp(17.0, 20.0),
                                ),
                              ),
                              SizedBox(width: contentWidth * 0.028),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'The customer will pay a 10% platform fee now to confirm the booking.',
                                      style: AppFonts.regularStyle(
                                        color: const Color(0xFFFFE0B2),
                                        fontSize: (contentWidth * 0.032)
                                            .clamp(12.0, 14.0),
                                        height: 1.35,
                                      ),
                                      textScaler: const TextScaler.linear(1.0),
                                    ),
                                    SizedBox(height: screenHeight * 0.005),
                                    Text(
                                      'GST 18% and platform fee are charged on the final amount (exclusive of the base price).',
                                      style: AppFonts.regularStyle(
                                        color: const Color(0xFFFFCC80)
                                            .withValues(alpha: 0.88),
                                        fontSize: (contentWidth * 0.03)
                                            .clamp(11.5, 13.5),
                                        height: 1.35,
                                      ),
                                      textScaler: const TextScaler.linear(1.0),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.024),

                        // Action Buttons
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: SizedBox(
                                height: 50.h,
                                child: OutlinedButton(
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => Navigator.of(context).pop(),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.04),
                                    side: BorderSide(
                                      color:
                                          Colors.white.withValues(alpha: 0.22),
                                      width: 1.2,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14.r),
                                    ),
                                    padding: EdgeInsets.symmetric(
                                        horizontal: contentWidth * 0.02),
                                  ),
                                  child: Text(
                                    'Cancel',
                                    style: AppFonts.boldStyle(
                                      color: Colors.white.withValues(alpha: 0.9),
                                      fontSize: (contentWidth * 0.038)
                                          .clamp(14.0, 16.0),
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: contentWidth * 0.03),
                            Expanded(
                              flex: 3,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14.r),
                                  boxShadow: (_isSubmitting ||
                                          _calculateFinalPrice() < 0)
                                      ? null
                                      : [
                                          BoxShadow(
                                            color: AppColors.rainbowAccent
                                                .withValues(alpha: 0.35),
                                            blurRadius: 14,
                                            offset: const Offset(0, 5),
                                          ),
                                        ],
                                ),
                                child: GradientButton(
                                  onPressed: (_isSubmitting ||
                                          _calculateFinalPrice() < 0)
                                      ? null
                                      : _confirmPayment,
                                  height: 50.h,
                                  borderRadius: 14.r,
                                  padding: EdgeInsets.symmetric(
                                      horizontal: contentWidth * 0.025),
                                  child: _isSubmitting
                                      ? SizedBox(
                                          width: 20.w,
                                          height: 20.w,
                                          child:
                                              const CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          'Confirm & Request Advance',
                                          style: AppFonts.boldStyle(
                                            color: Colors.white,
                                            fontSize: (contentWidth * 0.035)
                                                .clamp(13.0, 15.5),
                                          ),
                                          textScaler:
                                              const TextScaler.linear(1.0),
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: screenHeight * 0.016),

                        // Terms & Conditions
                        Center(
                          child: Text(
                            'Terms & Conditions',
                            style: AppFonts.regularStyle(
                              color: Colors.white.withValues(alpha: 0.48),
                              fontSize:
                                  (contentWidth * 0.03).clamp(11.5, 13.5),
                              decoration: TextDecoration.underline,
                            ).copyWith(
                              decorationColor:
                                  Colors.white.withValues(alpha: 0.48),
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.024),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBreakdownRow(String label, String value, double screenWidth,
      {bool isBold = false}) {
    final fontSize = (screenWidth * 0.037).clamp(13.5, 16.0);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: isBold
              ? AppFonts.boldStyle(
                  color: Colors.white,
                  fontSize: fontSize,
                )
              : AppFonts.regularStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: fontSize,
                ),
          textScaler: const TextScaler.linear(1.0),
        ),
        Text(
          value,
          style: AppFonts.boldStyle(
            color: Colors.white.withValues(alpha: isBold ? 1.0 : 0.92),
            fontSize: fontSize,
          ),
          textScaler: const TextScaler.linear(1.0),
        ),
      ],
    );
  }

  String _formatCurrency(int amount) {
    return amount.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
        );
  }
}

/// Thin outlined paper-plane, so the send-button gradient shows through.
class _OutlinedSendIconPainter extends CustomPainter {
  final Color color;

  const _OutlinedSendIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.1
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final w = size.width;
    final h = size.height;

    // Outer paper-plane pointing top-right.
    final outline = Path()
      ..moveTo(w * 0.08, h * 0.42)
      ..lineTo(w * 0.92, h * 0.12)
      ..lineTo(w * 0.48, h * 0.92)
      ..lineTo(w * 0.42, h * 0.58)
      ..close();

    // Center fold so the body stays hollow.
    final fold = Path()
      ..moveTo(w * 0.92, h * 0.12)
      ..lineTo(w * 0.42, h * 0.58)
      ..lineTo(w * 0.08, h * 0.42);

    canvas.drawPath(outline, paint);
    canvas.drawPath(fold, paint);
  }

  @override
  bool shouldRepaint(covariant _OutlinedSendIconPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _ChatBubbleAnimation extends StatefulWidget {
  final Widget child;
  final bool isSent;
  final bool animate;

  const _ChatBubbleAnimation({
    super.key,
    required this.child,
    required this.isSent,
    this.animate = true,
  });

  @override
  State<_ChatBubbleAnimation> createState() => _ChatBubbleAnimationState();
}

class _ChatBubbleAnimationState extends State<_ChatBubbleAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );
    _slideAnimation = Tween<Offset>(
      begin: widget.isSent
          ? const Offset(0.08, 0.20)
          : const Offset(-0.08, 0.20),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));
    _scaleAnimation = Tween<double>(
      begin: 0.92,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));

    if (widget.animate) {
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate && _controller.value == 1.0) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: ScaleTransition(
          scale: _scaleAnimation,
          alignment:
              widget.isSent ? Alignment.bottomRight : Alignment.bottomLeft,
          child: widget.child,
        ),
      ),
    );
  }
}

