import 'dart:io';

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class ImageUploadSection extends StatelessWidget {
  final List<XFile> selectedImages;
  final VoidCallback onPickImages;
  final void Function(int) onRemoveImage;
  final double spacing;

  const ImageUploadSection({
    Key? key,
    required this.selectedImages,
    required this.onPickImages,
    required this.onRemoveImage,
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
        _buildSectionTitle("Upload Your Images"),
        SizedBox(height: spacing),
        GestureDetector(
          onTap: onPickImages,
          child: DottedBorder(
            options: RoundedRectDottedBorderOptions(
              color: Colors.grey,
              strokeWidth: 1.5,
              dashPattern: [6, 3],
              radius: const Radius.circular(12),
              padding: const EdgeInsets.all(0),
            ),
            child: Container(
              width: double.infinity,
              height: 180,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.cloud_upload_outlined, size: 40, color: Colors.grey),
                  SizedBox(height: spacing),
                  Text(
                    "Tap to upload images",
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(height: spacing),
        if (selectedImages.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: selectedImages.asMap().entries.map((entry) {
              int index = entry.key;
              XFile img = entry.value;
              return Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(img.path),
                      width: 100,
                      height: 100,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: GestureDetector(
                      onTap: () => onRemoveImage(index),
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
      ],
    );
  }
}
