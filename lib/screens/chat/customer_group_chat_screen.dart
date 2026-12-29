import 'package:house_of_talent/utils/app_messenger.dart';
// import 'package:house_of_talent/widgets/gradient_button.dart';
// import 'dart:convert';
// import 'dart:async';
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:house_of_talent/main.dart';
// import 'package:house_of_talent/services/chat_services.dart';
// import 'package:house_of_talent/services/local_storage_service.dart';
// import 'package:house_of_talent/services/hive_storage_service.dart';
// import 'package:house_of_talent/widgets/profile_image_widget.dart';
// import 'package:house_of_talent/widgets/shimmer_widgets.dart';

// class CustomerGroupChatScreen extends ConsumerStatefulWidget {
//   final Map<String, dynamic> orderData;

//   const CustomerGroupChatScreen({
//     super.key,
//     required this.orderData,
//   });

//   @override
//   ConsumerState<CustomerGroupChatScreen> createState() =>
//       _CustomerGroupChatScreenState();
// }

// class _CustomerGroupChatScreenState
//     extends ConsumerState<CustomerGroupChatScreen> {
//   final ScrollController _scrollController = ScrollController();
//   final TextEditingController _messageController = TextEditingController();
//   final GroupChatServices _groupChatServices = GroupChatServices();

//   List<Map<String, dynamic>> _messages = [];
//   bool _isLoading = true;
//   String? _customerName;
//   Timer? _pollingTimer;
//   int? _customerId;

//   @override
//   void initState() {
//     super.initState();
//     _initEverything();
//     _startPolling();
//   }

//   @override
//   void dispose() {
//     _pollingTimer?.cancel();
//     _scrollController.dispose();
//     _messageController.dispose();
//     super.dispose();
//   }

//   Future<void> _initEverything() async {
//     setState(() => _isLoading = true);
//     await _initializeChat();
//     setState(() => _isLoading = false);
//   }

//   void _startPolling() {
//     _pollingTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
//       _loadMessages(showLoading: false);
//     });
//   }

//   Future<void> _initializeChat() async {
//     _customerId = await LocalStorageService.getCurrentUserID();
//     _customerName = await LocalStorageService.getCurrentUsername();

//     await _loadMessages();
//   }

//   Future<void> _loadMessages({bool showLoading = true}) async {
//     try {
//       if (showLoading && mounted) {
//         setState(() => _isLoading = true);
//       }

//       final orderId =
//           widget.orderData['id'] ?? widget.orderData['order_id'] ?? 0;
//       final response = await _groupChatServices.fetchChatByOrderId(orderId);

//       if (!mounted) return;

//       final decoded = jsonDecode(response.body);
//       final data = decoded['result']['data'] as List;
//       final rawChatData = data.isNotEmpty ? data[0]['group_chat'] : [];

//       List<Map<String, dynamic>> messages = [];
//       if (rawChatData is List) {
//         messages = List<Map<String, dynamic>>.from(rawChatData);
//       } else if (rawChatData is Map) {
//         messages = [Map<String, dynamic>.from(rawChatData)];
//       }

//       if (mounted) {
//         setState(() {
//           _messages = messages;
//           if (showLoading) _isLoading = false;
//         });
//       }
//     } catch (e) {
//       print("Failed to load group chat: $e");
//       if (mounted && showLoading) {
//         setState(() => _isLoading = false);
//       }
//     }
//   }

//   Future<void> _sendMessage() async {
//     final message = _messageController.text.trim();
//     if (message.isEmpty || _customerId == null) return;

//     _messageController.clear();
//     final timestamp = DateTime.now().toIso8601String();

//     try {
//       final orderId =
//           widget.orderData['id'] ?? widget.orderData['order_id'] ?? 0;

//       await _groupChatServices.sendCustomerGroupMessage(
//         customerName: _customerName ?? "Customer",
//         orderId: orderId,
//         message: message,
//         customerId: _customerId!,
//       );

//       // Add optimistic message
//       final newMessage = {
//         "message_id": (_messages.isNotEmpty
//             ? (_messages.last['message_id'] ?? 0) + 1
//             : 1),
//         "id": _customerId,
//         "customer_id": _customerId,
//         "sender_name": _customerName ?? "Customer",
//         "message": message,
//         "type": "text",
//         "timestamp": timestamp,
//       };

//       setState(() {
//         _messages.add(newMessage);
//       });

//       _scrollToBottom();

//       // Reload to sync with server
//       await _loadMessages(showLoading: false);
//     } catch (e) {
//       AppMessenger.showSnackBar(context, 
//         SnackBar(content: Text("Failed to send message: $e")),
//       );
//     }
//   }

