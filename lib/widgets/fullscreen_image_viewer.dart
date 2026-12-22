import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../theme/app_icons.dart';

/// Opens [bytes] full-screen over a black scrim, pinch-to-zoom and
/// double-tap-to-zoom (anchored at the tap point) — the tap target for
/// every small invoice-photo preview in the app (the attach flow's
/// `AttachedFileTile` thumbnail, and `InvoiceImageCard` on the transfer
/// detail screens).
Future<void> showFullScreenImage(BuildContext context, Uint8List bytes) {
  return Navigator.of(context).push(
    PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (context, animation, secondaryAnimation) =>
          _FullScreenImageViewer(bytes: bytes),
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class _FullScreenImageViewer extends StatefulWidget {
  const _FullScreenImageViewer({required this.bytes});
  final Uint8List bytes;

  @override
  State<_FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<_FullScreenImageViewer>
    with SingleTickerProviderStateMixin {
  final TransformationController _transform = TransformationController();
  late final AnimationController _animController;
  Animation<Matrix4>? _animation;
  TapDownDetails? _doubleTapDetails;

  static const double _zoomedScale = 3.0;

  @override
  void initState() {
    super.initState();
    _animController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 220),
        )..addListener(() {
          final animation = _animation;
          if (animation != null) _transform.value = animation.value;
        });
  }

  @override
  void dispose() {
    _animController.dispose();
    _transform.dispose();
    super.dispose();
  }

  void _onDoubleTapDown(TapDownDetails details) {
    _doubleTapDetails = details;
  }

  void _onDoubleTap() {
    // Zoomed in already (or the tap wasn't captured) → reset. Otherwise zoom
    // in, pinned to exactly where the tap landed rather than the centre.
    final details = _doubleTapDetails;
    final Matrix4 end;
    if (_transform.value.getMaxScaleOnAxis() > 1.01 || details == null) {
      end = Matrix4.identity();
    } else {
      final pos = details.localPosition;
      end = Matrix4.identity()
        ..translateByDouble(
          -pos.dx * (_zoomedScale - 1),
          -pos.dy * (_zoomedScale - 1),
          0,
          1,
        )
        ..scaleByDouble(_zoomedScale, _zoomedScale, _zoomedScale, 1);
    }
    _animation = Matrix4Tween(begin: _transform.value, end: end).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onDoubleTapDown: _onDoubleTapDown,
            onDoubleTap: _onDoubleTap,
            child: InteractiveViewer(
              transformationController: _transform,
              minScale: 1,
              maxScale: 5,
              child: Center(
                child: Image.memory(widget.bytes, fit: BoxFit.contain),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Align(
                alignment: Alignment.topRight,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.4),
                  shape: const CircleBorder(),
                  child: Semantics(
                    button: true,
                    label: 'Close',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).pop(),
                      child: const Padding(
                        padding: EdgeInsets.all(10),
                        child: AppIcon(
                          AppIcons.close,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
