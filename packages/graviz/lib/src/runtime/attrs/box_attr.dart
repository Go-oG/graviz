import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class BoxLayoutAttr extends LayoutAttr {
  static const double _outlierRadius = 2.5;

  final BoxType boxType;

  List<Normalized> xList = [];

  List<Normalized> yList = [];

  BoxLayoutAttr(this.boxType);

  @override
  FutureOr<Shape> toShape(view, element, shapeType, lineStyle, dash) {
    final coord = view.coord;
    final xe = view.xBinding;
    final ye = view.yBinding;
    if (xe == null || ye == null) {
      return EmptyShape();
    }

    final spec = _buildSpec();
    if (spec == null) {
      return EmptyShape();
    }

    if (coord is BasicPolarView) {
      return _toShapeForPolar(coord, xe, ye, spec);
    }
    return _toShapeForLinear(coord, xe, ye, spec);
  }

  _BoxSpec? _buildSpec() {
    final needMainCount = boxType.minCount;
    final xIsMain = xList.length >= needMainCount;
    final yIsMain = yList.length >= needMainCount;

    if (xIsMain == yIsMain) {
      return null;
    }

    final rawMain = xIsMain ? xList : yList;
    final rawCross = xIsMain ? yList : xList;
    if (rawCross.length < 2) {
      return null;
    }

    final mainCount = min(needMainCount, rawMain.length);
    final mainValues = rawMain.take(mainCount).toList();
    final outliers = boxType == BoxType.boxplot
        ? rawMain.skip(needMainCount).where((e) => e.isFinite).toList()
        : const <Normalized>[];
    final crossValues = normalizedExtent(rawCross.first, rawCross.last);

    return _BoxSpec(
      mainAxis: xIsMain ? AxisDim.x : AxisDim.y,
      mainValues: mainValues,
      outliers: outliers,
      crossValues: crossValues,
      crossCenter: Normalized((crossValues.first.value + crossValues.last.value) / 2),
    );
  }

  Shape _toShapeForLinear(CoordView coord, ScaleBinding xe, ScaleBinding ye, _BoxSpec spec) {
    final strokePath = Path();
    final fillPath = Path();
    final outlierPoints = <Offset>[];

    Offset point(Normalized main, Normalized cross) {
      if (spec.mainAxis == AxisDim.x) {
        return coord.pixelPosOf(xe, main, ye, cross);
      }
      return coord.pixelPosOf(xe, cross, ye, main);
    }

    if (boxType == BoxType.boxplot) {
      _buildLinearBoxPlot(strokePath, fillPath, spec, point, outlierPoints);
    } else {
      _buildLinearCandlestick(strokePath, fillPath, spec, point);
    }
    return LinearBoxShape(strokePath: strokePath, fillPath: fillPath, outlierPoints: outlierPoints);
  }

  void _buildLinearBoxPlot(
    Path strokePath,
    Path fillPath,
    _BoxSpec spec,
    Offset Function(Normalized main, Normalized cross) point,
    List<Offset> outlierPoints,
  ) {
    final values = spec.mainValues;
    final c0 = spec.crossValues.first;
    final c1 = spec.crossValues.last;
    final cc = spec.crossCenter;

    final p0 = point(values[1], c0);
    final p1 = point(values[1], c1);
    final p2 = point(values[3], c1);
    final p3 = point(values[3], c0);

    _line(strokePath, point(values[0], c0), point(values[0], c1));
    _line(strokePath, point(values[0], cc), point(values[1], cc));
    _box(strokePath, p0, p1, p2, p3);
    _box(fillPath, p0, p1, p2, p3);
    _line(strokePath, point(values[2], c0), point(values[2], c1));
    _line(strokePath, point(values[3], cc), point(values[4], cc));
    _line(strokePath, point(values[4], c0), point(values[4], c1));
    _buildLinearOutliers(strokePath, spec, point, outlierPoints);
  }

  void _buildLinearCandlestick(
    Path strokePath,
    Path fillPath,
    _BoxSpec spec,
    Offset Function(Normalized main, Normalized cross) point,
  ) {
    final values = spec.mainValues;
    final c0 = spec.crossValues.first;
    final c1 = spec.crossValues.last;
    final cc = spec.crossCenter;

    final p0 = point(values[1], c0);
    final p1 = point(values[1], c1);
    final p2 = point(values[2], c1);
    final p3 = point(values[2], c0);

    _line(strokePath, point(values[0], cc), point(values[1], cc));
    _box(strokePath, p0, p1, p2, p3);
    _box(fillPath, p0, p1, p2, p3);
    _line(strokePath, point(values[2], cc), point(values[3], cc));
  }

  Shape _toShapeForPolar(BasicPolarView coord, ScaleBinding xb, ScaleBinding yb, _BoxSpec spec) {
    final path = Path();

    final xValues = xList.map((e) => coord.pixelOf(xb, e)).toList();
    final yValues = yList.map((e) => coord.pixelOf(yb, e)).toList();
    final angleValues = (coord.visualAxisOfBinding(xb) == AxisDim.angle ? xValues : yValues)
        .map((e) => e.asRadians)
        .toList();
    final radiusValues = coord.visualAxisOfBinding(yb) == AxisDim.radius ? yValues : xValues;
    if (angleValues.isEmpty || radiusValues.isEmpty) {
      return EmptyShape();
    }

    if (coord.visualAxisOf(spec.mainAxis) == AxisDim.angle) {
      _buildPolarByAngle(path, coord.coordCenter, angleValues, radiusValues);
    } else {
      _buildPolarByRadius(path, coord.coordCenter, angleValues, radiusValues);
    }
    return PathShape(path, true);
  }

  void _buildPolarByAngle(Path path, Offset center, List<Angle> angleValues, List<double> radiusValues) {
    final angles = angleValues.take(boxType.minCount).toList();
    final radii = doubleExtent(radiusValues.first, radiusValues.last);
    final double radiusCenter = (radii.first + radii.last) / 2;

    if (boxType == BoxType.boxplot) {
      _radialLine(path, center, angles[0], radii);
      _arc(path, center, radiusCenter, angles[0], angles[1]);
      _arcRect(path, center, radii.first, radii.last, angles[1], angles[3]);
      _radialLine(path, center, angles[2], radii);
      _arc(path, center, radiusCenter, angles[3], angles[4]);
      _radialLine(path, center, angles[4], radii);
    } else {
      _arc(path, center, radiusCenter, angles[0], angles[1]);
      _arcRect(path, center, radii.first, radii.last, angles[1], angles[2]);
      _arc(path, center, radiusCenter, angles[2], angles[3]);
    }
  }

  void _buildPolarByRadius(Path path, Offset center, List<Angle> angleValues, List<double> radiusValues) {
    final angles = angleExtent(angleValues.first, angleValues.last);
    final angleCenter = Angle.radians((angles.first.radians + angles.last.radians) / 2);
    final radii = radiusValues.take(boxType.minCount).toList();

    if (boxType == BoxType.boxplot) {
      _arc(path, center, radii[0], angles.first, angles.last);
      _line(path, _circlePoint(center, radii[0], angleCenter), _circlePoint(center, radii[1], angleCenter));
      _arcRect(path, center, radii[1], radii[3], angles.first, angles.last);
      _arc(path, center, radii[2], angles.first, angles.last);
      _line(path, _circlePoint(center, radii[3], angleCenter), _circlePoint(center, radii[4], angleCenter));

      _arc(path, center, radii[4], angles.first, angles.last);
    } else {
      _line(path, _circlePoint(center, radii[0], angleCenter), _circlePoint(center, radii[1], angleCenter));
      _arcRect(path, center, radii[1], radii[2], angles.first, angles.last);
      _line(path, _circlePoint(center, radii[2], angleCenter), _circlePoint(center, radii[3], angleCenter));
    }
  }

  void _line(Path path, Offset start, Offset end) {
    path.moveTo2(start);
    path.lineTo2(end);
  }

  void _box(Path path, Offset p0, Offset p1, Offset p2, Offset p3) {
    path.moveTo2(p0);
    path.lineTo2(p1);
    path.lineTo2(p2);
    path.lineTo2(p3);
    path.close();
  }

  void _buildLinearOutliers(
    Path path,
    _BoxSpec spec,
    Offset Function(Normalized main, Normalized cross) point,
    List<Offset> outlierPoints,
  ) {
    for (final value in spec.outliers) {
      final center = point(value, spec.crossCenter);
      outlierPoints.add(center);
      _cross(path, center, _outlierRadius);
    }
  }

  void _cross(Path path, Offset center, double radius) {
    _line(path, Offset(center.dx - radius, center.dy - radius), Offset(center.dx + radius, center.dy + radius));
    _line(path, Offset(center.dx - radius, center.dy + radius), Offset(center.dx + radius, center.dy - radius));
  }

  void _radialLine(Path path, Offset center, Angle angle, List<double> radii) {
    _line(path, _circlePoint(center, radii.first, angle), _circlePoint(center, radii.last, angle));
  }

  void _arc(Path path, Offset center, double radius, Angle start, Angle end) {
    final clockwise = end.radians >= start.radians;
    path.moveTo2(_circlePoint(center, radius, start));
    path.arcToPoint(_circlePoint(center, radius, end), radius: Radius.circular(radius.abs()), clockwise: clockwise);
  }

  void _arcRect(Path path, Offset center, double r0, double r1, Angle a0, Angle a1) {
    final radii = doubleExtent(r0, r1);
    final clockwise = a1.radians >= a0.radians;
    path.moveTo2(_circlePoint(center, radii.first, a0));
    path.lineTo2(_circlePoint(center, radii.last, a0));
    path.arcToPoint(
      _circlePoint(center, radii.last, a1),
      radius: Radius.circular(radii.last.abs()),
      clockwise: clockwise,
    );
    path.lineTo2(_circlePoint(center, radii.first, a1));
    path.arcToPoint(
      _circlePoint(center, radii.first, a0),
      radius: Radius.circular(radii.first.abs()),
      clockwise: !clockwise,
    );
    path.close();
  }

  Offset _circlePoint(Offset center, double radius, Angle angle) {
    return CoordUtil.circlePoint(radius, angle, center: center);
  }
}

