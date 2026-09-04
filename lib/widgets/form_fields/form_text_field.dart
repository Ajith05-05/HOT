import "package:flutter/material.dart";

class FormTextField extends StatefulWidget {
  const FormTextField(
      {super.key,
      required this.label,
      required this.fieldValue,
      required this.textFieldController});

  final String label;
  final String fieldValue;
  final TextEditingController textFieldController;

  @override
  State<FormTextField> createState() => _FormTextField();
}

class _FormTextField extends State<FormTextField> {
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: TextFormField(
        controller: widget.textFieldController,
        style: Theme.of(context).textTheme.bodySmall!.copyWith(
            color: Theme.of(context).colorScheme.secondary, fontSize: 20),
        onChanged: (value) {
          _formKey.currentState!.validate();
        },
        validator: (value) {
          if (value!.isEmpty) {
            return 'Please enter a name';
          }
          return null;
        },
        decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            label: Text(
              widget.label,
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                  fontSize: 16),
            )),
      ),
    );
  }
}
