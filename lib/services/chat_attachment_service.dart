import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:house_of_talent/services/user_services.dart';

class ChatAttachment {
  final String id;
  final String chatId;
  final String filename;
  final String contentType;
  final int size;
  final String url;

  ChatAttachment({
    required this.id,
    required this.chatId,
    required this.filename,
    required this.contentType,
    required this.size,
    required this.url,
  });

  factory ChatAttachment.fromJson(Map<String, dynamic> json) {
    return ChatAttachment(
      id: json['id']?.toString() ?? '',
      chatId: json['chat_id']?.toString() ?? '',
      filename: json['filename']?.toString() ?? 'attachment',
      contentType: json['content_type']?.toString() ?? 'application/octet-stream',
      size: json['size'] is int
          ? json['size'] as int
          : int.tryParse(json['size']?.toString() ?? '0') ?? 0,
      url: json['url']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'chat_id': chatId,
      'filename': filename,
      'content_type': contentType,
      'size': size,
      'url': url,
    };
  }

  String get downloadUrl {
    final base = ChatAttachmentService.baseUrl;
    return url.startsWith('http') ? url : '$base$url';
  }

  String get extension =>
      p.extension(filename).replaceFirst('.', '').toLowerCase();

  bool get isImage {
    final ct = contentType.toLowerCase();
    if (ct.startsWith('image/')) return true;
    const imgExts = {'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp'};
    return imgExts.contains(extension);
  }

  bool get isAudio {
    final ct = contentType.toLowerCase();
    if (ct.startsWith('audio/')) return true;
    const audioExts = {'mp3', 'm4a', 'wav', 'aac', 'ogg', 'opus', 'caf'};
    return audioExts.contains(extension);
  }

  bool get isVideo {
    final ct = contentType.toLowerCase();
    if (ct.startsWith('video/')) return true;
    const videoExts = {'mp4', 'mov', 'avi', 'mkv', 'webm'};
    return videoExts.contains(extension);
  }

  bool get isPdf =>
      contentType.toLowerCase() == 'application/pdf' || extension == 'pdf';

  bool get isWord =>
      extension == 'doc' ||
      extension == 'docx' ||
      contentType.contains('wordprocessingml') ||
      contentType.contains('msword');

  bool get isExcel =>
      extension == 'xls' ||
      extension == 'xlsx' ||
      contentType.contains('spreadsheetml') ||
      contentType.contains('ms-excel');

  bool get isZip =>
      extension == 'zip' ||
      extension == 'rar' ||
      extension == 'tar' ||
      extension == 'gz';

