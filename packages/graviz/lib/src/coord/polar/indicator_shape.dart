import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

class PolarAxisIndicatorShape extends BaseIndicatorShape {
  Offset center;
  double innerRadius;
  double outerRadius;
  double startAngle;
  double sweepAngle;

  /// 若为 true，则把指针角度 clamp 到扇区内
  final bool clampAngle;
  final bool clampRadius;

  /// 指针不在扇区/半径范围时是否隐藏
  final bool hideWhenPointerOutside;

  /// 是否强制 radius indicator 用 arc 绘制
  /// false 且 sweep≈2π 时会退化成 circle
  final bool forceArcForRadiusIndicator;

  IndicatorLabelAlign angleLabelAlign;
  IndicatorLabelAlign radiusLabelAlign;

  PolarAxisIndicatorShape({
    required this.center,
    required this.innerRadius,
    required this.outerRadius,
    this.startAngle = -math.pi / 2,
    this.sweepAngle = math.pi * 2,
    this.clampAngle = true,
    this.clampRadius = true,
    this.hideWhenPointerOutside = false,
    this.forceArcForRadiusIndicator = false,
    this.angleLabelAlign = IndicatorLabelAlign.auto,
    this.radiusLabelAlign = IndicatorLabelAlign.auto,
    super.style,
  });

  @override
  IndicatorResolvedValue? resolve(Offset p) {
    if (outerRadius <= 0 || sweepAngle.abs() <= kAccuracy) {
      return null;
    }
    if (outerRadius < innerRadius) {
      return null;
    }

    final dx = p.dx - center.dx;
    final dy = p.dy - center.dy;
    final rawRadius = math.sqrt(dx * dx + dy * dy);
    final rawAngle = normalizeAngle(math.atan2(dy, dx));

    final angleInside = isAngleInSweep(rawAngle, startAngle, sweepAngle);
    final radiusInside = rawRadius >= innerRadius && rawRadius <= outerRadius;

    if (hideWhenPointerOutside && (!angleInside || !radiusInside)) {
      return null;
    }

    final angle = clampAngle ? clampAngleToSweep(rawAngle, startAngle, sweepAngle) : rawAngle;

    final radius = clampRadius ? rawRadius.clamp(innerRadius, outerRadius).toDouble() : rawRadius;
    final angleRatio = ratioInSweep(angle, startAngle, sweepAngle);
    final radiusSpan = outerRadius - innerRadius;
    final radiusRatio = radiusSpan <= 0 ? 0.0 : ((radius - innerRadius) / radiusSpan).clamp(0.0, 1.0);
    return IndicatorResolvedValue(
      point: pointOnCircle(center, radius, angle),
      xValue: angle,
      yValue: radius,
      xRatio: angleRatio,
      yRatio: radiusRatio,
    );
  }

  @override
  void drawResolved(Canvas2 canvas, IndicatorResolvedValue resolved) {
    final angle = resolved.xValue;
    final radius = resolved.yValue;
    final radialDir = unitVector(angle);

    if (style.showX) {
      _drawAngleIndicator(canvas, angle);
    }

    if (style.showY) {
      _drawRadiusIndicator(canvas, radius);
    }

    if (style.showMarker) {
      drawMarker(canvas, resolved.point);
    }

    if (style.showXLabel) {
      final text = _defaultAngleLabel(angle);
      var p = pointOnCircle(center, outerRadius + style.xLabelOffset, angle);
      p = applyDirectionalAlign(anchor: p, direction: radialDir, distance: 10, align: angleLabelAlign);
      drawXLabel(canvas, text, p);
    }

    if (style.showYLabel) {
      final text = radius.toStringAsFixed(1);
      var p = moveByDirection(resolved.point, radialDir, style.yLabelOffset);
      p = applyDirectionalAlign(anchor: p, direction: radialDir, distance: 10, align: radiusLabelAlign);
      drawYLabel(canvas, text, p);
    }
  }

  String _defaultAngleLabel(double angle) => '${(angle * 180 / math.pi).toStringAsFixed(1)}deg';

  void _drawAngleIndicator(Canvas2 canvas, double angle) {
    final p0 = pointOnCircle(center, innerRadius, angle);
    final p1 = pointOnCircle(center, outerRadius, angle);
    drawLine(canvas, p0, p1, style.xStyle);
  }

  void _drawRadiusIndicator(Canvas2 canvas, double radius) {
    final isCircle = !forceArcForRadiusIndicator && isFullCircle(sweepAngle);

    if (isCircle) {
      if (!style.yStyle.canDrawStroke) return;
      canvas.drawCircle(center, radius, style.yStyle.asPaint(true));
      return;
    }

    final rect = Rect.fromCircle(center: center, radius: radius);
    drawArcStroke(canvas, rect, startAngle, sweepAngle, style.yStyle);
  }
}
