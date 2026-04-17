import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class PositiveShapeSpec extends ShapeSpec {
  final Num radius;
  final int sideCount;
  final Angle rotate;

  const PositiveShapeSpec({this.radius = Num.full, this.sideCount = 6, this.rotate = Angle.zero}) : super('positive');

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) {
    final size = desc.boundary.asRect.shortestSide / 2;
    final c = desc.boundary.boxCenter;
    var v = radius.resolve(size);
    v = min(v, size);
    return PositiveShape(center: c, radius: v, sideCount: sideCount, dash: desc.dash, rotate: rotate);
  }
}

///正多边形
class PositiveShape extends VertexShape {
  final Offset center;
  final double radius;
  final int sideCount;
  final Angle rotate;

  PositiveShape({
    required this.center,
    required this.radius,
    required this.sideCount,
    this.rotate = Angle.zero,
    super.dash,
  });

  @override
  List<Offset> onBuildVertex() {
    final vertices = <Offset>[];
    final angleStep = (2 * pi / sideCount).asRadians;
    for (int i = 0; i < sideCount; i++) {
      final angle = rotate + angleStep * i;
      final x = center.dx + radius * angle.cos;
      final y = center.dy + radius * angle.sin;
      vertices.add(Offset(x, y));
    }
    vertices.add(vertices.first);
    return vertices;
  }
}
