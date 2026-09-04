import "package:flutter/material.dart";

class FormTextField extends StatefulWidget {
  const FormTextField(
      {super.key, required this.fieldName, required this.fieldValue});

  final String fieldName;
  final String fieldValue;

  @override
  State<FormTextField> createState() => _FormTextField();
}

class _FormTextField extends State<FormTextField> {
  final _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: TextFormField(
        controller: _emailController,
        style: Theme.of(context).textTheme.bodySmall!.copyWith(
            color: Theme.of(context).colorScheme.secondary, fontSize: 16),
        onChanged: (value) {
          _formKey.currentState!.validate();
        },
        validator: (value) {
          if (value!.isEmpty) {
            return 'Please enter valid mailId';
          }
          const pattern = r"(?:[a-z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[a-z0-9!#$%&'"
              r'*+/=?^_`{|}~-]+)*|"(?:[\x01-\x08\x0b\x0c\x0e-\x1f\x21\x23-\x5b\x5d-'
              r'\x7f]|\\[\x01-\x09\x0b\x0c\x0e-\x7f])*")@(?:(?:[a-z0-9](?:[a-z0-9-]*'
              r'[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]*[a-z0-9])?|\[(?:(?:(2(5[0-5]|[0-4]'
              r'[0-9])|1[0-9][0-9]|[1-9]?[0-9]))\.){3}(?:(2(5[0-5]|[0-4][0-9])|1[0-9]'
              r'[0-9]|[1-9]?[0-9])|[a-z0-9-]*[a-z0-9]:(?:[\x01-\x08\x0b\x0c\x0e-\x1f\'
              r'x21-\x5a\x53-\x7f]|\\[\x01-\x09\x0b\x0c\x0e-\x7f])+)\])';
          final regex = RegExp(pattern);

          return value.isNotEmpty && !regex.hasMatch(value)
              ? 'Enter a valid email address'
              : null;
        },
        decoration: InputDecoration(
            label: Text(
          'Email Id *',
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              color: Theme.of(context).colorScheme.onPrimaryContainer,
              fontSize: 14),
        )),
      ),
    );
  }
}
