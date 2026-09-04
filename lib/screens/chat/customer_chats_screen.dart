// import 'package:house_of_talent/widgets/gradient_button.dart';
// import 'dart:convert';
// import 'package:flutter/material.dart';
// import 'package:house_of_talent/main.dart';
// import 'package:house_of_talent/services/local_storage_service.dart';
// import 'package:house_of_talent/services/order_services.dart';
// import 'package:house_of_talent/screens/chat/chat_screen.dart';
// import 'package:house_of_talent/widgets/profile_image_widget.dart';
// import 'package:house_of_talent/widgets/shimmer_widgets.dart';

// class CustomerChatsScreen extends StatefulWidget {
//   const CustomerChatsScreen({super.key});

//   @override
//   State<CustomerChatsScreen> createState() => _CustomerChatsScreenState();
// }

// class _CustomerChatsScreenState extends State<CustomerChatsScreen> {
//   List<Map<String, dynamic>> _chatOrders = [];
//   bool _isLoading = true;
//   bool _hasError = false;

//   @override
//   void initState() {
//     super.initState();
//     _fetchCustomerChats();
//   }

//   Future<void> _fetchCustomerChats() async {
//     if (!mounted) return;

//     setState(() {
//       _isLoading = true;
//       _hasError = false;
//     });

//     try {
//       final customerId = await LocalStorageService.getCurrentUserID();

//       if (customerId == null) {
//         throw Exception('Customer ID not found');
//       }

//       // Use order getall API to fetch all orders for the customer
//       final response = await OrderServices.getAllCustomerOrders(customerId, []);

//       if (!mounted) return;

//       if (response.statusCode == 200 || response.statusCode == 201) {
//         final data = jsonDecode(response.body);

//         if (data['success'] == 1 && data['result']?['data'] != null) {
//           final orders = data['result']['data'] as List;

//           // Filter orders that are at least "Interested" status to show chats
//           final chatEnabledOrders = orders.where((order) {
//             final systemLabel =
//                 (order['system_label'] as String?)?.toLowerCase() ?? '';
//             return systemLabel == 'interested' ||
//                 systemLabel == 'payment requested' ||
//                 systemLabel == 'confirmed' ||
//                 systemLabel == 'event day' ||
//                 systemLabel == 'event completed';
//           }).toList();

//           setState(() {
//             _chatOrders = List<Map<String, dynamic>>.from(chatEnabledOrders);
//             _isLoading = false;
//           });
//         } else {
//           setState(() {
//             _chatOrders = [];
//             _isLoading = false;
//           });
//         }
//       } else {
//         throw Exception('Failed to load chats');
//       }
//     } catch (e) {
//       print('Error fetching customer chats: $e');
//       if (!mounted) return;
//       setState(() {
//         _hasError = true;
//         _isLoading = false;
//       });
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     final screenWidth = MediaQuery.of(context).size.width;
//     final screenHeight = MediaQuery.of(context).size.height;

//     return Stack(
//       children: [
//         Container(
//           decoration: BoxDecoration(
//             gradient: LinearGradient(
//               begin: Alignment.topCenter,
//               end: Alignment.bottomCenter,
//               colors: [
//                 AppColors.homeGradientTop,
//                 AppColors.homeGradientBottom,
//               ],
//               stops: const [0.0, 0.2],
//             ),
//           ),
//         ),
//         Scaffold(
//           backgroundColor: Colors.transparent,
//           body: SafeArea(
//             child: Column(
//               children: [
//                 // Header
//                 Padding(
//                   padding: EdgeInsets.all(screenWidth * 0.04),
//                   child: Row(
//                     mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                     children: [
//                       Text(
//                         'My Chats',
//                         style: TextStyle(
//                           color: Colors.white,
//                           fontSize: screenWidth * 0.08,
//                           fontWeight: FontWeight.bold,
//                         ),
//                         textScaler: const TextScaler.linear(1.0),
//                       ),
//                       // Icon(
//                       //   Icons.search,
//                       //   color: Colors.white,
//                       //   size: screenWidth * 0.07,
//                       // ),
//                     ],
//                   ),
//                 ),

//                 SizedBox(height: screenHeight * 0.01),

//                 // Chat List
//                 Expanded(
//                   child: _isLoading
//                       ? _buildChatsShimmer(screenWidth, screenHeight)
//                       : _hasError
//                           ? _buildErrorState(screenWidth, screenHeight)
//                           : _chatOrders.isEmpty
//                               ? _buildEmptyState(screenWidth, screenHeight)
//                               : RefreshIndicator(
//                                   onRefresh: _fetchCustomerChats,
//                                   gradient: AppColors.rainbowGradient,
//                                   child: ListView.builder(
//                                     padding: EdgeInsets.symmetric(
//                                       horizontal: screenWidth * 0.04,
//                                     ),
//                                     itemCount: _chatOrders.length,
//                                     itemBuilder: (context, index) {
//                                       final order = _chatOrders[index];
//                                       return _buildChatCard(
//                                         order,
//                                         screenWidth,
//                                         screenHeight,
//                                       );
//                                     },
//                                   ),
//                                 ),
//                 ),
//               ],
//             ),
//           ),
//         )
//       ],
//     );
//   }

