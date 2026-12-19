import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

import 'link_style.dart';

class TreeEdgeLayoutAttr extends LineLayoutAttr {
  bool? horizontal;

  /// Distance from the parent center to the nearest child's facing side.
  double? elbowLimit;
  Size sourceSize = Size.zero;
  Size targetSize = Size.zero;
  bool? sourceIsCircle;
  bool? targetIsCircle;
  Offset? radialOrigin;
  int depth = 0;

  final LineStyle treeLineStyle;
  TreeEdgeLayoutAttr({this.treeLineStyle = const NormalLineStyle()});

  @override
  Shape toShape(
    view,
    element,
    shapeType,
    LineStyle? lineStyle,
    List<double> dash,
  ) {
    final start = view.convert(startX, startY);
    final end = view.convert(endX, endY);
    if (!start.isFinite || !end.isFinite) return EmptyShape();
    final style = lineStyle ?? treeLineStyle;
    if (style.runtimeType == NormalLineStyle) {
      return LineShape(start, end, dash: dash);
    }
    if (style is TreeLinkStyle) {
      final x =
          style.horizontal ??
          horizontal ??
          ((end.dx - start.dx).abs() >= (end.dy - start.dy).abs());
      final sourceCircle =
          sourceIsCircle ?? element.mark.defaultShape is CircleShapeSpec;
      final targetCircle =
          targetIsCircle ?? element.mark.defaultShape is CircleShapeSpec;
      final a = style.endpoint(
        start,
        end,
        sourceSize,
        true,
        x,
        sourceCircle,
        otherSize: targetSize,
        otherCircle: targetCircle,
      );
      final b = style.endpoint(
        end,
        start,
        targetSize,
        false,
        x,
        targetCircle,
        otherSize: sourceSize,
        otherCircle: sourceCircle,
      );
      if (!a.isFinite || !b.isFinite) return EmptyShape();
      if (style.canDrawLine(a, b)) return LineShape(a, b, dash: dash);
      final origin = radialOrigin;
      final limit = style.usesSharedElbow ? elbowLimit : null;
      final curves = style.route(
        a,
        b,
        alongX: x,
        spine: depth == 0,
        elbowSpan: limit == null
            ? null
            : limit - (x ? a.dx - start.dx : a.dy - start.dy).abs(),
        origin: origin == null
            ? Offset.zero
            : view.convert(Normalized(origin.dx), Normalized(origin.dy)),
      );
      if (curves.isEmpty) return EmptyShape();
      return TreeEdgeShape(curves, dash: dash, linkStyle: style, depth: depth);
    }
    final curves = style.apply([start, end]);
    if (curves.isEmpty) return EmptyShape();
    return TreeEdgeShape(curves, dash: dash);
  }
}

class TreeEdgeShape extends Shape with ShapeMixin {
  final List<Curve> curves;
  final TreeLinkStyle linkStyle;
  final int depth;
  @override
  bool get supportsMorphFill => false;

  double? _phase;
  double get dashOffset => _phase ?? linkStyle.dashOffset;
  set dashOffset(double value) {
    if (!value.isFinite || dashOffset == value) return;
    _phase = value;
    _dashed = null;
  }

  Path? _dashed;
  PathMetric? _metric;

  TreeEdgeShape(
    this.curves, {
    super.dash,
    this.linkStyle = const TreeLinkStyle(TreeLink.straight),
    this.depth = 0,
  });

  @override
  List<Curve?> onBuildSegments() => curves;

  // The endpoints already give the exact bounds when both handles lie
  // inside their box. Avoid building a Bezier and solving for its extrema
  // for every line, fillet and axis-aligned cubic in the spatial index.
  static Rect _segmentBounds(Curve curve) {
    final box = Rect.fromPoints(curve.start, curve.end);
    bool inside(Offset p) =>
        p.dx >= box.left &&
        p.dx <= box.right &&
        p.dy >= box.top &&
        p.dy <= box.bottom;
    return inside(curve.c1) && inside(curve.c2) ? box : curve.boundary;
  }

