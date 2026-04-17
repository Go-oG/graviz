import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class PrismShapeSpec extends ShapeSpec {
  const PrismShapeSpec() : super('prism');

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) {
    final box = desc.boundary.asRect;
    return PrismShape(center: desc.boundary.boxCenter, width: box.width, height: box.height, dash: desc.dash);
  }
}

///棱形
class PrismShape extends VertexShape {
  Offset center;
  double width;
  double height;

  PrismShape({required this.center, required this.width, required this.height, super.dash});

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    final dx = (point.dx - center.dx).abs();
    final dy = (point.dy - center.dy).abs();
    return (dx / (width / 2) + dy / (height / 2)) <= 1 + accuracy;
  }

  @override
  Boundary onBoundary() => RectBoundary.fromCenter(center: center, width: width, height: height);

  @override
  List<Offset> onBuildVertex() {
    final l = Offset(center.dx - width / 2, center.dy);
    final t = Offset(center.dx, center.dy - height / 2);
    final r = Offset(center.dx + width / 2, center.dy);
    final b = Offset(center.dx, center.dy + height / 2);
    return [l, t, r, b, l];
  }
}
