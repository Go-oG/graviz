import 'dart:math';
import 'dart:ui';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

sealed class Boundary {
  static final zero = RectBoundary(left: 0, top: 0, right: 0, bottom: 0);

  const Boundary();

  Offset get boxCenter;

  Boundary lerpTo(covariant Boundary end, double t);

  Boundary scale(double s);

  bool overlaps(Boundary other);

  bool contains(Offset offset, {double accuracy = 1e-9});

  Path get asPath;

  Rect get asRect;

  Size get size;

  double get area;

  bool get isZero;

  Boundary expandToInclude(Boundary other);

  Boundary translate(double dx, double dy);

  void applyClip(Canvas2 canvas);

  double get shortSide {
    final box = this;
    if (box is RectBoundary) {
      final w = box.width;
      final h = box.height;
      if (w <= 0) return h <= 0 ? 0 : h;
      if (h <= 0) return w;
      return min(w, h);
    }
    if (box is PolarBoundary) {
      return box.or * 2;
    }

    return 8;
  }
}

final class RectBoundary extends Boundary {
  static final zero = RectBoundary(left: 0, top: 0, right: 0, bottom: 0);
  final double left;
  final double top;
  final double right;
  final double bottom;

  late final Rect rect;
  late final Offset center;

  RectBoundary({required this.left, required this.top, required this.right, required this.bottom}) {
    rect = Rect.fromLTRB(left, top, right, bottom);
    center = rect.center;
  }

  RectBoundary.fromRect(Rect r)
    : left = r.left,
      top = r.top,
      right = r.right,
      bottom = r.bottom,
      rect = r,
      center = r.center;

  RectBoundary.fromCircle({required Offset center, required double radius})
    : this.fromCenter(center: center, width: radius * 2, height: radius * 2);

  RectBoundary.fromCenter({required Offset center, required double width, required double height})
    : this(
        left: center.dx - width / 2,
        top: center.dy - height / 2,
        right: center.dx + width / 2,
        bottom: center.dy + height / 2,
      );

  RectBoundary.fromLTWH(double left, double top, double width, double height)
    : this(left: left, top: top, right: left + width, bottom: top + height);

  double get width => right - left;

  double get height => bottom - top;

  @override
  Offset get boxCenter => center;

  Path? _path;

  @override
  Path get asPath {
    if (_path != null) {
      return _path!;
    }
    Path p = Path();
    p.moveTo(left, top);
    p.lineTo(right, top);
    p.lineTo(right, bottom);
    p.lineTo(left, bottom);
    p.close();
    _path = p;
    return p;
  }

  @override
  Boundary lerpTo(covariant RectBoundary end, double p) {
    final l = lerpDouble(left, end.left, p)!;
    final t = lerpDouble(top, end.top, p)!;
    final r = lerpDouble(right, end.right, p)!;
    final b = lerpDouble(bottom, end.bottom, p)!;
    return RectBoundary(left: l, top: t, right: r, bottom: b);
  }

  RectBoundary copy({double? left, double? top, double? right, double? bottom}) {
    return RectBoundary(
      left: left ?? this.left,
      top: top ?? this.top,
      right: right ?? this.right,
      bottom: bottom ?? this.bottom,
    );
  }

  @override
  Boundary scale(double s) {
    if ((s - 1).abs() <= 1e-9) {
      return this;
    }
    final cx = (left + right) / 2;
    final cy = (top + bottom) / 2;
    final w = (width * s) / 2;
    final h = (height * s) / 2;
    return RectBoundary(left: cx - w, top: cy - h, right: cx + w, bottom: cy + h);
  }

  @override
  void applyClip(Canvas2 canvas) {
    canvas.clipRect(Rect.fromLTRB(left, top, right, bottom));
  }

  @override
  Rect get asRect => rect;

  @override
  bool contains(Offset offset, {double accuracy = 1e-9}) => asRect.contains2(offset, epsilon: accuracy);

  @override
  Boundary translate(double dx, double dy) {
    if (dx.equal(0) && dy.equal(0)) {
      return this;
    }
    return RectBoundary(left: left + dx, top: top + dy, right: right + dx, bottom: bottom + dy);
  }

  @override
  bool overlaps(Boundary other) {
    if (other is PolarBoundary) {
      return IntersectUtil.intersectRectWithArc(
        asRect,
        center: other.center,
        innerRadius: other.ir,
        outerRadius: other.or,
        startAngleRad: other.startAngle.radians,
        endAngleRad: other.endAngle.radians,
      );
    }
    return asRect.overlaps(other.asRect);
  }

  @override
  Size get size => Size(right - left, bottom - top);

  @override
  double get area => (right - left) * (bottom - top);

  @override
  bool get isZero => width <= 0 || height <= 0;

  @override
  Boundary expandToInclude(Boundary other) {
    return RectBoundary.fromRect(asRect.expandToInclude(other.asRect));
  }

  @override
  String toString() {
    return "RectBoundary:$asRect";
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      super == other &&
          other is RectBoundary &&
          runtimeType == other.runtimeType &&
          left == other.left &&
          top == other.top &&
          right == other.right &&
          bottom == other.bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);
}

final class PolarBoundary extends Boundary {
  final Offset center;
  final double ir;
  final double or;
  final Angle startAngle;
  final Angle endAngle;
  late final Arc arc;

