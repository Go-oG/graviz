import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 淡入动画转换。
/// 将图形透明度从 0 插值到目标透明度
final class FadeInAnimation extends AnimationTransform<double> {
  const FadeInAnimation();

  @override
  AnimFrame<double> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) =>
      AnimFrame(spec, a, b, 0, b.alpha, coordTransposed: coordTransposed);

  @override
  void applyAnim(AnimFrame<double> frame, double t) {
    frame.endShape.alpha = lerpDouble(frame.begin, frame.end, t)!;
  }
}

/// 淡出动画转换。
/// 将图形透明度从当前值插值到 0
final class FadeOutAnimation extends AnimationTransform<double> {
  const FadeOutAnimation();

  @override
  AnimFrame<double> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) {
    return AnimFrame(spec, a, b, a.alpha, 0, coordTransposed: coordTransposed);
  }

  @override
  void applyAnim(AnimFrame<double> frame, double t) {
    frame.endShape.alpha = lerpDouble(frame.begin, frame.end, t)!;
  }
}
