import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class Point {
  final double x;
  final double y;

  const Point(this.x, this.y);

  Point copy({double? x, double? y}) {
    return Point(x ?? this.x, y ?? this.y);
  }

  double get distance => sqrt(x * x + y * y);

  double get distanceSquared => x * x + y * y;

  double dotProduct(Point other) => x * other.x + y * other.y;

  double dotProduct2(double otherX, double otherY) => x * otherX + y * otherY;

  bool clockwise(Point other) {
    return x * other.y - y * other.x > 0;
  }

  Point get direction {
    final d = distance;
    if (d <= 0) {
      throw "Can't get the direction of a 0-length vector";
    }
    return Point(x / d, y / d);
  }

  Point operator -() {
    return Point(-x, -y);
  }

  Point operator -(Point other) {
    return Point(x - other.x, y - other.y);
  }

  Point operator +(Point other) {
    return Point(x + other.x, y + other.y);
  }

  Point operator *(Point other) {
    return Point(x * other.x, y * other.y);
  }

  Point operator /(Point other) {
    return Point(x / other.x, y / other.y);
  }

  Point div(num other) {
    return Point(x / other, y / other);
  }

  Point mul(num other) {
    return Point(x * other, y * other);
  }

  Point operator %(num operand) {
    return Point(x % operand, y % operand);
  }

  Point rotate90() => Point(-y, x);

  static Point interpolate(Point start, Point stop, double fraction) {
    return Point(lerpDouble(start.x, stop.x, fraction)!, lerpDouble(start.y, stop.y, fraction)!);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Point && runtimeType == other.runtimeType && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);
}

class Corner implements Lerpable<Corner> {
  static const zero = Corner(0, 0, 0, 0);
  final double topLeft;
  final double topRight;
  final double bottomLeft;
  final double bottomRight;

  const Corner(this.topLeft, this.topRight, this.bottomLeft, this.bottomRight);

  const Corner.all(double v) : topLeft = v, topRight = v, bottomLeft = v, bottomRight = v;

  const Corner.only({this.topLeft = 0, this.bottomLeft = 0, this.topRight = 0, this.bottomRight = 0});

  bool get isEmpty => topLeft == 0 && topRight == 0 && bottomLeft == 0 && bottomRight == 0;

  double get maxCorner {
    return max(max(topLeft, topRight), max(bottomLeft, bottomRight));
  }

  RRect toRRect(Rect rect) {
    return RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.circular(topLeft),
      topRight: Radius.circular(topRight),
      bottomLeft: Radius.circular(bottomLeft),
      bottomRight: Radius.circular(bottomRight),
    );
  }

  static Corner lerp(Corner s, Corner e, double t) {
    return Corner(
      lerpDouble(s.topLeft, e.topLeft, t)!,
      lerpDouble(s.topRight, e.topRight, t)!,
      lerpDouble(s.bottomLeft, e.bottomLeft, t)!,
      lerpDouble(s.bottomRight, e.bottomRight, t)!,
    );
  }

  @override
  Corner lerpTo(Corner end, double factor) {
    return lerp(this, end, factor);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Corner &&
          runtimeType == other.runtimeType &&
          topLeft == other.topLeft &&
          topRight == other.topRight &&
          bottomLeft == other.bottomLeft &&
          bottomRight == other.bottomRight;

  @override
  int get hashCode => Object.hash(topLeft, topRight, bottomLeft, bottomRight);
}

abstract class OffsetBase2 implements Lerpable<OffsetBase2> {
  late double _dx;
  late double _dy;

  OffsetBase2(this._dx, this._dy);

  bool get isInfinite => _dx >= double.infinity || _dy >= double.infinity;

  bool get isFinite => _dx.isFinite && _dy.isFinite;

  bool operator <(OffsetBase2 other) => _dx < other._dx && _dy < other._dy;

  bool operator <=(OffsetBase2 other) => _dx <= other._dx && _dy <= other._dy;

