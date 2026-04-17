import 'dart:math';

enum TidyOrientation { clockwise, counterClockwise, colinear }

final class TidyPoint {
  const TidyPoint({required this.x, required this.y});

  final double x;
  final double y;

  static TidyOrientation orientation(TidyPoint p, TidyPoint q, TidyPoint r) {
    final val = (q.y - p.y) * (r.x - q.x) - (q.x - p.x) * (r.y - q.y);

    if (val.abs() < 1e-7) {
      return TidyOrientation.colinear;
    }
    return val > 0 ? TidyOrientation.clockwise : TidyOrientation.counterClockwise;
  }

  @override
  bool operator ==(Object other) {
    return other is TidyPoint && other.x == x && other.y == y;
  }

  @override
  int get hashCode => Object.hash(x, y);
}

final class TidyLine {
  const TidyLine({required this.from, required this.to});

  final TidyPoint from;
  final TidyPoint to;

  bool _isPointOnLineIfColinear(TidyPoint point) {
    return point.x >= min(from.x, to.x) &&
        point.x <= max(from.x, to.x) &&
        point.y >= min(from.y, to.y) &&
        point.y <= max(from.y, to.y);
  }

  bool intersects(TidyLine other) {
    final o1 = TidyPoint.orientation(from, to, other.from);
    final o2 = TidyPoint.orientation(from, to, other.to);
    final o3 = TidyPoint.orientation(other.from, other.to, from);
    final o4 = TidyPoint.orientation(other.from, other.to, to);

    if (o1 != o2 && o3 != o4) {
      return true;
    }
    if (o1 == TidyOrientation.colinear && _isPointOnLineIfColinear(other.from)) {
      return true;
    }
    if (o2 == TidyOrientation.colinear && _isPointOnLineIfColinear(other.to)) {
      return true;
    }
    if (o3 == TidyOrientation.colinear && other._isPointOnLineIfColinear(from)) {
      return true;
    }
    if (o4 == TidyOrientation.colinear && other._isPointOnLineIfColinear(to)) {
      return true;
    }

    return false;
  }

  bool connectedTo(TidyLine other) {
    return from == other.from || from == other.to || to == other.from || to == other.to;
  }
}
