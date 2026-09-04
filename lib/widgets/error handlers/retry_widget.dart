import 'package:flutter/material.dart';

class RetryWidget extends StatefulWidget {
  final VoidCallback functionToRetry;
  final String textToDisplay;

  const RetryWidget(
      {super.key, required this.functionToRetry, required this.textToDisplay});

  @override
  State<RetryWidget> createState() => _RetryWidgetState();
}

class _RetryWidgetState extends State<RetryWidget> {
  @override
  Widget build(BuildContext context) {
    return Container(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              textAlign: TextAlign.center,
              widget.textToDisplay,
              style: TextStyle(
                  fontSize: 24,
                  color: Theme.of(context).colorScheme.onBackground),
            ),
            Text(
              "\u2639",
              style: TextStyle(
                  fontSize: 20,
                  color: Theme.of(context).colorScheme.onBackground),
            ),
            ElevatedButton(
              onPressed: widget.functionToRetry,
              child: const Text("Retry \u21BB"),
            ),
          ],
        ),
      ),
    );
  }
}
