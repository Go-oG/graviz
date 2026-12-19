import 'dart:ui';

class VennPoint {
  double x;
  double y;
  List<int> parentIndex = [];
  double angle = 0;
  bool disjoint = false;

  VennPoint(this.x, this.y);
}

class VennCircle extends VennPoint {
  double radius;
  VennCircle? parent;
  String? setId;

  VennCircle(super.x, super.y, this.radius);

  static VennCircle of({
    required double x,
    required double y,
    required double radius,
  }) {
    return VennCircle(x, y, radius);
  }
}

class VennArc {
  VennCircle circle;
  double width;
  VennPoint p1;
  VennPoint p2;

  VennArc(this.circle, this.width, this.p1, this.p2);
}

final class VennCircleList {
  final List<VennCircle> list = [];

  void add(VennCircle c) => list.add(c);

  Rect bounds = Rect.zero;
  double size = 0;

  VennCircle operator [](int index) => list[index];
}

final class VennOverlap {
  double size = 0;
  String set;
  double weight = 0;

  VennOverlap({required this.set, required this.size, double? weight}) {
    if (weight != null) {
      this.weight = weight;
    }
  }
}

final class CGResult {
  List<double> x;
  double fx;
  List<double> fxPrime;

  CGResult({required this.x, required this.fx, required this.fxPrime});
}

final class VennStats {
  double area = 0;
  double arcArea = 0;
  double polygonArea = 0;
  List<VennArc> arcs = [];
  List<VennPoint> innerPoints = [];
  List<VennPoint> intersectionPoints = [];
}
