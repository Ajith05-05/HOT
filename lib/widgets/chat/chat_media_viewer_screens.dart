import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:house_of_talent/services/chat_attachment_service.dart';
import 'package:house_of_talent/services/user_services.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

/// Utility to save downloaded files directly to the device's storage
class ChatMediaSaver {
  static Future<File?> saveFileToDevice({
    required String filename,
    required Uint8List bytes,
  }) async {
    try {
      Directory? targetDir;
      if (Platform.isAndroid) {
        // 1. Try public Download folder on Android
        try {
          final publicDownload = Directory('/storage/emulated/0/Download');
          if (await publicDownload.exists()) {
            final testFile = File(p.join(publicDownload.path, '.test_write_access'));
            await testFile.writeAsString('test');
            await testFile.delete();
            targetDir = publicDownload;
          }
        } catch (_) {
          targetDir = null;
        }

        // 2. Try standard external download directory
        if (targetDir == null) {
          try {
            final extDirs = await getExternalStorageDirectories(
              type: StorageDirectory.downloads,
            );
            if (extDirs != null && extDirs.isNotEmpty) {
              targetDir = extDirs.first;
            }
          } catch (_) {}
        }

        // 3. Try getExternalStorageDirectory
        if (targetDir == null) {
          try {
            targetDir = await getExternalStorageDirectory();
          } catch (_) {}
        }
      } else {
        // iOS: Application Documents Directory
        try {
          targetDir = await getApplicationDocumentsDirectory();
        } catch (_) {}
      }

      targetDir ??= await getApplicationDocumentsDirectory();

      final baseName = p.basenameWithoutExtension(filename);
      final ext = p.extension(filename);
      String savePath = p.join(targetDir.path, filename);
      int count = 1;
      while (await File(savePath).exists()) {
        savePath = p.join(targetDir.path, '${baseName}_$count$ext');
        count++;
      }

      final savedFile = File(savePath);
      await savedFile.writeAsBytes(bytes);
      debugPrint('📁 [MEDIA SAVER] File saved successfully at: ${savedFile.path}');
      return savedFile;
    } catch (e) {
      debugPrint('❌ [MEDIA SAVER] Error saving file to device: $e');
      return null;
    }
  }
}

/// In-App PDF Viewer Screen
/// Displays PDF directly inside the app without navigating to external apps.
/// Features in-app loading, page tracking, zoom, and a Download button.
class ChatPdfViewerScreen extends StatefulWidget {
  final ChatAttachment? attachment;
  final File? file;
  final String? title;
  final String? pdfUrl;
  final Uint8List? bytes;
  final bool isSent;

  const ChatPdfViewerScreen({
    super.key,
    this.attachment,
    this.file,
    this.title,
    this.pdfUrl,
    this.bytes,
    this.isSent = false,
  });

  @override
  State<ChatPdfViewerScreen> createState() => _ChatPdfViewerScreenState();
}

class _ChatPdfViewerScreenState extends State<ChatPdfViewerScreen> {
  final PdfViewerController _pdfViewerController = PdfViewerController();
  File? _resolvedFile;
  Uint8List? _resolvedBytes;
  bool _isLoading = true;
  bool _isDownloading = false;
  String? _errorMessage;
  int _pageCount = 0;
  int _currentPage = 1;

  String get _displayTitle {
    if (widget.title != null && widget.title!.isNotEmpty) {
      return widget.title!;
    }
    if (widget.attachment != null && widget.attachment!.filename.isNotEmpty) {
      return widget.attachment!.filename;
    }
    if (widget.file != null) {
      return p.basename(widget.file!.path);
    }
    return 'PDF Document';
  }

  @override
  void initState() {
    super.initState();
    _loadPdf();
  }

