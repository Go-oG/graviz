import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:lottie/lottie.dart';

class LottieShape extends AnimShape {
  final double centerX;
  final double centerY;
  final double width;
  final double height;
  final LottieComposition composition;
  final BoxFit? fit;
  final Alignment? alignment;
  late final Rect _destRect;

  LottieDrawable? _drawable;

  LottieShape({
    required this.composition,
    required super.repaint,
    required super.context,
    required super.duration,
    this.centerX = 0,
    this.centerY = 0,
    this.width = 48,
    this.height = 48,
    this.fit,
    this.alignment,
    super.fps,
  }) {
    _destRect = Rect.fromCenter(
      center: Offset(centerX, centerY),
      width: width,
      height: height,
    );
    _drawable = LottieDrawable(composition);
  }

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) =>
      boundary.contains(point, accuracy: accuracy);

  @override
  Boundary onBoundary() => RectBoundary.fromCenter(
    center: Offset(centerX, centerY),
    width: width,
    height: height,
  );

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, _) {
    final drawable = _drawable;
    if (drawable == null) {
      return;
    }
    final t = currentT;
    drawable.setProgress(t);
    drawable.draw(canvas.canvas, _destRect, fit: fit, alignment: alignment);
  }

  @override
  void dispose() {
    _drawable = null;
    super.dispose();
  }
}
