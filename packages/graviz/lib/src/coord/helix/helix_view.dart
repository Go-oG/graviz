import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment;
import 'package:graviz/graviz.dart';

class HelixCoordView extends BasicPolarView<Helix> {
  HelixCoordView(super.context, super.coord);

  @override
  Offset onPixelPosOf(ScaleBinding xBinding, double x, ScaleBinding yBinding, double y) {
    return map(x, y);
  }

  @override
  double onPixelOf(ScaleBinding binding, double normalizedV) {
    if (binding.isXPos) {
      return angleAt(normalizedV);
    }
    return bandOffsetAt(normalizedV);
  }

  @override
  AxisView onBuildAxisView(ScaleBinding binding) {
    return binding.isXPos ? HelixAngleAxisView(context, this, binding) : HelixBandAxisView(context, this, binding);
  }

  @override
  Boundary? get paintBoundary {
    final extra = effectiveThickness.abs() / 2;
    return RectBoundary.fromCircle(center: coordCenter, radius: radius.outer + extra);
  }

  double radiusAt(double t) {
    return radius.atT(t.clamp(0.0, 1.0));
  }

  double get sweepRadians => endAngle.radians - startAngle.radians;

  double get absSweepRadians => sweepRadians.abs();

  double get turnCount => absSweepRadians / (math.pi * 2);

  double get effectiveThickness {
    if (coord.thickness > 0) {
      return coord.thickness;
    }
    final turns = math.max(turnCount, 1.0);
    final pitch = radius.length / turns;
    if (pitch <= 0 || pitch.isNaN || pitch.isInfinite) {
      return 0;
    }
    return pitch * 0.72;
  }

  double bandOffsetAt(double y) {
    final t = y.clamp(0.0, 1.0);
    final thickness = effectiveThickness;
    return coord.centerBand ? (t - 0.5) * thickness : t * thickness;
  }

  Offset map(double x, double y) {
    final sample = sampleAt(x);
    return sample.point + sample.normal * bandOffsetAt(y);
  }

  HelixSample sampleAt(double x) {
    final t = x.clamp(0.0, 1.0);
    final theta = angleAt(t);
    final r = radiusAt(t);
    final center = coordCenter;
    final cosT = math.cos(theta);
    final sinT = math.sin(theta);
    final base = Offset(center.dx + r * cosT, center.dy + r * sinT);

    final drdt = radius.length;
    final dthetadt = sweepRadians;
    final dxdt = drdt * cosT - r * sinT * dthetadt;
    final dydt = drdt * sinT + r * cosT * dthetadt;
    final len = math.sqrt(dxdt * dxdt + dydt * dydt);
    final tangent = len <= 1e-9 ? Offset(-sinT, cosT) : Offset(dxdt / len, dydt / len);
    final normal = Offset(-tangent.dy, tangent.dx);
    return HelixSample(t, theta, r, base, tangent, normal);
  }

  List<Offset> sampleLine({double y = 0.5, double start = 0.0, double end = 1.0, int? count}) {
    final s = start.clamp(0.0, 1.0);
    final e = end.clamp(0.0, 1.0);
    final samples = count ?? sampleCount(s, e);
    if (samples <= 1) {
      return [map(s, y), map(e, y)];
    }
    return List.generate(samples, (i) {
      final t = lerpDouble(s, e, i / (samples - 1))!;
      return map(t, y);
    });
  }

  int sampleCount(double start, double end) {
    final spanTurns = ((end - start).abs() * turnCount).clamp(0.0, double.infinity);
    return math.max(8, (spanTurns * coord.samplesPerTurn).ceil() + 1);
  }

  Path pathOfLine({double y = 0.5, double start = 0.0, double end = 1.0}) {
    return _pathFromPoints(sampleLine(y: y, start: start, end: end));
  }

  Path bandPath(double y0, double y1, {double start = 0.0, double end = 1.0}) {
    final outer = sampleLine(y: y1, start: start, end: end);
    final inner = sampleLine(y: y0, start: start, end: end).reversed.toList();
    final path = Path();
    final points = [...outer, ...inner];
    if (points.isEmpty) return path;
    path.moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    path.close();
    return path;
  }

