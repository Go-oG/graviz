import 'dart:async';
import 'dart:ui';

import 'package:dart_graph/dart_graph.dart' as dg;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:graviz/graviz.dart';

class ArcShape extends BaseShape {
  final dg.Arc _arc;
  final double innerRadius;
  final double outRadius;
  final dg.Angle startAngle;
  final dg.Angle sweepAngle;
  final dg.Angle padAngle;
  final double cornerRadius;
  final Offset center;
  final double? padRadius;

  ArcShape({
    this.innerRadius = 0,
    this.outRadius = 0,
    this.startAngle = dg.Angle.zero,
    this.sweepAngle = dg.Angle.zero,
    this.cornerRadius = 0,
    this.padAngle = dg.Angle.zero,
    this.center = Offset.zero,
    this.padRadius,
    super.dash,
  }) : _arc = dg.Arc(
         innerRadius: innerRadius,
         outRadius: outRadius,
         startAngle: startAngle,
         sweepAngle: sweepAngle,
         cornerRadius: cornerRadius,
         padAngle: padAngle,
         center: center,
         padRadius: padRadius,
       );

  @override
  bool hasSameMorphGeometry(Shape end) =>
      end is ArcShape &&
      runtimeType == ArcShape &&
      end.runtimeType == ArcShape &&
      innerRadius == end.innerRadius &&
      outRadius == end.outRadius &&
      startAngle == end.startAngle &&
      sweepAngle == end.sweepAngle &&
      cornerRadius == end.cornerRadius &&
      padAngle == end.padAngle &&
      center == end.center &&
      padRadius == end.padRadius &&
      listEquals(dash, end.dash);

  @override
  Rect? morphBoundsTo(Shape end) {
    if (end is! ArcShape ||
        runtimeType != ArcShape ||
        end.runtimeType != ArcShape ||
        cornerRadius != 0 ||
        end.cornerRadius != 0 ||
        !padAngle.isZero ||
        !end.padAngle.isZero) {
      return null;
    }
    // 直角圆弧控制点最远约为半径的 1.143 倍，预留到 1.15 倍覆盖整段旋转
    final radius = innerRadius.abs() > outRadius.abs() ? innerRadius.abs() : outRadius.abs();
    final endRadius = end.innerRadius.abs() > end.outRadius.abs() ? end.innerRadius.abs() : end.outRadius.abs();
    final bounds = Rect.fromCircle(
      center: center,
      radius: radius * 1.15,
    ).expandToInclude(Rect.fromCircle(center: end.center, radius: endRadius * 1.15));
    return bounds.isFinite ? bounds : null;
  }

  @override
  Path? lerp(covariant ArcShape end, double t) {
    return dg.Arc(
      innerRadius: lerpDouble(innerRadius, end.innerRadius, t)!,
      outRadius: lerpDouble(outRadius, end.outRadius, t)!,
      startAngle: dg.Angle.radians(lerpDouble(startAngle.radians, end.startAngle.radians, t)!),
      sweepAngle: dg.Angle.radians(lerpDouble(sweepAngle.radians, end.sweepAngle.radians, t)!),
      cornerRadius: lerpDouble(cornerRadius, end.cornerRadius, t)!,
      padAngle: dg.Angle.radians(lerpDouble(padAngle.radians, end.padAngle.radians, t)!),
      center: Offset.lerp(center, end.center, t)!,
      padRadius: lerpDouble(padRadius ?? maxRadius, end.padRadius ?? end.maxRadius, t),
    ).path;
  }

  ArcShape copy({
    double? innerRadius,
    double? outRadius,
    dg.Angle? startAngle,
    dg.Angle? sweepAngle,
    double? cornerRadius,
    dg.Angle? padAngle,
    Offset? center,
    double? maxRadius,
  }) {
    return ArcShape(
      innerRadius: innerRadius ?? this.innerRadius,
      outRadius: outRadius ?? this.outRadius,
      startAngle: startAngle ?? this.startAngle,
      sweepAngle: sweepAngle ?? this.sweepAngle,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      padAngle: padAngle ?? this.padAngle,
      center: center ?? this.center,
      padRadius: maxRadius ?? this.maxRadius,
    );
  }

  @override
  bool contains(Offset offset, {double accuracy = 1e-9}) => _arc.containsPoint(offset, epsilon: accuracy);

  double get maxRadius => _arc.padRadius;

  dg.Angle get endAngle => _arc.endAngle;

  @override
  bool get isSimpleShape => false;

  @override
  bool get isClosedShape => true;

  @override
  Boundary onBoundary() {
    return PolarBoundary(
      center: center,
      ir: innerRadius,
      or: outRadius,
      startAngle: startAngle,
      endAngle: endAngle,
      arc: _arc,
    );
  }

  @override
  List<dg.Curve> onBuildSegments() => _arc.curveList;

  @override
  void onDrawArea(Canvas2 canvas, Paint paint) {
    final rect = Rect.fromCircle(center: center, radius: outRadius);
    canvas.drawArc(rect, startAngle.radians, sweepAngle.radians, true, paint);
  }

  @override
  void onDrawStroke(Canvas2 canvas, Paint paint) {
    final rect = Rect.fromCircle(center: center, radius: outRadius);
    canvas.drawArc(rect, startAngle.radians, sweepAngle.radians, true, paint);
  }

  @override
  Path? getPath() => _arc.path;

  @override
  String toString() {
    return 'ArcShape{'
        'innerRadius: $innerRadius,'
        ' outRadius: $outRadius,'
        ' startAngle: $startAngle,'
        ' sweepAngle: $sweepAngle,'
        ' cornerRadius: $cornerRadius,'
        ' center: $center'
        '}';
  }
}

class ArcShapeSpec extends ShapeSpec {
  final Num ir;
  final Num or;
  final dg.Angle startAngle;
  final dg.Angle sweepAngle;
  final dg.Angle padAngle;
  final double cornerRadius;
  final double? padRadius;

  const ArcShapeSpec({
    this.ir = Num.zero,
    this.or = const Num.percent(1),
    this.startAngle = dg.Angle.zero,
    required this.sweepAngle,
    this.padAngle = Angle.zero,
    this.cornerRadius = 0,
    this.padRadius,
  }) : super('arc');

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) {
    final c = desc.boundary.boxCenter;
    final size = desc.boundary.asRect.shortestSide / 2;

    return ArcShape(
      center: c,
      innerRadius: ir.resolve(size),
      outRadius: or.resolve(size),
      startAngle: startAngle,
      sweepAngle: sweepAngle,
      padAngle: padAngle,
      cornerRadius: cornerRadius,
      padRadius: padRadius,
    );
  }
}