//   void _scrollToBottom() {
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       if (_scrollController.hasClients) {
//         _scrollController.animateTo(
//           _scrollController.position.maxScrollExtent,
//           duration: const Duration(milliseconds: 300),
//           curve: Curves.easeOut,
//         );
//       }
//     });
//   }

//   bool _isSentByCurrentUser(Map<String, dynamic> message) {
//     // Check if message was sent by customer (current user)
//     return (message.containsKey('id') && message['id'] == _customerId) ||
//         (message.containsKey('customer_id') &&
//             message['customer_id'] == _customerId);
//   }

//   String _getSenderName(Map<String, dynamic> message) {
//     return message['sender_name'] ?? 'Unknown';
//   }

//   @override
//   Widget build(BuildContext context) {
//     final screenWidth = MediaQuery.of(context).size.width;
//     final screenHeight = MediaQuery.of(context).size.height;

//     final eventName = widget.orderData['user_event_name'] ?? 'Group Chat';

//     return Container(
//       decoration: BoxDecoration(
//         gradient: LinearGradient(
//           begin: Alignment.topCenter,
//           end: Alignment.bottomCenter,
//           colors: [
//             AppColors.homeGradientTop,
//             AppColors.homeGradientBottom,
//           ],
//           stops: const [0.0, 0.2],
//         ),
//       ),
//       child: Scaffold(
//         backgroundColor: Colors.transparent,
//         body: SafeArea(
//           child: Column(
//             children: [
//               // Header
//               _buildHeader(screenWidth, screenHeight, eventName),

//               // Messages List
//               Expanded(
//                 child: _isLoading && _messages.isEmpty
//                     ? _buildMessagesShimmer(screenWidth, screenHeight)
//                     : _messages.isEmpty
//                         ? _buildEmptyState(screenWidth, screenHeight)
//                         : ListView.builder(
//                             controller: _scrollController,
//                             padding: EdgeInsets.all(screenWidth * 0.04),
//                             itemCount: _messages.length,
//                             itemBuilder: (context, index) {
//                               final message = _messages[index];
//                               final isSent = _isSentByCurrentUser(message);
//                               final senderName = _getSenderName(message);
//                               final messageText = message['message'] ?? '';
//                               final imageUrl = message['image_url'];
//                               final type = message['type'] ?? 'text';

//                               // Format timestamp
//                               String timestamp = '';
//                               try {
//                                 final dt =
//                                     DateTime.parse(message['timestamp'] ?? '');
//                                 timestamp =
//                                     '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
//                               } catch (e) {
//                                 timestamp = '';
//                               }

//                               return _buildMessageBubble(
//                                 message: messageText,
//                                 senderName: senderName,
//                                 timestamp: timestamp,
//                                 isSent: isSent,
//                                 messageType: type,
//                                 imageUrl: imageUrl,
//                                 screenWidth: screenWidth,
//                                 screenHeight: screenHeight,
//                               );
//                             },
//                           ),
//               ),

//               // Input Section
//               _buildInputSection(screenWidth, screenHeight),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildHeader(
//       double screenWidth, double screenHeight, String eventName) {
//     return Container(
//       padding: EdgeInsets.all(screenWidth * 0.04),
//       child: Row(
//         children: [
//           GestureDetector(
//             onTap: () => Navigator.pop(context),
//             child: Container(
//               width: screenWidth * 0.12,
//               height: screenWidth * 0.12,
//               decoration: const BoxDecoration(
//                 gradient: AppColors.rainbowGradient,
//                 shape: BoxShape.circle,
//               ),
//               child: Icon(
//                 Icons.arrow_back_ios_new,
//                 color: Colors.white,
//                 size: screenWidth * 0.05,
//               ),
//             ),
//           ),
//           SizedBox(width: screenWidth * 0.03),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   'Group Chat',
//                   style: TextStyle(
//                     color: Colors.white,
//                     fontSize: screenWidth * 0.05,
//                     fontWeight: FontWeight.bold,
//                   ),
//                   textScaler: const TextScaler.linear(1.0),
//                 ),
//                 Text(
//                   eventName,
//                   style: TextStyle(
//                     color: Colors.grey[400],
//                     fontSize: screenWidth * 0.035,
//                   ),
//                   textScaler: const TextScaler.linear(1.0),
//                   maxLines: 1,
//                   overflow: TextOverflow.ellipsis,
//                 ),
//               ],
//             ),
//           ),
//           Icon(
//             Icons.more_vert,
//             color: Colors.white,
//             size: screenWidth * 0.06,
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildEmptyState(double screenWidth, double screenHeight) {
//     return Center(
//       child: Column(
//         mainAxisAlignment: MainAxisAlignment.center,
//         children: [
//           Icon(
//             Icons.chat_bubble_outline,
//             color: Colors.grey[600],
//             size: screenWidth * 0.2,
//           ),
//           SizedBox(height: screenHeight * 0.02),
//           Text(
//             'Start the group conversation',
//             style: TextStyle(
//               color: Colors.grey[500],
//               fontSize: screenWidth * 0.045,
//             ),
//             textScaler: const TextScaler.linear(1.0),
//             textAlign: TextAlign.center,
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildMessageBubble({
//     required String message,
//     required String senderName,
//     required String timestamp,
//     required bool isSent,
//     required String messageType,
//     String? imageUrl,
//     required double screenWidth,
//     required double screenHeight,
//   }) {
//     return Padding(
//       padding: EdgeInsets.only(bottom: screenHeight * 0.02),
//       child: Row(
//         mainAxisAlignment:
//             isSent ? MainAxisAlignment.end : MainAxisAlignment.start,
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           // Profile image for received messages
//           if (!isSent) ...[
//             ProfileImageWidget(
//               imageUrl: '',
//               assetPath: 'assets/images/profile.png',
//               size: screenWidth * 0.08,
//             ),
//             SizedBox(width: screenWidth * 0.02),
//           ],

//           // Message bubble
//           Column(
//             crossAxisAlignment:
//                 isSent ? CrossAxisAlignment.end : CrossAxisAlignment.start,
//             children: [
//               // Sender name for received messages
//               if (!isSent)
//                 Padding(
//                   padding: EdgeInsets.only(
//                     left: screenWidth * 0.02,
//                     bottom: screenHeight * 0.005,
//                   ),
//                   child: GradientColorize(
//                     child: Text(
//                       senderName,
//                       style: TextStyle(
//                         color: Colors.white,
//                         fontSize: screenWidth * 0.03,
//                         fontWeight: FontWeight.w600,
//                       ),
//                       textScaler: const TextScaler.linear(1.0),
//                     ),
//                   ),
//                 ),
//               Container(
//                 constraints: BoxConstraints(
//                   maxWidth: screenWidth * 0.7,
//                 ),
//                 padding: EdgeInsets.symmetric(
//                   horizontal: screenWidth * 0.04,
//                   vertical: screenHeight * 0.015,
//                 ),
//                 decoration: BoxDecoration(
//                   color: isSent
//                       ? const Color(0xFF0066FF)
//                       : const Color(0xFF2A2A2A),
//                   borderRadius: BorderRadius.only(
//                     topLeft: const Radius.circular(20),
//                     topRight: const Radius.circular(20),
//                     bottomLeft: Radius.circular(isSent ? 20 : 5),
//                     bottomRight: Radius.circular(isSent ? 5 : 20),
//                   ),
//                 ),
//                 child: messageType == 'image' && imageUrl != null
//                     ? ClipRRect(
//                         borderRadius: BorderRadius.circular(10),
//                         child: Image.network(
//                           imageUrl,
//                           width: screenWidth * 0.5,
//                           fit: BoxFit.cover,
//                           errorBuilder: (context, error, stackTrace) {
//                             return Container(
//                               padding: EdgeInsets.all(screenWidth * 0.04),
//                               child: Icon(
//                                 Icons.image_not_supported,
//                                 color: Colors.white,
//                                 size: screenWidth * 0.1,
//                               ),
//                             );
//                           },
//                         ),
//                       )
//                     : Text(
//                         message,
//                         style: TextStyle(
//                           color: Colors.white,
//                           fontSize: screenWidth * 0.04,
//                           height: 1.4,
//                         ),
//                         textScaler: const TextScaler.linear(1.0),
//                       ),
//               ),
//               SizedBox(height: screenHeight * 0.005),
//               Padding(
//                 padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.02),
//                 child: Text(
//                   timestamp,
//                   style: TextStyle(
//                     color: Colors.grey[600],
//                     fontSize: screenWidth * 0.03,
//                   ),
//                   textScaler: const TextScaler.linear(1.0),
//                 ),
//               ),
//             ],
//           ),

//           // Profile image for sent messages
//           if (isSent) ...[
//             SizedBox(width: screenWidth * 0.02),
//             ProfileImageWidget(
//               imageUrl: HiveStorageService.getProfileImage() ?? '',
//               assetPath: 'assets/images/profile.png',
//               size: screenWidth * 0.08,
//             ),
//           ],
//         ],
//       ),
//     );
//   }

//   Widget _buildMessagesShimmer(double screenWidth, double screenHeight) {
//     return ListView.builder(
//       padding: EdgeInsets.all(screenWidth * 0.04),
//       itemCount: 5,
//       itemBuilder: (context, index) {
//         final isSent = index % 2 == 0;
//         return Padding(
//           padding: EdgeInsets.only(bottom: screenHeight * 0.02),
//           child: Row(
//             mainAxisAlignment:
//                 isSent ? MainAxisAlignment.end : MainAxisAlignment.start,
//             crossAxisAlignment: CrossAxisAlignment.end,
//             children: [
//               if (!isSent) ...[
//                 ShimmerWidget.rectangular(
//                   height: screenWidth * 0.08,
//                   width: screenWidth * 0.08,
//                   borderRadius: screenWidth * 0.04,
//                 ),
//                 SizedBox(width: screenWidth * 0.02),
//               ],
//               Column(
//                 crossAxisAlignment:
//                     isSent ? CrossAxisAlignment.end : CrossAxisAlignment.start,
//                 children: [
//                   ShimmerWidget.rectangular(
//                     height: screenHeight * 0.08,
//                     width: screenWidth * 0.5,
//                     borderRadius: 20,
//                   ),
//                   SizedBox(height: screenHeight * 0.005),
//                   ShimmerWidget.rectangular(
//                     height: screenHeight * 0.015,
//                     width: screenWidth * 0.15,
//                     borderRadius: 4,
//                   ),
//                 ],
//               ),
//               if (isSent) ...[
//                 SizedBox(width: screenWidth * 0.02),
//                 ShimmerWidget.rectangular(
//                   height: screenWidth * 0.08,
//                   width: screenWidth * 0.08,
//                   borderRadius: screenWidth * 0.04,
//                 ),
//               ],
//             ],
//           ),
//         );
//       },
//     );
//   }

//   Widget _buildInputSection(double screenWidth, double screenHeight) {
//     return Container(
//       padding: EdgeInsets.all(screenWidth * 0.04),
//       decoration: BoxDecoration(
//         color: const Color(0xFF1A1A1A),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.2),
//             blurRadius: 10,
//             offset: const Offset(0, -2),
//           ),
//         ],
//       ),
//       child: Row(
//         children: [
//           // Attach button
//           GestureDetector(
//             onTap: () {
//               // TODO: Implement image picker
//               AppMessenger.showSnackBar(context, 
//                 const SnackBar(content: Text('Image upload coming soon')),
//               );
//             },
//             child: Container(
//               width: screenWidth * 0.11,
//               height: screenWidth * 0.11,
//               decoration: BoxDecoration(
//                 color: Colors.white.withOpacity(0.1),
//                 shape: BoxShape.circle,
//               ),
//               child: Icon(
//                 Icons.add,
//                 color: Colors.white,
//                 size: screenWidth * 0.06,
//               ),
//             ),
//           ),
//           SizedBox(width: screenWidth * 0.03),
//           // Text input
//           Expanded(
//             child: Container(
//               padding: EdgeInsets.symmetric(
//                 horizontal: screenWidth * 0.04,
//                 vertical: screenHeight * 0.01,
//               ),
//               decoration: BoxDecoration(
//                 color: const Color(0xFF2A2A2A),
//                 borderRadius: BorderRadius.circular(25),
//               ),
//               child: TextField(
//                 controller: _messageController,
//                 style: const TextStyle(color: Colors.white),
//                 keyboardType: TextInputType.multiline,
//                 minLines: 1,
//                 maxLines: 5,
//                 textInputAction: TextInputAction.newline,
//                 decoration: InputDecoration(
//                   hintText: 'Type a message...',
//                   hintStyle: TextStyle(
//                     color: Colors.grey[600],
//                     fontSize: screenWidth * 0.04,
//                   ),
//                   border: InputBorder.none,
//                   contentPadding: EdgeInsets.zero,
//                 ),
//               ),
//             ),
//           ),
//           SizedBox(width: screenWidth * 0.03),
//           // Send button
//           GestureDetector(
//             onTap: _sendMessage,
//             child: Container(
//               width: screenWidth * 0.11,
//               height: screenWidth * 0.11,
//               decoration: const BoxDecoration(
//                 gradient: AppColors.rainbowGradient,
//                 shape: BoxShape.circle,
//               ),
//               child: Icon(
//                 Icons.send,
//                 color: Colors.white,
//                 size: screenWidth * 0.05,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
