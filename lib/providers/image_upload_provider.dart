import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/services/http_logger.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart';

class ImageUploadState {
  final List<XFile> selectedImages;
  final List<XFile> selectedVideos; // NEW
  final List<String> uploadedImageUrls;
  final List<String> uploadedVideoUrls; // NEW
  final String? lastUploadedImageUrl;
  final bool uploadSuccess;
  final bool isUploading;

  ImageUploadState({
    required this.selectedImages,
    required this.selectedVideos, // NEW
    required this.uploadedImageUrls,
    required this.uploadedVideoUrls, // NEW
    this.lastUploadedImageUrl,
    required this.uploadSuccess,
    this.isUploading = false,
  });

  ImageUploadState copyWith({
    List<XFile>? selectedImages,
    List<XFile>? selectedVideos,
    List<String>? uploadedImageUrls,
    List<String>? uploadedVideoUrls,
    String? lastUploadedImageUrl,
    bool? uploadSuccess,
    bool? isUploading,
  }) {
    return ImageUploadState(
      selectedImages: selectedImages ?? this.selectedImages,
      selectedVideos: selectedVideos ?? this.selectedVideos,
      uploadedImageUrls: uploadedImageUrls ?? this.uploadedImageUrls,
      uploadedVideoUrls: uploadedVideoUrls ?? this.uploadedVideoUrls,
      lastUploadedImageUrl: lastUploadedImageUrl ?? this.lastUploadedImageUrl,
      uploadSuccess: uploadSuccess ?? this.uploadSuccess,
      isUploading: isUploading ?? this.isUploading,
    );
  }

  factory ImageUploadState.initial() => ImageUploadState(
        selectedImages: [],
        selectedVideos: [],
        uploadedImageUrls: [],
        uploadedVideoUrls: [],
        lastUploadedImageUrl: null,
        uploadSuccess: false,
        isUploading: false,
      );
}

class ImageUploadNotifier extends StateNotifier<ImageUploadState> {
  ImageUploadNotifier() : super(ImageUploadState.initial());

