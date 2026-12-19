import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 坐标轴指示器
class Indicator {
  final AxisDim axisDim;
  final PaintStyle style;
  final List<double> dash;
  final LabelStyle label;
  final IndicatorLabelAlign labelAlign;

  final SnapMode snapMode;
  final IndicatorOverflow overflow;
  final IndicatorTriggerMode triggerMode;

  /// 是否要求落在 coord 区域内才显示
  final bool requireInsideCoord;

  const Indicator({
    required this.axisDim,
    this.style = const PaintStyle.stroke(),
    this.dash = const [],
    this.label = const LabelStyle(),
    this.labelAlign = IndicatorLabelAlign.auto,
    this.snapMode = SnapMode.none,
    this.overflow = IndicatorOverflow.hide,
    this.triggerMode = IndicatorTriggerMode.autoHideOutside,
    this.requireInsideCoord = true,
  });
}

enum SnapMode {
  /// 不吸附，直接使用 pointer 位置
  none,

  /// 吸附到最近的 x 值
  nearestX,

  /// 吸附到最近的 y 值
  nearestY,

  /// x/y 都吸附
  nearestXY,

  /// 吸附到最近的数据点
  nearestPoint,
}

enum IndicatorOverflow {
  /// 超出 coord 区域则隐藏
  hide,

  /// 超出时裁剪到边界
  clamp,

  /// 允许超出，由调用方自行决定绘制
  allow,
}

enum IndicatorTriggerMode {
  /// show/hide 完全由 action 控制
  manual,

  /// pointer 不在 coord 区域则自动隐藏
  autoHideOutside,
}

enum IndicatorLabelAlign { auto, start, center, end }

class IndicatorStyle {
  final bool showX;
  final PaintStyle xStyle;

  final bool showY;
  final PaintStyle yStyle;

  final bool showMarker;
  final PaintStyle markerStyle;
  final double markerRadius;

  final bool showXLabel;
  final LabelStyle xLabelStyle;

  final bool showYLabel;
  final LabelStyle yLabelStyle;

  /// x/angle 标签到参考边界外侧的偏移
  final double xLabelOffset;

  /// y/radius 标签到参考边界外侧的偏移
  final double yLabelOffset;

  const IndicatorStyle({
    this.showX = true,
    this.xStyle = const PaintStyle.stroke(),
    this.showY = true,
    this.yStyle = const PaintStyle.stroke(),
    this.showMarker = true,
    this.markerStyle = const PaintStyle(),
    this.markerRadius = 6.0,
    this.showXLabel = true,
    this.xLabelStyle = const LabelStyle(),
    this.showYLabel = true,
    this.yLabelStyle = const LabelStyle(),
    this.xLabelOffset = 8.0,
    this.yLabelOffset = 8.0,
  });
}

class IndicatorResolvedValue {
  final Offset point;

  /// Cartesian: x 像素偏移 / Polar: angle(rad)
  final double xValue;

  /// Cartesian: y 像素偏移 / Polar: radius
  final double yValue;

  /// `[0,1]`
  final double xRatio;

  /// `[0,1]`
  final double yRatio;

  const IndicatorResolvedValue({
    required this.point,
    required this.xValue,
    required this.yValue,
    required this.xRatio,
    required this.yRatio,
  });
}

abstract class IndicatorShape implements Disposable {
  void draw(Canvas2 canvas);

  @override
  void dispose() {}
}

abstract class BaseIndicatorShape extends IndicatorShape {
  static const double _epsilon = 1e-6;

  IndicatorStyle style;
  Offset? pointer;

  Text2? _xLabel;
  Text2? _yLabel;

  BaseIndicatorShape({this.style = const IndicatorStyle()});

  void updatePointer(Offset? localOffset) {
    pointer = localOffset;
  }

  @override
  void draw(Canvas2 canvas) {
    final p = pointer;
    if (p == null) {
      _clearLabels();
      return;
    }

    final resolved = resolve(p);
    if (resolved == null) {
      _clearLabels();
      return;
    }

    drawResolved(canvas, resolved);
  }

  IndicatorResolvedValue? resolve(Offset localOffset);

  void drawResolved(Canvas2 canvas, IndicatorResolvedValue resolved);

  void drawMarker(Canvas2 canvas, Offset point) {
    final radius = style.markerRadius;
    if (!radius.isFinite || radius <= 0) return;
    if (style.markerStyle.canDrawArea) {
      canvas.drawCircle(point, radius, style.markerStyle.asPaint(false));
    }
    if (style.markerStyle.canDrawStroke) {
      canvas.drawCircle(point, radius, style.markerStyle.asPaint(true));
    }
  }

  void drawLine(Canvas2 canvas, Offset p0, Offset p1, PaintStyle style) {
    if (!style.canDrawStroke) return;
    canvas.drawLine(p0, p1, style.asPaint(true));
  }

  void drawArcStroke(Canvas2 canvas, Rect rect, double start, double sweep, PaintStyle style) {
    if (!style.canDrawStroke) return;
    canvas.drawArc(rect, start, sweep, false, style.asPaint(true));
  }