  String get formattedSize {
    if (size <= 0) return '';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class ChatAttachmentService {
  static const String baseUrl = 'https://houseoftalent.ecbee.net:1060';
  static const int maxFilesPerRequest = 5;
  static const int maxFileSizeBytes = 15 * 1024 * 1024; // 15 MB

  /// Determine MIME MediaType based on file extension
  static MediaType _getMediaType(String filePath) {
    final ext = p.extension(filePath).replaceFirst('.', '').toLowerCase();
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return MediaType('image', 'jpeg');
      case 'png':
        return MediaType('image', 'png');
      case 'webp':
        return MediaType('image', 'webp');
      case 'gif':
        return MediaType('image', 'gif');
      case 'mp3':
        return MediaType('audio', 'mpeg');
      case 'm4a':
        return MediaType('audio', 'mp4');
      case 'wav':
        return MediaType('audio', 'wav');
      case 'aac':
        return MediaType('audio', 'aac');
      case 'ogg':
        return MediaType('audio', 'ogg');
      case 'mp4':
        return MediaType('video', 'mp4');
      case 'mov':
        return MediaType('video', 'quicktime');
      case 'pdf':
        return MediaType('application', 'pdf');
      case 'doc':
        return MediaType('application', 'msword');
      case 'docx':
        return MediaType(
          'application',
          'vnd.openxmlformats-officedocument.wordprocessingml.document',
        );
      case 'xls':
        return MediaType('application', 'vnd.ms-excel');
      case 'xlsx':
        return MediaType(
          'application',
          'vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );
      case 'zip':
        return MediaType('application', 'zip');
      default:
        return MediaType('application', 'octet-stream');
    }
  }

  /// Upload up to 5 files to the chat attachment service (port 1060).
  /// Files must be <= 15 MB each.
  static Future<List<ChatAttachment>> uploadAttachments({
    required String chatId,
    required List<File> files,
  }) async {
    if (files.isEmpty) return [];

    if (files.length > maxFilesPerRequest) {
      throw Exception(
        'Cannot upload more than $maxFilesPerRequest files at a time.',
      );
    }

    for (final file in files) {
      final length = await file.length();
      if (length > maxFileSizeBytes) {
        final name = p.basename(file.path);
        throw Exception('File "$name" exceeds maximum allowed size of 15 MB.');
      }
    }

    String? token = await UserServices.getOrRefreshAccessToken();
    if (token == null || token.isEmpty) {
      throw Exception('Authentication token unavailable. Please sign in again.');
    }

    Future<http.Response> doUpload(String bearerToken) async {
      final uri = Uri.parse('$baseUrl/imageupload/create');
      final request = http.MultipartRequest('POST', uri);
      request.headers['Authorization'] = 'Bearer $bearerToken';
      request.fields['chat_id'] = chatId;

      debugPrint('========================================');
      debugPrint('🌐 [ATTACHMENT SERVICE] UPLOAD ATTACHMENTS - REQUEST:');
      debugPrint('URL: $baseUrl/imageupload/create');
      debugPrint('Chat ID: $chatId');
      debugPrint('Files Count: ${files.length}');
      for (int i = 0; i < files.length; i++) {
        debugPrint('  File $i: ${files[i].path} (${files[i].lengthSync()} bytes)');
      }
      debugPrint('========================================');

      for (final file in files) {
        final length = await file.length();
        final filename = p.basename(file.path);
        final contentType = _getMediaType(file.path);

        request.files.add(
          http.MultipartFile(
            'upload',
            file.openRead(),
            length,
            filename: filename,
            contentType: contentType,
          ),
        );
      }

      final streamed = await request.send();
      return await http.Response.fromStream(streamed);
    }

    http.Response response = await doUpload(token);

    // If 401 unauthorized, refresh token once and retry
    if (response.statusCode == 401) {
      debugPrint('⚠️ [ATTACHMENT SERVICE] 401 Unauthorized - Refreshing Token...');
      token = await UserServices.getOrRefreshAccessToken(forceRefresh: true);
      if (token != null && token.isNotEmpty) {
        response = await doUpload(token);
      }
    }

    debugPrint('========================================');
    debugPrint('📥 [ATTACHMENT SERVICE] UPLOAD ATTACHMENTS - RESPONSE:');
    debugPrint('Status Code: ${response.statusCode}');
    debugPrint('Body: ${response.body}');
    debugPrint('========================================');

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = jsonDecode(response.body);
      final rawList = data['result']?['data'];
      if (rawList is List) {
        final list = rawList
            .map((item) =>
                ChatAttachment.fromJson(Map<String, dynamic>.from(item)))
            .toList();

        // Pre-cache the uploaded files locally so they don't need to be re-downloaded
        try {
          final tempDir = await getTemporaryDirectory();
          final cacheDir = Directory(p.join(tempDir.path, 'chat_attachments'));
          if (!await cacheDir.exists()) {
            await cacheDir.create(recursive: true);
          }
          for (int i = 0; i < list.length && i < files.length; i++) {
            final att = list[i];
            final srcFile = files[i];
            final sanitizedName =
                att.filename.replaceAll(RegExp(r'[^\w\.\-]'), '_');
            final cachePath = p.join(cacheDir.path, '${att.id}_$sanitizedName');
            if (!File(cachePath).existsSync() && srcFile.existsSync()) {
              await srcFile.copy(cachePath);
            }
          }
        } catch (_) {}

        return list;
      }
      return [];
    } else {
      String errorMessage = 'Upload failed with status ${response.statusCode}';
      try {
        final errJson = jsonDecode(response.body);
        if (errJson['message'] != null) {
          errorMessage = errJson['message'].toString();
        }
      } catch (_) {}
      throw Exception(errorMessage);
    }
  }

  /// Returns the locally cached file if already downloaded and exists, null otherwise.
  static Future<File?> getCachedFile(ChatAttachment attachment) async {
    try {
      if (attachment.url.isNotEmpty && File(attachment.url).existsSync()) {
        return File(attachment.url);
      }
      final tempDir = await getTemporaryDirectory();
      final cacheDir = Directory(p.join(tempDir.path, 'chat_attachments'));
      final sanitizedName =
          attachment.filename.replaceAll(RegExp(r'[^\w\.\-]'), '_');
      final localPath =
          p.join(cacheDir.path, '${attachment.id}_$sanitizedName');
      final localFile = File(localPath);
      if (await localFile.exists() && await localFile.length() > 0) {
        return localFile;
      }
      if (await cacheDir.exists()) {
        final entries = cacheDir.listSync();
        for (final entry in entries) {
          if (entry is File) {
            final baseName = p.basename(entry.path);
            if (baseName.endsWith(sanitizedName) && entry.lengthSync() > 0) {
              return entry;
            }
          }
        }
      }
    } catch (_) {}
    return null;
  }

  /// Downloads and caches an attachment locally so it can be previewed/played.
  static Future<File> getOrDownloadAttachment(ChatAttachment attachment) async {
    if (attachment.url.isNotEmpty && File(attachment.url).existsSync()) {
      return File(attachment.url);
    }
    final tempDir = await getTemporaryDirectory();
    final cacheDir = Directory(p.join(tempDir.path, 'chat_attachments'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    final sanitizedName =
        attachment.filename.replaceAll(RegExp(r'[^\w\.\-]'), '_');
    final localPath =
        p.join(cacheDir.path, '${attachment.id}_$sanitizedName');
    final localFile = File(localPath);

    if (await localFile.exists() && await localFile.length() > 0) {
      return localFile;
    }

    String? token = await UserServices.getOrRefreshAccessToken();
    if (token == null || token.isEmpty) {
      throw Exception('Authentication token unavailable. Please sign in again.');
    }

    debugPrint('========================================');
    debugPrint('🌐 [ATTACHMENT SERVICE] DOWNLOAD ATTACHMENT - REQUEST:');
    debugPrint('URL: ${attachment.downloadUrl}');
    debugPrint('Filename: ${attachment.filename}');
    debugPrint('Attachment ID: ${attachment.id}');
    debugPrint('Size: ${attachment.formattedSize}');
    debugPrint('========================================');

    Future<http.Response> doDownload(String bearerToken) async {
      return await http.get(
        Uri.parse(attachment.downloadUrl),
        headers: {
          'Authorization': 'Bearer $bearerToken',
        },
      );
    }

    http.Response response = await doDownload(token);
    if (response.statusCode == 401) {
      debugPrint('⚠️ [ATTACHMENT SERVICE] 401 Unauthorized - Refreshing Token for download...');
      token = await UserServices.getOrRefreshAccessToken(forceRefresh: true);
      if (token != null && token.isNotEmpty) {
        response = await doDownload(token);
      }
    }

    debugPrint('========================================');
    debugPrint('📥 [ATTACHMENT SERVICE] DOWNLOAD ATTACHMENT - RESPONSE:');
    debugPrint('Status Code: ${response.statusCode}');
    debugPrint('Bytes Received: ${response.bodyBytes.length}');
    debugPrint('Target Local Path: ${localFile.path}');
    debugPrint('========================================');

    if (response.statusCode == 200) {
      await localFile.writeAsBytes(response.bodyBytes);
      return localFile;
    } else {
      throw Exception(
        'Failed to download attachment (status ${response.statusCode})',
      );
    }
  }

  /// Deletes an attachment via the NestJS service.
  static Future<bool> deleteAttachment({
    required String chatId,
    required String attachmentId,
  }) async {
    String? token = await UserServices.getOrRefreshAccessToken();
    if (token == null || token.isEmpty) return false;

    final url = '$baseUrl/imageupload/delete';
    final payload = {
      'chat_id': chatId,
      'attachment_ids': [attachmentId],
    };

    debugPrint('========================================');
    debugPrint('🌐 [ATTACHMENT SERVICE] DELETE ATTACHMENT - REQUEST:');
    debugPrint('URL: $url');
    debugPrint('Payload: ${jsonEncode(payload)}');
    debugPrint('========================================');

    Future<http.Response> doDelete(String bearerToken) async {
      return await http.post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $bearerToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(payload),
      );
    }

    http.Response response = await doDelete(token);
    if (response.statusCode == 401) {
      token = await UserServices.getOrRefreshAccessToken(forceRefresh: true);
      if (token != null && token.isNotEmpty) {
        response = await doDelete(token);
      }
    }

    debugPrint('========================================');
    debugPrint('📥 [ATTACHMENT SERVICE] DELETE ATTACHMENT - RESPONSE:');
    debugPrint('Status Code: ${response.statusCode}');
    debugPrint('Body: ${response.body}');
    debugPrint('========================================');

    return response.statusCode == 200 || response.statusCode == 201;
  }

  /// Fetches raw bytes for a given URL or attachment.
  static Future<Uint8List?> fetchBytes(
    dynamic source, {
    Map<String, String>? headers,
  }) async {
    try {
      if (source == null) return null;
      if (source is File) {
        return await source.readAsBytes();
      }
      String downloadUrl = '';
      if (source is ChatAttachment) {
        downloadUrl = source.downloadUrl;
      } else if (source is String) {
        if (source.isEmpty) return null;
        if (File(source).existsSync()) {
          return await File(source).readAsBytes();
        }
        downloadUrl = source.startsWith('http') ? source : '$baseUrl$source';
      } else {
        downloadUrl = source.toString();
      }

      String? token = await UserServices.getOrRefreshAccessToken();
      final reqHeaders = <String, String>{
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
        if (headers != null) ...headers,
      };

      final response = await http.get(Uri.parse(downloadUrl), headers: reqHeaders);
      if (response.statusCode == 200) {
        return response.bodyBytes;
      }
    } catch (_) {}
    return null;
  }

  /// Saves raw bytes to the local attachment cache and returns the File.
  static Future<File> saveBytesToCache(
    dynamic keyOrAttachment,
    dynamic bytes,
  ) async {
    final tempDir = await getTemporaryDirectory();
    final cacheDir = Directory(p.join(tempDir.path, 'chat_attachments'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    String fileName;
    if (keyOrAttachment is ChatAttachment) {
      final sanitized =
          keyOrAttachment.filename.replaceAll(RegExp(r'[^\w\.\-]'), '_');
      fileName = '${keyOrAttachment.id}_$sanitized';
    } else {
      final str =
          keyOrAttachment.toString().replaceAll(RegExp(r'[^\w\.\-]'), '_');
      fileName = 'cached_$str';
    }
    final file = File(p.join(cacheDir.path, fileName));
    if (bytes != null) {
      if (bytes is List<int>) {
        await file.writeAsBytes(bytes);
      }
    }
    return file;
  }
}
