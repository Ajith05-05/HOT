import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/screens/chat/chat_screen.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class GroupChatOptionsScreen extends StatefulWidget {
  final Map<String, dynamic> orderData;
  final String userType; // 'talent', 'customer', 'pr'

  const GroupChatOptionsScreen({
    super.key,
    required this.orderData,
    required this.userType,
  });

  @override
  State<GroupChatOptionsScreen> createState() => _GroupChatOptionsScreenState();
}
class _GroupChatOptionsScreenState extends State<GroupChatOptionsScreen> {
  late bool _allowPrToChat;
  bool _hasExistingAllowPrChat = false;
  bool _isUpdatingAllowPrChat = false;

  @override
  void initState() {
    super.initState();
    final raw = widget.orderData['allow_pr_chat'];
    if (raw != null) {
      _hasExistingAllowPrChat = true;
      _allowPrToChat = raw == true;
    } else {
      _allowPrToChat = false;
    }
  }

  Future<void> _toggleAllowPrChat(bool value) async {
    final orderId = widget.orderData['id'];
    if (orderId == null || orderId == 0) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Unable to update chat permission'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final previousValue = _allowPrToChat;
    final bool? previousForApi = _hasExistingAllowPrChat ? previousValue : null;

    setState(() {
      _allowPrToChat = value;
      _isUpdatingAllowPrChat = true;
    });

    try {
      final response = await OrderServices.updatePROrderforChat(
        orderId is int ? orderId : int.parse(orderId.toString()),
        value,
        previousAllowPrChat: previousForApi,
      );

      if (!mounted) return;

      final ok = response.statusCode == 200 || response.statusCode == 201;
      if (!ok) {
        setState(() {
          _allowPrToChat = previousValue;
          _isUpdatingAllowPrChat = false;
        });
        AppMessenger.showSnackBar(context, 
          const SnackBar(
            content: Text('Failed to update chat permission'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final parsed = jsonDecode(response.body);
      if (parsed is Map && parsed['success'] == 0) {
        setState(() {
          _allowPrToChat = previousValue;
          _isUpdatingAllowPrChat = false;
        });
        AppMessenger.showSnackBar(context, 
          const SnackBar(
            content: Text('Failed to update chat permission'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      widget.orderData['allow_pr_chat'] = value;
      _hasExistingAllowPrChat = true;
      setState(() => _isUpdatingAllowPrChat = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _allowPrToChat = previousValue;
        _isUpdatingAllowPrChat = false;
      });
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Failed to update chat permission'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    // Extract data
    final orderData = widget.orderData;
    final userType = widget.userType;
    final customerName = orderData['customer_name'] ?? 'Customer';
    final customerImage = orderData['customer_profile_image'];
    final talentName = orderData['talent_name'] ?? 'Talent';
    final talentImage = orderData['talent_profile_image'];
    final prImage = orderData['pr_profile_image'];
    final eventName = orderData['user_event_name'] ?? 'Event';
    final prName = orderData['pr_name'] ??
        orderData['publicrelation_name'] ??
        orderData['pr_user_name'] ??
        (userType == 'talent' && eventName.isNotEmpty ? 'PR' : 'PR');
    final eventDate = orderData['event_date'] ?? '';
    final orderId = orderData['id'] ?? 0;
    final eventId = orderData['event_id'] ?? 0;
    final prId = orderData['publicrelation_id'];

    // Format date
    String formattedDate = eventDate;
    try {
      final date = DateTime.parse(eventDate);
      final months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ];
      formattedDate = '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      // Keep original if parsing fails
    }

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.screenScaffoldGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              // Header with back button
              Padding(
                padding: EdgeInsets.all(screenWidth * 0.04),
                child: Row(
                  children: [
                    Center(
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
                    SizedBox(width: screenWidth * 0.03),
                    Expanded(
                      child: Text(
                        'Chats',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: screenWidth * 0.06,
                          fontWeight: FontWeight.bold,
                        ),
                        textScaler: const TextScaler.linear(1.0),
                      ),
                    ),
                    Icon(
                      Icons.more_vert,
                      color: Colors.white,
                      size: screenWidth * 0.06,
                    ),
                  ],
                ),
              ),

              // Event Card
              Container(
                margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                padding: EdgeInsets.all(screenWidth * 0.04),
                decoration: BoxDecoration(
                  color: const Color(0xFF2A2A2A),
                  borderRadius: BorderRadius.circular(screenWidth * 0.04),
                ),
                child: Row(
                  children: [
                    ProfileImageWidget(
                      imageUrl:
                          userType == 'talent' ? customerImage : talentImage,
                      size: screenWidth * 0.15,
                    ),
                    SizedBox(width: screenWidth * 0.03),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            userType == 'talent' ? customerName : talentName,
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: screenWidth * 0.035,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                          SizedBox(height: screenHeight * 0.005),
                          Text(
                            eventName,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.045,
                              fontWeight: FontWeight.w600,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: screenHeight * 0.005),
                          GradientColorize(
                            child: Text(
                            formattedDate,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: screenWidth * 0.035,
                              fontWeight: FontWeight.w500,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: screenHeight * 0.03),

              // Chat Options Section
              Container(
                margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
                padding: EdgeInsets.all(screenWidth * 0.04),
                decoration: BoxDecoration(
                  color: const Color(0xFF2A2A2A),
                  borderRadius: BorderRadius.circular(screenWidth * 0.04),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GradientColorize(
                      child: Text(
                      'Chat',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.05,
                        fontWeight: FontWeight.bold,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    ),
                    ),
                    SizedBox(height: screenHeight * 0.02),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        // First chat option based on user type
                        _buildChatOption(
                          context,
                          screenWidth,
                          screenHeight,
                          image: userType == 'talent'
                              ? prImage
                              : (userType == 'customer'
                                  ? talentImage
                                  : customerImage),
                          label: userType == 'talent'
                              ? 'PR'
                              : (userType == 'customer'
                                  ? 'Talent'
                                  : 'Customer'),
                          onTap: () {
                            if (userType == 'talent' && prId != null) {
                              // Talent -> PR individual chat (talent_pr chat type) - Private chat
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ChatScreen(
                                    orderId: orderId,
                                    contactName: prName,
                                    contactImage: prImage,
                                    orderData: orderData,
                                    senderType: 'talent',
                                    chatType: 'talent_pr',
                                    isPrivateChat:
                                        true, // Private chat between PR and Talent
                                  ),
                                ),
                              );
                            } else if (userType == 'customer') {
                              // Customer -> Talent individual chat (customer_talent chat type)
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ChatScreen(
                                    orderId: orderId,
                                    contactName: talentName,
                                    contactImage: talentImage,
                                    orderData: orderData,
                                    senderType: 'customer',
                                    chatType: 'customer_talent',
                                  ),
                                ),
                              );
                            } else if (userType == 'pr') {
                              // PR -> Customer individual chat (customer_pr chat type)
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ChatScreen(
                                    orderId: orderId,
                                    contactName: customerName,
                                    contactImage: customerImage,
                                    orderData: orderData,
                                    senderType: 'pr',
                                    chatType: 'customer_pr',
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                        // Second chat option
                        _buildChatOption(
                          context,
                          screenWidth,
                          screenHeight,
                          image: userType == 'talent'
                              ? customerImage
                              : (userType == 'customer'
                                  ? prImage
                                  : talentImage),
                          label: userType == 'talent'
                              ? 'Customer'
                              : (userType == 'customer' ? 'PR' : 'Talent'),
                          onTap: () {
                            if (userType == 'talent') {
                              // Talent -> Customer individual chat (customer_talent chat type)
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ChatScreen(
                                    orderId: orderId,
                                    contactName: customerName,
                                    contactImage: customerImage,
                                    orderData: orderData,
                                    senderType: 'talent',
                                    chatType: 'customer_talent',
                                  ),
                                ),
                              );
                            } else if (userType == 'customer' && prId != null) {
                              // Customer -> PR individual chat (customer_pr chat type)
                              print(eventId);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ChatScreen(
                                    orderId: orderId,
                                    contactName: prName,
                                    contactImage: prImage,
                                    orderData: orderData,
                                    senderType: 'customer',
                                    chatType: 'customer_pr',
                                  ),
                                ),
                              );
                            } else if (userType == 'pr') {
                              // PR -> Talent individual chat (talent_pr chat type) - Private chat
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ChatScreen(
                                    orderId: orderId,
                                    contactName: talentName,
                                    contactImage: talentImage,
                                    orderData: orderData,
                                    senderType: 'pr',
                                    chatType: 'talent_pr',
                                    isPrivateChat:
                                        true, // Private chat between PR and Talent
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                        // // Group Chat
                        // _buildChatOption(
                        //   context,
                        //   screenWidth,
                        //   screenHeight,
                        //   image: null,
                        //   label: 'Group Chat',
                        //   isGroup: true,
                        //   groupImages: [
                        //     customerImage,
                        //     talentImage,
                        //     if (prId != null) prImage,
                        //   ],
                        //   onTap: () {
                        //     if (prId == null) {
                        //       AppMessenger.showSnackBar(context, 
                        //         const SnackBar(
                        //           content: Text(
                        //               'Group chat is only available when a PR is assigned'),
                        //           backgroundColor: Colors.red,
                        //         ),
                        //       );
                        //       return;
                        //     }

                        //     // Navigate to group chat based on user type
                        //     if (userType == 'talent') {
                        //       Navigator.push(
                        //         context,
                        //         MaterialPageRoute(
                        //           builder: (context) => TalentGroupChatScreen(
                        //             orderData: orderData,
                        //           ),
                        //         ),
                        //       );
                        //     } else if (userType == 'customer') {
                        //       Navigator.push(
                        //         context,
                        //         MaterialPageRoute(
                        //           builder: (context) => CustomerGroupChatScreen(
                        //             orderData: orderData,
                        //           ),
                        //         ),
                        //       );
                        //     } else if (userType == 'pr') {
                        //       Navigator.push(
                        //         context,
                        //         MaterialPageRoute(
                        //           builder: (context) => PRGroupChatScreen(
                        //             orderData: orderData,
                        //           ),
                        //         ),
                        //       );
                        //     }
                        //   },
                        // ),
                      ],
                    ),
                    SizedBox(height: screenHeight * 0.02),
                    if (userType == 'talent')
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Allow PR to chat',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenWidth * 0.04,
                                fontWeight: FontWeight.w500,
                              ),
                              textScaler: const TextScaler.linear(1.0),
                            ),
                          ),
                          Switch(
                            value: _allowPrToChat,
                            activeColor: AppColors.rainbowAccent,
                            activeTrackColor:
                                AppColors.rainbowAccent.withOpacity(0.45),
                            inactiveThumbColor: Colors.grey[400],
                            inactiveTrackColor: Colors.grey[700],
                            onChanged: _isUpdatingAllowPrChat
                                ? null
                                : _toggleAllowPrChat,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatOption(
    BuildContext context,
    double screenWidth,
    double screenHeight, {
    String? image,
    required String label,
    bool isGroup = false,
    List<String?>? groupImages,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          // Profile image or group images
          if (isGroup && groupImages != null)
            SizedBox(
              width: screenWidth * 0.18,
              height: screenWidth * 0.18,
              child: Stack(
                children: [
                  // Background images (2 or 3 stacked)
                  Positioned(
                    left: 0,
                    top: screenWidth * 0.02,
                    child: ProfileImageWidget(
                      imageUrl: groupImages[0],
                      size: screenWidth * 0.12,
                      borderColor: const Color(0xFF2A2A2A),
                      borderWidth: 2,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: ProfileImageWidget(
                      imageUrl: groupImages[1],
                      size: screenWidth * 0.12,
                      borderColor: const Color(0xFF2A2A2A),
                      borderWidth: 2,
                    ),
                  ),
                  if (groupImages.length > 2 && groupImages[2] != null)
                    Positioned(
                      right: screenWidth * 0.03,
                      bottom: 0,
                      child: ProfileImageWidget(
                        imageUrl: groupImages[2],
                        size: screenWidth * 0.1,
                        borderColor: const Color(0xFF2A2A2A),
                        borderWidth: 2,
                      ),
                    ),
                ],
              ),
            )
          else
            ProfileImageWidget(
              imageUrl: image,
              size: screenWidth * 0.15,
            ),
          SizedBox(height: screenHeight * 0.01),
          Text(
            label,
            style: TextStyle(
              color: Colors.white,
              fontSize: screenWidth * 0.04,
              fontWeight: FontWeight.w500,
            ),
            textScaler: const TextScaler.linear(1.0),
          ),
        ],
      ),
    );
  }
}
