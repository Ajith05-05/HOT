import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:house_of_talent/widgets/hot_logo.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

/// Bakes capture time and the HOT logo into the photo pixels so they remain
/// when the image is uploaded, viewed, or downloaded.
class ReviewPhotoStamp {
  ReviewPhotoStamp._();

  static const int maxSide = 960;

  static String formatStamp(DateTime dateTime) {
    final date = DateFormat('dd-MM-yyyy').format(dateTime);
    final time = DateFormat('hh:mm a').format(dateTime).toUpperCase();
    return '$date -$time';
  }

  static Future<ui.Image> _decodeUiImage(
    Uint8List bytes, {
    int? maxWidth,
  }) async {
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: maxWidth,
    );
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  /// Returns a stamped JPEG/PNG file, or [source] if stamping fails / times out.
  static Future<File> stamp({
    required File source,
    required DateTime capturedAt,
  }) async {
    try {
      return await _stamp(source: source, capturedAt: capturedAt)
          .timeout(const Duration(seconds: 12), onTimeout: () => source);
    } catch (_) {
      return source;
    }
  }

  static Future<File> _stamp({
    required File source,
    required DateTime capturedAt,
  }) async {
    final photo = await _decodeUiImage(
      await source.readAsBytes(),
      maxWidth: maxSide,
    );
    final logoData = await rootBundle.load(HotHeaderLogo.assetPath);
    final logo = await _decodeUiImage(
      logoData.buffer.asUint8List(),
      maxWidth: 256,
    );

    final width = photo.width.toDouble();
    final height = photo.height.toDouble();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));

    paintImage(
      canvas: canvas,
      rect: Rect.fromLTWH(0, 0, width, height),
      image: photo,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.low,
    );

    final barHeight = height * 0.16;
    canvas.drawRect(
      Rect.fromLTWH(0, height - barHeight, width, barHeight),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, height - barHeight),
          Offset(0, height),
          const [Color(0x00000000), Color(0xB3000000)],
        ),
    );

    final pad = width * 0.035;
    final logoHeight = height * 0.042;
    final logoWidth = logoHeight * (logo.width / logo.height);
    canvas.drawImageRect(
      logo,
      Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()),
      Rect.fromLTWH(
        width - pad - logoWidth,
        height - pad - logoHeight,
        logoWidth,
        logoHeight,
      ),
      Paint()..filterQuality = FilterQuality.low,
    );

    final stamp = TextPainter(
      text: TextSpan(
        text: formatStamp(capturedAt),
        style: TextStyle(
          color: Colors.white,
          fontSize: height * 0.016,
          fontWeight: FontWeight.w600,
          shadows: const [
            Shadow(color: Colors.black54, blurRadius: 6),
          ],
        ),
      ),
      textDirection: ui.TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: width - logoWidth - pad * 3);
    stamp.paint(
      canvas,
      Offset(pad, height - pad - stamp.height),
    );

    final stamped = await recorder.endRecording().toImage(
          photo.width,
          photo.height,
        );
    photo.dispose();
    logo.dispose();

    final png = await stamped.toByteData(format: ui.ImageByteFormat.png);
    stamped.dispose();
    if (png == null) return source;

    final dir = await getTemporaryDirectory();
    final out = File(
      '${dir.path}/review_photo_${capturedAt.millisecondsSinceEpoch}.png',
    );
    await out.writeAsBytes(
      png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
    );
    return out;
  }
}
