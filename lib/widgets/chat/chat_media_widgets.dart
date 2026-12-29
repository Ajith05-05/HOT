// lib/widgets/chat/chat_media_widgets.dart
//
// WhatsApp-style chat media for House of Talent:
//  - ChatVoiceRecordSheet        : live waveform recorder, 0:23 / 2:00, pause/resume, send
//  - ChatAudioController         : single shared player + auto-play next audio queue
//  - ChatAudioPlayerWidget       : voice-note bubble with waveform, seek, speed
//  - ChatImageAttachmentWidget   : square image, receiver sees blur + download icon
//  - ChatImageViewer             : full-screen zoom viewer
//  - ChatDocumentAttachmentWidget: pdf/doc/xls/zip card, download icon on receiver only
//
// pubspec: record, just_audio, open_filex, path, path_provider

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/config/primary_config_data.dart';
import 'package:house_of_talent/utils/app_size.dart';
import 'package:house_of_talent/services/chat_attachment_service.dart';

String _fmt(Duration d) {
  final m = d.inMinutes;
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

// ─────────────────────────────────────────────────────────────────────────────
// AUDIO PLAYBACK CONTROLLER (one player for the whole chat)
// ─────────────────────────────────────────────────────────────────────────────

class ChatAudioController extends ChangeNotifier {
  static final ChatAudioController instance = ChatAudioController._();

  ChatAudioController._() {
    _player.playerStateStream.listen((s) {
      final playing =
          s.playing && s.processingState != ProcessingState.completed;
      if (playing != isPlaying) {
        isPlaying = playing;
        notifyListeners();
      }
      if (s.processingState == ProcessingState.completed) {
        _onCompleted();
      }
    });
    _player.positionStream.listen((pos) => positionNotifier.value = pos);
    _player.durationStream.listen((d) {
      if (d != null) {
        duration = d;
        notifyListeners();
      }
    });
  }

  final AudioPlayer _player = AudioPlayer();
  final ValueNotifier<Duration> positionNotifier =
      ValueNotifier<Duration>(Duration.zero);

  List<ChatAttachment> _playlist = [];
  String? currentId;
  bool isPlaying = false;
  bool isLoading = false;
  Duration duration = Duration.zero;
  double speed = 1.0;
  bool _handlingComplete = false;

  /// All attachments of the open chat, in message order.
  /// When an audio ends, the next item plays only if it is also audio.
  void setPlaylist(List<ChatAttachment> items) => _playlist = items;

  Future<void> toggle(ChatAttachment a) async {
    if (currentId == a.id && !isLoading) {
      if (_player.playing) {
        await _player.pause();
      } else {
        unawaited(_player.play());
      }
      return;
    }
    await _start(a);
  }

  Future<void> _start(ChatAttachment a) async {
    currentId = a.id;
    isLoading = true;
    duration = Duration.zero;
    positionNotifier.value = Duration.zero;
    notifyListeners();
    try {
      final file = await ChatAttachmentService.getOrDownloadAttachment(a);
      if (currentId != a.id) return; // user tapped another one meanwhile
      await _player.setFilePath(file.path);
      await _player.setSpeed(speed);
      isLoading = false;
      notifyListeners();
      unawaited(_player.play());
    } catch (_) {
      isLoading = false;
      currentId = null;
      notifyListeners();
    }
  }

  Future<void> _onCompleted() async {
    if (_handlingComplete) return;
    _handlingComplete = true;
    try {
      final i = _playlist.indexWhere((e) => e.id == currentId);
      final next =
          (i >= 0 && i + 1 < _playlist.length) ? _playlist[i + 1] : null;
      if (next != null && next.isAudio) {
        await _start(next);
      } else {
        await stop();
      }
    } finally {
      _handlingComplete = false;
    }
  }

  Future<void> seekFraction(double f) async {
    if (duration == Duration.zero) return;
    await _player.seek(duration * f.clamp(0.0, 1.0));
  }

  Future<void> cycleSpeed() async {
    speed = speed == 1.0 ? 1.5 : (speed == 1.5 ? 2.0 : 1.0);
    await _player.setSpeed(speed);
    notifyListeners();
  }

  Future<void> stop() async {
    await _player.stop();
    currentId = null;
    isPlaying = false;
    isLoading = false;
    duration = Duration.zero;
    positionNotifier.value = Duration.zero;
    notifyListeners();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// VOICE NOTE BUBBLE
// ─────────────────────────────────────────────────────────────────────────────

class ChatAudioPlayerWidget extends StatelessWidget {
  final ChatAttachment attachment;
  final bool isSent;

  const ChatAudioPlayerWidget({
    super.key,
    required this.attachment,
    required this.isSent,
  });

  static final Map<String, List<double>> _barCache = {};

  static List<double> _barsFor(String seed) {
    return _barCache.putIfAbsent(seed, () {
      final r = math.Random(seed.hashCode);
      const n = 38;
      return List.generate(n, (i) {
        final env = 0.55 + 0.45 * math.sin(i / n * math.pi);
        return (0.18 + 0.82 * r.nextDouble()) * env;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = ChatAudioController.instance;
    final width = math.min(MediaQuery.of(context).size.width * 0.62, 280.0);
    final bars = _barsFor(attachment.id);

    return SizedBox(
      width: width,
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final active = c.currentId == attachment.id;
          final playing = active && c.isPlaying;
          final loading = active && c.isLoading;

          return Row(
            children: [
              GestureDetector(
                onTap: () => c.toggle(attachment),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.rainbowAccent,
                  ),
                  alignment: Alignment.center,
                  child: loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(builder: (context, box) {
                      void seekTo(double dx) {
                        if (active) c.seekFraction(dx / box.maxWidth);
                      }

                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => seekTo(d.localPosition.dx),
                        onHorizontalDragUpdate: (d) =>
                            seekTo(d.localPosition.dx),
                        child: ValueListenableBuilder<Duration>(
                          valueListenable: c.positionNotifier,
                          builder: (context, pos, _) {
                            final progress = (active &&
                                    c.duration.inMilliseconds > 0)
                                ? (pos.inMilliseconds /
                                        c.duration.inMilliseconds)
                                    .clamp(0.0, 1.0)
                                : 0.0;
                            return SizedBox(
                              height: 32,
                              width: double.infinity,
                              child: CustomPaint(
                                painter: _PlaybackWavePainter(
                                  bars: bars,
                                  progress: progress,
                                  played: AppColors.rainbowAccent,
                                  unplayed: Colors.white24,
                                  showThumb: active,
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    }),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        active
                            ? ValueListenableBuilder<Duration>(
                                valueListenable: c.positionNotifier,
                                builder: (_, pos, __) => Text(
                                  '${_fmt(pos)} / ${_fmt(c.duration)}',
                                  style: TextStyle(
                                      color: Colors.grey[400], fontSize: 11),
                                  textScaler: const TextScaler.linear(1.0),
                                ),
                              )
                            : Text(
                                attachment.formattedSize.isEmpty
                                    ? 'Voice message'
                                    : 'Voice • ${attachment.formattedSize}',
                                style: TextStyle(
                                    color: Colors.grey[500], fontSize: 11),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                        if (active)
                          GestureDetector(
                            onTap: c.cycleSpeed,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 1),
                              decoration: BoxDecoration(
                                color: Colors.white12,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${c.speed == c.speed.roundToDouble() ? c.speed.toInt() : c.speed}x',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600),
                                textScaler: const TextScaler.linear(1.0),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PlaybackWavePainter extends CustomPainter {
  final List<double> bars;
  final double progress;
  final Color played;
  final Color unplayed;
  final bool showThumb;

  _PlaybackWavePainter({
    required this.bars,
    required this.progress,
    required this.played,
    required this.unplayed,
    required this.showThumb,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final n = bars.length;
    final slot = size.width / n;
    final bw = slot * 0.55;
    final mid = size.height / 2;
    final paint = Paint();

    for (var i = 0; i < n; i++) {
      final h = math.max(4.0, bars[i] * size.height);
      final x = i * slot + slot / 2;
      paint.color = ((i + 0.5) / n <= progress) ? played : unplayed;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, mid), width: bw, height: h),
          Radius.circular(bw / 2),
        ),
        paint,
      );
    }
    if (showThumb) {
      canvas.drawCircle(
          Offset((progress * size.width).clamp(5.0, size.width - 5.0), mid),
          5,
          Paint()..color = played);
    }
  }

  @override
  bool shouldRepaint(covariant _PlaybackWavePainter old) =>
      old.progress != progress || old.showThumb != showThumb;
}

// ─────────────────────────────────────────────────────────────────────────────
// VOICE RECORDER SHEET
// ─────────────────────────────────────────────────────────────────────────────

enum _RecPhase { starting, recording, paused, finished }

class ChatVoiceRecordSheet extends StatefulWidget {
  final void Function(File audioFile) onRecordingComplete;

  const ChatVoiceRecordSheet({super.key, required this.onRecordingComplete});

  static Future<void> show(
    BuildContext context, {
    required void Function(File audioFile) onRecordingComplete,
  }) {
    return showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          ChatVoiceRecordSheet(onRecordingComplete: onRecordingComplete),
    );
  }

  @override
  State<ChatVoiceRecordSheet> createState() => _ChatVoiceRecordSheetState();
}

class _ChatVoiceRecordSheetState extends State<ChatVoiceRecordSheet>
    with SingleTickerProviderStateMixin {
  static const Duration _max = Duration(minutes: 2);

  final AudioRecorder _recorder = AudioRecorder();
  final List<double> _amps = [];
  final Stopwatch _sw = Stopwatch();
  Timer? _ticker;
  StreamSubscription<Amplitude>? _ampSub;
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  )..repeat(reverse: true);

  _RecPhase _phase = _RecPhase.starting;
  String? _path;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    // Stop any playing voice note so it doesn't leak into the recording.
    ChatAudioController.instance.stop();
    _begin();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _ampSub?.cancel();
    _pulse.dispose();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _begin() async {
    try {
      final dir = await getTemporaryDirectory();
      _path = p.join(
          dir.path, 'voice_${DateTime.now().millisecondsSinceEpoch}.m4a');
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
          numChannels: 1,
        ),
        path: _path!,
      );
      _sw.start();
      if (!mounted) return;
      setState(() => _phase = _RecPhase.recording);

      _ampSub = _recorder
          .onAmplitudeChanged(const Duration(milliseconds: 70))
          .listen((a) {
        if (_phase != _RecPhase.recording || !mounted) return;
        final n = ((a.current + 45) / 45).clamp(0.0, 1.0).toDouble();
        setState(() => _amps.add(math.pow(n, 1.4).toDouble()));
      });

      _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (!mounted) return;
        if (_sw.elapsed >= _max) {
          _finish();
        } else if (_phase == _RecPhase.recording) {
          setState(() {});
        }
      });
    } catch (_) {
      _close();
    }
  }

  Future<void> _pause() async {
    await _recorder.pause();
    _sw.stop();
    if (mounted) setState(() => _phase = _RecPhase.paused);
  }

  Future<void> _resume() async {
    await _recorder.resume();
    _sw.start();
    if (mounted) setState(() => _phase = _RecPhase.recording);
  }

  Future<void> _finish() async {
    if (_phase == _RecPhase.finished) return;
    _phase = _RecPhase.finished; // guard against double calls
    _ticker?.cancel();
    _sw.stop();
    try {
      final out = await _recorder.stop();
      _path = out ?? _path;
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _discard() async {
    if (_closing) return;
    _ticker?.cancel();
    try {
      await _recorder.cancel();
    } catch (_) {}
    try {
      if (_path != null) {
        final f = File(_path!);
        if (await f.exists()) await f.delete();
      }
    } catch (_) {}
    _close();
  }

  Future<void> _send() async {
    if (_closing) return;
    if (_phase != _RecPhase.finished) await _finish();
    if (_sw.elapsed < const Duration(seconds: 1) || _path == null) {
      await _discard();
      return;
    }
    final file = File(_path!);
    _close();
    widget.onRecordingComplete(file);
  }

  void _close() {
    if (_closing || !mounted) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = _sw.elapsed > _max ? _max : _sw.elapsed;
    final fraction = elapsed.inMilliseconds / _max.inMilliseconds;
    final recording = _phase == _RecPhase.recording;
    final finished = _phase == _RecPhase.finished;
    final status = finished
        ? 'Recorded'
        : (_phase == _RecPhase.paused ? 'Paused' : 'Recording');

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _discard();
      },
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF1A1A1A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  FadeTransition(
                    opacity: recording
                        ? Tween(begin: 0.25, end: 1.0).animate(_pulse)
                        : const AlwaysStoppedAnimation(1.0),
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: finished
                            ? Colors.greenAccent
                            : (recording ? Colors.redAccent : Colors.amber),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(status,
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight: FontWeight.w500),
                      textScaler: const TextScaler.linear(1.0)),
                  const Spacer(),
                  Text(
                    '${_fmt(elapsed)} / ${_fmt(_max)}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [ui.FontFeature.tabularFigures()]),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Container(
                  height: 4,
                  color: Colors.white12,
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: fraction.clamp(0.0, 1.0),
                    child: Container(
                      decoration: const BoxDecoration(
                          gradient: AppColors.rainbowGradient),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                height: 96,
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF2A2A2A),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: CustomPaint(
                  painter: _LiveWavePainter(
                    amps: List<double>.of(_amps),
                    gradient: AppColors.rainbowGradient,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                finished
                    ? 'Maximum length reached. Tap send.'
                    : 'Up to 2 minutes per voice message',
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
                textScaler: const TextScaler.linear(1.0),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _roundBtn(
                    icon: Icons.delete_outline_rounded,
                    color: const Color(0xFF2A2A2A),
                    iconColor: Colors.redAccent,
                    onTap: _discard,
                  ),
                  if (finished)
                    const SizedBox(width: 64, height: 64)
                  else
                    GestureDetector(
                      onTap: _phase == _RecPhase.starting
                          ? null
                          : (recording ? _pause : _resume),
                      child: Container(
                        width: 64,
                        height: 64,
                        padding: const EdgeInsets.all(2.5),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppColors.rainbowGradient,
                        ),
                        child: Container(
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFF1A1A1A),
                          ),
                          child: Icon(
                            recording
                                ? Icons.pause_rounded
                                : Icons.mic_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                      ),
                    ),
                  _roundBtn(
                    icon: Icons.send_rounded,
                    color: AppColors.rainbowAccent,
                    iconColor: Colors.white,
                    size: 56,
                    onTap: _phase == _RecPhase.starting ? null : _send,
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roundBtn({
    required IconData icon,
    required Color color,
    required Color iconColor,
    double size = 50,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        child: Icon(icon, color: iconColor, size: size * 0.46),
      ),
    );
  }
}

class _LiveWavePainter extends CustomPainter {
  final List<double> amps;
  final Gradient gradient;

  _LiveWavePainter({required this.amps, required this.gradient});

  @override
  void paint(Canvas canvas, Size size) {
    const barW = 3.0;
    const gap = 3.0;
    const slot = barW + gap;
    final maxBars = (size.width / slot).floor();
    final visible =
        amps.length > maxBars ? amps.sublist(amps.length - maxBars) : amps;
    final mid = size.height / 2;

    // idle dots on the left (newest audio enters from the right, like WhatsApp)
    final dot = Paint()..color = Colors.white24;
    final emptySlots = maxBars - visible.length;
    for (var i = 0; i < emptySlots; i++) {
      final x = i * slot + slot / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, mid), width: barW, height: 4),
          const Radius.circular(2),
        ),
        dot,
      );
    }

    final paint = Paint()
      ..shader = gradient.createShader(Offset.zero & size)
      ..style = PaintingStyle.fill;

    for (var i = 0; i < visible.length; i++) {
      final x = (emptySlots + i) * slot + slot / 2;
      final h = math.max(5.0, visible[i] * size.height * 0.92);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, mid), width: barW, height: h),
          const Radius.circular(2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LiveWavePainter old) => true;
}

// ─────────────────────────────────────────────────────────────────────────────
// IMAGE ATTACHMENT (square, blurred + download icon on receiver)
// ─────────────────────────────────────────────────────────────────────────────

class ChatImageAttachmentWidget extends StatefulWidget {
  final ChatAttachment attachment;
  final bool isSent;

  const ChatImageAttachmentWidget({
    super.key,
    required this.attachment,
    this.isSent = false,
  });

  @override
  State<ChatImageAttachmentWidget> createState() =>
      _ChatImageAttachmentWidgetState();
}

class _ChatImageAttachmentWidgetState extends State<ChatImageAttachmentWidget> {
  File? _file;
  Uint8List? _preview;
  bool _busy = false;
  bool _failed = false;

  ChatAttachment get _a => widget.attachment;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final cached = await ChatAttachmentService.getCachedFile(_a);
    if (!mounted) return;
    if (cached != null) {
      setState(() => _file = cached);
      return;
    }
    if (widget.isSent) {
      await _download(); // sender never sees a download icon
    } else {
      try {
        final bytes = await ChatAttachmentService.fetchBytes(_a);
        if (mounted) setState(() => _preview = bytes);
      } catch (_) {
        if (mounted) setState(() => _failed = true);
      }
    }
  }

  Future<void> _download() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final File f = widget.isSent
          ? await ChatAttachmentService.getOrDownloadAttachment(_a)
          : await ChatAttachmentService.saveBytesToCache(
              _a, _preview ?? await ChatAttachmentService.fetchBytes(_a));
      if (mounted) setState(() => _file = f);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onTap() {
    if (_file != null) {
      Navigator.of(context).push(PageRouteBuilder(
        opaque: false,
        pageBuilder: (_, __, ___) => ChatImageViewer(
          file: _file!,
          heroTag: 'chat_img_${_a.id}',
          title: _a.filename,
        ),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ));
    } else if (!_busy) {
      _download();
    }
  }

  @override
  Widget build(BuildContext context) {
    final side = math.min(MediaQuery.of(context).size.width * 0.55, 240.0);
    final downloaded = _file != null;

    Widget content;
    if (downloaded) {
      content = Hero(
        tag: 'chat_img_${_a.id}',
        child: Image.file(_file!,
            width: side, height: side, fit: BoxFit.cover, cacheWidth: 700),
      );
    } else if (_preview != null) {
      content = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Image.memory(_preview!,
            width: side, height: side, fit: BoxFit.cover, cacheWidth: 120),
      );
    } else {
      content = Container(width: side, height: side, color: const Color(0xFF2A2A2A));
    }

    final showDownloadOverlay = !downloaded && !widget.isSent;
    final showLoader = _busy || (!downloaded && !_failed && _preview == null);

    return GestureDetector(
      onTap: _onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: side,
          height: side,
          child: Stack(
            fit: StackFit.expand,
            children: [
              content,
              if (showDownloadOverlay)
                Container(color: Colors.black.withOpacity(0.25)),
              if (showDownloadOverlay && !_busy && _preview != null)
                Center(child: _circleIcon(Icons.download_rounded)),
              if (_failed)
                Center(child: _circleIcon(Icons.refresh_rounded)),
              if (showLoader)
                const Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white),
                  ),
                ),
              if (showDownloadOverlay && _a.formattedSize.isNotEmpty)
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(_a.formattedSize,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 11),
                        textScaler: const TextScaler.linear(1.0)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _circleIcon(IconData icon) => Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black54,
          border: Border.all(color: Colors.white70, width: 1.5),
        ),
        child: Icon(icon, color: Colors.white, size: 28),
      );
}

class ChatImageViewer extends StatelessWidget {
  final File file;
  final String heroTag;
  final String title;

  const ChatImageViewer({
    super.key,
    required this.file,
    required this.heroTag,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14)),
      ),
      body: Center(
        child: Hero(
          tag: heroTag,
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: Image.file(file, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// DOCUMENT ATTACHMENT (pdf / word / excel / zip / other)
// ─────────────────────────────────────────────────────────────────────────────

class ChatDocumentAttachmentWidget extends StatefulWidget {
  final ChatAttachment attachment;
  final bool isSent;

  const ChatDocumentAttachmentWidget({
    super.key,
    required this.attachment,
    required this.isSent,
  });

  @override
  State<ChatDocumentAttachmentWidget> createState() =>
      _ChatDocumentAttachmentWidgetState();
}

class _ChatDocumentAttachmentWidgetState
    extends State<ChatDocumentAttachmentWidget> {
  File? _file;
  bool _busy = false;
  bool _checked = false;

  ChatAttachment get _a => widget.attachment;

  @override
  void initState() {
    super.initState();
    ChatAttachmentService.getCachedFile(_a).then((f) {
      if (mounted) {
        setState(() {
          _file = f;
          _checked = true;
        });
      }
    });
  }

  Future<File?> _download() async {
    if (_busy) return _file;
    setState(() => _busy = true);
    try {
      final f = await ChatAttachmentService.getOrDownloadAttachment(_a);
      if (mounted) setState(() => _file = f);
      return f;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Download failed. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onTap() async {
    // Receiver must download first; sender opens directly (fetched on demand).
    if (_file == null) {
      final f = await _download();
      if (f == null || !widget.isSent) return; // receiver: stop after download
    }
    final path = _file?.path;
    if (path != null) await OpenFilex.open(path);
  }

  ({Color color, String label}) get _type {
    if (_a.isPdf) return (color: const Color(0xFFE5484D), label: 'PDF');
    if (_a.isWord) return (color: const Color(0xFF3B82F6), label: 'DOC');
    if (_a.isExcel) return (color: const Color(0xFF16A34A), label: 'XLS');
    if (_a.isZip) return (color: const Color(0xFFF59E0B), label: 'ZIP');
    if (_a.isVideo) return (color: const Color(0xFF8B5CF6), label: 'VID');
    final e = _a.extension;
    return (
      color: const Color(0xFF6B7280),
      label: e.isEmpty ? 'FILE' : e.toUpperCase().substring(0, math.min(4, e.length))
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = math.min(MediaQuery.of(context).size.width * 0.62, 280.0);
    final t = _type;
    final showDownload = !widget.isSent && _checked && _file == null;

    return GestureDetector(
      onTap: _onTap,
      child: Container(
        width: width,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 48,
              decoration: BoxDecoration(
                color: t.color.withOpacity(0.18),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.color.withOpacity(0.6)),
              ),
              alignment: Alignment.center,
              child: Text(t.label,
                  style: TextStyle(
                      color: t.color,
                      fontSize: 12,
                      fontWeight: FontWeight.w800),
                  textScaler: const TextScaler.linear(1.0)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_a.filename,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500),
                      textScaler: const TextScaler.linear(1.0)),
                  const SizedBox(height: 3),
                  Text(
                    [t.label, _a.formattedSize]
                        .where((s) => s.isNotEmpty)
                        .join(' • '),
                    style: TextStyle(color: Colors.grey[500], fontSize: 11),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                ],
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.5, color: Colors.white),
                ),
              )
            else if (showDownload)
              Container(
                margin: const EdgeInsets.only(left: 8),
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white54, width: 1.5),
                ),
                child: const Icon(Icons.download_rounded,
                    color: Colors.white, size: 20),
              ),
          ],
        ),
      ),
    );
  }
}