//   Widget _buildChatCard(
//     Map<String, dynamic> order,
//     double screenWidth,
//     double screenHeight,
//   ) {
//     final talentName = order['talent_name'] ?? 'Talent';
//     final talentImage = order['talent_profile_image'];
//     final eventName = order['user_event_name'] ?? 'Event';
//     final orderId = order['id'] ?? 0;
//     final eventId = order['event_id'] ?? 0;

//     // Get last message timestamp or create a placeholder
//     String lastMessageTime = 'Tap to chat';

//     // Format date
//     String eventDate = '';
//     try {
//       final date = DateTime.parse(order['event_date'] ?? '');
//       final months = [
//         'Jan',
//         'Feb',
//         'Mar',
//         'Apr',
//         'May',
//         'Jun',
//         'Jul',
//         'Aug',
//         'Sep',
//         'Oct',
//         'Nov',
//         'Dec'
//       ];
//       eventDate = '${months[date.month - 1]} ${date.day}, ${date.year}';
//     } catch (e) {
//       eventDate = order['event_date'] ?? '';
//     }

//     return GestureDetector(
//       onTap: () {
//         // For customer: Always navigate to single chat window (shows messages from both Talent and PR)
//         // Use talent name as contact name (messages from both Talent and PR will appear)
    
//         Navigator.push(
//           context,
//           MaterialPageRoute(
//             builder: (context) => ChatScreen(
//               orderId: orderId,
//               contactName: talentName,
//               contactImage: talentImage,
//               orderData: order,
//               senderType: 'customer',
//             ),
//           ),
//         );
//       },
//       child: Container(
//         margin: EdgeInsets.only(bottom: screenHeight * 0.015),
//         padding: EdgeInsets.all(screenWidth * 0.04),
//         decoration: BoxDecoration(
//           color: const Color(0xFF2A2A2A),
//           borderRadius: BorderRadius.circular(screenWidth * 0.04),
//         ),
//         child: Row(
//           children: [
//             // Talent Profile Image
//             Stack(
//               children: [
//                 ProfileImageWidget(
//                   imageUrl: talentImage,
//                   size: screenWidth * 0.14,
//                   borderColor: Colors.white,
//                   borderWidth: 1,
//                 ),
//                 // Online indicator (optional - can be made dynamic later)
//                 // Positioned(
//                 //   right: 0,
//                 //   bottom: 0,
//                 //   child: Container(
//                 //     width: screenWidth * 0.035,
//                 //     height: screenWidth * 0.035,
//                 //     decoration: BoxDecoration(
//                 //       color: const Color(0xFF4CAF50),
//                 //       shape: BoxShape.circle,
//                 //       border: Border.all(
//                 //         color: const Color(0xFF2A2A2A),
//                 //         width: 2,
//                 //       ),
//                 //     ),
//                 //   ),
//                 // ),
//               ],
//             ),
//             SizedBox(width: screenWidth * 0.03),

//             // Chat Info
//             Expanded(
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   // Talent Name
//                   Text(
//                     talentName,
//                     style: TextStyle(
//                       color: Colors.white,
//                       fontSize: screenWidth * 0.045,
//                       fontWeight: FontWeight.bold,
//                     ),
//                     textScaler: const TextScaler.linear(1.0),
//                     maxLines: 1,
//                     overflow: TextOverflow.ellipsis,
//                   ),
//                   SizedBox(height: screenHeight * 0.005),

//                   // Event Name
//                   Text(
//                     eventName,
//                     style: TextStyle(
//                       color: Colors.grey[400],
//                       fontSize: screenWidth * 0.035,
//                     ),
//                     textScaler: const TextScaler.linear(1.0),
//                     maxLines: 1,
//                     overflow: TextOverflow.ellipsis,
//                   ),
//                   SizedBox(height: screenHeight * 0.003),

//                   // Event Date
//                   GradientColorize(
//                     child: Text(
//                       eventDate,
//                       style: TextStyle(
//                         color: Colors.white,
//                         fontSize: screenWidth * 0.032,
//                         fontWeight: FontWeight.w500,
//                       ),
//                       textScaler: const TextScaler.linear(1.0),
//                     ),
//                   ),
//                 ],
//               ),
//             ),

//             // Right Side Info
//             Column(
//               crossAxisAlignment: CrossAxisAlignment.end,
//               children: [
//                 // Last message time
//                 Text(
//                   lastMessageTime,
//                   style: TextStyle(
//                     color: Colors.grey[600],
//                     fontSize: screenWidth * 0.03,
//                   ),
//                   textScaler: const TextScaler.linear(1.0),
//                 ),
//                 SizedBox(height: screenHeight * 0.008),

