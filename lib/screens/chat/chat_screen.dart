///// old version
import 'dart:convert';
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
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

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
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ChatServices _chatServices = ChatServices();
  bool _isLoadingMessages = true;
  List<Map<String, dynamic>> _messages = [];
  int? _currentUserId;
  int? _currentPRId;
  String? _businessType;
  bool _paymentInitiated = false;
  int? _talentPrice;
  String? _currentStatus;
  String? _currentSystemLabel;
  String? _currentUserName; // Store current user's name
  String? _currentUserImage; // Store current user's profile image
  String? _chatType; // Determined chat type for this conversation
  Map<String, dynamic>? _fetchedOrderData;
  late String _displayContactName; // Local display name that can be updated
  final ValueNotifier<bool> _hasText = ValueNotifier<bool>(false);
  @override
  void initState() {
    super.initState();
    _displayContactName = widget.contactName;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      globals.currentlyOpenOrderId = widget.orderId;
      globals.currentlyIsPrivate = widget.isPrivateChat;
      ref.read(activeChatOrderIdProvider.notifier).state = widget.orderId;
    });
    _initializeUserData();
    _loadChatMessages(initialLoad: true);
    _fetchOrderDetails();
    _messageController.addListener(() {
      _hasText.value = _messageController.text.trim().isNotEmpty;
    });
  }

  @override
  void dispose() {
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
      _currentStatus = widget.orderData!['status'] as String?;
      _currentSystemLabel = widget.orderData!['system_label'] as String?;
      // Treat "payment initiated" as active only while the order is still
      // in Payment Requested state; once confirmed, consider it completed.
      _paymentInitiated = widget.orderData!['payment_initiated'] == true &&
          _currentSystemLabel == 'Payment Requested';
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
      final response = await OrderServices.getOrderById(widget.orderId);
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
            _paymentInitiated = orderData['payment_initiated'] == true &&
                systemLower == 'payment requested';
            payNeed = userIdFromHive != null &&
                orderCustomerId != null &&
                userIdFromHive == orderCustomerId &&
                systemLower == 'payment requested' &&
                _paymentInitiated;

            finalPay = (resolvedPrice ?? 0).toDouble();
            loadingEventData = false;
          });
          _scheduleOpenPaymentIfNeeded();
        }
      }
    } catch (e) {
      print('Error fetching order details in Chat Screen: $e');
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

  Future<void> _loadChatMessages({bool initialLoad = false}) async {
    if (!mounted) return;

    if (initialLoad) {
      setState(() {
        _isLoadingMessages = true;
      });
    }

    try {
      // Fetch all messages
      final response = await _chatServices.fetchChatByOrderId(widget.orderId);

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);

        if (data['success'] == 1 && data['result'] != null) {
          final result = data['result'];
          final List<dynamic> chatData = result['data'] ?? [];

          if (chatData.isNotEmpty) {
            final chatHistory = chatData[0];
            final List<dynamic> allChats = chatHistory['individual_chat'] ?? [];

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

            setState(() {
              _messages = individualChat.map((message) {
                return _mapApiMessageToUIMessage(message);
              }).toList();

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

            // Scroll optimization: jump to bottom on initial load, animate otherwise
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_scrollController.hasClients) {
                if (initialLoad) {
                  _scrollController
                      .jumpTo(_scrollController.position.maxScrollExtent);
                } else {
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
          }
        } else {
          setState(() {
            _messages = [];
            _isLoadingMessages = false;
          });
        }
      }
    } catch (e) {
      print('Error loading chat messages: $e');
      if (mounted) {
        setState(() {
          _messages = [];
          _isLoadingMessages = false;
        });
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

    return {
      'message': apiMessage['message'] ?? '',
      'timestamp': formattedTimestamp,
      'rawTimestamp': rawDateTime, // Added for date grouping
      'isSent': isSent,
      'profileImage': profileImageToUse,
      'type': apiMessage['type'] ?? 'text',
      'imageUrl': apiMessage['image_url'],
      'messageId': apiMessage['message_id'],
      'senderType': actualSenderType, // Add sender type for UI display
      'senderName': messageSenderName, // Add sender name for UI display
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

  Widget _buildDateSeparator(String label, double screenWidth) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 20.h),
      child: Row(
        children: [
          Expanded(child: Divider(color: Colors.grey[800], thickness: 0.5)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey[500],
                fontSize: screenWidth * 0.035,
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

  String _formatMessageTimestamp(DateTime dateTime) {
    final hour = dateTime.hour;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'pm' : 'am';
    final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    return '$displayHour.$minute $period';
  }

  Future<void> _sendMessage({bool sendPushNotification = true}) async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;

    // Clear input immediately for better UX
    _messageController.clear();

    // Add message to UI optimistically
    final optimisticMessage = {
      'message': message,
      'timestamp': _formatMessageTimestamp(DateTime.now()),
      'isSent': true,
      'profileImage':
          HiveStorageService.getProfileImage() ?? 'assets/images/profile.png',
      'type': 'text',
      'messageId': _messages.length + 1,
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
        // (customer_pr messages will also be visible in customer view)
        response = await _chatServices.sendCustomerChatMessage(
          orderId: widget.orderId,
          message: message,
          customerId: _currentUserId!,
          customerName: _currentUserName ?? 'Customer',
          chatType:
              'customer_talent', // Customer messages go to customer_talent chat
          senderImage: _currentUserImage,
        );
      }

      if (response != null) {
        if (response.statusCode == 200 || response.statusCode == 201) {
          print('Message sent successfully');
          final responseData = jsonDecode(response.body);
          print('Send Message Response: ${jsonEncode(responseData)}');

          if (sendPushNotification) {
            // --- Trigger Push Notifications ---
            final String eventName =
                _fetchedOrderData?['user_event_name'] ?? 'Chat Message';
            final int? prId = _fetchedOrderData?['publicrelation_id'] != null
                ? int.tryParse(
                    _fetchedOrderData!['publicrelation_id'].toString())
                : null;
            final int? customerId = _fetchedOrderData?['customer_id'] != null
                ? int.tryParse(_fetchedOrderData!['customer_id'].toString())
                : null;
            final int? orderTalentId = _fetchedOrderData?['product_id'] != null
                ? int.tryParse(_fetchedOrderData!['product_id'].toString())
                : (_fetchedOrderData?['talent_id'] != null
                    ? int.tryParse(_fetchedOrderData!['talent_id'].toString())
                    : null);
            final String timestamp = DateTime.now().toIso8601String();

            if (_businessType == 'talent') {
              if (widget.isPrivateChat) {
                if (prId != null) {
                  TalentChatNotificationService.sendNotificationToPR(
                    prId: prId,
                    message: message,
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
                // Group-style: notify both PR and Customer when available.
                if (prId != null && customerId != null) {
                  TalentChatNotificationService.sendGroupNotificationToPR(
                    prId: prId,
                    customerId: customerId,
                    message: message,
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
                  // Fallback when PR is not assigned yet.
                  TalentChatNotificationService.sendNotificationToCustomer(
                    customerId: customerId,
                    message: message,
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
              if (widget.isPrivateChat) {
                if (orderTalentId != null) {
                  PRNotificationService.sendNotificationToTalent(
                      talentId: orderTalentId,
                      message: message,
                      timestamp: timestamp,
                      orderId: widget.orderId,
                      eventName: eventName,
                      senderName: (_currentUserName != null &&
                              _currentUserName!.isNotEmpty)
                          ? _currentUserName!
                          : 'PR',
                      senderImage: _currentUserImage ?? '');
                }
              } else {
                if (orderTalentId != null && customerId != null) {
                  // Group-style: notify both Talent and Customer.
                  final String senderNameForNotification =
                      (_currentUserName != null && _currentUserName!.isNotEmpty)
                          ? _currentUserName!
                          : 'PR';

                  PRNotificationService.sendGroupNotificationToTalent(
                    talentId: orderTalentId,
                    customerId: customerId,
                    message: message,
                    timestamp: timestamp,
                    orderId: widget.orderId,
                    eventName: eventName,
                    senderName: senderNameForNotification,
                    senderImage: _currentUserImage ?? '',
                  );
                } else if (customerId != null) {
                  // Fallback: notify only customer when talent is missing.
                  final String talentSenderName =
                      (_fetchedOrderData?['talent_name']?.toString() ?? '')
                              .isNotEmpty
                          ? _fetchedOrderData!['talent_name'].toString()
                          : 'Talent';

                  PRNotificationService.sendNotificationToCustomer(
                    customerId: customerId,
                    message: message,
                    timestamp: timestamp,
                    orderId: widget.orderId,
                    eventName: eventName,
                    senderName: talentSenderName,
                    senderImage: _currentUserImage ?? '',
                  );
                }
              }
            } else if (_businessType == 'customer') {
              if (prId != null) {
                if (orderTalentId != null) {
                  CustomerNotificationService.sendNotificationToCustomer(
                      talentID: orderTalentId,
                      prId: prId,
                      message: message,
                      timestamp: timestamp,
                      orderId: widget.orderId,
                      eventName: eventName,
                      senderName: (_currentUserName != null &&
                              _currentUserName!.isNotEmpty)
                          ? _currentUserName!
                          : 'Customer',
                      senderImage: _currentUserImage ?? '');
                }
              } else {
                if (orderTalentId != null) {
                  CustomerNotificationService
                      .sendIndividualNotificationToTalent(
                          talentID: orderTalentId,
                          message: message,
                          timestamp: timestamp,
                          orderId: widget.orderId,
                          eventName: eventName,
                          senderName: (_currentUserName != null &&
                                  _currentUserName!.isNotEmpty)
                              ? _currentUserName!
                              : 'Customer',
                          senderImage: _currentUserImage ?? '');
                }
              }
            }
          }
          // --- End Push Notifications ---

          // Refresh messages to get the latest from API without showing shimmer
          await _loadChatMessages(initialLoad: false);
        } else {
          throw Exception('Failed to send message: ${response.statusCode}');
        }
      }
    } catch (e) {
      print('Error sending message: $e');

      // Remove the optimistic message on error
      if (mounted) {
        setState(() {
          _messages.removeLast();
        });

        AppMessenger.showSnackBar(context, 
          const SnackBar(
            content: Text('Failed to send message. Please try again.'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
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

    // Listen for chat refreshes from Riverpod
    ref.listen(chatRefreshProvider, (previous, next) {
      if (next == widget.orderId) {
        print("🔄 Refreshing chat for order ${widget.orderId}");
        _loadChatMessages();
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
          child: Column(
            children: [
              // Header
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04,
                  vertical: screenHeight * 0.015,
                ),
                child: Row(
                  children: [
                    AppBarCircularBackLeading(
                      onTap: () => Navigator.pop(context),
                      leftInset: 0,
                    ),
                    SizedBox(width: screenWidth * 0.04),
                    // Contact profile image
                    ProfileImageWidget(
                      imageUrl: widget.contactImage ?? '',
                      assetPath: 'assets/images/profile.png',
                      size: screenWidth * 0.12,
                    ),
                    SizedBox(width: screenWidth * 0.03),
                    // Contact name
                    Expanded(
                      child: Text(
                        _displayContactName,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.05,
                          fontWeight: FontWeight.w600,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                  ],
                ),
              ),
              // Event Card (for talent only in regular chats, not in private chats)
              if (!widget.isPrivateChat)
                _buildEventCard(screenWidth, screenHeight),
              // Messages area
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.homeGradientBottom,
                  ),
                  child: _isLoadingMessages
                      ? _buildMessagesShimmer(screenWidth, screenHeight)
                      : _messages.isEmpty
                          ? _buildEmptyState(screenWidth, screenHeight)
                          : ListView.builder(
                              controller: _scrollController,
                              padding: EdgeInsets.all(screenWidth * 0.04),
                              itemCount: _messages.length,
                              itemBuilder: (context, index) {
                                final message = _messages[index];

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

                                return Column(
                                  children: [
                                    if (showDateLabel)
                                      _buildDateSeparator(
                                          dateLabel, screenWidth),
                                    _buildMessageBubble(
                                      message: message['message'] ?? '',
                                      timestamp:
                                          message['timestamp'] ?? 'Just now',
                                      isSent: message['isSent'] == true,
                                      profileImage: message['profileImage'] ??
                                          'assets/images/profile.png',
                                      messageType: message['type'] ?? 'text',
                                      imageUrl: message['imageUrl'],
                                      senderType: message['senderType'],
                                      senderName: message['senderName'],
                                      screenWidth: screenWidth,
                                      screenHeight: screenHeight,
                                    ),
                                  ],
                                );
                              },
                            ),
                ),
              ),

              // Message input area
              Container(
                padding: EdgeInsets.all(screenWidth * 0.04),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A1A),
                ),
                child: Padding(
                  padding: EdgeInsets.only(bottom: 16.h),
                  child: Row(
                    children: [
                      // Camera button
                      // GestureDetector(
                      //   onTap: () {

                      //     AppMessenger.showSnackBar(context, 
                      //       const SnackBar(
                      //         content: Text('Image picker will be added'),
                      //         duration: Duration(seconds: 2),
                      //       ),
                      //     );
                      //   },
                      //   child: Container(
                      //     padding: EdgeInsets.all(screenWidth * 0.035),
                      //     decoration: BoxDecoration(
                      //       color: const Color(0xFF2A2A2A),
                      //       borderRadius: BorderRadius.circular(12),
                      //     ),
                      //     child: Icon(
                      //       Icons.camera_alt_outlined,
                      //       color: Colors.white,
                      //       size: screenWidth * 0.06,
                      //     ),
                      //   ),
                      // ),
                      // SizedBox(width: screenWidth * 0.03),
                      // Text input
                      Expanded(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.04,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2A2A2A),
                            borderRadius: BorderRadius.circular(25.r),
                          ),
                          child: TextField(
                            controller: _messageController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              hintText: 'Message...',
                              hintStyle: TextStyle(
                                color: Colors.grey[600],
                                fontSize: screenWidth * 0.04,
                              ),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                vertical: screenHeight * 0.015,
                              ),
                            ),
                            onSubmitted: (_) => _sendMessage(),
                          ),
                        ),
                      ),
                      SizedBox(width: screenWidth * 0.03),
                      ValueListenableBuilder<bool>(
                        valueListenable: _hasText,
                        builder: (context, hasText, _) {
                          return GestureDetector(
                            onTap: hasText ? _sendMessage : null,
                            child: Container(
                              width: screenWidth * 0.12,
                              height: screenWidth * 0.12,
                              decoration: BoxDecoration(
                                color: AppColors.rainbowAccent,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: CustomPaint(
                                size: Size(
                                  screenWidth * 0.055,
                                  screenWidth * 0.055,
                                ),
                                painter: _OutlinedSendIconPainter(
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(double screenWidth, double screenHeight) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 24.w,
                  vertical: 16.h,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      color: Colors.grey[600],
                      size: (screenWidth * 0.2).clamp(48.0, 88.0),
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      'Say something to get the conversation going',
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: screenWidth * 0.045,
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
    required String message,
    required String timestamp,
    required bool isSent,
    required String profileImage,
    required String messageType,
    String? imageUrl,
    String? senderType,
    String? senderName,
    required double screenWidth,
    required double screenHeight,
  }) {
    // For Talent/PR regular view, show sender name when viewing messages
    // from the other party on the same side. For private PR–Talent chat
    // and customer view, don't show sender names.
    final bool showSenderName = !widget.isPrivateChat &&
        (_businessType == 'talent' || _businessType == 'pr') &&
        isSent &&
        senderType != null &&
        ((_businessType == 'talent' && senderType == 'pr') ||
            (_businessType == 'pr' && senderType == 'talent'));
    return Padding(
      padding: EdgeInsets.only(bottom: screenHeight * 0.02),
      child: Row(
        mainAxisAlignment:
            isSent ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Profile image for received messages
          if (!isSent) ...[
            ProfileImageWidget(
              imageUrl: profileImage.startsWith('http') ? profileImage : null,
              assetPath: profileImage.startsWith('http') ? null : profileImage,
              size: screenWidth * 0.08,
            ),
            SizedBox(width: screenWidth * 0.02),
          ],

          // Message bubble
          Column(
            crossAxisAlignment:
                isSent ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              // Show sender name for Talent/PR view when viewing messages from the other party (same side)
              if (showSenderName && senderName != null) ...[
                Padding(
                  padding: EdgeInsets.only(bottom: screenHeight * 0.005),
                  child: Text(
                    senderName,
                    style: TextStyle(
                      color: senderType == 'talent'
                          ? const Color(0xFF4567D4)
                          : const Color(0xFFAC8E3F),
                      fontSize: screenWidth * 0.032,
                      fontWeight: FontWeight.w600,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                ),
              ],
              Container(
                constraints: BoxConstraints(
                  maxWidth: screenWidth * 0.7,
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04,
                  vertical: screenHeight * 0.015,
                ),
                decoration: BoxDecoration(
                  color: isSent
                      ? const Color(0xFF1B1B1D)
                      : const Color(0xFF101012),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(20.r),
                    topRight: Radius.circular(20.r),
                    bottomLeft: Radius.circular(isSent ? 20.r : 5.r),
                    bottomRight: Radius.circular(isSent ? 5.r : 20.r),
                  ),
                ),
                child: messageType == 'image' && imageUrl != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(10.r),
                        child: Image.network(
                          imageUrl,
                          width: screenWidth * 0.5,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              padding: EdgeInsets.all(screenWidth * 0.04),
                              child: Icon(
                                Icons.image_not_supported,
                                color: Colors.white,
                                size: screenWidth * 0.1,
                              ),
                            );
                          },
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Container(
                              width: screenWidth * 0.5,
                              height: screenWidth * 0.5,
                              child: Center(
                                child: GradientCircularProgressIndicator(value: loadingProgress.expectedTotalBytes !=
                                          null
                                      ? loadingProgress.cumulativeBytesLoaded /
                                          loadingProgress.expectedTotalBytes!
                                      : null),
                              ),
                            );
                          },
                        ),
                      )
                    : Text(
                        message,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.04,
                          height: 1.4,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
              ),
              SizedBox(height: screenHeight * 0.005),
              Text(
                timestamp,
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: screenWidth * 0.03,
                ),
                textScaler: const TextScaler.linear(1.0),
              ),
            ],
          ),

          // Profile image for sent messages
          if (isSent) ...[
            SizedBox(width: screenWidth * 0.02),
            ProfileImageWidget(
              imageUrl: profileImage.startsWith('http') ? profileImage : null,
              assetPath: profileImage.startsWith('http') ? null : profileImage,
              size: screenWidth * 0.08,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMessagesShimmer(double screenWidth, double screenHeight) {
    return ListView.builder(
      padding: EdgeInsets.all(screenWidth * 0.04),
      itemCount: 5,
      itemBuilder: (context, index) {
        final isSent = index % 2 == 0;
        return Padding(
          padding: EdgeInsets.only(bottom: screenHeight * 0.02),
          child: Row(
            mainAxisAlignment:
                isSent ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Profile shimmer for received messages
              if (!isSent) ...[
                ShimmerWidget.rectangular(
                  height: screenWidth * 0.08,
                  width: screenWidth * 0.08,
                  borderRadius: screenWidth * 0.04,
                ),
                SizedBox(width: screenWidth * 0.02),
              ],

              // Message bubble shimmer
              Column(
                crossAxisAlignment:
                    isSent ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  ShimmerWidget.rectangular(
                    height: screenHeight * 0.08,
                    width: screenWidth * 0.5,
                    borderRadius: 20,
                  ),
                  SizedBox(height: screenHeight * 0.005),
                  ShimmerWidget.rectangular(
                    height: screenHeight * 0.015,
                    width: screenWidth * 0.15,
                    borderRadius: 4,
                  ),
                ],
              ),

              // Profile shimmer for sent messages
              if (isSent) ...[
                SizedBox(width: screenWidth * 0.02),
                ShimmerWidget.rectangular(
                  height: screenWidth * 0.08,
                  width: screenWidth * 0.08,
                  borderRadius: screenWidth * 0.04,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildEventCard(double screenWidth, double screenHeight) {
    final orderData = _fetchedOrderData ?? widget.orderData;
    if (orderData == null) return SizedBox.shrink();

    final eventName = orderData['user_event_name'] ?? 'Event';
    final eventDate = orderData['event_date'] ?? '';
    final forms = orderData['forms'] as List?;
    final eventTime =
        forms != null && forms.isNotEmpty ? forms[0]['event_time'] ?? '' : '';
    final address =
        forms != null && forms.isNotEmpty ? forms[0]['address'] ?? '' : '';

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

    return Container(
      margin: EdgeInsets.all(screenWidth * 0.04),
      padding: EdgeInsets.all(screenWidth * 0.04),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F5DC),
        borderRadius: BorderRadius.circular(15.r),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: screenWidth * 0.12,
                height: screenWidth * 0.12,
                decoration: BoxDecoration(
                  gradient: AppColors.rainbowGradient,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Icon(
                  Icons.calendar_today,
                  color: const Color(0xFF131313),
                  size: screenWidth * 0.06,
                ),
              ),
              SizedBox(width: screenWidth * 0.03),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eventName,
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: screenWidth * 0.045,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: screenHeight * 0.005),
                    Text(
                      '$formattedDate | $eventTime',
                      style: TextStyle(
                        color: Colors.black87,
                        fontSize: screenWidth * 0.035,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: screenHeight * 0.003),
                    Text(
                      address,
                      style: TextStyle(
                        color: Colors.black87,
                        fontSize: screenWidth * 0.035,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: screenHeight * 0.01),
          Align(
              alignment: Alignment.centerRight,
              child: _buildPaymentButton(screenWidth, screenHeight)),
        ],
      ),
    );
  }

  Widget _buildPaymentButton(
    double screenWidth,
    double screenHeight,
  ) {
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
      );
    }

    // TALENT VIEW
    if (isTalent) {
      // 1) Confirmed → show Paid (read-only)
      if (statusLower == 'confirmed') {
        return _paymentButton(
          text: 'Paid',
          color: const Color(0xFF16A34A),
          onPressed: null,
          screenWidth: screenWidth,
          screenHeight: screenHeight,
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
        );
      }

      // 3) Interested / other → allow Initiate Payment
      return _paymentButton(
        text: 'Initiate Payment',
        gradient: AppColors.rainbowGradient,
        onPressed: _showPaymentDialog,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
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
        );
      }

      if (statusLower == 'payment requested') {
        return _paymentButton(
          text: 'Payment Initiated',
          gradient: AppColors.rainbowGradient,
          onPressed: null,
          screenWidth: screenWidth,
          screenHeight: screenHeight,
        );
      }

      return _paymentButton(
        text: 'Payment Not Yet Initiated',
        color: Colors.grey[600]!,
        onPressed: null,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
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
  }) {
    final isDisabled = onPressed == null;
    final fillColor = color ?? AppColors.rainbowAccent;
    final labelColor = Colors.white;

    return GestureDetector(
      onTap: onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(
          horizontal: screenWidth * 0.045,
          vertical: screenHeight * 0.014,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12.r),
          color: fillColor,
          boxShadow: isDisabled || color == null
              ? []
              : [
                  BoxShadow(
                    color: color.withOpacity(0.35),
                    blurRadius: 10.r,
                    offset: Offset(0, 4.h),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              text,
              style: TextStyle(
                color: labelColor,
                fontSize: screenWidth * 0.035,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3.sp,
              ),
            ),
          ],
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
            AppMessenger.showSnackBar(context, 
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

        AppMessenger.showSnackBar(context, 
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

      AppMessenger.showSnackBar(context, 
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
        AppMessenger.showSnackBar(context, 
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
        AppMessenger.showSnackBar(context, 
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
      final fromForm = (form['address'] ?? form['event_location'] ?? '')
          .toString()
          .trim();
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

    final topLevel = (orderData['address'] ?? orderData['location'] ?? '')
        .toString()
        .trim();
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
      AppMessenger.showSnackBar(context, 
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
            widget.onPaymentInitiated(finalPrice);
            AppMessenger.showSnackBar(context, 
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
            widget.onPaymentInitiated(finalPrice);
            AppMessenger.showSnackBar(context, 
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
        AppMessenger.showSnackBar(context, 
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

    final finalPrice = _calculateFinalPrice();
    final discountedAmount = finalPrice < 0 ? 0 : finalPrice;
    final gstPercent = 18;
    final platformFeePercent = 10;
    // Platform fee and GST are both calculated on the discounted amount.
    final platformFee = (discountedAmount * platformFeePercent / 100).round();
    final gstAmount = (discountedAmount * gstPercent / 100).round();
    final totalAmount = discountedAmount + platformFee + gstAmount;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: screenHeight * 0.9,
        decoration: BoxDecoration(
          color: const Color(0xFFF5F5DC),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(25.r),
            topRight: Radius.circular(25.r),
          ),
        ),
        child: Column(
          children: [
            // Drag handle
            Container(
              margin: EdgeInsets.symmetric(vertical: screenHeight * 0.015),
              width: screenWidth * 0.15,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey[400],
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),

            // Header
            Padding(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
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
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: screenWidth * 0.05,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                  ),
                  SizedBox(width: screenWidth * 0.06),
                ],
              ),
            ),
            SizedBox(height: screenHeight * 0.02),

            // Scrollable content
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Your Event Price
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Your Event Price',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: screenWidth * 0.04,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                        GradientColorize(
                          child: Text(
                          '₹${_formatCurrency(widget.originalPrice)}',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.045,
                            fontWeight: FontWeight.bold,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                        ),
                      ],
                    ),
                    SizedBox(height: screenHeight * 0.02),

                    // Add Your Discount
                    Text(
                      'Add Your Discount %:',
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: screenWidth * 0.038,
                        fontWeight: FontWeight.w600,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _discountPercentController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d+\.?\d{0,2}')),
                            ],
                            onChanged: _onDiscountPercentChanged,
                            decoration: InputDecoration(
                              hintText: '10%',
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              contentPadding:
                                  EdgeInsets.all(screenWidth * 0.03),
                            ),
                            style: TextStyle(fontSize: screenWidth * 0.04),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: screenWidth * 0.02),
                          child: Text(
                            'or',
                            style: TextStyle(
                              color: Colors.black87,
                              fontSize: screenWidth * 0.035,
                            ),
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _discountAmountController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: _onDiscountAmountChanged,
                            decoration: InputDecoration(
                              hintText: '₹8000',
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              contentPadding:
                                  EdgeInsets.all(screenWidth * 0.03),
                            ),
                            style: TextStyle(fontSize: screenWidth * 0.04),
                          ),
                        ),
                      ],
                    ),

                    // Error message display
                    if (_errorMessage != null) ...[
                      SizedBox(height: screenHeight * 0.01),
                      Container(
                        padding: EdgeInsets.all(screenWidth * 0.03),
                        decoration: BoxDecoration(
                          color: Colors.red[50],
                          borderRadius: BorderRadius.circular(8.r),
                          border: Border.all(color: Colors.red[300]!, width: 1),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: Colors.red[700],
                              size: screenWidth * 0.05,
                            ),
                            SizedBox(width: screenWidth * 0.02),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: TextStyle(
                                  color: Colors.red[700],
                                  fontSize: screenWidth * 0.035,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    SizedBox(height: screenHeight * 0.02),

                    // Final Discount Amount
                    Container(
                      padding: EdgeInsets.all(screenWidth * 0.04),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10.r),
                        border: Border.all(
                            color: AppColors.rainbowAccent, width: 2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '₹${_formatCurrency(finalPrice)}',
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: screenWidth * 0.06,
                              fontWeight: FontWeight.bold,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                          SizedBox(height: screenHeight * 0.005),
                          Text(
                            'This is the final agreed price for the booking.',
                            style: TextStyle(
                              color: Colors.black87,
                              fontSize: screenWidth * 0.032,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.02),

                    // Price Breakdown
                    Container(
                      padding: EdgeInsets.all(screenWidth * 0.04),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      child: Column(
                        children: [
                          _buildBreakdownRow(
                            'Amount',
                            '₹${_formatCurrency(discountedAmount)}',
                            screenWidth,
                          ),
                          SizedBox(height: screenHeight * 0.01),
                          _buildBreakdownRow(
                            'GST $gstPercent%',
                            '₹${_formatCurrency(gstAmount)}',
                            screenWidth,
                          ),
                          SizedBox(height: screenHeight * 0.01),
                          _buildBreakdownRow(
                            'Platform Fee 10%',
                            '₹${_formatCurrency(platformFee)}',
                            screenWidth,
                          ),
                          SizedBox(height: screenHeight * 0.01),
                          Divider(color: Colors.grey[300]),
                          SizedBox(height: screenHeight * 0.01),
                          // _buildBreakdownRow(
                          //   'Total',
                          //   '₹${_formatCurrency(discountedAmount)} + ₹${_formatCurrency(gstAmount)}',
                          //   screenWidth,
                          //   isBold: true,
                          // ),
                          // SizedBox(height: screenHeight * 0.01),
                          // Divider(color: Colors.grey[300], thickness: 2),
                          // SizedBox(height: screenHeight * 0.01),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Total',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: screenWidth * 0.045,
                                  fontWeight: FontWeight.bold,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                              Text(
                                '₹${_formatCurrency(totalAmount)}',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: screenWidth * 0.05,
                                  fontWeight: FontWeight.bold,
                                ),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.015),

                    // Important Note
                    Container(
                      padding: EdgeInsets.all(screenWidth * 0.03),
                      decoration: BoxDecoration(
                        color: Colors.red[50],
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'The customer will pay a 10% platform fee now to confirm the booking.',
                            style: TextStyle(
                              color: Colors.red[700],
                              fontSize: screenWidth * 0.032,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                          SizedBox(height: screenHeight * 0.004),
                          Text(
                            'GST 18% and platform fee are charged on the final amount (exclusive of the base price).',
                            style: TextStyle(
                              color: Colors.red[700],
                              fontSize: screenWidth * 0.03,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.02),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _isSubmitting
                                ? null
                                : () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                  color: AppColors.rainbowAccent, width: 2),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                              padding: EdgeInsets.symmetric(
                                  vertical: screenHeight * 0.015),
                            ),
                            child: GradientColorize(
                              child: Text(
                              'Cancel',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenWidth * 0.04,
                                fontWeight: FontWeight.bold,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                            ),
                          ),
                        ),
                        SizedBox(width: screenWidth * 0.03),
                        Expanded(
                          child: GradientButton(
                            onPressed:
                                (_isSubmitting || _calculateFinalPrice() < 0)
                                    ? null
                                    : _confirmPayment,
                            borderRadius: 10,
                            padding: EdgeInsets.symmetric(
                                vertical: screenHeight * 0.015),
                            child: _isSubmitting
                                ? SizedBox(
                                    width: screenWidth * 0.05,
                                    height: screenWidth * 0.05,
                                    child: const GradientCircularProgressIndicator(strokeWidth: 2),
                                  )
                                : Text(
                                    'Confirm & Request Advance',
                                    style: TextStyle(
                                      color: Color(0xFF131313),
                                      fontSize: screenWidth * 0.038,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textScaler: const TextScaler.linear(1.0),
                                    textAlign: TextAlign.center,
                                  ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: screenHeight * 0.01),

                    // Terms & Conditions
                    Center(
                      child: Text(
                        'Terms & Conditions',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: screenWidth * 0.03,
                          decoration: TextDecoration.underline,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.02),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBreakdownRow(String label, String value, double screenWidth,
      {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.black87,
            fontSize: screenWidth * 0.038,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          ),
          textScaler: const TextScaler.linear(1.0),
        ),
        Text(
          value,
          style: TextStyle(
            color: Colors.black87,
            fontSize: screenWidth * 0.038,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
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
