import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class StarShapeSpec extends ShapeSpec {
  final Num or;
  final Num ir;
  final int N;
  final Angle startAngle;

  const StarShapeSpec({this.or = Num.full, this.ir = Num.zero, this.N = 5, this.startAngle = const Angle.degrees(-90)})
    : super('star');

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) {
    final size = desc.boundary.shortSide / 2;
    var irV = ir.resolve(size);
    var orV = or.resolve(size);
    return StarShape(
      center: desc.boundary.boxCenter,
      or: orV,
      ir: irV,
      dash: desc.dash,
      startAngle: startAngle.radians,
    );
  }
}

class StarShape extends VertexShape {
  final Offset center;
  final double or;
  final double ir;
  final int N;
  final double startAngle;

  StarShape({
    required this.center,
    required this.or,
    required this.ir,
    this.N = 5,
    this.startAngle = -pi / 2,
    super.dash,
  });

  @override
  List<Offset> onBuildVertex() {
    final cx = center.dx;
    final cy = center.dy;
    final double start = startAngle;
    final int total = 2 * N;
    final double step = pi / N;

    final vertices = List<Offset>.generate(total, (i) {
      final bool isOuter = i % 2 == 0;
      final double r = isOuter ? or : ir;
      final double angle = start + i * step;
      final double x = cx + cos(angle) * r;
      final double y = cy + sin(angle) * r;
      return Offset(x, y);
    });
    if (vertices.isNotEmpty) {
      vertices.add(vertices.first);
    }
    return vertices;
  }
}