//                 // Unread count badge (optional - can be made dynamic later)
//                 // Container(
//                 //   padding: EdgeInsets.symmetric(
//                 //     horizontal: screenWidth * 0.02,
//                 //     vertical: screenWidth * 0.01,
//                 //   ),
//                 //   decoration: const BoxDecoration(
//                 //     gradient: AppColors.rainbowGradient,
//                 //     shape: BoxShape.circle,
//                 //   ),
//                 //   child: Text(
//                 //     '3',
//                 //     style: TextStyle(
//                 //       color: Colors.white,
//                 //       fontSize: screenWidth * 0.025,
//                 //       fontWeight: FontWeight.bold,
//                 //     ),
//                 //     textScaler: const TextScaler.linear(1.0),
//                 //   ),
//                 // ),

//                 // Arrow icon
//                 Icon(
//                   Icons.arrow_forward_ios,
//                   color: Colors.grey[600],
//                   size: screenWidth * 0.04,
//                 ),
//               ],
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildChatsShimmer(double screenWidth, double screenHeight) {
//     return ListView.builder(
//       padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
//       itemCount: 5,
//       itemBuilder: (context, index) {
//         return Container(
//           margin: EdgeInsets.only(bottom: screenHeight * 0.015),
//           padding: EdgeInsets.all(screenWidth * 0.04),
//           decoration: BoxDecoration(
//             color: const Color(0xFF2A2A2A),
//             borderRadius: BorderRadius.circular(screenWidth * 0.04),
//           ),
//           child: Row(
//             children: [
//               // Profile shimmer
//               ShimmerWidget.rectangular(
//                 height: screenWidth * 0.14,
//                 width: screenWidth * 0.14,
//                 borderRadius: screenWidth * 0.07,
//               ),
//               SizedBox(width: screenWidth * 0.03),
//               Expanded(
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     ShimmerWidget.rectangular(
//                       height: screenHeight * 0.02,
//                       width: screenWidth * 0.4,
//                       borderRadius: 4,
//                     ),
//                     SizedBox(height: screenHeight * 0.008),
//                     ShimmerWidget.rectangular(
//                       height: screenHeight * 0.015,
//                       width: screenWidth * 0.5,
//                       borderRadius: 4,
//                     ),
//                     SizedBox(height: screenHeight * 0.005),
//                     ShimmerWidget.rectangular(
//                       height: screenHeight * 0.013,
//                       width: screenWidth * 0.25,
//                       borderRadius: 4,
//                     ),
//                   ],
//                 ),
//               ),
//               ShimmerWidget.rectangular(
//                 height: screenHeight * 0.015,
//                 width: screenWidth * 0.15,
//                 borderRadius: 4,
//               ),
//             ],
//           ),
//         );
//       },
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
//             'No chats available',
//             style: TextStyle(
//               color: Colors.grey[500],
//               fontSize: screenWidth * 0.045,
//               fontWeight: FontWeight.w600,
//             ),
//             textScaler: const TextScaler.linear(1.0),
//           ),
//           SizedBox(height: screenHeight * 0.01),
//           Text(
//             'Your conversations will appear here\nonce you connect with talents',
//             style: TextStyle(
//               color: Colors.grey[600],
//               fontSize: screenWidth * 0.035,
//             ),
//             textScaler: const TextScaler.linear(1.0),
//             textAlign: TextAlign.center,
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildErrorState(double screenWidth, double screenHeight) {
//     return Center(
//       child: Column(
//         mainAxisAlignment: MainAxisAlignment.center,
//         children: [
//           Icon(
//             Icons.error_outline,
//             color: Colors.grey[600],
//             size: screenWidth * 0.2,
//           ),
//           SizedBox(height: screenHeight * 0.02),
//           Text(
//             'Error loading chats',
//             style: TextStyle(
//               color: Colors.grey[500],
//               fontSize: screenWidth * 0.045,
//             ),
//             textScaler: const TextScaler.linear(1.0),
//           ),
//           SizedBox(height: screenHeight * 0.02),
//           ElevatedButton(
//             onPressed: _fetchCustomerChats,
//             style: ElevatedButton.styleFrom(
//               backgroundColor: AppColors.rainbowAccent,
//               shape: RoundedRectangleBorder(
//                 borderRadius: BorderRadius.circular(20),
//               ),
//               padding: EdgeInsets.symmetric(
//                 horizontal: screenWidth * 0.08,
//                 vertical: screenHeight * 0.015,
//               ),
//             ),
//             child: Text(
//               'Retry',
//               style: TextStyle(
//                 color: Colors.white,
//                 fontSize: screenWidth * 0.04,
//               ),
//               textScaler: const TextScaler.linear(1.0),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
