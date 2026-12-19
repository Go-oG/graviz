import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

enum TreeLink {
  straight,
  cubic,
  elbow,
  radialCubic,
  radialElbow,
  tapered,
  fishbone,
  quadratic,
}

enum TreeElbow { mid, before, after }

enum EdgeAnchorMode { center, directionSide, boundaryClip, customPort }

enum TreeMarker { none, arrow, openArrow, dot, diamond }

typedef TreePort = Offset Function(Rect node, Offset otherCenter, bool source);

/// Tree-specific routes. Coordinates, radii and marker sizes are in content pixels.
class TreeLinkStyle implements LineStyle {
  /// 点布局使用中心连线。共线时保留直线的批量绘制路径。
  static const smooth = TreeLinkStyle(TreeLink.cubic, simplifyStraight: true);

  final TreeLink link;

  /// 允许将轴对齐且没有装饰的三次曲线、折线简化为 [LineShape]。
  final bool simplifyStraight;
  final TreeElbow elbow;
  final bool? horizontal;
  final double curvature;
  final double splitRatio;
  final double cornerRadius;
  final double arcOffset;
  final double startWidth;
  final double endWidth;
  final EdgeAnchorMode anchor;
  final TreePort? port;
  final TreeMarker startMarker;
  final TreeMarker endMarker;
  final double markerSize;
  final double hitSlop;
  final double dashOffset;
  final Color? halo;
  final double haloWidth;

  const TreeLinkStyle(
    this.link, {
    this.simplifyStraight = false,
    this.horizontal,
    this.elbow = TreeElbow.mid,
    this.curvature = 0.5,
    this.splitRatio = 0.5,
    this.cornerRadius = 0,
    this.arcOffset = 16,
    this.startWidth = 6,
    this.endWidth = 1,
    this.anchor = EdgeAnchorMode.center,
    this.port,
    this.startMarker = TreeMarker.none,
    this.endMarker = TreeMarker.none,
    this.markerSize = 6,
    this.hitSlop = 3,
    this.dashOffset = 0,
    this.halo,
    this.haloWidth = 4,
  }) : assert(anchor != EdgeAnchorMode.customPort || port != null),
       assert(splitRatio >= 0 && splitRatio <= 1),
       assert(curvature >= 0 && curvature <= 1),
       assert(startWidth >= 0 && endWidth >= 0 && cornerRadius >= 0),
       assert(markerSize >= 0 && hitSlop >= 0 && haloWidth >= 0);

  bool get decorated =>
      startMarker != TreeMarker.none ||
      endMarker != TreeMarker.none ||
      halo != null ||
      dashOffset != 0 ||
      link == TreeLink.tapered;

  @override
  List<Curve> apply(List<Offset> points) =>
      points.length < 2 ? const [] : route(points.first, points.last);

  double get _split => switch (elbow) {
    TreeElbow.mid => splitRatio,
    TreeElbow.before => 0,
    TreeElbow.after => 1,
  };

  bool get usesSharedElbow =>
      link == TreeLink.elbow &&
      anchor == EdgeAnchorMode.directionSide &&
      _split > 0 &&
      _split < 1;

  bool canDrawLine(Offset a, Offset b) {
    if (decorated) return false;
    if (link == TreeLink.straight) return true;
    return simplifyStraight &&
        (link == TreeLink.cubic || link == TreeLink.elbow) &&
        (a.dx == b.dx || a.dy == b.dy);
  }

  Offset endpoint(
    Offset center,
    Offset other,
    Size size,
    bool source,
    bool alongX,
    bool circle, {
    Size? otherSize,
    bool otherCircle = false,
  }) {
    switch (anchor) {
      case EdgeAnchorMode.center:
        return center;
      case EdgeAnchorMode.customPort:
        return port!(
          Rect.fromCenter(
            center: center,
            width: size.width,
            height: size.height,
          ),
          other,
          source,
        );
      case EdgeAnchorMode.directionSide:
        final delta = other - center;
        final singleBend =
            link == TreeLink.elbow && (_split == 0 || _split == 1);
        if (singleBend && delta.dx != 0 && delta.dy != 0) {
          final firstX = _firstLegAlongX(alongX);
          return center +
              _turnPort(
                delta,
                source ? firstX : !firstX,
                size,
                circle,
                otherSize,
                otherCircle,
              );
        }
        // An aligned pair has just one leg, including an outline with zero indent.
        final x = singleBend ? delta.dx != 0 : alongX;
        final distance = x ? delta.dx : delta.dy;
        final side = _halfExtent(size, x, circle);
        final otherSide = otherSize == null
            ? side
            : _halfExtent(otherSize, x, otherCircle);
        // Allow unequal nodes to extend past the midpoint when both fit.
        final shift = side + otherSide > distance.abs()
            ? distance * 0.5
            : distance.sign * side;
        return center + (x ? Offset(shift, 0) : Offset(0, shift));
      case EdgeAnchorMode.boundaryClip:
        final delta = other - center;
        final half = size * 0.5;
        if (delta == Offset.zero || size.isEmpty) return center;
        final scale = circle
            ? half.shortestSide / delta.distance
            : 1 /
                  math.max(
                    delta.dx.abs() / half.width,
                    delta.dy.abs() / half.height,
                  );
        return center + delta * math.min(scale, 0.5);
    }
  }

  static double _halfExtent(Size size, bool x, bool circle) =>
      (circle ? size.shortestSide : (x ? size.width : size.height)) * 0.5;

  bool _firstLegAlongX(bool alongX) => _split == 0 ? !alongX : alongX;