  late final _center = CoordUtil.circlePoint((ir + or) / 2, (startAngle + endAngle) / 2, center: center);

  late final _rect = BoundsUtil.arcBounds(
    center: center,
    ir: ir,
    or: or,
    startAngle: startAngle,
    sweepAngle: endAngle - startAngle,
  );

  PolarBoundary({
    required this.center,
    required this.ir,
    required this.or,
    required this.startAngle,
    required this.endAngle,
    Arc? arc,
  }) {
    this.arc =
        arc ??
        Arc(innerRadius: ir, outRadius: or, startAngle: startAngle, sweepAngle: endAngle - startAngle, center: center);
  }

  @override
  Offset get boxCenter => _center;

  @override
  Path get asPath => arc.path;

  @override
  Boundary lerpTo(covariant PolarBoundary end, double t) {
    final p = t.clamp(0.0, 1.0);
    final c = Offset.lerp(center, end.center, p)!;
    final nir = lerpDouble(ir, end.ir, p)!;
    final nor = lerpDouble(or, end.or, p)!;
    final sa = lerpDouble(startAngle.radians, end.startAngle.radians, p)!.asRadians;
    final ea = lerpDouble(endAngle.radians, end.endAngle.radians, p)!.asRadians;
    return PolarBoundary(center: c, ir: nir, or: nor, startAngle: sa, endAngle: ea);
  }

  PolarBoundary copy({Offset? center, double? ir, double? or, Angle? startAngle, Angle? endAngle}) {
    return PolarBoundary(
      center: center ?? this.center,
      ir: ir ?? this.ir,
      or: or ?? this.or,
      startAngle: startAngle ?? this.startAngle,
      endAngle: endAngle ?? this.endAngle,
    );
  }

  @override
  Boundary scale(double s) {
    if ((s - 1).abs() <= 1e-9) return this;

    final cr = (ir + or) / 2;
    final ca = (startAngle + endAngle) / 2;

    final halfR = ((or - ir) / 2) * s;
    final halfA = ((endAngle - startAngle) / 2);

    const maxHalfA = pi;
    final safeHalfA = halfA.radians.abs() > maxHalfA
        ? (halfA.radians.isNegative ? (-maxHalfA).asRadians : maxHalfA.asRadians)
        : halfA;

    return PolarBoundary(
      center: center,
      ir: max(0.0, cr - halfR),
      or: max(0.0, cr + halfR),
      startAngle: ca - safeHalfA,
      endAngle: ca + safeHalfA,
    );
  }

  @override
  void applyClip(Canvas2 canvas) => canvas.clipPath(asPath);

  @override
  Rect get asRect => _rect;

  @override
  bool contains(Offset offset, {double accuracy = 1e-9}) => arc.containsPoint(offset, epsilon: accuracy);

  @override
  Boundary translate(double dx, double dy) => copy(center: center.translate(dx, dy));

  @override
  bool overlaps(Boundary other) {
    if (other is PolarBoundary) return arc.isOverlap(other.arc);
    if (other is RectBoundary) return other.overlaps(this);
    return asRect.overlaps(other.asRect);
  }

  @override
  Size get size => asRect.size;

  @override
  double get area {
    final theta = (endAngle - startAngle).normalized.abs.radians;
    if (theta <= 0 || or <= ir) return 0.0;
    return 0.5 * theta * (or * or - ir * ir);
  }

  @override
  bool get isZero => or <= ir || (endAngle - startAngle).normalized.abs.radians <= kAccuracy;

  @override
  Boundary expandToInclude(Boundary other) => RectBoundary.fromRect(asRect.expandToInclude(other.asRect));

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PolarBoundary &&
          runtimeType == other.runtimeType &&
          center == other.center &&
          ir == other.ir &&
          or == other.or &&
          startAngle == other.startAngle &&
          endAngle == other.endAngle;

  @override
  int get hashCode => Object.hash(center, ir, or, startAngle, endAngle);

  @override
  String toString() {
    return "PolarBoundary:c:$center ir:$ir or:$or sa:${startAngle.degrees} ea:${endAngle.degrees}";
  }
}

final class LabelResult {
  final Offset position;
  final Alignment align;

  const LabelResult(this.position, this.align);
}

sealed class Clipper {
  const Clipper();

  void apply(Canvas2 canvas);
}

final class RectClipper extends Clipper {
  final Rect rect;

  RectClipper(this.rect);

  @override
  void apply(Canvas2 canvas) {
    canvas.clipRect(rect);
  }
}

final class RRectClipper extends Clipper {
  final RRect rect;

  RRectClipper(this.rect);

  @override
  void apply(Canvas2 canvas) {
    canvas.clipRRect(rect);
  }
}

final class PathClipper extends Clipper {
  final Path path;

  const PathClipper(this.path);

  @override
  void apply(Canvas2 canvas) {
    canvas.clipPath(path);
  }
}

final class RSuperellipseClipper extends Clipper {
  final RSuperellipse rSuperellipse;

  const RSuperellipseClipper(this.rSuperellipse);

  @override
  void apply(Canvas2 canvas) {
    canvas.clipRSuperellipse(rSuperellipse);
  }
}
