import "package:flutter/material.dart";

class ProfileTextField extends StatefulWidget {
  const ProfileTextField(
      {super.key, required this.fieldName, required this.fieldValue});

  final String fieldName;
  final String fieldValue;

  @override
  State<ProfileTextField> createState() => _ProfileTextField();
}

class _ProfileTextField extends State<ProfileTextField> {
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [Text("${widget.fieldName} : "), Text(widget.fieldValue)],
    );
  }
}
