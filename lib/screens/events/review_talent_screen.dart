import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/providers/image_upload_provider.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/utils/review_photo_stamp.dart';
import 'package:image_picker/image_picker.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

/// Customer reviews a talent after an event has ended.
class ReviewTalentScreen extends StatefulWidget {
  final Map<String, dynamic> talent;
  final String eventName;
  final int initialOverallRating;

  const ReviewTalentScreen({
    super.key,
    required this.talent,
    required this.eventName,
    this.initialOverallRating = 0,
  });

  @override
  State<ReviewTalentScreen> createState() => _ReviewTalentScreenState();
}

class _ReviewTalentScreenState extends State<ReviewTalentScreen> {
  static const Color _starFill = Color(0xFFFDBB1B);

  final _experienceController = TextEditingController();
  final _imagePicker = ImagePicker();
  final _imageUploader = ImageUploadNotifier();

  int _overallStars = 0;
  int _professionalismStars = 0;
  int _communicationStars = 0;
  int _qualityStars = 0;

  String _attendance = '';
  String _punctuality = '';
  String _hireAgain = '';
  String _responsibilities = '';
  bool _isSubmitting = false;
  bool _isLoadingOrder = true;
  bool _isReadOnly = false;
  File? _photoFile;
  String? _uploadedPhotoUrl;
  bool _isUploadingPhoto = false;

  bool get _answeredYes => _attendance == 'Yes';
  bool get _answeredNo => _attendance == 'No';

  bool get _canSubmit {
    if (_isReadOnly || _isSubmitting || _isLoadingOrder) {
      return false;
    }
    if (_answeredNo) return true;
    if (!_answeredYes) return false;
    return _punctuality.isNotEmpty &&
        _hireAgain.isNotEmpty &&
        _responsibilities.isNotEmpty &&
        _overallStars >= 1 &&
        _professionalismStars >= 1 &&
        _communicationStars >= 1 &&
        _qualityStars >= 1;
  }

  int? _orderId() {
    final id = widget.talent['id'];
    if (id is int) return id;
    return int.tryParse(id?.toString() ?? '');
  }

  @override
  void initState() {
    super.initState();
    _loadExistingReview();
  }

  void _onAttendanceChanged(String value) {
    if (_isReadOnly) return;
    setState(() {
      _attendance = value;
      _punctuality = '';
      _hireAgain = '';
      _responsibilities = '';
      _overallStars = 0;
      _professionalismStars = 0;
      _communicationStars = 0;
      _qualityStars = 0;
      _experienceController.clear();
      _photoFile = null;
      _uploadedPhotoUrl = null;
      _isUploadingPhoto = false;
    });
  }

  Future<void> _loadExistingReview() async {
    final orderId = _orderId();
    if (orderId == null) {
      setState(() => _isLoadingOrder = false);
      return;
    }

    try {
      final response = await OrderServices.getOrderById(orderId);
      if (!mounted) return;
      final data = jsonDecode(response.body);
      Map<String, dynamic>? order;
      if (data is Map &&
          data['success'] == 1 &&
          data['result']?['data'] is List) {
        final orders = data['result']['data'] as List;
        if (orders.isNotEmpty && orders[0] is Map) {
          order = Map<String, dynamic>.from(orders[0] as Map);
        }
      }

      final review = _parseCustomerReview(order?['customer_review']);
      if (review != null) {
        _applyExistingReview(review);
        _isReadOnly = true;
      }
    } catch (_) {
      // Keep the form editable if the fetch fails.
    }

    if (!mounted) return;
    setState(() => _isLoadingOrder = false);
  }

