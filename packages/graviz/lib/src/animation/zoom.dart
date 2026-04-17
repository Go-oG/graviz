import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 放大入场动画转换
/// 将图形缩放比例从 0 插值到 1
final class ZoomInAnimation extends AnimationTransform<double> {
  const ZoomInAnimation();

  @override
  AnimFrame<double> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) {
    return AnimFrame(spec, a, b, 0, 1, coordTransposed: coordTransposed);
  }

  @override
  void applyAnim(AnimFrame<double> frame, double t) {
    if (t >= 1) {
      frame.endShape.scale = 1;
      return;
    }
    frame.endShape.scale = lerpDouble(frame.begin, frame.end, t)!;
  }
}

/// 缩小退场动画转换
/// 将图形当前缩放比例插值到 0
final class ZoomOutAnimation extends AnimationTransform<double> {
  const ZoomOutAnimation();

  @override
  AnimFrame<double> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) => AnimFrame(
    spec,
    a,
    b,
    math.min(b.scaleX, b.scaleY),
    0,
    coordTransposed: coordTransposed,
  );

  @override
  void applyAnim(AnimFrame<double> frame, double t) {
    frame.endShape.scale = lerpDouble(frame.begin, frame.end, t)!;
  }
}
