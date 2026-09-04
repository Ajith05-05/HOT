import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/providers/image_upload_provider.dart';
import 'package:house_of_talent/services/order_services.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/utils/review_photo_stamp.dart';
import 'package:image_picker/image_picker.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

/// Talent reviews the customer / event host after the event has ended.
class ReviewCustomerScreen extends StatefulWidget {
  final Map<String, dynamic> orderData;
  final bool scrollToPhoto;

  const ReviewCustomerScreen({
    super.key,
    required this.orderData,
    this.scrollToPhoto = false,
  });

  @override
  State<ReviewCustomerScreen> createState() => _ReviewCustomerScreenState();
}

class _ReviewCustomerScreenState extends State<ReviewCustomerScreen> {
  final _feedbackController = TextEditingController();
  final _imagePicker = ImagePicker();
  final _imageUploader = ImageUploadNotifier();
  final _photoFieldKey = GlobalKey();

  int _communicationStars = 0;
  int _briefingStars = 0;
  String _eventCompleted = 'Yes';
  String _venueMatch = 'Perfect';
  String _workAgain = 'Definitely';

  File? _photoFile;
  String? _uploadedPhotoUrl;
  bool _isUploadingPhoto = false;
  bool _isSubmitting = false;
  bool _isLoadingOrder = true;
  bool _isReadOnly = false;

  bool get _canSubmit {
    if (_isReadOnly) return false;
    final hasRatings = _communicationStars > 0 && _briefingStars > 0;
    final hasFeedback = _feedbackController.text.trim().isNotEmpty;
    final hasUploadedPhoto =
        _uploadedPhotoUrl != null && _uploadedPhotoUrl!.isNotEmpty;
    return hasRatings &&
        hasFeedback &&
        hasUploadedPhoto &&
        !_isUploadingPhoto &&
        !_isSubmitting;
  }

  @override
  void initState() {
    super.initState();
    _feedbackController.addListener(() {
      if (!_isReadOnly) setState(() {});
    });
    _loadExistingReview();
  }

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  Future<void> _loadExistingReview() async {
    final orderId = _orderId();
    if (orderId == null) {
      setState(() => _isLoadingOrder = false);
      _scrollToPhotoIfNeeded();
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
          order = Map<String, dynamic>.from(orders[0]);
        }
      }

