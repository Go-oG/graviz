import 'package:graviz/graviz.dart';

abstract class _GrowAnimation extends AnimationTransform<Boundary> {
  final bool dataX;
  final bool enter;

  const _GrowAnimation({required this.dataX, required this.enter});

  @override
  AnimFrame<Boundary> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) {
    final boundary = b.boundary;
    return AnimFrame(spec, a, b, boundary, boundary, coordTransposed: coordTransposed);
  }

  @override
  void applyAnim(AnimFrame<Boundary> frame, double t) {
    if (enter && t >= 1) {
      frame.endShape.clipBox = null;
      return;
    }
    if (!enter && (t <= 0 || t >= 1)) {
      frame.endShape.clipBox = null;
      return;
    }

    final full = frame.end;
    final horizontal = dataX != frame.coordTransposed;
    final collapsed = switch (full) {
      RectBoundary() => horizontal ? full.copy(right: full.left) : full.copy(top: full.bottom),
      PolarBoundary() => horizontal ? full.copy(endAngle: full.startAngle) : full.copy(or: full.ir),
    };
    frame.endShape.clipBox = enter ? collapsed.lerpTo(full, t) : full.lerpTo(collapsed, t);
  }
}

class GrowInXAnimation extends _GrowAnimation {
  const GrowInXAnimation() : super(dataX: true, enter: true);
}

class GrowOutXAnimation extends _GrowAnimation {
  const GrowOutXAnimation() : super(dataX: true, enter: false);
}

class GrowInYAnimation extends _GrowAnimation {
  const GrowInYAnimation() : super(dataX: false, enter: true);
}

class GrowOutYAnimation extends _GrowAnimation {
  const GrowOutYAnimation() : super(dataX: false, enter: false);
}