  bool operator >(OffsetBase2 other) => _dx > other._dx && _dy > other._dy;

  bool operator >=(OffsetBase2 other) => _dx >= other._dx && _dy >= other._dy;
}

class Offset2 extends OffsetBase2 {
  Offset2(super.dx, super.dy);

  factory Offset2.fromDirection(double direction, [double distance = 1.0]) {
    return Offset2(distance * cos(direction), distance * sin(direction));
  }

  double get dx => _dx;

  set dx(num v) => _dx = v.toDouble();

  double get dy => _dy;

  set dy(num v) => _dy = v.toDouble();

  double get x => dx;

  double get y => dy;

  set x(double v) => dx = v;

  set y(double v) => dy = v;

  double get distance => sqrt(dx * dx + dy * dy);

  double get distanceSquared => dx * dx + dy * dy;

  double get direction => atan2(dy, dx);

  Offset2 scale(double scaleX, double scaleY) => Offset2(dx * scaleX, dy * scaleY);

  Offset2 translate(double translateX, double translateY) => Offset2(dx + translateX, dy + translateY);

  double distance2(Offset2 o2) {
    return asOffset.distance3(o2.dx, o2.dy);
  }

  double distance3(Offset o2) {
    return o2.distance3(dx, dy);
  }

  void add(Offset other) {
    _dx += other.dx;
    _dy += other.dy;
  }

  void sub(Offset other) {
    _dx -= other.dx;
    _dy -= other.dy;
  }

  Offset2 operator -() => Offset2(-dx, -dy);

  Offset2 operator -(Offset2 other) => Offset2(dx - other.dx, dy - other.dy);

  Offset2 operator +(Offset2 other) => Offset2(dx + other.dx, dy + other.dy);

  Offset2 operator *(double operand) => Offset2(dx * operand, dy * operand);

  Offset2 operator /(double operand) => Offset2(dx / operand, dy / operand);

  Offset2 operator ~/(double operand) => Offset2((dx ~/ operand).toDouble(), (dy ~/ operand).toDouble());

  Offset2 operator %(double operand) => Offset2(dx % operand, dy % operand);

  Offset get asOffset {
    return Offset(dx, dy);
  }

  static Offset2? lerp(Offset2? a, Offset2? b, double t) {
    if (b == null) {
      if (a == null) {
        return null;
      } else {
        return a * (1.0 - t);
      }
    } else {
      if (a == null) {
        return b * t;
      } else {
        return Offset2(lerpDouble(a.dx, b.dx, t)!, lerpDouble(a.dy, b.dy, t)!);
      }
    }
  }

  /// Compares two Offsets for equality.
  @override
  bool operator ==(Object other) {
    return other is Offset2 && other.dx == dx && other.dy == dy;
  }

  @override
  int get hashCode => Object.hash(dx, dy);

  @override
  String toString() => 'Offset(${dx.toStringAsFixed(1)}, ${dy.toStringAsFixed(1)})';

  @override
  OffsetBase2 lerpTo(covariant Offset2 end, double factor) {
    return lerp(this, end, factor)!;
  }
}

class BBox implements Lerpable<BBox> {
  double left;
  double top;
  double width;
  double height;

  BBox(this.left, this.top, this.width, this.height);

  @override
  BBox lerpTo(BBox end, double factor) {
    return BBox(
      lerpNum(left, end.left, factor),
      lerpNum(top, end.top, factor),
      lerpNum(width, end.width, factor),
      lerpNum(height, end.height, factor),
    );
  }
}

class Point2 implements Lerpable<Point2> {
  double x;
  double y;

  Point2(this.x, this.y);

  List<double> toList() {
    return [x, y];
  }

  double distance(Point2 other) {
    var dx = x - other.x;
    var dy = y - other.y;
    return sqrt(dx * dx + dy * dy);
  }

  @override
  Point2 lerpTo(Point2 end, double factor) {
    return Point2(lerpNum(x, end.x, factor), lerpNum(y, end.y, factor));
  }
}