  @override
  Boundary onBoundary() {
    if (curves.isEmpty) return Boundary.zero;
    var box = _segmentBounds(curves.first);
    for (var i = 1; i < curves.length; i++) {
      box = box.expandToInclude(_segmentBounds(curves[i]));
    }
    final s = linkStyle;
    final margin = math.max(
      s.halo == null ? 0.0 : s.haloWidth,
      math.max(
        s.startMarker == TreeMarker.none && s.endMarker == TreeMarker.none
            ? 0.0
            : s.markerSize,
        s.link == TreeLink.tapered
            ? math.max(s.startWidth, s.endWidth) * 0.5
            : 0.0,
      ),
    );
    return RectBoundary.fromRect(box.inflate(margin));
  }

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (curves.isEmpty) return false;
    final tolerance = math.max(linkStyle.hitSlop, accuracy);
    if (!boundary.asRect.inflate(tolerance).contains(point)) return false;
    if (linkStyle.link == TreeLink.tapered && _branch.contains(point)) {
      return true;
    }
    for (final curve in curves) {
      if (curve.boundary.inflate(tolerance).contains(point) &&
          curve.contains(point, epsilon: tolerance)) {
        return true;
      }
    }
    return false;
  }

  Tangent? _at(double t) {
    final metric = _metric ??= getPath()?.computeMetrics().firstOrNull;
    return metric?.getTangentForOffset(metric.length * t.clamp(0, 1));
  }

  Offset pointAt(double t) =>
      _at(t)?.position ?? curves.firstOrNull?.start ?? Offset.zero;
  Offset tangentAt(double t) => _at(t)?.vector ?? Offset.zero;

  @override
  void clearCache() {
    _metric = null;
    _dashed = null;
    super.clearCache();
  }

  @override
  void onDashChanged() => rebuild();

  late final Path _branch = _envelope();

  Path _envelope() {
    final path = Path();
    if (curves.isEmpty) return path;
    final scale = 0.5 / (depth + 1);
    final start = linkStyle.startWidth * scale;
    final end = linkStyle.endWidth * scale;
    if (curves.length == 1) {
      _addBranch(path, curves.first, start, end);
      return path;
    }

    // A merged path tapers once across its entire length, including port gaps.
    final total = curves.fold<double>(0, (sum, c) => sum + c.length);
    if (total <= 0 || !total.isFinite) return path;
    var distance = 0.0;
    var radius = start;
    Offset? previous;
    for (final c in curves) {
      if (c.length <= 0) continue;
      if (previous == c.start && radius > 0) {
        path.addOval(Rect.fromCircle(center: c.start, radius: radius));
      }
      distance += c.length;
      final next = start + (end - start) * (distance / total);
      _addBranch(path, c, radius, next);
      previous = c.end;
      radius = next;
    }
    return path;
  }

  static void _addBranch(Path path, Curve c, double start, double end) {
    final chord = c.end - c.start;
    Offset normal(Offset tangent) {
      if (tangent == Offset.zero) tangent = chord;
      if (tangent == Offset.zero) return Offset.zero;
      return Offset(tangent.dy, -tangent.dx) / tangent.distance;
    }

    final u = normal(c.c1 - c.start) * start;
    final v = normal(c.end - c.c2) * end;
    final a = c.start + u, b = c.end + v, p = c.c1 + u, q = c.c2 + v;
    final a2 = c.start - u, b2 = c.end - v, p2 = c.c1 - u, q2 = c.c2 - v;
    path
      ..moveTo(a.dx, a.dy)
      ..cubicTo(p.dx, p.dy, q.dx, q.dy, b.dx, b.dy)
      ..lineTo(b2.dx, b2.dy)
      ..cubicTo(q2.dx, q2.dy, p2.dx, p2.dy, a2.dx, a2.dy)
      ..close();
  }

  @override
  void onDraw(
    Canvas2 canvas,
    Boundary? viewport,
    PaintStyle style,
    double animateT,
  ) {
    final path = getPath();
    if (path == null || !style.canDrawStroke) return;
    final paint = getStrokePaint(style);
    final halo = linkStyle.halo;
    if (halo != null) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = paint.strokeWidth + 2 * linkStyle.haloWidth
          ..color = halo,
      );
    }
    if (linkStyle.link == TreeLink.tapered) {
      canvas.drawPath(
        _branch,
        Paint()
          ..color = paint.color
          ..shader = paint.shader,
      );
    } else {
      canvas.drawPath(dash.isEmpty ? path : (_dashed ??= _dash(path)), paint);
    }
    _marker(canvas, paint, linkStyle.startMarker, 0);
    _marker(canvas, paint, linkStyle.endMarker, 1);
  }

  Path _dash(Path path) {
    if (dash.any((d) => !d.isFinite || d <= 0)) return path;
    if (dashOffset == 0) return path.dashPath(dash);
    final pattern = dash.length.isEven ? dash : [...dash, ...dash];
    var position = -(dashOffset % pattern.reduce((a, b) => a + b));
    final result = Path();
    var i = 0;
    for (final metric in path.computeMetrics()) {
      while (position < metric.length) {
        final end = position + pattern[i % pattern.length];
        if (i.isEven && end > 0) {
          result.addPath(
            metric.extractPath(math.max(0, position), end),
            Offset.zero,
          );
        }
        position = end;
        i++;
      }
      position -= metric.length;
    }
    return result;
  }

  void _marker(Canvas2 canvas, Paint stroke, TreeMarker type, double t) {
    if (type == TreeMarker.none) return;
    final tangent = _at(t);
    if (tangent == null) return;
    final a = tangent.position;
    final d =
        tangent.vector *
        (t == 0 ? -linkStyle.markerSize : linkStyle.markerSize);
    final side = Offset(-d.dy, d.dx) * 0.45;
    final paint = Paint()..color = stroke.color;
    if (type == TreeMarker.dot) {
      canvas.drawCircle(a, d.distance * 0.5, paint);
      return;
    }
    final base = a - d * (type == TreeMarker.diamond ? 0.5 : 1);
    final l = base + side, r = base - side;
    final path = Path()
      ..moveTo(l.dx, l.dy)
      ..lineTo(a.dx, a.dy)
      ..lineTo(r.dx, r.dy);
    if (type == TreeMarker.diamond) path.lineTo(a.dx - d.dx, a.dy - d.dy);
    if (type == TreeMarker.openArrow) {
      canvas.drawPath(path, stroke);
    } else {
      canvas.drawPath(path..close(), paint);
    }
  }
}
