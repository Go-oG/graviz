import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class CurveShape extends Shape with ShapeMixin {
  final Offset start;
  final Offset end;
  final Offset c1;
  final Offset c2;
  CurveMeta? _meta;
  Curve? _curve;

  CurveShape({required this.start, required this.end, required this.c1, required this.c2, super.dash});

  CurveShape.of(this.start, this.c1, this.c2, this.end, {super.dash});

  @override
  bool get supportsInlineAlpha => runtimeType == CurveShape && fillStyleFilter == null && strokeStyleFilter == null;

  @override
  bool get supportsMorphFill => false;

  @override
  Rect? morphBoundsTo(Shape end) => end is CurveShape && runtimeType == end.runtimeType
      ? Rect.fromPoints(start, this.end)
            .expandToInclude(Rect.fromPoints(c1, c2))
            .expandToInclude(Rect.fromPoints(end.start, end.end))
            .expandToInclude(Rect.fromPoints(end.c1, end.c2))
      : null;

  @override
  bool hasSameMorphGeometry(Shape end) =>
      end is CurveShape &&
      runtimeType == CurveShape &&
      end.runtimeType == CurveShape &&
      start == end.start &&
      this.end == end.end &&
      c1 == end.c1 &&
      c2 == end.c2 &&
      listEquals(dash, end.dash);

  @override
  Path? Function(double) prepareLerp(covariant CurveShape end) {
    if (runtimeType != CurveShape || end.runtimeType != CurveShape) {
      return super.prepareLerp(end);
    }
    final path = Path();
    return (t) => _lerpPath(end, t, path);
  }

  @override
  Path? lerp(covariant CurveShape end, double t) {
    return _lerpPath(end, t, Path());
  }

  Path _lerpPath(CurveShape end, double t, Path path) {
    path.reset();
    path.moveTo(lerpDouble(start.dx, end.start.dx, t)!, lerpDouble(start.dy, end.start.dy, t)!);
    path.cubicTo(
      lerpDouble(c1.dx, end.c1.dx, t)!,
      lerpDouble(c1.dy, end.c1.dy, t)!,
      lerpDouble(c2.dx, end.c2.dx, t)!,
      lerpDouble(c2.dy, end.c2.dy, t)!,
      lerpDouble(this.end.dx, end.end.dx, t)!,
      lerpDouble(this.end.dy, end.end.dy, t)!,
    );
    return path;
  }

  CurveMeta get meta {
    if (_meta != null) {
      return _meta!;
    }
    Path? sidePath;
    Path? dashPath;
    if (dash.isNotEmpty || !isLine) {
      sidePath = Path();
      sidePath.moveTo2(start);
      if (isLine) {
        sidePath.lineTo2(end);
      } else {
        sidePath.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
      }
      if (dash.isNotEmpty) {
        dashPath = sidePath.dashPath(dash);
      }
    }
    _meta = CurveMeta(sidePath: sidePath, dashPath: dashPath);
    return _meta!;
  }

  Offset pointAt(double t) => curve.pointAt(t);

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (!boundary.contains(point, accuracy: accuracy)) {
      return false;
    }
    if (isLine) {
      return ContainsUtil.pointOnSegment(point, start, end, epsilon: accuracy);
    }

    return curve.contains(point, epsilon: accuracy);
  }

  @override
  Boundary onBoundary() => RectBoundary.fromRect(curve.boundary);

  @override
  List<Curve> onBuildSegments() => [curve];

  Curve get reversed => Curve(start: end, c1: c2, c2: c1, end: start);

  bool get isLine => curve.isLine;

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double t) {
    if (!style.canDrawStroke) {
      return;
    }
    drawWithNotResetStyle(canvas, getStrokePaint(style), viewport);
  }

  void drawWithNotResetStyle(Canvas2 canvas, Paint paint, Boundary? viewport) {
    final meta = this.meta;
    final dashPath = meta.dashPath;
    if (dashPath != null) {
      canvas.drawPath(dashPath, paint);
      return;
    }
    if (isLine) {
      canvas.drawLine(start, end, paint);
      return;
    }
    final sidePath = meta.sidePath;
    if (sidePath != null) {
      canvas.drawPath(sidePath, paint);
    }
  }

  void drawShadowWithNodeResetStyle(Canvas canvas, Paint paint, Rect? viewport, List<BoxShadow> shadows) {
    meta.sidePath?.drawShadows(canvas, meta.sidePath!, shadows);
  }

  @override
  void clearCache() {
    _meta = null;
    super.clearCache();
  }

  @override
  void onDashChanged() => rebuild();

  @override
  Path? getPath() => meta.sidePath ?? super.getPath();

  Curve get curve {
    _curve ??= Curve(start: start, end: end, c1: c1, c2: c2);
    return _curve!;
  }
}

class CurveMeta {
  final Path? sidePath;
  Path? dashPath;

  CurveMeta({this.sidePath, this.dashPath});
}
