import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:graviz/graviz.dart';

class PositionShapeSpec extends ShapeSpec {
  const PositionShapeSpec() : super('position');

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) {
    final rect = desc.boundary.asRect;
    final c = rect.center;
    return PositionShape(x: c.dx, y: c.dy, width: rect.width, height: rect.height, dash: desc.dash);
  }
}

class PositionShape extends BaseShape {
  static const double _svgWidth = 1024.0;
  static const double _svgHeight = 1024.0;
  static const double _segmentSampleStep = 4.0;
  static final Path _svgPath = _buildSvgPath();

  final double x;
  final double y;
  final double width;
  final double height;

  late final Rect _layoutRect = Rect.fromLTWH(x, y, width, height);
  late final Path _path = _buildScaledPath();
  late final Rect _bounds = _path.getBounds();

  PositionShape({super.dash, required this.x, required this.y, required this.width, required this.height});

  @override
  Path? lerp(covariant PositionShape end, double t) {
    return _scaledPath(
      lerpDouble(x, end.x, t)!,
      lerpDouble(y, end.y, t)!,
      lerpDouble(width, end.width, t)!,
      lerpDouble(height, end.height, t)!,
    );
  }

  @override
  bool hasSameMorphGeometry(Shape end) =>
      end is PositionShape &&
      runtimeType == PositionShape &&
      end.runtimeType == PositionShape &&
      x == end.x &&
      y == end.y &&
      width == end.width &&
      height == end.height &&
      listEquals(dash, end.dash);

  @override
  Path getPath() => _path;

  static Path _buildSvgPath() {
    final path = Path()..fillType = PathFillType.evenOdd;

    path.moveTo(210.307143, 724.056458);
    path.arcToPoint(
      const Offset(210.307143, 124.254706),
      radius: const Radius.elliptical(422.3956, 422.3956),
      rotation: 0,
      largeArc: false,
      clockwise: true,
    );
    path.cubicTo(376.918741, -41.418235, 647.08126, -41.418235, 813.692857, 124.254706);
    path.arcToPoint(
      const Offset(813.692857, 724.099124),
      radius: const Radius.elliptical(422.3956, 422.3956),
      rotation: 0,
      largeArc: false,
      clockwise: true,
    );
    path.lineTo(512, 1024);
    path.relativeLineTo(-301.692857, -299.943542);
    path.close();

    path.moveTo(512, 554.671556);
    path.arcToPoint(
      const Offset(512, 298.674222),
      radius: const Radius.elliptical(127.998667, 127.998667),
      rotation: 0,
      largeArc: true,
      clockwise: false,
    );
    path.arcToPoint(
      const Offset(512, 554.671556),
      radius: const Radius.elliptical(127.998667, 127.998667),
      rotation: 0,
      largeArc: false,
      clockwise: false,
    );
    path.close();
    return path;
  }

  Path _buildScaledPath() => _scaledPath(x, y, width, height);

  static Path _scaledPath(double x, double y, double width, double height) {
    if (!x.isFinite || !y.isFinite || !width.isFinite || !height.isFinite || width <= 0 || height <= 0) {
      return Path();
    }

    // 按比例缩放并完整显示在给定区域内（contain），保持不拉伸。
    final scale = math.min(width / _svgWidth, height / _svgHeight);
    if (!scale.isFinite || scale <= 0) {
      return Path();
    }
    final drawWidth = _svgWidth * scale;
    final drawHeight = _svgHeight * scale;
    final dx = x + (width - drawWidth) / 2;
    final dy = y + (height - drawHeight) / 2;

    final matrix = Float64List.fromList([scale, 0, 0, 0, 0, scale, 0, 0, 0, 0, 1, 0, dx, dy, 0, 1]);
    return _svgPath.transform(matrix);
  }

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (!_layoutRect.contains(point) || _bounds.isEmpty || !_bounds.contains(point)) {
      return false;
    }
    return _path.contains(point);
  }

  @override
  bool get isClosedShape => true;

  @override
  bool get isSimpleShape => true;

  @override
  List<Curve?> onBuildSegments() {
    if (_bounds.isEmpty) {
      return const [];
    }
    final result = <Curve?>[];
    for (final metric in _path.computeMetrics()) {
      if (metric.length <= 0) {
        continue;
      }
      final steps = math.max(1, (metric.length / _segmentSampleStep).ceil());
      final firstTangent = metric.getTangentForOffset(0);
      if (firstTangent == null) {
        continue;
      }
      if (result.isNotEmpty) {
        result.add(null);
      }
      var prev = firstTangent.position;
      for (int i = 1; i <= steps; i++) {
        final tangent = metric.getTangentForOffset(metric.length * i / steps);
        if (tangent == null) {
          continue;
        }
        final cur = tangent.position;
        if ((cur - prev).distanceSquared <= 1e-9) {
          prev = cur;
          continue;
        }
        result.add(CurveUtil.ofLine(prev, cur));
        prev = cur;
      }
    }
    return result;
  }

  @override
  void onDrawArea(Canvas2 canvas, Paint paint) {
    if (_bounds.isEmpty) {
      return;
    }
    canvas.drawPath(_path, paint);
  }

  @override
  void onDrawStroke(Canvas2 canvas, Paint paint) {
    if (_bounds.isEmpty) {
      return;
    }
    canvas.drawPath(_path, paint);
  }

  @override
  Boundary onBoundary() {
    if (_bounds.isEmpty) {
      return Boundary.zero;
    }
    return RectBoundary.fromRect(_bounds);
  }
}
