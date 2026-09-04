import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/providers/image_upload_provider.dart';

import 'package:house_of_talent/widgets/gradient_button.dart';
class ImageUploadSection extends ConsumerWidget {
  final void Function(List<String> imageUrls) onUploadComplete;

  const ImageUploadSection({Key? key, required this.onUploadComplete})
      : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uploadState = ref.watch(imageUploadProvider);
    final uploadNotifier = ref.read(imageUploadProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => uploadNotifier.pickImages(),
          child: Container(
            height: 180,
            width: double.infinity,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(Icons.cloud_upload_outlined, size: 40, color: Colors.grey),
                SizedBox(height: 12),
                Text("Tap to upload images", style: TextStyle(color: Colors.grey)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (uploadState.selectedImages.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: uploadState.selectedImages.asMap().entries.map((entry) {
              final index = entry.key;
              final file = entry.value;
              return Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(file.path),
                      width: 100,
                      height: 100,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: GestureDetector(
                      onTap: () => uploadNotifier.removeImageAt(index),
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close, size: 20, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        const SizedBox(height: 12),
        if (uploadState.selectedImages.isNotEmpty)
          ElevatedButton(
            onPressed: uploadState.isUploading
                ? null
                : () async {
                    await uploadNotifier.uploadAllImages();
                    final uploadedUrls = ref.read(imageUploadProvider).uploadedImageUrls;
                    final success = ref.read(imageUploadProvider).uploadSuccess;

                    if (success && uploadedUrls.isNotEmpty) {
                      onUploadComplete(uploadedUrls);
                      uploadNotifier.clear();
                      Navigator.of(context).pop();
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: uploadState.isUploading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: const GradientCircularProgressIndicator(
                      strokeWidth: 2.5,
                    ),
                  )
                : const Text("Upload All", style: TextStyle(color: Colors.white)),
          ),
        if (uploadState.uploadSuccess)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 8),
                Text("Images uploaded successfully", style: TextStyle(color: Colors.green)),
              ],
            ),
          ),
      ],
    );
  }
}
