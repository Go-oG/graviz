import 'package:graviz/graviz.dart';

/// 波纹入场动画转换
/// 在极坐标下沿角度方向展开弧形，普通图形回退为 X 方向裁剪展开
final class WaveInAnimation extends AnimationTransform<Boundary> {
  const WaveInAnimation();

  @override
  AnimFrame<Boundary> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) {
    final endBox = b.boundary;
    Boundary startBox;
    switch (endBox) {
      case RectBoundary():
        startBox = endBox.copy(right: endBox.left);
        break;
      case PolarBoundary():
        startBox = endBox.copy(endAngle: endBox.startAngle);
        break;
    }
    return AnimFrame(spec, a, b, startBox, endBox, coordTransposed: coordTransposed);
  }

  @override
  void applyAnim(AnimFrame<Boundary> frame, double t) {
    if (t >= 1) {
      frame.endShape.clipBox = null;
      return;
    }
    frame.endShape.clipBox = frame.begin.lerpTo(frame.end, t);
  }
}
