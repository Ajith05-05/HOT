import 'package:flutter/material.dart';

class BusinessContactSection extends StatelessWidget {
  final TextEditingController businessNameController;
  final TextEditingController businessEmailController;
  final TextEditingController businessPhoneController;
  final double spacing;

  const BusinessContactSection({
    Key? key,
    required this.businessNameController,
    required this.businessEmailController,
    required this.businessPhoneController,
    this.spacing = 12.0,
  }) : super(key: key);

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle("Business Contact Details"),
        SizedBox(height: spacing),
        TextFormField(
          controller: businessNameController,
          decoration: const InputDecoration(
            labelText: 'Business Contact Name',
            floatingLabelStyle: TextStyle(color: Colors.white),
            border: OutlineInputBorder(),
          ),
          validator: (value) => value == null || value.isEmpty ? 'Enter contact name' : null,
        ),
        SizedBox(height: spacing),
        TextFormField(
          controller: businessEmailController,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Business Email',
            floatingLabelStyle: TextStyle(color: Colors.white),
            border: OutlineInputBorder(),
          ),
          validator: (value) => value == null || value.isEmpty ? 'Enter email' : null,
        ),
        SizedBox(height: spacing),
        TextFormField(
          controller: businessPhoneController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Business Phone Number',
            floatingLabelStyle: TextStyle(color: Colors.white),
            border: OutlineInputBorder(),
          ),
          validator: (value) => value == null || value.isEmpty ? 'Enter phone number' : null,
        ),
      ],
    );
  }
}
