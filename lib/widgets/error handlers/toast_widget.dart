import 'package:flutter/material.dart';

class HOTSnackbarWidget {
  final String
      displayText; // This is the text that is to be displayed on the snackbar

  const HOTSnackbarWidget({required this.displayText});

  SnackBar _baseSnackBar(String text) {
    return SnackBar(
      content: Text(text),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  SnackBar informationSnackbar() {
    return _baseSnackBar(displayText);
  }

  SnackBar errorSnackbar() {
    return _baseSnackBar(displayText);
  }

  SnackBar successSnackbar() {
    return _baseSnackBar(displayText);
  }

  SnackBar alertSnackbar() {
    return _baseSnackBar(displayText);
  }

  SnackBar warningSnackbar() {
    return _baseSnackBar(displayText);
  }

  SnackBar confirmationSnackbar() {
    return _baseSnackBar(displayText);
  }
}
