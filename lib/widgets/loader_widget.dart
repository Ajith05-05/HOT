import 'package:flutter/material.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';

class LoaderWidget extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: GradientCircularProgressIndicator(),
    );
  }
}
