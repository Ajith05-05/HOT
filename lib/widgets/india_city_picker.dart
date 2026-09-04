import 'package:flutter/material.dart';
import 'package:house_of_talent/data/india_locations.dart';
import 'package:house_of_talent/main.dart';

Future<String?> showIndiaOptionPicker(
  BuildContext context, {
  required String title,
  required List<String> options,
  String selected = '',
}) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: const Color(0xFF1C1E24),
    builder: (ctx) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: options.map((option) {
                  final isSelected = option == selected;
                  return ListTile(
                    title: Text(
                      option,
                      style: TextStyle(
                        color: isSelected ? AppColors.notice : Colors.white70,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    onTap: () => Navigator.pop(ctx, option),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
}

Future<String?> showIndiaStatePicker(
  BuildContext context, {
  String selected = '',
}) {
  return showIndiaOptionPicker(
    context,
    title: 'Select state',
    options: IndiaLocations.states,
    selected: selected,
  );
}

Future<String?> showIndiaCityPickerForState(
  BuildContext context, {
  required String state,
  String selected = '',
}) {
  return showIndiaOptionPicker(
    context,
    title: 'Select city',
    options: IndiaLocations.citiesFor(state),
    selected: selected,
  );
}

/// Ensures [city] belongs to [state]; clears city when state changes.
String resolveCityForState({
  required String state,
  required String city,
}) {
  if (state.trim().isEmpty || city.trim().isEmpty) return '';
  final cities = IndiaLocations.citiesFor(state);
  return cities.contains(city) ? city : '';
}