  final ImagePicker _picker = ImagePicker();
  static const Set<String> _imageExtensions = {'jpg', 'jpeg', 'png', 'webp'};
  static const Set<String> _documentExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
    'pdf'
  };
  static const Set<String> _videoExtensions = {'mp4', 'mov'};

  Future<void> pickImages({int? maxSelection}) async {
    int? remainingSlots;
    if (maxSelection != null) {
      remainingSlots = maxSelection - state.selectedImages.length;
      if (remainingSlots <= 0) return;
    }

    final pickedFiles = await _picker.pickMultiImage(
      limit: remainingSlots,
    );
    if (pickedFiles.isEmpty) return;

    final merged = [...state.selectedImages, ...pickedFiles];
    final limited = (maxSelection != null && merged.length > maxSelection)
        ? merged.take(maxSelection).toList()
        : merged;
    state = state.copyWith(selectedImages: limited);
  }

  Future<void> pickVideos() async {
    final pickedFile = await _picker.pickVideo(source: ImageSource.gallery);
    if (pickedFile != null) {
      state = state.copyWith(
        selectedVideos: [...state.selectedVideos, pickedFile],
      );
    }
  }

  void removeImageAt(int index) {
    final updatedImages = [...state.selectedImages]..removeAt(index);
    state = state.copyWith(selectedImages: updatedImages);
  }

  void clear() {
    state = ImageUploadState.initial();
  }

  Future<void> uploadAllImages(
      {void Function(List<String> urls)? onComplete}) async {
    state = state.copyWith(
      uploadedImageUrls: [],
      uploadSuccess: false,
      isUploading: true,
    );

    List<String> uploaded = [];
    for (var image in state.selectedImages) {
      final url = await _uploadImageToAWS(File(image.path));
      if (url != null) uploaded.add(url);
    }

    state = state.copyWith(
      uploadedImageUrls: uploaded,
      uploadSuccess: uploaded.length == state.selectedImages.length,
      isUploading: false,
    );

    if (onComplete != null) {
      onComplete(uploaded); // ✅ trigger sending to chat here
    }
  }

  Future<String?> uploadSingleImage(
    File imageFile, {
    bool allowGif = false,
  }) async {
    state = state.copyWith(isUploading: true, uploadSuccess: false);
    final ext = _fileExtension(imageFile.path);
    final isImage =
        _imageExtensions.contains(ext) || (allowGif && ext == 'gif');

    if (!isImage) {
      state = state.copyWith(
        isUploading: false,
        uploadSuccess: false,
        lastUploadedImageUrl: null,
      );
      return null;
    }

    try {
      final url = await _uploadImageToAWS(imageFile, allowGif: allowGif);
      state = state.copyWith(
        isUploading: false,
        uploadSuccess: url != null,
        lastUploadedImageUrl: url,
      );
      return url;
    } catch (_) {
      state = state.copyWith(
        isUploading: false,
        uploadSuccess: false,
        lastUploadedImageUrl: null,
      );
      return null;
    }
  }

  Future<String?> uploadSingleDocument(
    File file, {
    bool allowGif = false,
  }) async {
    state = state.copyWith(isUploading: true, uploadSuccess: false);
    final ext = _fileExtension(file.path);
    final isAllowed =
        _documentExtensions.contains(ext) || (allowGif && ext == 'gif');

    if (!isAllowed) {
      state = state.copyWith(
        isUploading: false,
        uploadSuccess: false,
        lastUploadedImageUrl: null,
      );
      return null;
    }

    try {
      final url = await _uploadFileToAWS(
        file,
        allowPdf: true,
        allowGif: allowGif,
      );
      state = state.copyWith(
        isUploading: false,
        uploadSuccess: url != null,
        lastUploadedImageUrl: url,
      );
      return url;
    } catch (_) {
      state = state.copyWith(
        isUploading: false,
        uploadSuccess: false,
        lastUploadedImageUrl: null,
      );
      return null;
    }
  }

  Future<void> uploadAllVideos(
      {void Function(List<String> urls)? onComplete}) async {
    state = state.copyWith(
      uploadedVideoUrls: [],
      uploadSuccess: false,
      isUploading: true,
    );

    List<String> uploaded = [];
    for (var video in state.selectedVideos) {
      final url = await _uploadFileToAWS(File(video.path), isVideo: true);
      if (url != null) uploaded.add(url);
    }

    state = state.copyWith(
      uploadedVideoUrls: uploaded,
      uploadSuccess: uploaded.length == state.selectedVideos.length,
      isUploading: false,
    );

    if (onComplete != null) {
      onComplete(uploaded);
    }
  }

  Future<String?> _uploadFileToAWS(
    File file, {
    bool isVideo = false,
    bool allowPdf = false,
    bool allowGif = false,
  }) async {
    final ext = _fileExtension(file.path);
    final isSupportedType = isVideo
        ? _videoExtensions.contains(ext)
        : _imageExtensions.contains(ext) ||
            (allowPdf && ext == 'pdf') ||
            (allowGif && ext == 'gif');

    if (!isSupportedType) return null;

    final uri = Uri.parse(
        "${PrimaryConfigData.domainName}:${ApiEndPoints.imageupload}");
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll({
        'Accept': 'application/json,text/plain,*/*',
        'domain_name': PrimaryConfigData.domainName,
        'source': isVideo ? 'Video' : 'Product',
      })
      ..files.add(await http.MultipartFile.fromPath(
        'upload',
        file.path,
        filename: basename(file.path),
        contentType:
            isVideo ? _getVideoMediaType(ext) : _getDocumentMediaType(ext),
      ));

    final response = await HttpLogger.logMultipart(
      tag: 'ImageUploadProvider._uploadFileToAWS',
      request: request,
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = json.decode(response.body);
      final data = decoded['result']?['data'];
      return data != null && data is List && data.isNotEmpty
          ? data[0]['location']
          : null;
    }
    return null;
  }

  String _fileExtension(String filePath) {
    return extension(filePath).replaceFirst('.', '').toLowerCase();
  }

  MediaType _getImageMediaType(String ext) {
    switch (ext) {
      case 'jpeg':
      case 'jpg':
        return MediaType('image', 'jpeg');
      case 'png':
        return MediaType('image', 'png');
      case 'webp':
        return MediaType('image', 'webp');
      case 'gif':
        return MediaType('image', 'gif');
      default:
        return MediaType('application', 'octet-stream');
    }
  }

  MediaType _getVideoMediaType(String ext) {
    switch (ext) {
      case 'mp4':
        return MediaType('video', 'mp4');
      case 'mov':
        return MediaType('video', 'quicktime');
      default:
        return MediaType('application', 'octet-stream');
    }
  }

  MediaType _getDocumentMediaType(String ext) {
    switch (ext) {
      case 'jpeg':
      case 'jpg':
        return MediaType('image', 'jpeg');
      case 'png':
        return MediaType('image', 'png');
      case 'webp':
        return MediaType('image', 'webp');
      case 'gif':
        return MediaType('image', 'gif');
      case 'pdf':
        return MediaType('application', 'pdf');
      default:
        return MediaType('application', 'octet-stream');
    }
  }

  Future<String?> _uploadImageToAWS(
    File imageFile, {
    bool allowGif = false,
  }) async {
    final ext = _fileExtension(imageFile.path);
    final isImage =
        _imageExtensions.contains(ext) || (allowGif && ext == 'gif');
    if (!isImage) return null;

    final uri = Uri.parse(
        "${PrimaryConfigData.domainName}:${ApiEndPoints.imageupload}");
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll({
        'Accept': 'application/json,text/plain,*/*',
        'domain_name': PrimaryConfigData.domainName,
        'source': 'Product',
      })
      ..files.add(await http.MultipartFile.fromPath(
        'upload',
        imageFile.path,
        filename: basename(imageFile.path),
        contentType: _getImageMediaType(ext),
      ));

    final response = await HttpLogger.logMultipart(
      tag: 'ImageUploadProvider._uploadImageToAWS',
      request: request,
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = json.decode(response.body);
      final data = decoded['result']?['data'];
      return data != null && data is List && data.isNotEmpty
          ? data[0]['location']
          : null;
    }
    return null;
  }

  /// Uploads one camera-captured image to AWS (`imageupload/create`).
  ///
  /// Isolated from gallery/feed flows: does not change [selectedImages],
  /// [uploadedImageUrls], or [isUploading] on this notifier.
  Future<String?> uploadCapturedImage(File imageFile) async {
    return _uploadCapturedImageToAWS(imageFile);
  }

  Future<String?> _uploadCapturedImageToAWS(File imageFile) async {
    var ext = _fileExtension(imageFile.path);
    if (ext.isEmpty) ext = 'jpg';
    if (!_imageExtensions.contains(ext)) return null;

    final filename = basename(imageFile.path);
    final safeFilename =
        filename.contains('.') ? filename : '$filename.jpg';

    final uri = Uri.parse(
        "${PrimaryConfigData.domainName}:${ApiEndPoints.imageupload}");
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll({
        'Accept': 'application/json,text/plain,*/*',
        'domain_name': PrimaryConfigData.domainName,
        'source': 'Product',
      })
      ..files.add(await http.MultipartFile.fromPath(
        'upload',
        imageFile.path,
        filename: safeFilename,
        contentType: _getImageMediaType(ext),
      ));

    try {
      final response = await HttpLogger.logMultipart(
        tag: 'ImageUploadProvider._uploadCapturedImageToAWS',
        request: request,
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        final data = decoded['result']?['data'];
        return data != null && data is List && data.isNotEmpty
            ? data[0]['location']
            : null;
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}

final imageUploadProvider =
    StateNotifierProvider<ImageUploadNotifier, ImageUploadState>(
  (ref) => ImageUploadNotifier(),
);
