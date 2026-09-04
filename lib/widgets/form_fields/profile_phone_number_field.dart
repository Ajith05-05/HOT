import "package:flutter/material.dart";
import "package:flutter/services.dart";

class ProfilePhoneNumberField extends StatefulWidget {
  const ProfilePhoneNumberField(
      {super.key, required this.fieldName, required this.fieldValue});

  final String fieldName;
  final String fieldValue;

  @override
  State<ProfilePhoneNumberField> createState() => _ProfilePhoneNumberField();
}

class _ProfilePhoneNumberField extends State<ProfilePhoneNumberField> {
  final _phoneNumberController = TextEditingController();
  final bool _validate = false;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      onChanged: (value) {
        if (value.length == 10) {
          FocusScope.of(context).unfocus();
        }
      },
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      controller: _phoneNumberController,
      decoration: InputDecoration(
          errorText: !_validate
              ? _phoneNumberController.text.isEmpty
                  ? 'Enter the valid phone number'
                  : _phoneNumberController.text.length <= 9
                      ? 'Phone number should be 10 digit'
                      : null
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(20))),
      maxLength: 10,
      keyboardType: TextInputType.phone,
      cursorHeight: 30,
      style: Theme.of(context).textTheme.bodySmall!.copyWith(
          color: Theme.of(context).colorScheme.secondary, fontSize: 20),
    );
  }
}
