import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class ConcertPickedFile {
  final String path;
  final String name;
  final int sizeBytes;

  const ConcertPickedFile({
    required this.path,
    required this.name,
    required this.sizeBytes,
  });

  Map<String, dynamic> toJson() => {
        'path': path,
        'name': name,
        'size_bytes': sizeBytes,
      };

  static Future<ConcertPickedFile?> fromXFile(XFile? file) async {
    if (file == null) return null;
    return ConcertPickedFile(
      path: file.path,
      name: file.name,
      sizeBytes: 0,
    );
  }
}

class TicketCategoryEntry {
  final TextEditingController categoryNameController;
  final TextEditingController totalTicketsController;
  final TextEditingController basePriceController;
  final TextEditingController maxPerBookingController;
  final TextEditingController descriptionController;

  String seatingType;
  bool gstEnabled;
  DateTime? saleStart;
  DateTime? saleEnd;
  String visibility;

  TicketCategoryEntry({
    String categoryName = '',
    this.seatingType = 'seated',
    int totalTickets = 0,
    double basePriceInr = 0,
    this.gstEnabled = false,
    this.saleStart,
    this.saleEnd,
    int maxTicketsPerBooking = 0,
    String description = '',
    this.visibility = 'public',
  })  : categoryNameController = TextEditingController(text: categoryName),
        totalTicketsController = TextEditingController(
          text: totalTickets > 0 ? '$totalTickets' : '',
        ),
        basePriceController = TextEditingController(
          text: basePriceInr > 0 ? basePriceInr.toStringAsFixed(0) : '',
        ),
        maxPerBookingController = TextEditingController(),
        descriptionController = TextEditingController(text: description);

  void dispose() {
    categoryNameController.dispose();
    totalTicketsController.dispose();
    basePriceController.dispose();
    maxPerBookingController.dispose();
    descriptionController.dispose();
  }

  Map<String, dynamic> toJson() => {
        'category_name': categoryNameController.text.trim(),
        'seating_type': seatingType,
        'total_tickets': int.tryParse(totalTicketsController.text.trim()) ?? 0,
        'base_price_inr': double.tryParse(basePriceController.text.trim()) ?? 0,
        'gst_enabled': gstEnabled,
        'gst_rate_percent': gstEnabled ? 18 : 0,
        'sale_start': saleStart?.toIso8601String(),
        'sale_end': saleEnd?.toIso8601String(),
        'max_tickets_per_booking':
            int.tryParse(maxPerBookingController.text.trim()) ?? 4,
        'description': descriptionController.text.trim(),
        'visibility': visibility,
      };
}
