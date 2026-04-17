import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class NormalizedRectAttr extends LayoutAttr {
  Corner? corner;

  Normalized left = Normalized.zero;
  Normalized top = Normalized.zero;
  Normalized right = Normalized.zero;
  Normalized bottom = Normalized.zero;

  NormalizedRectAttr({
    this.left = Normalized.zero,
    this.top = Normalized.zero,
    this.right = Normalized.zero,
    this.bottom = Normalized.zero,
  });

  @override
  RectBoundary? createBoundary(MarkView view) {
    final coord = view.coord;
    final xBinding = view.xBinding;
    final yBinding = view.yBinding;
    if (xBinding == null || yBinding == null) {
      return null;
    }

    final xRange = coord.resolveNormalizedRange(xBinding, left, right);
    final yRange = coord.resolveNormalizedRange(yBinding, top, bottom);
    final points = [
      coord.pixelPosOf(xBinding, xRange.start, yBinding, yRange.start),
      coord.pixelPosOf(xBinding, xRange.end, yBinding, yRange.start),
      coord.pixelPosOf(xBinding, xRange.end, yBinding, yRange.end),
      coord.pixelPosOf(xBinding, xRange.start, yBinding, yRange.end),
    ];
    return offsetBoundary(RectBoundary.fromRect(BoundsUtil.pointsBounds(points) ?? Rect.zero)) as RectBoundary;
  }

  @override
  FutureOr<Shape> toShape(view, element, shapeType, lineStyle, dash) {
    final boundary = createBoundary(view);
    if (boundary == null) {
      logW("无法获取Encoder xEncoder:${view.xBinding} yEncoder:${view.yBinding}");
      return EmptyShape();
    }
    final shapeCorner = _resolveCorner(shapeType, corner);
    final desc = ShapeDesc(element: element, boundary: boundary, dash: dash, lineStyle: lineStyle, corner: shapeCorner);
    final created = chartFactory.createShape(view, shapeType, desc);
    if (created is Future<Shape?>) {
      return created.then((shape) => shape ?? _fallbackShape(boundary, shapeCorner, dash));
    }
    return created ?? _fallbackShape(boundary, shapeCorner, dash);
  }

  Shape _fallbackShape(Boundary boundary, Corner? shapeCorner, List<double> dash) {
    final rect = boundary.asRect;
    if (shapeCorner == null || shapeCorner.isEmpty) {
      return RectShape.fromRect(rect, dash: dash);
    }
    return RectShape.fromRRect(shapeCorner.toRRect(rect), dash: dash);
  }
}

class NormalizedArcAttr extends LayoutAttr {
  Corner? corner;
  Angle padAngle = Angle.zero;

  Normalized startAngle = Normalized.zero;
  Normalized endAngle = Normalized.zero;
  Normalized innerRadius = Normalized.zero;
  Normalized outerRadius = Normalized.one;

  NormalizedArcAttr({
    this.startAngle = Normalized.zero,
    this.endAngle = Normalized.zero,
    this.innerRadius = Normalized.zero,
    this.outerRadius = Normalized.one,
  });

  Normalized get sweepAngle => endAngle - startAngle;

  @override
  FutureOr<Shape> toShape(view, element, shapeType, lineStyle, dash) {
    final coord = view.coord;
    if (coord is! BasicPolarView) {
      return EmptyShape();
    }
    if (coord is HelixCoordView) {
      return _toHelixShape(coord, dash);
    }

    final angle0 = coord.angleAt(startAngle).radians;
    final angle1 = coord.angleAt(endAngle).radians;
    final radius0 = coord.radius.atT(innerRadius);
    final radius1 = coord.radius.atT(outerRadius);
    final start = min(angle0, angle1).asRadians;
    final end = max(angle0, angle1).asRadians;
    final ir = min(radius0, radius1);
    final or = max(radius0, radius1);
    final shapeCorner = _resolveCorner(shapeType, corner);

    if (coord is PolarCoordView || coord is ThetaCoordView) {
      return ArcShape(
        startAngle: start,
        sweepAngle: end - start,
        innerRadius: ir,
        outRadius: or,
        center: coord.coordCenter,
        padRadius: coord.radius.outer,
        dash: dash,
        cornerRadius: shapeCorner?.maxCorner ?? 0,
        padAngle: padAngle,
      );
    }

    final points = [
      CoordUtil.circlePoint(ir, start, center: coord.coordCenter),
      CoordUtil.circlePoint(ir, end, center: coord.coordCenter),
      CoordUtil.circlePoint(or, end, center: coord.coordCenter),
      CoordUtil.circlePoint(or, start, center: coord.coordCenter),
    ];
    return PolygonShape([...points, points.first], dash: dash);
  }

  Shape _toHelixShape(HelixCoordView coord, List<double> dash) {
    final start = min(startAngle.value, endAngle.value);
    final end = max(startAngle.value, endAngle.value);
    final inner = min(innerRadius.value, outerRadius.value);
    final outer = max(innerRadius.value, outerRadius.value);
    return PathShape(coord.bandPath(inner, outer, start: start, end: end), true)..dash = dash;
  }
}

Corner? _resolveCorner(ShapeSpec shapeType, Corner? corner) {
  if (shapeType is RectShapeSpec) {
    return shapeType.corner ?? corner;
  }
  return corner;
}