  Map<String, dynamic>? _parseCustomerReview(dynamic value) {
    if (value == null) return null;
    if (value is Map) {
      if (value.isEmpty) return null;
      return Map<String, dynamic>.from(value);
    }
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty || trimmed == '{}' || trimmed == 'null') return null;
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map && decoded.isNotEmpty) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }
    return null;
  }

  int _asInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse('$value') ?? 0;
  }

  String _matchOption(List<String> options, dynamic value) {
    final raw = '${value ?? ''}'.trim();
    if (raw.isEmpty) return '';
    for (final opt in options) {
      if (opt.toLowerCase() == raw.toLowerCase()) return opt;
    }
    return raw;
  }

  String _normalizeYesNo(dynamic value) {
    final raw = '${value ?? ''}'.trim().toLowerCase();
    if (raw == 'yes') return 'Yes';
    if (raw == 'no') return 'No';
    return _matchOption(['Yes', 'No'], value);
  }

  void _applyExistingReview(Map<String, dynamic> review) {
    _attendance = _normalizeYesNo(review['is_talent_come']);
    _punctuality = _matchOption(
      ['Very Early', 'On Time', 'Slightly Late'],
      review['was_talent_on_time'],
    );
    _hireAgain = _matchOption(
      ['Definitely', 'Maybe', 'No'],
      review['hire_again'],
    );
    _responsibilities = _matchOption(
      ['Yes', 'Partially', 'No'],
      review['responsibilities_completed'],
    );
    _overallStars = _asInt(review['overall_rating']).clamp(0, 5);
    _professionalismStars = _asInt(review['professionalism']).clamp(0, 5);
    _communicationStars = _asInt(review['communication']).clamp(0, 5);
    _qualityStars = _asInt(review['quality_of_work']).clamp(0, 5);
    _experienceController.text = '${review['experience'] ?? ''}'.trim();
    final photo = '${review['event_photo'] ?? ''}'.trim();
    _uploadedPhotoUrl = photo.isEmpty ? null : photo;
    _photoFile = null;
  }

  @override
  void dispose() {
    _experienceController.dispose();
    super.dispose();
  }

  Future<String?> _uploadPhotoToAws(File imageFile) async {
    return _imageUploader.uploadCapturedImage(imageFile);
  }

  Future<void> _takeAndUploadPhoto() async {
    if (_isReadOnly) return;

    final captured = await _imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 70,
      maxWidth: 1280,
      maxHeight: 1280,
      preferredCameraDevice: CameraDevice.rear,
    );
    if (captured == null || !mounted) return;

    final capturedAt = DateTime.now();
    setState(() {
      _photoFile = File(captured.path);
      _uploadedPhotoUrl = null;
      _isUploadingPhoto = true;
    });
    await WidgetsBinding.instance.endOfFrame;

    try {
      final stamped = await ReviewPhotoStamp.stamp(
        source: File(captured.path),
        capturedAt: capturedAt,
      );
      if (!mounted) return;
      setState(() => _photoFile = stamped);

      final url = await _uploadPhotoToAws(stamped)
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      setState(() {
        _uploadedPhotoUrl = url;
        _isUploadingPhoto = false;
      });
      if (url == null || url.isEmpty) {
        AppMessenger.showSnackBar(context, 
          const SnackBar(
            content: Text('Failed to upload photo. Please try again.'),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isUploadingPhoto = false);
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Failed to upload photo. Please try again.'),
        ),
      );
    }
  }

  void _removePhoto() {
    if (_isReadOnly) return;
    setState(() {
      _photoFile = null;
      _uploadedPhotoUrl = null;
      _isUploadingPhoto = false;
    });
  }

  void _openFullScreenPhoto() {
    final file = _photoFile;
    final url = _uploadedPhotoUrl;
    Widget? image;
    if (file != null) {
      image = Image.file(file);
    } else if (url != null && url.isNotEmpty) {
      image = Image.network(url);
    }
    if (image == null) return;
    final viewer = image;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            elevation: 0,
            iconTheme: const IconThemeData(color: Colors.white),
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: viewer,
            ),
          ),
        ),
      ),
    );
  }

  /// All values are strings, as required by `customer_review`.
  Map<String, String> _customerReviewMap() {
    if (_answeredNo) {
      return const {'is_talent_come': 'no'};
    }
    return {
      'is_talent_come': 'yes',
      'was_talent_on_time': _punctuality,
      'hire_again': _hireAgain,
      'responsibilities_completed': _responsibilities,
      'overall_rating': '$_overallStars',
      'professionalism': '$_professionalismStars',
      'communication': '$_communicationStars',
      'quality_of_work': '$_qualityStars',
      'experience': _experienceController.text.trim(),
      if ((_uploadedPhotoUrl ?? '').trim().isNotEmpty)
        'event_photo': _uploadedPhotoUrl!.trim(),
    };
  }

  Future<void> _submit() async {
    if (!_canSubmit || _isReadOnly) return;

    final orderId = _orderId();
    if (orderId == null) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Unable to submit review. Missing order id.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      if (_answeredYes) {
        var photoUrl = (_uploadedPhotoUrl ?? '').trim();
        if (photoUrl.isEmpty && _photoFile != null) {
          photoUrl = (await _uploadPhotoToAws(_photoFile!))?.trim() ?? '';
          if (!mounted) return;
          setState(() => _uploadedPhotoUrl = photoUrl.isEmpty ? null : photoUrl);
        }
      }

      final review = _customerReviewMap();
      print('========================================');
      print('REVIEW TALENT — customer_review:');
      print(const JsonEncoder.withIndent('  ').convert(review));
      print('========================================');

      final response =
          await OrderServices.updateCustomerReview(orderId, review);
      if (!mounted) return;

      final parsed = jsonDecode(response.body);
      final success = parsed is Map && parsed['success'] == 1;
      if (!success) {
        setState(() => _isSubmitting = false);
        AppMessenger.showSnackBar(context, 
          const SnackBar(
            content: Text('Failed to submit review. Please try again.'),
          ),
        );
        return;
      }

      Navigator.pop(context);
      AppMessenger.show(
        null,
        message: 'Review submitted successfully',
        backgroundColor: Colors.green,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      AppMessenger.showSnackBar(context, 
        const SnackBar(
          content: Text('Failed to submit review. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final h = MediaQuery.sizeOf(context).height;
    final name =
        (widget.talent['talent_name'] ?? widget.talent['name'] ?? 'Talent')
            .toString();
    final profile = (widget.talent['profile_image'] as String?)?.trim();

    return Scaffold(
      backgroundColor: AppColors.homeGradientBottom,
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.screenScaffoldGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: w * 0.04),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: AppColors.notice),
                    ),
                    Expanded(
                      child: Text(
                        'Review Talent',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: w * 0.045.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(width: w * 0.12),
                  ],
                ),
              ),
              Expanded(
                child: _isLoadingOrder
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    : SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: w * 0.04),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _card(
                        child: Row(
                          children: [
                            ProfileImageWidget(
                              imageUrl: profile != null && profile.isNotEmpty
                                  ? profile
                                  : null,
                              size: w * 0.16,
                              backgroundColor: Colors.grey[800],
                              placeholderIcon: Icons.person,
                            ),
                            SizedBox(width: w * 0.03),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: w * 0.042.sp,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    'Actor | Host',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: w * 0.034.sp,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SizedBox(height: h * 0.006),
                                  Row(
                                    children: [
                                      Icon(Icons.calendar_today,
                                          size: w * 0.035,
                                          color: const Color(0xFFD6D383)),
                                      SizedBox(width: w * 0.02),
                                      Expanded(
                                        child: Text(
                                          widget.eventName,
                                          style: TextStyle(
                                            color: const Color(0xFFD6D383),
                                            fontSize: w * 0.032.sp,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: h * 0.02),
                      _questionChips(
                        w,
                        'Did this talent come to the event?',
                        ['Yes', 'No'],
                        _attendance,
                        _onAttendanceChanged,
                      ),
                      if (_answeredYes) ...[
                        _questionChips(
                          w,
                          'Was the talent on time?',
                          ['Very Early', 'On Time', 'Slightly Late'],
                          _punctuality,
                          (v) => setState(() => _punctuality = v),
                        ),
                        _questionChips(
                          w,
                          'Would you hire this talent again?',
                          ['Definitely', 'Maybe', 'No'],
                          _hireAgain,
                          (v) => setState(() => _hireAgain = v),
                        ),
                        _questionChips(
                          w,
                          'Did the talent complete all responsibilities?',
                          ['Yes', 'Partially', 'No'],
                          _responsibilities,
                          (v) => setState(() => _responsibilities = v),
                        ),
                        Text(
                          'How was your experience?',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: w * 0.038.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        _starRow(
                          w,
                          _overallStars,
                          (s) => setState(() => _overallStars = s),
                        ),
                        SizedBox(height: h * 0.015),
                        Text(
                          'Performance metrics',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: w * 0.04.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        _metricStars(
                          w,
                          'Professionalism',
                          _professionalismStars,
                          (s) => setState(() => _professionalismStars = s),
                        ),
                        _metricStars(
                          w,
                          'Communication',
                          _communicationStars,
                          (s) => setState(() => _communicationStars = s),
                        ),
                        _metricStars(
                          w,
                          'Quality of Work',
                          _qualityStars,
                          (s) => setState(() => _qualityStars = s),
                        ),
                        Text(
                          'Share your experience',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: w * 0.038.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: h * 0.01),
                        TextField(
                          controller: _experienceController,
                          readOnly: _isReadOnly,
                          enabled: !_isReadOnly,
                          maxLines: 5,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText:
                                'Share your experience with this talent...',
                            hintStyle: TextStyle(color: Colors.grey[500]),
                            filled: true,
                            fillColor: const Color(0xFF2A2A2A),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        SizedBox(height: h * 0.02),
                        _uploadImageHeading(w),
                        _card(child: _buildPhotoCaptureField(w)),
                      ],
                      SizedBox(height: h * 0.1),
                    ],
                  ),
                ),
              ),
              if (!_isLoadingOrder && !_isReadOnly)
                Padding(
                  padding: EdgeInsets.all(w * 0.04),
                  child: GradientButton(
                    onPressed: _canSubmit ? _submit : null,
                    width: double.infinity,
                    borderRadius: 28,
                    padding: EdgeInsets.symmetric(
                        vertical: h * 0.018, horizontal: 24.w),
                    child:  Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle_outline, color: Colors.white),
                        SizedBox(width: 8.w),
                        Text('Submit Review'),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      margin:  EdgeInsets.only(bottom: 12.h),
      padding:  EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1C),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFF333333)),
      ),
      child: child,
    );
  }

  Widget _uploadImageHeading(double w) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h, top: 4.h),
      child: Row(
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            color: const Color(0xFFD6D383),
            size: w * 0.045,
          ),
          SizedBox(width: w * 0.02),
          Text(
            'UPLOAD IMAGE',
            style: TextStyle(
              color: const Color(0xFFD6D383),
              fontSize: w * 0.03.sp,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoCaptureField(double w) {
    if (_isReadOnly) {
      final url = _uploadedPhotoUrl;
      if (url == null || url.isEmpty) {
        return Text(
          'No image submitted',
          style: TextStyle(color: Colors.grey[500], fontSize: w * 0.032.sp),
        );
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(12.r),
        child: GestureDetector(
          onTap: _openFullScreenPhoto,
          child: Image.network(
            url,
            width: double.infinity,
            fit: BoxFit.contain,
            alignment: Alignment.center,
            errorBuilder: (_, __, ___) => Text(
              'Unable to load photo',
              style: TextStyle(color: Colors.grey[500], fontSize: w * 0.032.sp),
            ),
          ),
        ),
      );
    }

    if (_photoFile == null) {
      return GestureDetector(
        onTap: _takeAndUploadPhoto,
        child: Container(
          width: double.infinity,
          height: 150.h,
          decoration: BoxDecoration(
            color: const Color(0xFF2A2A2A),
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: const Color(0xFF333333)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.add_photo_alternate_outlined,
                color: const Color(0xFFD6D383),
                size: w * 0.09,
              ),
              SizedBox(height: 10.h),
              Text(
                'Take a photo',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: w * 0.038.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                'Opens camera only — gallery is not allowed',
                style: TextStyle(
                  color: Colors.grey[500],
                  fontSize: w * 0.028.sp,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12.r),
          child: Stack(
            alignment: Alignment.center,
            children: [
              GestureDetector(
                onTap: _openFullScreenPhoto,
                child: Image.file(
                  _photoFile!,
                  key: ValueKey(_photoFile!.path),
                  width: double.infinity,
                  cacheWidth: 800,
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                ),
              ),
              if (_isUploadingPhoto)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ColoredBox(
                    color: Colors.black54,
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.h),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 16.r,
                            height: 16.r,
                            child: const GradientCircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          const Text(
                            'Uploading...',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 10.h),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _takeAndUploadPhoto,
                icon: const Icon(Icons.photo_camera_outlined,
                    color: Colors.white),
                label: const Text(
                  'Retake',
                  style: TextStyle(color: Colors.white),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.grey[700]!),
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                ),
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _removePhoto,
                icon: const Icon(Icons.delete_outline, color: Colors.white),
                label: const Text(
                  'Remove',
                  style: TextStyle(color: Colors.white),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.grey[700]!),
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _questionChips(
    double w,
    String question,
    List<String> options,
    String selected,
    ValueChanged<String> onSelect,
  ) {
    return Padding(
      padding:  EdgeInsets.only(bottom: 14.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: TextStyle(
              color: Colors.white,
              fontSize: w * 0.036.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
           SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: options.map((opt) {
              final isSel = opt == selected;
              return SelectableChip(
                label: opt,
                isSelected: isSel,
                onTap: _isReadOnly ? () {} : () => onSelect(opt),
                padding:
                     EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _starRow(double w, int value, ValueChanged<int> onChanged) {
    return Row(
      children: List.generate(5, (i) {
        return IconButton(
          onPressed: _isReadOnly ? null : () => onChanged(i + 1),
          icon: Icon(
            i < value ? Icons.star : Icons.star_border,
            color: i < value ? _starFill : Colors.grey[600],
            size: w * 0.08,
          ),
        );
      }),
    );
  }

  Widget _metricStars(
    double w,
    String label,
    int value,
    ValueChanged<int> onChanged,
  ) {
    return Padding(
      padding:  EdgeInsets.only(bottom: 10.h),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey[300], fontSize: w * 0.034.sp),
            ),
          ),
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: List.generate(5, (i) {
                return GestureDetector(
                  onTap: _isReadOnly ? null : () => onChanged(i + 1),
                  child: Icon(
                    i < value ? Icons.star : Icons.star_border,
                    color: i < value ? _starFill : Colors.grey[600],
                    size: w * 0.055,
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
