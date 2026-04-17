import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:graviz/graviz.dart';

final _windSpeedDims = [
  Dim.of('speed', isNumType: true),
  Dim.of('windSpeed', isNumType: true),
  Dim.of('wind_speed', isNumType: true),
];

class WindArrowShapeSpec extends ShapeSpec {
  final bool showShaft;
  final Num startPadding;
  final Num endPadding;
  final WindArrowHeadStyle headStyle;
  final Num headLength;
  final Num headWidth;
  final WindArrowMarkerStyle startMarkerStyle;
  final WindArrowMarkerStyle endMarkerStyle;
  final Num markerSize;
  final List<WindBarb>? barbs;

  WindArrowShapeSpec({
    this.showShaft = true,
    this.startPadding = Num.zero,
    this.endPadding = Num.zero,
    this.headStyle = WindArrowHeadStyle.open,
    this.headLength = const Num.percent(0.28),
    this.headWidth = const Num.percent(0.31),
    this.startMarkerStyle = WindArrowMarkerStyle.none,
    this.endMarkerStyle = WindArrowMarkerStyle.none,
    this.markerSize = const Num.percent(0.12),
    this.barbs,
  }) : super('windArrow');

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) async {
    final rect = desc.boundary.asRect;
    final rotate = (desc.datum?.rowDimData(Dim.rotate) as num?)?.toDouble() ?? 0;
    final speed = _pickWindSpeed(desc.datum);
    return WindArrowShape(
      center: rect.center,
      length: rect.shortestSide,
      angle: Angle.degrees(rotate),
      windSpeed: speed,
      dash: desc.dash,
      showShaft: showShaft,
      startPadding: startPadding,
      endPadding: endPadding,
      headStyle: headStyle,
      headLength: headLength,
      headWidth: headWidth,
      startMarkerStyle: startMarkerStyle,
      endMarkerStyle: endMarkerStyle,
      markerSize: markerSize,
      barbs: barbs,
    );
  }
}

FutureOr<Shape?> windArrowShape(MarkView view, ShapeSpec type, ShapeDesc desc) {
  final rect = desc.boundary.asRect;
  final rotate = (desc.datum?.rowDimData(Dim.rotate) as num?)?.toDouble() ?? 0;
  final speed = _pickWindSpeed(desc.datum);
  return WindArrowShape(
    center: rect.center,
    length: rect.shortestSide,
    angle: Angle.degrees(rotate),
    windSpeed: speed,
    dash: desc.dash,
  );
}

double? _pickWindSpeed(Datum? datum) {
  if (datum == null) {
    return null;
  }
  for (final dim in _windSpeedDims) {
    final value = datum.rowDimData(dim);
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      final parsed = double.tryParse(value);
      if (parsed != null) {
        return parsed;
      }
    }
  }
  return null;
}

/// 箭头头部样式
enum WindArrowHeadStyle { none, open, triangle, diamond, circle, bar }

/// 起点或终点的附加标记样式
enum WindArrowMarkerStyle { none, circle, square, diamond, cross, bar }

/// 风羽类型，约定 half/full/flag 分别表达 5/10/50 的风速单位
enum WindBarbKind { half, full, flag }

/// 风羽绘制在箭杆的哪一侧
enum WindBarbSide { left, right, both }

final class WindBarb {
  final WindBarbKind kind;
  final Num position;
  final Num length;
  final Num flagWidth;
  final Angle angle;
  final WindBarbSide side;

  const WindBarb({
    this.kind = WindBarbKind.full,
    this.position = const Num.percent(0.75),
    this.length = const Num.percent(0.28),
    this.flagWidth = const Num.percent(0.08),
    this.angle = const Angle.radians(math.pi / 3),
    this.side = WindBarbSide.left,
  });

  const WindBarb.half({
    this.position = const Num.percent(0.75),
    this.length = const Num.percent(0.28),
    this.flagWidth = const Num.percent(0.08),
    this.angle = const Angle.radians(math.pi / 3),
    this.side = WindBarbSide.left,
  }) : kind = WindBarbKind.half;

  const WindBarb.full({
    this.position = const Num.percent(0.75),
    this.length = const Num.percent(0.28),
    this.flagWidth = const Num.percent(0.08),
    this.angle = const Angle.radians(math.pi / 3),
    this.side = WindBarbSide.left,
  }) : kind = WindBarbKind.full;