  Future<void> _loadPdf() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Direct file passed
      if (widget.file != null && await widget.file!.exists()) {
        _resolvedFile = widget.file;
        _resolvedBytes = await widget.file!.readAsBytes();
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // 2. Direct bytes passed
      if (widget.bytes != null && widget.bytes!.isNotEmpty) {
        _resolvedBytes = widget.bytes;
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // 3. Attachment object passed
      if (widget.attachment != null) {
        final att = widget.attachment!;
        if (att.url.isNotEmpty && File(att.url).existsSync()) {
          _resolvedFile = File(att.url);
          _resolvedBytes = await _resolvedFile!.readAsBytes();
          if (mounted) setState(() => _isLoading = false);
          return;
        }

        final cached = await ChatAttachmentService.getCachedFile(att);
        if (cached != null && await cached.exists()) {
          _resolvedFile = cached;
          _resolvedBytes = await cached.readAsBytes();
          if (mounted) setState(() => _isLoading = false);
          return;
        }

        debugPrint('🌐 [PDF VIEWER] Downloading attachment: ${att.filename} (${att.id})');
        final downloaded = await ChatAttachmentService.getOrDownloadAttachment(att);
        _resolvedFile = downloaded;
        _resolvedBytes = await downloaded.readAsBytes();
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // 4. URL string passed
      if (widget.pdfUrl != null && widget.pdfUrl!.isNotEmpty) {
        if (File(widget.pdfUrl!).existsSync()) {
          _resolvedFile = File(widget.pdfUrl!);
          _resolvedBytes = await _resolvedFile!.readAsBytes();
          if (mounted) setState(() => _isLoading = false);
          return;
        }

        String? token = await UserServices.getOrRefreshAccessToken();
        final uri = Uri.parse(widget.pdfUrl!);
        final response = await http.get(
          uri,
          headers: {
            if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
          },
        );

        if (response.statusCode == 200) {
          _resolvedBytes = response.bodyBytes;
          if (mounted) setState(() => _isLoading = false);
          return;
        } else {
          throw Exception('Failed to load PDF (HTTP ${response.statusCode})');
        }
      }

      throw Exception('No valid PDF source provided');
    } catch (e) {
      debugPrint('❌ [PDF VIEWER] Error loading PDF: $e');
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleDownload() async {
    if (_isDownloading) return;

    Uint8List? bytes = _resolvedBytes;
    if (bytes == null && _resolvedFile != null && await _resolvedFile!.exists()) {
      bytes = await _resolvedFile!.readAsBytes();
    }

    if (bytes == null || bytes.isEmpty) {
      if (!mounted) return;
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Cannot download: PDF content not loaded yet.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isDownloading = true);

    final filename = _displayTitle.toLowerCase().endsWith('.pdf')
        ? _displayTitle
        : '$_displayTitle.pdf';

    final savedFile = await ChatMediaSaver.saveFileToDevice(
      filename: filename,
      bytes: bytes,
    );

    if (!mounted) return;
    setState(() => _isDownloading = false);

    if (savedFile != null) {
      final savedName = p.basename(savedFile.path);
      AppMessenger.showSnackBar(
        context,
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.greenAccent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Downloaded: $savedName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF1E1E22),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Open',
            textColor: const Color(0xFFFFB300),
            onPressed: () {
              OpenFilex.open(savedFile.path);
            },
          ),
        ),
      );
    } else {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Failed to save PDF to device storage.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121214),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E22),
        elevation: 1,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _displayTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (_pageCount > 0)
              Text(
                'Page $_currentPage of $_pageCount',
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 11,
                ),
              ),
          ],
        ),
        actions: [
          if (_isDownloading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.download_rounded, color: Colors.white, size: 24),
              tooltip: 'Download PDF',
              onPressed: _handleDownload,
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 38,
              height: 38,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: Color(0xFFE53935),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Loading PDF...',
              style: TextStyle(color: Colors.grey[300], fontSize: 14),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
              const SizedBox(height: 14),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE53935),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.refresh, color: Colors.white),
                label: const Text('Retry', style: TextStyle(color: Colors.white)),
                onPressed: _loadPdf,
              ),
            ],
          ),
        ),
      );
    }

    if (_resolvedFile != null && _resolvedFile!.existsSync()) {
      return SfPdfViewer.file(
        _resolvedFile!,
        controller: _pdfViewerController,
        canShowScrollHead: true,
        canShowScrollStatus: true,
        enableDoubleTapZooming: true,
        onDocumentLoaded: (PdfDocumentLoadedDetails details) {
          if (mounted) {
            setState(() {
              _pageCount = details.document.pages.count;
            });
          }
        },
        onPageChanged: (PdfPageChangedDetails details) {
          if (mounted) {
            setState(() {
              _currentPage = details.newPageNumber;
            });
          }
        },
        onDocumentLoadFailed: (PdfDocumentLoadFailedDetails details) {
          if (mounted) {
            setState(() {
              _errorMessage = details.description;
            });
          }
        },
      );
    }

    if (_resolvedBytes != null && _resolvedBytes!.isNotEmpty) {
      return SfPdfViewer.memory(
        _resolvedBytes!,
        controller: _pdfViewerController,
        canShowScrollHead: true,
        canShowScrollStatus: true,
        enableDoubleTapZooming: true,
        onDocumentLoaded: (PdfDocumentLoadedDetails details) {
          if (mounted) {
            setState(() {
              _pageCount = details.document.pages.count;
            });
          }
        },
        onPageChanged: (PdfPageChangedDetails details) {
          if (mounted) {
            setState(() {
              _currentPage = details.newPageNumber;
            });
          }
        },
        onDocumentLoadFailed: (PdfDocumentLoadFailedDetails details) {
          if (mounted) {
            setState(() {
              _errorMessage = details.description;
            });
          }
        },
      );
    }

    return const Center(
      child: Text(
        'Unable to display document',
        style: TextStyle(color: Colors.white70),
      ),
    );
  }
}

