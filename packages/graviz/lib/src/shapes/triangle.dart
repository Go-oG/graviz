import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class TriangleShapeSpec extends ShapeSpec {
  const TriangleShapeSpec() : super('triangle');

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) {
    final box = desc.boundary.asRect;
    return TriangleShape(a: box.topCenter, b: box.bottomRight, c: box.bottomLeft, dash: desc.dash);
  }
}

class TriangleShape extends VertexShape {
  static TriangleShape fromRect(Rect rect, {List<double> dash = const []}) {
    return TriangleShape(a: rect.topCenter, b: rect.bottomRight, c: rect.bottomLeft, dash: dash);
  }

  final Offset a, b, c;

  TriangleShape({required this.a, required this.b, required this.c, super.dash});

  double get area {
    return 0.5 * ((a.dx * b.dy - b.dx * a.dy) + (b.dx * c.dy - c.dx * b.dy) + (c.dx * a.dy - a.dx * c.dy));
  }

  @override
  List<Offset> onBuildVertex() => [a, b, c, a];
}