  const WindBarb.flag({
    this.position = const Num.percent(0.75),
    this.length = const Num.percent(0.28),
    this.flagWidth = const Num.percent(0.08),
    this.angle = const Angle.radians(math.pi / 3),
    this.side = WindBarbSide.left,
  }) : kind = WindBarbKind.flag;

  /// 按常见气象风羽规则把风速拆成旗帜、长羽和短羽
  static List<WindBarb> standard(
    double speed, {
    double startPosition = 0.82,
    double spacing = 0.12,
    Num length = const Num.percent(0.28),
    Num flagWidth = const Num.percent(0.08),
    Angle angle = const Angle.radians(math.pi / 3),
    WindBarbSide side = WindBarbSide.left,
  }) {
    if (!speed.isFinite || speed.abs() < 2.5) {
      return const [];
    }
    var value = ((speed.abs() + 2.5) ~/ 5) * 5;
    var cursor = startPosition;
    final result = <WindBarb>[];

    void add(WindBarbKind kind) {
      final position = cursor.clamp(0.04, 0.96).toDouble();
      result.add(
        WindBarb(
          kind: kind,
          position: Num.percent(position),
          length: length,
          flagWidth: flagWidth,
          angle: angle,
          side: side,
        ),
      );
      cursor -= spacing;
    }

    while (value >= 50) {
      add(WindBarbKind.flag);
      value -= 50;
    }
    while (value >= 10) {
      add(WindBarbKind.full);
      value -= 10;
    }
    if (value >= 5) {
      add(WindBarbKind.half);
    }
    return List.unmodifiable(result);
  }
}

class WindArrowShape extends BaseShape {
  final Offset center;
  final double length;
  final Angle angle;
  final bool showShaft;
  final Num startPadding;
  final Num endPadding;
  final WindArrowHeadStyle headStyle;
  final Num headLength;
  final Num headWidth;
  final WindArrowMarkerStyle startMarkerStyle;
  final WindArrowMarkerStyle endMarkerStyle;
  final Num markerSize;
  final List<WindBarb> barbs;

  late final _pathData = _buildPathData();

  WindArrowShape({
    super.dash,
    required this.center,
    required this.length,
    required this.angle,
    this.showShaft = true,
    this.startPadding = Num.zero,
    this.endPadding = Num.zero,
    this.headStyle = WindArrowHeadStyle.open,
    this.headLength = const Num.percent(0.28),
    this.headWidth = const Num.percent(0.31),
    this.startMarkerStyle = WindArrowMarkerStyle.none,
    this.endMarkerStyle = WindArrowMarkerStyle.none,
    this.markerSize = const Num.percent(0.12),
    List<WindBarb>? barbs,
    double? windSpeed,
  }) : barbs = List.unmodifiable(barbs ?? (windSpeed == null ? const [] : WindBarb.standard(windSpeed)));

  factory WindArrowShape.fromEndpoints({
    required Offset start,
    required Offset end,
    List<double> dash = const [],
    bool showShaft = true,
    Num startPadding = Num.zero,
    Num endPadding = Num.zero,
    WindArrowHeadStyle headStyle = WindArrowHeadStyle.open,
    Num headLength = const Num.percent(0.28),
    Num headWidth = const Num.percent(0.31),
    WindArrowMarkerStyle startMarkerStyle = WindArrowMarkerStyle.none,
    WindArrowMarkerStyle endMarkerStyle = WindArrowMarkerStyle.none,
    Num markerSize = const Num.percent(0.12),
    List<WindBarb>? barbs,
    double? windSpeed,
  }) {
    final vector = end - start;
    return WindArrowShape(
      center: (start + end) / 2,
      length: vector.distance,
      angle: Angle.radians(math.atan2(-vector.dy, vector.dx)),
      dash: dash,
      showShaft: showShaft,
      startPadding: startPadding,
      endPadding: endPadding,
      headStyle: headStyle,
      headLength: headLength,
      headWidth: headWidth,
      startMarkerStyle: startMarkerStyle,
      endMarkerStyle: endMarkerStyle,
      markerSize: markerSize,
      barbs: barbs,
      windSpeed: windSpeed,
    );
  }

  double get drawableLength => length.isFinite ? length.abs() : 0;