/// In-App Image Viewer Screen
/// Displays chat images inside the app with smooth pinch-to-zoom and a Download button.
class ChatImageViewerScreen extends StatefulWidget {
  final ChatAttachment? attachment;
  final File? file;
  final String? imageUrl;
  final String? title;
  final Uint8List? bytes;
  final bool isSent;

  const ChatImageViewerScreen({
    super.key,
    this.attachment,
    this.file,
    this.imageUrl,
    this.title,
    this.bytes,
    this.isSent = false,
  });

  @override
  State<ChatImageViewerScreen> createState() => _ChatImageViewerScreenState();
}

class _ChatImageViewerScreenState extends State<ChatImageViewerScreen> {
  File? _resolvedFile;
  Uint8List? _resolvedBytes;
  bool _isLoading = true;
  bool _isDownloading = false;
  String? _errorMessage;

  String get _displayTitle {
    if (widget.title != null && widget.title!.isNotEmpty) {
      return widget.title!;
    }
    if (widget.attachment != null && widget.attachment!.filename.isNotEmpty) {
      return widget.attachment!.filename;
    }
    if (widget.file != null) {
      return p.basename(widget.file!.path);
    }
    return 'Photo';
  }

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Direct file passed
      if (widget.file != null && await widget.file!.exists()) {
        _resolvedFile = widget.file;
        _resolvedBytes = await widget.file!.readAsBytes();
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // 2. Direct bytes passed
      if (widget.bytes != null && widget.bytes!.isNotEmpty) {
        _resolvedBytes = widget.bytes;
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // 3. Attachment passed
      if (widget.attachment != null) {
        final att = widget.attachment!;
        if (att.url.isNotEmpty && File(att.url).existsSync()) {
          _resolvedFile = File(att.url);
          _resolvedBytes = await _resolvedFile!.readAsBytes();
          if (mounted) setState(() => _isLoading = false);
          return;
        }

        final cached = await ChatAttachmentService.getCachedFile(att);
        if (cached != null && await cached.exists()) {
          _resolvedFile = cached;
          _resolvedBytes = await cached.readAsBytes();
          if (mounted) setState(() => _isLoading = false);
          return;
        }

        debugPrint('🌐 [IMAGE VIEWER] Downloading image attachment: ${att.filename} (${att.id})');
        final downloaded = await ChatAttachmentService.getOrDownloadAttachment(att);
        _resolvedFile = downloaded;
        _resolvedBytes = await downloaded.readAsBytes();
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // 4. Image URL string passed
      if (widget.imageUrl != null && widget.imageUrl!.isNotEmpty) {
        if (File(widget.imageUrl!).existsSync()) {
          _resolvedFile = File(widget.imageUrl!);
          _resolvedBytes = await _resolvedFile!.readAsBytes();
          if (mounted) setState(() => _isLoading = false);
          return;
        }

        final uri = Uri.parse(widget.imageUrl!);
        String? token = await UserServices.getOrRefreshAccessToken();
        final response = await http.get(
          uri,
          headers: {
            if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
          },
        );

        if (response.statusCode == 200) {
          _resolvedBytes = response.bodyBytes;
          if (mounted) setState(() => _isLoading = false);
          return;
        } else {
          throw Exception('Failed to load image (HTTP ${response.statusCode})');
        }
      }

      throw Exception('No valid image source provided');
    } catch (e) {
      debugPrint('❌ [IMAGE VIEWER] Error loading image: $e');
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleDownload() async {
    if (_isDownloading) return;

    Uint8List? bytes = _resolvedBytes;
    if (bytes == null && _resolvedFile != null && await _resolvedFile!.exists()) {
      bytes = await _resolvedFile!.readAsBytes();
    }

    if (bytes == null || bytes.isEmpty) {
      if (!mounted) return;
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Cannot download: Image content not loaded yet.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isDownloading = true);

    String filename = _displayTitle;
    final lower = filename.toLowerCase();
    if (!lower.endsWith('.jpg') &&
        !lower.endsWith('.jpeg') &&
        !lower.endsWith('.png') &&
        !lower.endsWith('.webp')) {
      filename = '$filename.jpg';
    }

    final savedFile = await ChatMediaSaver.saveFileToDevice(
      filename: filename,
      bytes: bytes,
    );

    if (!mounted) return;
    setState(() => _isDownloading = false);

    if (savedFile != null) {
      final savedName = p.basename(savedFile.path);
      AppMessenger.showSnackBar(
        context,
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.greenAccent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Downloaded: $savedName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF1E1E22),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Open',
            textColor: const Color(0xFFFFB300),
            onPressed: () {
              OpenFilex.open(savedFile.path);
            },
          ),
        ),
      );
    } else {
      AppMessenger.showSnackBar(
        context,
        const SnackBar(
          content: Text('Failed to save image to device storage.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withOpacity(0.85),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          _displayTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          if (_isDownloading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.download_rounded, color: Colors.white, size: 24),
              tooltip: 'Download Image',
              onPressed: _handleDownload,
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: SizedBox(
          width: 36,
          height: 36,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: Colors.white70,
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.broken_image_outlined, color: Colors.redAccent, size: 48),
              const SizedBox(height: 14),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF26262A),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.refresh, color: Colors.white),
                label: const Text('Retry', style: TextStyle(color: Colors.white)),
                onPressed: _loadImage,
              ),
            ],
          ),
        ),
      );
    }

    Widget imageWidget;
    if (_resolvedFile != null && _resolvedFile!.existsSync()) {
      imageWidget = Image.file(
        _resolvedFile!,
        fit: BoxFit.contain,
      );
    } else if (_resolvedBytes != null && _resolvedBytes!.isNotEmpty) {
      imageWidget = Image.memory(
        _resolvedBytes!,
        fit: BoxFit.contain,
      );
    } else {
      imageWidget = const Center(
        child: Text(
          'Image unavailable',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    return Center(
      child: InteractiveViewer(
        minScale: 0.8,
        maxScale: 5.0,
        clipBehavior: Clip.none,
        child: imageWidget,
      ),
    );
  }
}
