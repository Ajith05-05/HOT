import 'package:flutter/material.dart';
import 'package:house_of_talent/screens/approved_screen.dart';
import 'package:house_of_talent/screens/rejected_screen.dart';
import 'package:house_of_talent/screens/requested_screen.dart';
import 'package:house_of_talent/screens/verification_screen.dart';

class StatusScreen extends StatefulWidget {
  const StatusScreen({super.key});

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  @override
  Widget build(BuildContext context) {
    return  DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            toolbarHeight: 25,
            bottom: const TabBar(
              
              indicatorColor: Colors.amber,
              automaticIndicatorColorAdjustment: true,
              labelColor: Colors.amber,
              isScrollable: true,
              tabs: [

                Tab(icon: Icon(Icons.request_page),text: 'Requested',),
                Tab(icon: Icon(Icons.verified),text: 'Verification'),
                Tab(icon: Icon(Icons.approval),text: 'Approved'),
                Tab(icon: Icon(Icons.remove),text: 'Rejected',)
              ],
            ), // TabBar
            //title: const Text('GeeksForGeeks'),
            backgroundColor: Theme.of(context).colorScheme.onPrimary,
          ), // AppBar
          body:  const TabBarView(
            children: [
               RequestedScreen(),
              VerificationScreen(),
               ApprovedScreen(),
             RejectedScreen()
            ],
          ), // TabBarView
        ), // Scaffold
      );
  }
}