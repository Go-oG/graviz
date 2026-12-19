import 'package:flutter/painting.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:graviz/graviz.dart';

class SvgShape extends Shape with ShapeMixin {
  final PictureInfo picture;
  final Rect position;
  final BoxFit fit;
  final double opacity;

  SvgShape({
    required this.picture,
    required this.position,
    this.opacity = 1,
    this.fit = BoxFit.contain,
  });

  @override
  void dispose() {
    picture.picture.dispose();
    super.dispose();
  }

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, _) {
    final pictureSize = picture.size;
    final outputSize = position.size;
    if (pictureSize.isEmpty || outputSize.isEmpty) {
      return;
    }
    final fitted = applyBoxFit(fit, pictureSize, outputSize);
    if (fitted.source.isEmpty || fitted.destination.isEmpty) {
      return;
    }

    final sourceRect = Alignment.center.inscribe(
      fitted.source,
      Offset.zero & pictureSize,
    );
    final destRect = Alignment.center.inscribe(fitted.destination, position);
    final scaleX = destRect.width / sourceRect.width;
    final scaleY = destRect.height / sourceRect.height;

    final saveCount = canvas.getSaveCount();
    canvas.save();
    canvas.clipRect(position);
    canvas.translate(destRect.left, destRect.top);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-sourceRect.left, -sourceRect.top);
    canvas.drawPicture(picture.picture);
    canvas.restoreToCount(saveCount);
  }

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    return position.contains2(point, epsilon: accuracy);
  }

  @override
  List<Curve?> get segments => [];

  @override
  Boundary onBoundary() => RectBoundary.fromRect(position);

  @override
  List<Curve?> onBuildSegments() => [];
}
