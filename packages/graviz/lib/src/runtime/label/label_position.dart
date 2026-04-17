import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

sealed class LabelPosition {
  static const topLeft = _TopLeftPosition();
  static const top = _TopPosition();
  static const topRight = _TopRightPosition();
  static const center = _CenterPosition();
  static const bottomLeft = _BottomLeftPosition();
  static const bottomRight = _BottomRightPosition();
  static const bottom = _BottomPosition();
  static const centerLeft = _CenterLeftPosition();
  static const centerRight = _CenterRightPosition();
  static const inside = _InsidePosition();
  static const outside = _OutsidePosition();
  static const spider = _SpiderPosition();
  static const follow = _FollowPosition();

  const LabelPosition._();

  /// 根据图形边界计算标签的锚点和文本对齐方式。
  LabelResult apply(Boundary boundary);
}

final class _TopLeftPosition extends LabelPosition {
  const _TopLeftPosition() : super._();

  @override
  LabelResult apply(Boundary boundary) => switch (boundary) {
    RectBoundary() => LabelResult(boundary.asRect.topLeft, Alignment.bottomRight),
    PolarBoundary() => _radialPosition(boundary, boundary.or, boundary.startAngle),
  };
}

class _TopPosition extends LabelPosition {
  const _TopPosition() : super._();

  @override
  LabelResult apply(Boundary boundary) => switch (boundary) {
    RectBoundary() => LabelResult(Offset(boundary.boxCenter.dx, boundary.top), Alignment.bottomCenter),
    PolarBoundary() => _radialPosition(boundary, boundary.or, (boundary.startAngle + boundary.endAngle) / 2),
  };
}

final class _TopRightPosition extends LabelPosition {
  const _TopRightPosition() : super._();

  @override
  LabelResult apply(Boundary boundary) => switch (boundary) {
    RectBoundary() => LabelResult(boundary.asRect.topRight, Alignment.bottomLeft),
    PolarBoundary() => _radialPosition(boundary, boundary.or, boundary.endAngle),
  };
}

class _CenterPosition extends LabelPosition {
  const _CenterPosition() : super._();

  @override
  LabelResult apply(Boundary boundary) => LabelResult(boundary.boxCenter, Alignment.center);
}

final class _BottomLeftPosition extends LabelPosition {
  const _BottomLeftPosition() : super._();

  @override
  LabelResult apply(Boundary boundary) => switch (boundary) {
    RectBoundary() => LabelResult(boundary.asRect.bottomLeft, Alignment.topRight),
    PolarBoundary() => _radialPosition(boundary, boundary.ir, boundary.startAngle, inner: true),
  };
}

final class _BottomRightPosition extends LabelPosition {
  const _BottomRightPosition() : super._();

  @override
  LabelResult apply(Boundary boundary) => switch (boundary) {
    RectBoundary() => LabelResult(boundary.asRect.bottomRight, Alignment.topLeft),
    PolarBoundary() => _radialPosition(boundary, boundary.ir, boundary.endAngle, inner: true),
  };
}

final class _BottomPosition extends LabelPosition {
  const _BottomPosition() : super._();

  @override
  LabelResult apply(Boundary boundary) => switch (boundary) {
    RectBoundary() => LabelResult(Offset(boundary.boxCenter.dx, boundary.bottom), Alignment.topCenter),
    PolarBoundary() => _radialPosition(
      boundary,
      boundary.ir,
      (boundary.startAngle + boundary.endAngle) / 2,
      inner: true,
    ),
  };
}

final class _CenterLeftPosition extends LabelPosition {
  const _CenterLeftPosition() : super._();

  @override
  LabelResult apply(Boundary boundary) => switch (boundary) {
    RectBoundary() => LabelResult(Offset(boundary.left, boundary.boxCenter.dy), Alignment.centerRight),
    PolarBoundary() => _angularPosition(boundary, boundary.startAngle, -math.pi / 2),
  };
}

final class _CenterRightPosition extends LabelPosition {
  const _CenterRightPosition() : super._();

  @override
  LabelResult apply(Boundary boundary) => switch (boundary) {
    RectBoundary() => LabelResult(Offset(boundary.right, boundary.boxCenter.dy), Alignment.centerLeft),
    PolarBoundary() => _angularPosition(boundary, boundary.endAngle, math.pi / 2),
  };
}

final class _InsidePosition extends _CenterPosition {
  const _InsidePosition();
}

final class _OutsidePosition extends _TopPosition {
  const _OutsidePosition();
}

final class _SpiderPosition extends _TopPosition {
  const _SpiderPosition();

  @override
  LabelResult apply(Boundary boundary) {
    if (boundary is RectBoundary) {
      return LabelResult(Offset(boundary.boxCenter.dx, boundary.top - boundary.height * 0.5), Alignment.bottomCenter);
    }
    return super.apply(boundary);
  }
}

final class _FollowPosition extends _CenterPosition {
  const _FollowPosition();
}

LabelResult _radialPosition(PolarBoundary boundary, double radius, Angle angle, {bool inner = false}) {
  return LabelResult(CoordUtil.circlePoint(radius, angle, center: boundary.center), angle.asAlignment(inner: inner));
}

LabelResult _angularPosition(PolarBoundary boundary, Angle angle, double alignmentAngleOffset) {
  final radius = (boundary.ir + boundary.or) / 2;
  final alignmentAngle = (angle.radians + alignmentAngleOffset).asRadians;
  return LabelResult(CoordUtil.circlePoint(radius, angle, center: boundary.center), alignmentAngle.asAlignment());
}