      final review = _parseReviewCustomerTalent(
        order?['review_customer_talet'] ??
            widget.orderData['review_customer_talet'],
      );
      if (review != null) {
        _applyExistingReview(review);
      }
    } catch (_) {
      // Keep the form editable if the fetch fails.
    }

    if (!mounted) return;
    setState(() => _isLoadingOrder = false);
    _scrollToPhotoIfNeeded();
  }

  void _scrollToPhotoIfNeeded() {
    if (!widget.scrollToPhoto) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _photoFieldKey.currentContext;
      if (ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        alignment: 0.08,
      );
    });
  }

  Map<String, dynamic>? _parseReviewCustomerTalent(dynamic value) {
    if (value == null) return null;
    if (value is Map) {
      if (value.isEmpty) return null;
      return Map<String, dynamic>.from(value);
    }
    if (value is String && value.trim().isNotEmpty && value.trim() != '{}') {
      try {
        final decoded = jsonDecode(value);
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

  void _applyExistingReview(Map<String, dynamic> review) {
    final eventCompleted = '${review['event_completed'] ?? _eventCompleted}';
    final venue = '${review['venue_as_described'] ?? _venueMatch}';
    final workAgain = '${review['work_again'] ?? _workAgain}';
    final photo = '${review['event_photo'] ?? ''}'.trim();

    _eventCompleted = ['Yes', 'No'].contains(eventCompleted)
        ? eventCompleted
        : _eventCompleted;
    _communicationStars = _asInt(review['communication']).clamp(0, 5);
    _briefingStars = _asInt(review['briefing_clarity']).clamp(0, 5);
    _venueMatch = ['Perfect', 'Minor Issues', 'Poor'].contains(venue)
        ? venue
        : _venueMatch;
    _workAgain = ['Definitely', 'Maybe', 'No'].contains(workAgain)
        ? workAgain
        : _workAgain;
    _feedbackController.text = '${review['detailed_feedback'] ?? ''}'.trim();
    _uploadedPhotoUrl = photo.isEmpty ? null : photo;
    _photoFile = null;
    _isReadOnly = true;
  }

  Future<void> _takeAndUploadPhoto() async {
    if (_isReadOnly || _isUploadingPhoto) return;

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

      final url = await _imageUploader.uploadCapturedImage(stamped)
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      setState(() {
        _uploadedPhotoUrl = url;
        _isUploadingPhoto = false;
      });
      if (url == null) {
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
    if (_isReadOnly || _isUploadingPhoto) return;
    setState(() {
      _photoFile = null;
      _uploadedPhotoUrl = null;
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

  int? _orderId() {
    final id = widget.orderData['id'];
    if (id is int) return id;
    return int.tryParse('$id');
  }

  Map<String, dynamic> _reviewCustomerTalentJson() {
    return {
      'event_completed': _eventCompleted,
      'communication': _communicationStars,
      'briefing_clarity': _briefingStars,
      'venue_as_described': _venueMatch,
      'work_again': _workAgain,
      'detailed_feedback': _feedbackController.text.trim(),
      'event_photo': _uploadedPhotoUrl,
      'customer_name':
          (widget.orderData['customer_name'] ?? 'Customer').toString(),
      'event_name':
          (widget.orderData['user_event_name'] ?? 'Event').toString(),
      'submitted_at': DateTime.now().toIso8601String(),
    };
  }

  Future<void> _submit() async {
    if (_isReadOnly || !_canSubmit) return;

    final orderId = _orderId();
    if (orderId == null) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(content: Text('Unable to submit review. Missing order id.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final response = await OrderServices.updateOrderCustomerReview(
        orderId,
        _reviewCustomerTalentJson(),
      );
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
    final customerName =
        (widget.orderData['customer_name'] ?? 'Customer').toString();
    final eventName =
        (widget.orderData['user_event_name'] ?? 'Event').toString();
    final profile =
        (widget.orderData['customer_profile_image'] as String?)?.trim();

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
                        'Review Customer',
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
                    ? const Center(child: GradientCircularProgressIndicator())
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
                                    customerName,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: w * 0.042.sp,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Icon(Icons.calendar_today,
                                          size: w * 0.035,
                                          color: const Color(0xFFD6D383)),
                                      SizedBox(width: w * 0.02),
                                      Expanded(
                                        child: Text(
                                          eventName,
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
                      _card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Is the event completed?',
                              style: TextStyle(
                                  color: Colors.white, fontSize: w * 0.036.sp),
                            ),
                             SizedBox(height: 10.h),
                            _chipRow(
                              w,
                              ['Yes', 'No'],
                              _eventCompleted,
                              (v) => setState(() => _eventCompleted = v),
                            ),
                          ],
                        ),
                      ),
                      _sectionTitle(
                          w, Icons.shield_outlined, 'CLIENT PROFESSIONALISM'),
                      _card(
                        child: Column(
                          children: [
                            _metricRow(w, 'Communication', _communicationStars,
                                (s) => setState(() => _communicationStars = s)),
                            const Divider(color: Color(0xFF333333)),
                            _metricRow(w, 'Briefing Clarity', _briefingStars,
                                (s) => setState(() => _briefingStars = s)),
                          ],
                        ),
                      ),
                      _sectionTitle(
                          w, Icons.apartment_outlined, 'WORKING ENVIRONMENT'),
                      _card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Was the venue as described?',
                              style: TextStyle(
                                  color: Colors.white, fontSize: w * 0.036.sp),
                            ),
                             SizedBox(height: 10.h),
                            _chipRow(
                                w,
                                ['Perfect', 'Minor Issues', 'Poor'],
                                _venueMatch,
                                (v) => setState(() => _venueMatch = v)),
                          ],
                        ),
                      ),
                      _sectionTitle(
                          w, Icons.handshake_outlined, 'FUTURE COLLABORATION'),
                      _card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Would you work with them again?',
                              style: TextStyle(
                                  color: Colors.white, fontSize: w * 0.036.sp),
                            ),
                             SizedBox(height: 10.h),
                            _chipRow(
                                w,
                                ['Definitely', 'Maybe', 'No'],
                                _workAgain,
                                (v) => setState(() => _workAgain = v)),
                          ],
                        ),
                      ),
                      _sectionTitle(
                          w, Icons.rate_review_outlined, 'DETAILED FEEDBACK'),
                      TextField(
                        controller: _feedbackController,
                        maxLines: 5,
                        readOnly: _isReadOnly,
                        enabled: !_isReadOnly,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText:
                              'Share details about your experience with $customerName...',
                          hintStyle: TextStyle(color: Colors.grey[500]),
                          filled: true,
                          fillColor: const Color(0xFF2A2A2A),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                       SizedBox(height: 16.h),
                      KeyedSubtree(
                        key: _photoFieldKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionTitle(
                                w, Icons.photo_camera_outlined, 'EVENT PHOTO'),
                            _card(child: _buildPhotoCaptureField(w)),
                          ],
                        ),
                      ),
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
                  padding:
                      EdgeInsets.symmetric(vertical: h * 0.018, horizontal: 24.w),
                  child:  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_outline, color: Colors.white),
                      SizedBox(width: 8.w),
                      Text('Closure and Review'),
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

  Widget _buildPhotoCaptureField(double w) {
    if (_isReadOnly) {
      final url = _uploadedPhotoUrl;
      if (url == null || url.isEmpty) {
        return Text(
          'No event photo submitted',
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
                Icons.photo_camera_outlined,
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
                onPressed: _isUploadingPhoto ? null : _takeAndUploadPhoto,
                icon: const Icon(Icons.photo_camera_outlined,
                    color: Colors.white),
                label: const Text(
                  'Retake',
                  style: TextStyle(color: Colors.white),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.grey[700]!),
                  padding:  EdgeInsets.symmetric(vertical: 12.h),
                ),
              ),
            ),
             SizedBox(width: 10.w),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isUploadingPhoto ? null : _removePhoto,
                icon: const Icon(Icons.delete_outline, color: Colors.white),
                label: const Text(
                  'Remove',
                  style: TextStyle(color: Colors.white),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.grey[700]!),
                  padding:  EdgeInsets.symmetric(vertical: 12.h),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _sectionTitle(double w, IconData icon, String title) {
    return Padding(
      padding:  EdgeInsets.only(bottom: 8.h, top: 4.h),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFD6D383), size: w * 0.045),
          SizedBox(width: w * 0.02),
          Text(
            title,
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

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      margin:  EdgeInsets.only(bottom: 14.h),
      padding:  EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1C),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFF333333)),
      ),
      child: child,
    );
  }

  Widget _metricRow(
    double w,
    String label,
    int value,
    ValueChanged<int> onChanged,
  ) {
    return Padding(
      padding:  EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: Colors.white, fontSize: w * 0.036.sp),
            ),
          ),
          Row(
            children: List.generate(5, (i) {
              return GestureDetector(
                onTap: _isReadOnly ? null : () => onChanged(i + 1),
                child: Icon(
                  i < value ? Icons.star : Icons.star_border,
                  color: AppColors.notice,
                  size: w * 0.055,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _chipRow(
    double w,
    List<String> options,
    String selected,
    ValueChanged<String> onSelect,
  ) {
    return Wrap(
      spacing: 8.w,
      runSpacing: 8.h,
      children: options.map((opt) {
        final isSel = opt == selected;
        return GestureDetector(
          onTap: _isReadOnly ? null : () => onSelect(opt),
          child: Container(
            padding:  EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: isSel ? AppColors.notice : const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(20.r),
              border: Border.all(
                color: isSel ? AppColors.notice : Colors.grey[700]!,
              ),
            ),
            child: Text(
              opt,
              style: TextStyle(
                color: Colors.white,
                fontSize: w * 0.032.sp,
                fontWeight: isSel ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
