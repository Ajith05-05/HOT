import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/utils/org_event_responsive.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/event_ticket_ui.dart';

class TicketPreviewScreen extends StatelessWidget {
  final String title;
  final String venue;
  final String? eventId;
  final String? eventDate;
  final List<Ticket> tickets;

  const TicketPreviewScreen({
    super.key,
    required this.title,
    required this.venue,
    this.eventId,
    required this.eventDate,
    required this.tickets,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Container(
        decoration:
            const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  left: 4,
                  right: screenWidth * 0.04,
                  top: screenWidth * 0.02,
                ),
                child: Row(
                  children: [
                    AppBarCircularBackLeading(
                      onTap: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Ticket pass',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: OrgEventResponsiveBody(
                  child: ListView(
                    padding: orgEventListPadding(context).copyWith(
                      top: 12,
                      bottom: 32,
                    ),
                    children: [
                      EventTicketPassCard(
                        title: title,
                        venue: venue,
                        eventId: eventId ??
                            (tickets.isNotEmpty ? tickets.first.eventId : null),
                        eventDate: eventDate,
                        tickets: tickets,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Show this screen at the venue gate for entry.\n'
                        '*Never share your ticket QR code with anyone else, as it can only be used once.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 12,
                          height: 1.4,
                        ),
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
}