final class LinearBoxShape extends Shape with ShapeMixin {
  @override
  Path? Function(double) prepareLerp(covariant LinearBoxShape end) {
    final morph = preparePathMorph(end);
    return (t) => morph?.lerp(t);
  }

  @override
  Rect? morphBoundsTo(Shape end) => end is LinearBoxShape ? boundary.asRect.expandToInclude(end.boundary.asRect) : null;

  @override
  bool hasSameMorphGeometry(Shape end) =>
      end is LinearBoxShape && identical(strokePath, end.strokePath) && identical(fillPath, end.fillPath);

  final Path strokePath;
  final Path fillPath;
  final List<Offset> outlierPoints;

  LinearBoxShape({required this.strokePath, required this.fillPath, this.outlierPoints = const []});

  @override
  Path getPath() => strokePath;

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (!boundary.contains(point, accuracy: accuracy)) {
      return false;
    }
    if (fillPath.contains(point)) {
      return true;
    }
    for (final center in outlierPoints) {
      if ((point - center).distance <= BoxLayoutAttr._outlierRadius + accuracy) {
        return true;
      }
    }
    return false;
  }

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    if (style.canDrawArea) {
      canvas.drawPath(fillPath, getFillPaint(style));
    }
    if (style.canDrawStroke) {
      canvas.drawPath(strokePath, getStrokePaint(style));
    }
  }

  @override
  Boundary onBoundary() {
    var rect = strokePath.getBounds();
    for (final center in outlierPoints) {
      rect = rect.expandToInclude(Rect.fromCircle(center: center, radius: BoxLayoutAttr._outlierRadius));
    }
    return RectBoundary.fromRect(rect);
  }

  @override
  List<Curve> onBuildSegments() => const [];
}

final class _BoxSpec {
  final AxisDim mainAxis;
  final List<Normalized> mainValues;
  final List<Normalized> outliers;
  final List<Normalized> crossValues;
  final Normalized crossCenter;

  const _BoxSpec({
    required this.mainAxis,
    required this.mainValues,
    required this.outliers,
    required this.crossValues,
    required this.crossCenter,
  });
}