  // Resolve a single bend in local coordinates, with 'forward' pointing
  // along this port's leg and 'cross' along the perpendicular leg.
  static Offset _turnPort(
    Offset delta,
    bool x,
    Size size,
    bool circle,
    Size? other,
    bool otherCircle,
  ) {
    Offset local(double forward, double cross) =>
        x ? Offset(forward, cross) : Offset(cross, forward);
    final distance = x ? delta.dx : delta.dy;
    final side = _halfExtent(size, x, circle);
    if (circle || otherCircle || other == null) {
      return local(distance.sign * math.min(side, distance.abs()), 0);
    }

    final cross = x ? delta.dy : delta.dx;
    final half = _halfExtent(size, !x, false);
    final clearance = cross.abs() - _halfExtent(other, !x, false);
    // A wide card can cover the parent's centerline. Place the trunk in
    // the gutter between their leading edges, or use the facing side.
    if (clearance <= 0 && clearance > -half) {
      return local(
        distance.sign * math.min(side, distance.abs()),
        cross.sign * (clearance - half) * 0.5,
      );
    }
    if (side >= distance.abs() + _halfExtent(other, x, false)) {
      return local(distance, cross.sign * math.min(half, cross.abs()));
    }
    return local(distance.sign * side, 0);
  }

  List<Curve> route(
    Offset a,
    Offset b, {
    bool? alongX,
    Offset origin = Offset.zero,
    bool spine = true,
    double? elbowSpan,
  }) {
    final delta = b - a;
    final x = horizontal ?? alongX ?? (delta.dx.abs() >= delta.dy.abs());
    switch (link) {
      case TreeLink.straight:
        return [CurveUtil.ofLine(a, b)];
      case TreeLink.cubic:
      case TreeLink.tapered:
        final tangent =
            (x ? Offset(delta.dx, 0) : Offset(0, delta.dy)) * curvature;
        return [Curve.of(a, a + tangent, b - tangent, b)];
      case TreeLink.quadratic:
        final normal = delta == Offset.zero
            ? Offset.zero
            : Offset(-delta.dy, delta.dx) / delta.distance;
        return [
          CurveUtil.ofQuadratic(a, b, (a + b) * 0.5 + normal * arcOffset),
        ];
      case TreeLink.elbow:
        return _elbow(a, b, x, elbowSpan);
      case TreeLink.fishbone:
        if (!spine) return _elbow(a, b, horizontal ?? alongX ?? false);
        // Keep part of the spine visible even on a tall, narrow canvas.
        final run = math.min(
          delta.dx.abs() * (1 - splitRatio),
          delta.dy.abs() / math.sqrt(3),
        );
        return _polyline([a, Offset(b.dx - delta.dx.sign * run, a.dy), b]);
      case TreeLink.radialCubic:
      case TreeLink.radialElbow:
        final u = a - origin;
        final v = b - origin;
        if (u == Offset.zero || v == Offset.zero) {
          return [CurveUtil.ofLine(a, b)];
        }
        if (link == TreeLink.radialCubic) {
          final ra = u.distance, rb = v.distance;
          final handle = (rb - ra) * curvature;
          return [Curve.of(a, a + u * (handle / ra), b - v * (handle / rb), b)];
        }
        final sweep =
            (v.direction - u.direction + math.pi) % (2 * math.pi) - math.pi;
        final count = (sweep.abs() / (math.pi / 2)).ceil();
        final circle = Rect.fromCircle(center: origin, radius: u.distance);
        final result = <Curve>[];
        for (var i = 0; i < count; i++) {
          result.add(
            CurveUtil.ofArc(
              circle,
              Angle.radians(u.direction + sweep * i / count),
              Angle.radians(sweep / count),
              false,
            ),
          );
        }
        result.add(CurveUtil.ofLine(result.isEmpty ? a : result.last.end, b));
        return result;
    }
  }

  List<Curve> _elbow(Offset a, Offset b, bool x, [double? span]) {
    if (a.dx == b.dx || a.dy == b.dy) return [CurveUtil.ofLine(a, b)];
    final t = _split;
    if (t == 0 || t == 1) {
      return _polyline([
        a,
        _firstLegAlongX(x) ? Offset(b.dx, a.dy) : Offset(a.dx, b.dy),
        b,
      ]);
    }
    final delta = x ? b.dx - a.dx : b.dy - a.dy;
    final run = span == null
        ? delta
        : delta.sign * span.clamp(0.0, delta.abs());
    final mid = (x ? a.dx : a.dy) + run * t;
    return _polyline([
      a,
      x ? Offset(mid, a.dy) : Offset(a.dx, mid),
      x ? Offset(mid, b.dy) : Offset(b.dx, mid),
      b,
    ]);
  }

  List<Curve> _polyline(List<Offset> path) {
    final curves = <Curve>[];
    var start = path.first;
    for (var i = 1; i < path.length - 1; i++) {
      final p = path[i];
      if (p == start || p == path[i + 1]) continue;
      if (cornerRadius == 0) {
        curves.add(CurveUtil.ofLine(start, p));
        start = p;
        continue;
      }
      final prev = path[i - 1] - p;
      final next = path[i + 1] - p;
      final incoming = prev.distance, outgoing = next.distance;
      final r = math.min(cornerRadius, math.min(incoming, outgoing) * 0.5);
      final before = p + prev * (r / incoming);
      final after = p + next * (r / outgoing);
      if (start != before) curves.add(CurveUtil.ofLine(start, before));
      // Cubic approximation of a circular fillet, tangent to both legs.
      const kappa = 0.5522847498307936;
      curves.add(
        Curve.of(
          before,
          before + (p - before) * kappa,
          after + (p - after) * kappa,
          after,
        ),
      );
      start = after;
    }
    if (start != path.last) curves.add(CurveUtil.ofLine(start, path.last));
    return curves;
  }
}