  Path _pathFromPoints(List<Offset> points) {
    final path = Path();
    if (points.isEmpty) {
      return path;
    }
    path.moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    return path;
  }

  @override
  List<IndicatorValue> resolveIndicatorValues(IndicatorContext ctx) {
    return [
      IndicatorValue(kind: AxisDim.angle, value: ctx.resolvedNormalized.dx),
      IndicatorValue(kind: AxisDim.radius, value: ctx.resolvedNormalized.dy),
    ];
  }

  @override
  NormalizedOffset? indicatorLocalToNormalized(Offset local) {
    final t = _nearestSampleT(local);
    final sample = sampleAt(t);
    final offset = (local - sample.point).dot(sample.normal);
    final thickness = effectiveThickness;
    final y = thickness <= 0 ? 0.5 : (coord.centerBand ? offset / thickness + 0.5 : offset / thickness);
    final transformed = NormalizedOffset.of(t, y.clamp(0.0, 1.0));
    final axisList = curIndicatorAxisPair;
    if (axisList == null) {
      return transformed;
    }
    return invertCoordTransform(axisList.first, transformed.dx, axisList.second, transformed.dy);
  }

  @override
  Offset indicatorNormalizedToLocal(NormalizedOffset normalized) {
    final axisList = curIndicatorAxisPair;
    if (axisList == null) {
      return map(normalized.dx, normalized.dy);
    }
    return pixelPosOf(axisList.first, normalized.dx, axisList.second, normalized.dy);
  }

  @override
  List<IndicatorItem> buildIndicatorItems(ctx, List<IndicatorValue> values) {
    Normalized? xValue;
    Normalized? yValue;
    var showX = false;
    var showY = false;
    for (final value in values) {
      if (value.kind == AxisDim.angle) {
        xValue = value.value;
        showX = value.visible;
      } else {
        yValue = value.value;
        showY = value.visible;
      }
    }
    if (xValue == null || yValue == null) {
      return const [];
    }
    final sample = sampleAt(xValue);
    final p = map(xValue, yValue);
    final half = effectiveThickness / 2;
    final bandStart = coord.centerBand ? sample.point - sample.normal * half : sample.point;
    final bandEnd = coord.centerBand
        ? sample.point + sample.normal * half
        : sample.point + sample.normal * effectiveThickness;

    final angleText = formatIndicatorText(IndicatorValue(kind: AxisDim.angle, value: xValue), ctx);
    final bandText = formatIndicatorText(IndicatorValue(kind: AxisDim.radius, value: yValue), ctx);
    final items = <IndicatorItem>[];
    if (showX) {
      items.add(
        IndicatorItem(
          kind: AxisDim.angle,
          visible: true,
          shapes: [
            StyledShape(
              shape: PathsShape.fromVertex(sampleLine(y: yValue), dash: ctx.config.dash),
              style: ctx.config.style,
            ),
          ],
          labels: angleText == null
              ? const []
              : [
                  buildIndicatorText(
                    angleText,
                    p,
                    ctx.config.label,
                    labelAlign: ctx.config.labelAlign,
                    autoAlign: Alignment(-sample.normal.dx, -sample.normal.dy),
                  ),
                ],
        ),
      );
    }
    if (showY) {
      items.add(
        IndicatorItem(
          kind: AxisDim.radius,
          visible: true,
          shapes: [
            StyledShape(
              shape: LineShape(bandStart, bandEnd, dash: ctx.config.dash),
              style: ctx.config.style,
            ),
          ],
          labels: bandText == null
              ? const []
              : [
                  buildIndicatorText(
                    bandText,
                    bandEnd,
                    ctx.config.label,
                    labelAlign: ctx.config.labelAlign,
                    autoAlign: Alignment(-sample.normal.dx, -sample.normal.dy),
                  ),
                ],
        ),
      );
    }
    return items;
  }

  double _nearestSampleT(Offset point) {
    final count = sampleCount(0, 1);
    var bestT = 0.0;
    var bestDistance = double.infinity;
    for (var i = 0; i < count; i++) {
      final t = count <= 1 ? 0.0 : i / (count - 1);
      final distance = (sampleAt(t).point - point).distanceSquared;
      if (distance < bestDistance) {
        bestDistance = distance;
        bestT = t;
      }
    }
    return bestT;
  }
}
