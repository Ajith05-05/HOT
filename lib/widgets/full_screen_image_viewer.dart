import 'package:flutter/material.dart';

class FullScreenImageViewer extends StatefulWidget {
  final String imagePath;

  const FullScreenImageViewer({Key? key, required this.imagePath}) : super(key: key);

  @override
  State<FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<FullScreenImageViewer> with SingleTickerProviderStateMixin {
  late TransformationController _transformationController;
  late AnimationController _animationController;
  Animation<Matrix4>? _animationReset;

  final double _minScale = 1.0;
  final double _maxScale = 5.0;
  final double _doubleTapScale = 3.0;

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();

    _animationController = AnimationController(vsync: this, duration: const Duration(milliseconds: 200))
      ..addListener(() {
        _transformationController.value = _animationReset!.value;
      });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _transformationController.dispose();
    super.dispose();
  }

  void _handleInteractionEnd(ScaleEndDetails details) {
    final matrix = _transformationController.value;
    final currentScale = matrix.getMaxScaleOnAxis();

    if (currentScale < _minScale) {
      _animateReset(matrix, Matrix4.identity());
    } else if (currentScale > _maxScale) {
      final clampedMatrix = Matrix4.identity()..scale(_maxScale);
      _animateReset(matrix, clampedMatrix);
    }
  }

  void _animateReset(Matrix4 from, Matrix4 to) {
    _animationReset = Matrix4Tween(begin: from, end: to).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _animationController.forward(from: 0);
  }

  void _handleDoubleTap(TapDownDetails details) {
  final matrix = _transformationController.value;
  final currentScale = matrix.getMaxScaleOnAxis();

  final tapPosition = details.localPosition;
  final RenderBox renderBox = context.findRenderObject() as RenderBox;
  final size = renderBox.size;

  if (currentScale != _minScale) {
    // Zoom out to identity
    _animateReset(matrix, Matrix4.identity());
  } else {
    final double scale = _doubleTapScale;

    // Calculate the focal point offset from center
    final focalX = tapPosition.dx - size.width / 2;
    final focalY = tapPosition.dy - size.height / 2;

    final zoomedMatrix = Matrix4.identity()
      ..translate(-focalX * (scale - 1), -focalY * (scale - 1))
      ..scale(scale);

    _animateReset(matrix, zoomedMatrix);
  }
}


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => Navigator.pop(context),
        onDoubleTapDown: _handleDoubleTap, // Needed to get tap position
        onDoubleTap: () {}, // Just to detect double tap event
        child: Center(
          child: Hero(
            tag: widget.imagePath,
            child: InteractiveViewer(
              transformationController: _transformationController,
              clipBehavior: Clip.none,
              panEnabled: true,
              minScale: _minScale,
              maxScale: _maxScale,
              onInteractionEnd: _handleInteractionEnd,
              child: Image.asset(widget.imagePath),
            ),
          ),
        ),
      ),
    );
  }
}
