import 'package:flutter/material.dart';

class EventSelectionSection extends StatelessWidget {
  final bool hasSelectedEvents;
  final VoidCallback onRemoveEvents;
  final Widget selectedEventsWidget;

  const EventSelectionSection({
    Key? key,
    required this.hasSelectedEvents,
    required this.onRemoveEvents,
    required this.selectedEventsWidget,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasSelectedEvents) ...[
          selectedEventsWidget,
          const SizedBox(height: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: onRemoveEvents,
            child: const Text(
              "Remove Events",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ] else
          const Padding(
            padding: EdgeInsets.only(top: 4.0),
            child: Text(
              "No events selected",
              style: TextStyle(color: Colors.grey),
            ),
          ),
      ],
    );
  }
}
