import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

const double _zeroScale = 0.01;
const double _zeroRadius = 0.0001;
const double _visibilityOffset = 0.01;

abstract class _ScaleAnimation extends AnimationTransform<Object> {
  final bool dataX;
  final bool enter;

  const _ScaleAnimation({required this.dataX, required this.enter});

  @override
  AnimFrame<Object> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) {
    final state = _ScaleState.fromShape(b);
    return AnimFrame(
      spec,
      a,
      b,
      state.withFactor(enter ? _zeroScale : 1),
      state.withFactor(enter ? 1 : _zeroScale),
      coordTransposed: coordTransposed,
    );
  }

  @override
  void applyAnim(AnimFrame<Object> frame, double t) {
    final begin = frame.begin as _ScaleState;
    final end = frame.end as _ScaleState;
    final shape = frame.endShape;

    if (enter && t >= 1) {
      end.restore(shape);
      return;
    }
    if (!enter && t <= 0) {
      begin.restore(shape);
      return;
    }

    final opacityProgress = t.clamp(0.0, 1.0);
    shape.alpha = _opacityAt(end.alpha, opacityProgress);

    if (enter && !dataX && end.boundary is PolarBoundary) {
      _applyPolarScaleInY(frame, end, t);
      return;
    }

    shape.morphState = end.morphState;
    final scaleX = dataX != frame.coordTransposed;
    final factor = lerpDouble(begin.factor, end.factor, t)!;
    shape.scaleX = scaleX ? end.scaleX * factor : end.scaleX;
    shape.scaleY = scaleX ? end.scaleY : end.scaleY * factor;

    final rect = end.boundary.asRect;
    shape.transformOrigin = scaleX ? rect.topLeft : rect.bottomLeft;
  }

  double _opacityAt(double alpha, double t) {
    if (enter) {
      if (t >= _visibilityOffset) return alpha;
      return alpha * t / _visibilityOffset;
    }
    if (t <= 1 - _visibilityOffset) return alpha;
    return alpha * (1 - t) / _visibilityOffset;
  }

  void _applyPolarScaleInY(AnimFrame<Object> frame, _ScaleState state, double t) {
    final shape = frame.endShape;
    final boundary = state.boundary as PolarBoundary;
    final collapsed = boundary.copy(or: math.min(boundary.or, boundary.ir + _zeroRadius));
    final animated = collapsed.lerpTo(boundary, t);

    shape.scaleX = state.scaleX;
    shape.scaleY = state.scaleY;
    shape.transformOrigin = state.transformOrigin;
    shape.morphState = MorphState(
      path: animated.asPath,
      style: frame.endStyle,
      fillOpacity: shape.supportsMorphFill ? 1 : 0,
      strokeOpacity: shape.supportsMorphStroke ? 1 : 0,
    );
  }
}

/// X 方向缩放入场动画转换
class ScaleInXAnimation extends _ScaleAnimation {
  const ScaleInXAnimation() : super(dataX: true, enter: true);
}

/// X 方向缩放退场动画转换
class ScaleOutXAnimation extends _ScaleAnimation {
  const ScaleOutXAnimation() : super(dataX: true, enter: false);
}

/// Y 方向缩放入场动画转换
class ScaleInYAnimation extends _ScaleAnimation {
  const ScaleInYAnimation() : super(dataX: false, enter: true);
}

/// Y 方向缩放退场动画转换
class ScaleOutYAnimation extends _ScaleAnimation {
  const ScaleOutYAnimation() : super(dataX: false, enter: false);
}

final class _ScaleState {
  final double factor;
  final double scaleX;
  final double scaleY;
  final double alpha;
  final Offset? transformOrigin;
  final MorphState? morphState;
  final Boundary boundary;

  const _ScaleState({
    required this.factor,
    required this.scaleX,
    required this.scaleY,
    required this.alpha,
    required this.transformOrigin,
    required this.morphState,
    required this.boundary,
  });

  factory _ScaleState.fromShape(Shape shape) {
    return _ScaleState(
      factor: 1,
      scaleX: shape.scaleX,
      scaleY: shape.scaleY,
      alpha: shape.alpha,
      transformOrigin: shape.transformOrigin,
      morphState: shape.morphState,
      boundary: shape.boundary,
    );
  }

  _ScaleState withFactor(double factor) {
    return _ScaleState(
      factor: factor,
      scaleX: scaleX,
      scaleY: scaleY,
      alpha: alpha,
      transformOrigin: transformOrigin,
      morphState: morphState,
      boundary: boundary,
    );
  }

  void restore(Shape shape) {
    shape.scaleX = scaleX;
    shape.scaleY = scaleY;
    shape.alpha = alpha;
    shape.transformOrigin = transformOrigin;
    shape.morphState = morphState;
  }
}