  Offset get direction {
    if (!angle.radians.isFinite) {
      return const Offset(1, 0);
    }
    return Offset(math.cos(angle.radians), -math.sin(angle.radians));
  }

  Offset get normal {
    final d = direction;
    return Offset(-d.dy, d.dx);
  }

  Offset get tail => center - direction * drawableLength * 0.5;

  Offset get head => center + direction * drawableLength * 0.5;

  Offset get shaftStart => _resolveAxis().start;

  Offset get shaftEnd => _resolveAxis().end;

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (_pathData.isEmpty || !boundary.contains(point, accuracy: accuracy)) {
      return false;
    }
    if (_pathData.path.contains(point)) {
      return true;
    }
    for (final curve in segments) {
      if (curve == null) {
        continue;
      }
      if (curve.contains(point, epsilon: accuracy)) {
        return true;
      }
    }
    return false;
  }

  @override
  bool get isClosedShape => false;

  @override
  bool get isSimpleShape => false;

  @override
  List<Curve?> onBuildSegments() {
    return _pathData.curves;
  }

  @override
  Boundary onBoundary() {
    if (_pathData.isEmpty) {
      return Boundary.zero;
    }
    return RectBoundary.fromRect(_pathData.bounds);
  }

  @override
  Path? getPath() => _pathData.isEmpty ? null : _pathData.path;

  @override
  bool hasSameMorphGeometry(Shape end) =>
      end is WindArrowShape &&
      runtimeType == WindArrowShape &&
      end.runtimeType == WindArrowShape &&
      center == end.center &&
      length == end.length &&
      angle == end.angle &&
      _canLerpAsWindArrow(end) &&
      listEquals(dash, end.dash);

  @override
  Path? Function(double) prepareLerp(covariant WindArrowShape end) {
    if (runtimeType != WindArrowShape || end.runtimeType != WindArrowShape) {
      return super.prepareLerp(end);
    }
    if (!_canLerpAsWindArrow(end)) {
      final morph = preparePathMorph(end);
      return (t) => morph?.lerp(t);
    }
    if (length != end.length || !angle.radians.isFinite || !end.angle.radians.isFinite) {
      return super.prepareLerp(end);
    }
    final path = getPath();
    if (path == null) {
      return (_) => null;
    }
    // 长度和装饰固定时只需变换原路径，无需每帧重建箭头和风羽曲线
    final matrix = Float64List(16)
      ..[10] = 1
      ..[15] = 1;
    return (t) {
      final delta = -(end.angle.radians - angle.radians) * t;
      final cosine = math.cos(delta);
      final sine = math.sin(delta);
      matrix[0] = matrix[5] = cosine;
      matrix[1] = sine;
      matrix[4] = -sine;
      matrix[12] = lerpDouble(center.dx, end.center.dx, t)! - cosine * center.dx + sine * center.dy;
      matrix[13] = lerpDouble(center.dy, end.center.dy, t)! - sine * center.dx - cosine * center.dy;
      return path.transform(matrix);
    };
  }

  @override
  Path? lerp(covariant WindArrowShape end, double t) {
    if (!_canLerpAsWindArrow(end)) {
      return super.lerp(end, t);
    }
    return WindArrowShape(
      center: Offset.lerp(center, end.center, t)!,
      length: lerpDouble(length, end.length, t)!,
      angle: Angle.radians(lerpDouble(angle.radians, end.angle.radians, t)!),
      dash: dash,
      showShaft: showShaft,
      startPadding: startPadding,
      endPadding: endPadding,
      headStyle: headStyle,
      headLength: headLength,
      headWidth: headWidth,
      startMarkerStyle: startMarkerStyle,
      endMarkerStyle: endMarkerStyle,
      markerSize: markerSize,
      barbs: barbs,
    ).getPath();
  }

  @override
  void onDrawArea(Canvas2 canvas, Paint paint) {}

  @override
  void onDrawStroke(Canvas2 canvas, Paint paint) {
    final path = getPath();
    if (path == null) {
      return;
    }
    canvas.drawPath(path, paint);
  }

  bool _canLerpAsWindArrow(WindArrowShape end) {
    return showShaft == end.showShaft &&
        startPadding == end.startPadding &&
        endPadding == end.endPadding &&
        headStyle == end.headStyle &&
        headLength == end.headLength &&
        headWidth == end.headWidth &&
        startMarkerStyle == end.startMarkerStyle &&
        endMarkerStyle == end.endMarkerStyle &&
        markerSize == end.markerSize &&
        _sameBarbs(end.barbs);
  }

  bool _sameBarbs(List<WindBarb> other) {
    if (barbs.length != other.length) {
      return false;
    }
    for (var i = 0; i < barbs.length; i++) {
      final a = barbs[i];
      final b = other[i];
      if (a.kind != b.kind ||
          a.position != b.position ||
          a.length != b.length ||
          a.flagWidth != b.flagWidth ||
          a.angle != b.angle ||
          a.side != b.side) {
        return false;
      }
    }
    return true;
  }

  _WindArrowAxis _resolveAxis() {
    final len = drawableLength;
    if (len <= kAccuracy) {
      return _WindArrowAxis(center, center, 0);
    }
    final d = direction;
    final rawStart = center - d * len * 0.5;
    final rawEnd = center + d * len * 0.5;
    final startInset = startPadding.resolve(len).clamp(0.0, len).toDouble();
    final endInset = endPadding.resolve(len).clamp(0.0, len - startInset).toDouble();
    final start = rawStart + d * startInset;
    final end = rawEnd - d * endInset;
    return _WindArrowAxis(start, end, (end - start).distance);
  }

  _WindArrowPathData _buildPathData() {
    if (!center.isFinite || drawableLength <= kAccuracy || !angle.radians.isFinite) {
      return _WindArrowPathData.empty;
    }

    final path = Path();
    final curves = <Curve>[];
    final axis = _resolveAxis();
    if (axis.length <= kAccuracy) {
      return _WindArrowPathData.empty;
    }

    if (showShaft) {
      _appendLine(path, curves, axis.start, axis.end);
    }
    _appendHead(path, curves, axis.end);
    _appendBarbs(path, curves, axis);
    _appendMarker(path, curves, axis.start, startMarkerStyle);
    _appendMarker(path, curves, axis.end, endMarkerStyle);

    if (curves.isEmpty) {
      return _WindArrowPathData.empty;
    }
    return _WindArrowPathData(path, curves, path.getBounds());
  }

  void _appendHead(Path path, List<Curve> curves, Offset tip) {
    if (headStyle == WindArrowHeadStyle.none) {
      return;
    }
    final len = drawableLength;
    final d = direction;
    final n = normal;
    final hLen = headLength.resolve(len).clamp(0.0, len).toDouble();
    final hWidth = headWidth.resolve(len).clamp(0.0, len * 2).toDouble();
    if (hLen <= kAccuracy && hWidth <= kAccuracy) {
      return;
    }

    final halfWidth = hWidth * 0.5;
    final base = tip - d * hLen;
    final left = base - n * halfWidth;
    final right = base + n * halfWidth;

    switch (headStyle) {
      case WindArrowHeadStyle.none:
        return;
      case WindArrowHeadStyle.open:
        _appendPolyline(path, curves, [left, tip, right]);
      case WindArrowHeadStyle.triangle:
        _appendPolygon(path, curves, [tip, left, right]);
      case WindArrowHeadStyle.diamond:
        final middle = tip - d * hLen * 0.5;
        final back = tip - d * hLen;
        _appendPolygon(path, curves, [tip, middle - n * halfWidth, back, middle + n * halfWidth]);
      case WindArrowHeadStyle.circle:
        final radius = math.max(hWidth, hLen) * 0.5;
        if (radius > kAccuracy) {
          path.addOval(Rect.fromCircle(center: tip, radius: radius));
          curves.addAll(CurveUtil.ofCircle(tip, radius));
        }
      case WindArrowHeadStyle.bar:
        _appendLine(path, curves, tip - n * halfWidth, tip + n * halfWidth);
    }
  }

  void _appendBarbs(Path path, List<Curve> curves, _WindArrowAxis axis) {
    if (barbs.isEmpty) {
      return;
    }
    final d = direction;
    final n = normal;
    for (final barb in barbs) {
      final rootDistance = barb.position.resolve(axis.length).clamp(0.0, axis.length).toDouble();
      final root = axis.start + d * rootDistance;
      final rawLength = barb.length.resolve(drawableLength).clamp(0.0, drawableLength).toDouble();
      if (rawLength <= kAccuracy) {
        continue;
      }
      final angle = barb.angle.radians.abs().clamp(0.0, math.pi).toDouble();
      for (final sideSign in _sideSigns(barb.side)) {
        final side = n * sideSign;
        final barbLength = barb.kind == WindBarbKind.half ? rawLength * 0.6 : rawLength;
        final outer = root - d * barbLength * math.cos(angle) + side * barbLength * math.sin(angle);
        switch (barb.kind) {
          case WindBarbKind.half:
          case WindBarbKind.full:
            _appendLine(path, curves, root, outer);
          case WindBarbKind.flag:
            final width = barb.flagWidth.resolve(axis.length).clamp(0.0, axis.length).toDouble();
            if (width <= kAccuracy) {
              _appendLine(path, curves, root, outer);
            } else {
              _appendPolygon(path, curves, [root, outer, root - d * width]);
            }
        }
      }
    }
  }

  Iterable<double> _sideSigns(WindBarbSide side) sync* {
    switch (side) {
      case WindBarbSide.left:
        yield -1;
      case WindBarbSide.right:
        yield 1;
      case WindBarbSide.both:
        yield -1;
        yield 1;
    }
  }

  void _appendMarker(Path path, List<Curve> curves, Offset point, WindArrowMarkerStyle style) {
    if (style == WindArrowMarkerStyle.none) {
      return;
    }
    final size = markerSize.resolve(drawableLength).clamp(0.0, drawableLength).toDouble();
    if (size <= kAccuracy) {
      return;
    }
    final radius = size * 0.5;
    final d = direction;
    final n = normal;

    switch (style) {
      case WindArrowMarkerStyle.none:
        return;
      case WindArrowMarkerStyle.circle:
        path.addOval(Rect.fromCircle(center: point, radius: radius));
        curves.addAll(CurveUtil.ofCircle(point, radius));
      case WindArrowMarkerStyle.square:
        _appendPolygon(path, curves, [
          point - d * radius - n * radius,
          point + d * radius - n * radius,
          point + d * radius + n * radius,
          point - d * radius + n * radius,
        ]);
      case WindArrowMarkerStyle.diamond:
        _appendPolygon(path, curves, [point - d * radius, point - n * radius, point + d * radius, point + n * radius]);
      case WindArrowMarkerStyle.cross:
        _appendLine(path, curves, point - d * radius - n * radius, point + d * radius + n * radius);
        _appendLine(path, curves, point + d * radius - n * radius, point - d * radius + n * radius);
      case WindArrowMarkerStyle.bar:
        _appendLine(path, curves, point - n * radius, point + n * radius);
    }
  }

  void _appendLine(Path path, List<Curve> curves, Offset start, Offset end) {
    if ((end - start).distance <= kAccuracy) {
      return;
    }
    path.moveTo2(start);
    path.lineTo2(end);
    curves.add(CurveUtil.ofLine(start, end));
  }

  void _appendPolyline(Path path, List<Curve> curves, List<Offset> points) {
    if (points.length < 2) {
      return;
    }
    path.moveTo2(points.first);
    for (var i = 1; i < points.length; i++) {
      final start = points[i - 1];
      final end = points[i];
      if ((end - start).distance <= kAccuracy) {
        continue;
      }
      path.lineTo2(end);
      curves.add(CurveUtil.ofLine(start, end));
    }
  }

  void _appendPolygon(Path path, List<Curve> curves, List<Offset> points) {
    if (points.length < 3) {
      return;
    }
    _appendPolyline(path, curves, points);
    final start = points.last;
    final end = points.first;
    if ((end - start).distance > kAccuracy) {
      path.lineTo2(end);
      curves.add(CurveUtil.ofLine(start, end));
    }
    path.close();
  }
}

final class _WindArrowAxis {
  final Offset start;
  final Offset end;
  final double length;

  const _WindArrowAxis(this.start, this.end, this.length);
}

final class _WindArrowPathData {
  static final empty = _WindArrowPathData(Path(), const [], Rect.zero);

  final Path path;
  final List<Curve> curves;
  final Rect bounds;

  const _WindArrowPathData(this.path, this.curves, this.bounds);

  bool get isEmpty => curves.isEmpty;
}