  Text2 _resolveXLabel(String text, Offset position) {
    final old = _xLabel;
    if (old == null || old.text != text || old.labelStyle != style.xLabelStyle) {
      old?.dispose();
      _xLabel = Text2(text: text, labelStyle: style.xLabelStyle, alignPoint: position);
    } else {
      old.update(position: position);
    }
    return _xLabel!;
  }

  Text2 _resolveYLabel(String text, Offset position) {
    final old = _yLabel;
    if (old == null || old.text != text || old.labelStyle != style.yLabelStyle) {
      old?.dispose();
      _yLabel = Text2(text: text, labelStyle: style.yLabelStyle, alignPoint: position);
    } else {
      old.update(position: position);
    }
    return _yLabel!;
  }

  void drawXLabel(Canvas2 canvas, String text, Offset position) {
    _resolveXLabel(text, position).draw(canvas, null);
  }

  void drawYLabel(Canvas2 canvas, String text, Offset position) {
    _resolveYLabel(text, position).draw(canvas, null);
  }

  void _clearLabels() {
    _xLabel?.dispose();
    _yLabel?.dispose();
    _xLabel = null;
    _yLabel = null;
  }

  Offset pointOnCircle(Offset center, double radius, double angle) {
    return Offset(center.dx + math.cos(angle) * radius, center.dy + math.sin(angle) * radius);
  }

  Offset unitVector(double angle) {
    return Offset(math.cos(angle), math.sin(angle));
  }

  double normalizeAngle(double value) {
    if (!value.isFinite) return 0.0;
    var a = value % (math.pi * 2);
    if (a < 0) a += math.pi * 2;
    return a;
  }

  double shortestAngleDistance(double a, double b) {
    var d = normalizeAngle(b) - normalizeAngle(a);
    if (d > math.pi) d -= math.pi * 2;
    if (d < -math.pi) d += math.pi * 2;
    return d;
  }

  bool isFullCircle(double sweep) {
    return sweep.isFinite && sweep.abs() >= math.pi * 2 - _epsilon;
  }

  double signedSweepProgress(double start, double target, double sweep) {
    if (!start.isFinite || !target.isFinite || !sweep.isFinite || sweep.abs() <= _epsilon) {
      return 0.0;
    }

    final s = normalizeAngle(start);
    final t = normalizeAngle(target);

    if (sweep > 0) {
      var d = t - s;
      if (d < 0) d += math.pi * 2;
      return d;
    } else {
      var d = s - t;
      if (d < 0) d += math.pi * 2;
      return d;
    }
  }

  bool isAngleInSweep(double angle, double start, double sweep) {
    if (!angle.isFinite || !start.isFinite || !sweep.isFinite) return false;
    if (isFullCircle(sweep)) return true;
    final progress = signedSweepProgress(start, angle, sweep);
    return progress >= 0 && progress <= sweep.abs() + _epsilon;
  }

  double clampAngleToSweep(double angle, double start, double sweep) {
    if (!start.isFinite) return 0.0;
    if (!sweep.isFinite || sweep.abs() <= _epsilon) {
      return normalizeAngle(start);
    }
    if (!angle.isFinite || isFullCircle(sweep)) {
      return normalizeAngle(angle);
    }

    final a = normalizeAngle(angle);
    if (isAngleInSweep(a, start, sweep)) {
      return a;
    }

    final end = normalizeAngle(start + sweep);
    final distToStart = shortestAngleDistance(a, start).abs();
    final distToEnd = shortestAngleDistance(a, end).abs();
    return distToStart <= distToEnd ? normalizeAngle(start) : end;
  }

  double ratioInSweep(double angle, double start, double sweep) {
    if (!angle.isFinite || !start.isFinite || !sweep.isFinite || sweep.abs() <= _epsilon) {
      return 0.0;
    }
    final progress = signedSweepProgress(start, angle, sweep);
    return (progress / sweep.abs()).clamp(0.0, 1.0);
  }

  Offset moveByDirection(Offset p, Offset dir, double distance) {
    return Offset(p.dx + dir.dx * distance, p.dy + dir.dy * distance);
  }

  /// 给 label 一个更稳定的外推方向。
  /// start: 偏向正方向
  /// end: 偏向反方向
  /// center: 不偏移
  /// auto: 根据方向自动决定
  Offset applyDirectionalAlign({
    required Offset anchor,
    required Offset direction,
    required double distance,
    required IndicatorLabelAlign align,
  }) {
    if (align == IndicatorLabelAlign.center || !distance.isFinite || distance == 0) {
      return anchor;
    }
    final len = direction.distance;
    final unit = len > _epsilon ? Offset(direction.dx / len, direction.dy / len) : const Offset(1, 0);
    final sign = switch (align) {
      IndicatorLabelAlign.start => 1.0,
      IndicatorLabelAlign.end => -1.0,
      IndicatorLabelAlign.center => 0.0,
      IndicatorLabelAlign.auto => 1.0,
    };
    return Offset(anchor.dx + unit.dx * distance * sign, anchor.dy + unit.dy * distance * sign);
  }

  @override
  void dispose() {
    _clearLabels();
  }
}
