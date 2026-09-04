import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:house_of_talent/main.dart';

import 'package:house_of_talent/widgets/gradient_button.dart';
class EditNumberModal extends StatefulWidget {
  final String currentNumber;
  final Future<String?> Function(String) onSave;

  const EditNumberModal({
    super.key,
    required this.currentNumber,
    required this.onSave,
  });

  @override
  State<EditNumberModal> createState() => _EditNumberModalState();
}

class _EditNumberModalState extends State<EditNumberModal> {
  late TextEditingController _numberController;
  String _message = '';
  bool _isSaving = false;

  bool get _canSave {
    final currentDigits = widget.currentNumber.replaceAll(RegExp(r'\D'), '');
    final inputDigits = _numberController.text.replaceAll(RegExp(r'\D'), '');
    return inputDigits.length == 10 && inputDigits != currentDigits;
  }

  @override
  void initState() {
    super.initState();
    _numberController = TextEditingController(text: widget.currentNumber);
  }

  @override
  void dispose() {
    _numberController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: EdgeInsets.all(screenWidth * 0.06),
        decoration: BoxDecoration(
          color: AppColors.sectionSurface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Number',
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: screenWidth * 0.04,
              ),
              textScaleFactor: 1.0,
            ),
            SizedBox(height: screenWidth * 0.03),
            TextField(
              controller: _numberController,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(
                color: Colors.white,
                fontSize: screenWidth * 0.045,
              ),
              decoration: InputDecoration(
                counterText: '',
                enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.grey[600]!),
                ),
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.grey[400]!),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            SizedBox(height: screenWidth * 0.03),
            Text(
              _message,
              style: const TextStyle(color: Colors.redAccent),
            ),
            SizedBox(height: screenWidth * 0.03),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.grey[800],
                    padding: EdgeInsets.symmetric(
                      horizontal: screenWidth * 0.06,
                      vertical: screenWidth * 0.03,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: screenWidth * 0.04,
                    ),
                    textScaleFactor: 1.0,
                  ),
                ),
                SizedBox(width: screenWidth * 0.03),
                TextButton(
                  onPressed: (_canSave && !_isSaving)
                      ? () async {
                          setState(() {
                            _isSaving = true;
                            _message = '';
                          });
                          final result = await widget.onSave(
                            _numberController.text
                                .replaceAll(RegExp(r'\D'), ''),
                          );
                          if (!mounted) return;
                          setState(() {
                            _isSaving = false;
                            _message = result ?? '';
                          });
                        }
                      : null,
                  style: TextButton.styleFrom(
                    backgroundColor:
                        _canSave ? AppColors.notice : Colors.grey[700],
                    padding: EdgeInsets.symmetric(
                      horizontal: screenWidth * 0.06,
                      vertical: screenWidth * 0.03,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: GradientCircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          'Save',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.04,
                          ),
                          textScaleFactor: 1.0,
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
