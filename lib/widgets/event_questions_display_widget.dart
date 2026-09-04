import 'package:flutter/material.dart';

class EventQuestionsDisplayWidget extends StatefulWidget {
  final dynamic eventForms;
  const EventQuestionsDisplayWidget({
    super.key,
    required this.eventForms,
  });

  @override
  State<EventQuestionsDisplayWidget> createState() =>
      _EventQuestionsDisplayWidgetState();
}

class _EventQuestionsDisplayWidgetState
    extends State<EventQuestionsDisplayWidget> {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
      child: Container(
        padding: const EdgeInsets.all(16.0),
        decoration: BoxDecoration(
          border: Border.all(
            width: 2,
            color: Theme.of(context).colorScheme.onPrimary.withOpacity(0.6),
          ),
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          color: Theme.of(context).colorScheme.primaryContainer,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: widget.eventForms.entries.map<Widget>((entry) {
            print(entry.value is Map<String, dynamic>);
            print(entry.value);
            return _buildListItem(entry.key, entry.value);
            // return Text("hello");
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildListItem(String key, dynamic value) {
    Widget trailingWidget;
    trailingWidget = const Text("something went wrong");

    if (value is bool) {
      // For boolean values, display a tick mark or cross mark
      trailingWidget = value
          ? const Icon(Icons.check_box, color: Colors.green)
          : const Icon(Icons.indeterminate_check_box, color: Colors.red);
    } else if (value is String) {
      // For string values, display the string
      trailingWidget = Text(":    $value");
      ;
    } else if (value is Map<String, dynamic>) {
      // For map values, which represent a more complex structure
      if (value.containsKey('sub_questions')) {
        // Display as a statement with boolean sub-questions
        List<Widget> subQuestionWidgets =
            value['sub_questions'].entries.map<Widget>((entry) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "${_capitalize(entry.key)}:",
                style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                      fontWeight: FontWeight.w400,
                    ),
              ),
              entry.value
                  ? const Icon(Icons.check_box, color: Colors.green)
                  : const Icon(Icons.indeterminate_check_box,
                      color: Colors.red),
            ],
          );
        }).toList();
        trailingWidget = Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(
              color: const Color.fromARGB(255, 78, 78, 78),
              width: 1.5,
            ),
            borderRadius: const BorderRadius.all(
              Radius.circular(8.0),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: subQuestionWidgets,
          ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "${_capitalize(key)}:",
              style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            trailingWidget,
          ],
        );
      }
    }

    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            "${_capitalize(key)}:",
            style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w400,
                ),
          ),
          trailingWidget,
        ],
      ),
    );
  }

  String _capitalize(String s) {
    String temp = s[0].toUpperCase() + s.substring(1);

    temp = temp.replaceAll("_", " ");

    return temp;
  }
}
