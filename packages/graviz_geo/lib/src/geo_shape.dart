import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment, BoxShadow;
import 'package:graviz/graviz.dart';

import 'geo_roam.dart';
import 'geo_tile.dart';

/// 通过 Path 绘制地理面和线，线条按路径距离命中
class GeoPathShape extends Shape with ShapeMixin {
  final GeoTileLayer? geometry;
  final Offset offset;
  final double radius;
  final double simplifyPixels;
  final double Function()? scale;
  final bool isClosed;
  final bool hitAsArea;
  final bool hitStroke;
  final double strokeWidth;
  final GeoScaleMode strokeScaleMode;
  final GeoScaleMode pointScaleMode;

  Path? _path;

  Path get path => _path ??= geometry!.path(radius: radius, origin: -offset);
  late final _metrics = path.computeMetrics().toList();
  late final _length = _metrics.fold<double>(0, (n, m) => n + m.length);

  late final List<(Offset, Offset)> _hitSegments = _buildHitSegments();
  Path? _dashPath;

  GeoPathShape(
    Path path,
    this.isClosed, {
    this.hitAsArea = true,
    this.hitStroke = true,
    this.strokeWidth = 1,
    super.dash,
  }) : _path = path,
       offset = Offset.zero,
       geometry = null,
       radius = 0,
       scale = null,
       simplifyPixels = 0,
       strokeScaleMode = GeoScaleMode.world,
       pointScaleMode = GeoScaleMode.world;

  GeoPathShape.projected(
    GeoTileLayer data, {
    required this.offset,
    required this.radius,
    required this.scale,
    required this.simplifyPixels,
    required this.hitAsArea,
    required this.hitStroke,
    required this.strokeWidth,
    this.strokeScaleMode = GeoScaleMode.world,
    this.pointScaleMode = GeoScaleMode.world,
    super.dash,
  }) : geometry = data,
       isClosed = data.kind != GeoPartKind.line;

  double get _zoom {
    final z = scale?.call();
    return z != null && z.isFinite && z > 0 ? z : 1.0;
  }

  double get effectiveRadius =>
      resolveGeoScaledSize(radius, _zoom, pointScaleMode);

  double effectiveStrokeWidthFor(PaintStyle style) => resolveGeoScaledSize(
    pathWidth ?? style.strokeWidth,
    _zoom,
    strokeScaleMode,
  );

  double get worldTolerance {
    if (simplifyPixels == 0) return 0;
    final zoom = _zoom;
    final level = (math.log(zoom) / math.ln2).round().clamp(-30, 30);
    return simplifyPixels / math.pow(2, level);
  }

  @override
  bool get supportsMorphFill => isClosed;

  @override
  bool get supportsInlineAlpha =>
      fillStyleFilter == null && strokeStyleFilter == null;

  /// 颜色编码生成的填充样式在线几何中作为描边使用
  static PaintStyle lineStyle(PaintStyle style) =>
      style.canDrawStroke || !style.canDrawArea
      ? style
      : PaintStyle.stroke(
          strokeColor: style.fillColor,
          strokeGradient: style.fillGradient,
          shadow: style.shadow,
        );

  static bool _isColorOnlyFilter(StyleFilter? filter) =>
      filter == null || filter is ColorMatrixFilter || filter is TintFilter;

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    final source = geometry;
    if (hitAsArea) {
      if (source == null) {
        if (path.contains(point)) return true;
      } else {
        final local = point - offset;
        final bounds = source.bounds;
        if (bounds != null &&
            local.dx >= bounds.left &&
            local.dx <= bounds.right &&
            local.dy >= bounds.top &&
            local.dy <= bounds.bottom &&
            source.containsArea(local)) {
          return true;
        }
      }
    }
    final zoom = _zoom;
    final currentRadius = effectiveRadius;
    if (source?.kind == GeoPartKind.points && hitAsArea && !hitStroke) {
      return source!.hitsStroke(
        point - offset,
        math.max(0, accuracy),
        currentRadius,
        true,
      );
    }
    if (!hitStroke) return false;
    final currentStroke = resolveGeoScaledSize(
      strokeWidth,
      zoom,
      strokeScaleMode,
    );
    final tolerance =
        math.max(3.0 / zoom, currentStroke / 2) + math.max(0, accuracy);
    if (!boundary.contains(point, accuracy: tolerance)) return false;
    if (source != null) {
      return source.hitsStroke(
        point - offset,
        tolerance,
        currentRadius,
        hitAsArea,
      );
    }
    for (final (start, end) in _hitSegments) {
      final delta = end - start;
      final length = delta.distanceSquared;
      final t = length == 0
          ? 0.0
          : (((point.dx - start.dx) * delta.dx +
                        (point.dy - start.dy) * delta.dy) /
                    length)
                .clamp(0.0, 1.0);
      if ((point - (start + delta * t)).distanceSquared <=
          tolerance * tolerance) {
        return true;
      }
    }
    return false;
  }

  List<(Offset, Offset)> _buildHitSegments() {
    final result = <(Offset, Offset)>[];
    for (final metric in path.computeMetrics()) {
      final steps = math.max(1, (metric.length / 2).ceil());
      var previous = metric.getTangentForOffset(0)?.position;
      for (var i = 1; i <= steps; i++) {
        final current = metric
            .getTangentForOffset(metric.length * i / steps)
            ?.position;
        if (previous != null && current != null) {
          result.add((previous, current));
        }
        previous = current;
      }
    }
    return result;
  }

  @override
  void onDashChanged() => _dashPath = null;

  @override
  void onDraw(
    Canvas2 canvas,
    Boundary? viewport,
    PaintStyle style,
    double animateT,
  ) {
    if (animateT <= 0) return;
    if (!isClosed) style = lineStyle(style);
    final growing = animateT < 1;
    final data = geometry;
    final simple =
        !growing &&
        data != null &&
        dash.isEmpty &&
        style.shadow.isEmpty &&
        style.fillGradient == null &&
        style.strokeGradient == null &&
        _isColorOnlyFilter(fillStyleFilter) &&
        _isColorOnlyFilter(strokeStyleFilter);
    final tol = worldTolerance;
    if (simple &&
        data.kind == GeoPartKind.polygon &&
        tol > 0 &&
        data.bounds!.longestSide < (style.canDrawStroke ? tol * 0.5 : tol)) {
      return;
    }
    final currentRadius = effectiveRadius;
    final currentStroke = effectiveStrokeWidthFor(style);
    final clip = viewport?.asRect ?? canvas.getLocalClipBounds();
    final visible = clip
        .shift(-offset)
        .inflate(currentRadius + currentStroke * 2 + 1);
    if (simple &&
        data.kind == GeoPartKind.points &&
        !style.canDrawStroke &&
        style.fillColor?.a == 1) {
      final paint = getFillPaint(style)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = currentRadius * 2;
      data.drawPoints((origin, coords) {
        canvas.save();
        canvas.translate(origin.dx + offset.dx, origin.dy + offset.dy);
        canvas.drawRawPoints(PointMode.points, coords, paint);
        canvas.restore();
      }, visible);
      return;
    }

    Path drawn;
    Offset origin = Offset.zero;
    if (growing) {
      drawn = _pathAt(animateT);
    } else if (simple && clip.isFinite && !clip.isEmpty) {
      origin = data.bounds!.shift(offset).intersect(clip).center;
      final pathTol = data.kind == GeoPartKind.polygon ? tol * 0.5 : tol;
      drawn = data.path(
        radius: currentRadius,
        region: visible,
        origin: origin - offset,
        tolerance: pathTol,
      );
    } else {
      drawn = path;
    }
    if (origin != Offset.zero) {
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
    }
    if (isClosed && style.canDrawArea && (!growing || !style.canDrawStroke)) {
      canvas.drawPath(drawn, getFillPaint(style));
    }
    if (style.canDrawStroke && pathWidth != 0) {
      final stroke = dash.isEmpty
          ? drawn
          : growing
          ? drawn.dashPath(dash)
          : (_dashPath ??= path.dashPath(dash));
      canvas.drawPath(
        stroke,
        getStrokePaint(
          style,
          strokeWidth: strokeScaleMode == GeoScaleMode.world
              ? null
              : currentStroke,
        ),
      );
    }
    if (origin != Offset.zero) canvas.restore();
  }

  @override
  void onDrawShadow(
    Canvas2 canvas,
    List<BoxShadow> shadowList,
    double animateT,
  ) {
    if (animateT >= 1) {
      super.onDrawShadow(canvas, shadowList, animateT);
    } else if (animateT > 0) {
      drawShadows(canvas, _pathAt(animateT), shadowList);
    }
  }

  Path _pathAt(double t) {
    final result = Path();
    var remaining = _length * t;
    for (final metric in _metrics) {
      if (remaining <= 0) break;
      result.addPath(
        metric.extractPath(0, math.min(remaining, metric.length)),
        Offset.zero,
      );
      remaining -= metric.length;
    }
    return result;
  }

  @override
  Boundary onBoundary() => RectBoundary.fromRect(
    (geometry?.bounds?.shift(offset).inflate(radius) ?? path.getBounds())
        .inflate(hitStroke ? math.max(3, strokeWidth / 2) : 0),
  );

  @override
  List<Curve> onBuildSegments() => const [];

  @override
  Path getPath() => path;
}

typedef GeoShapeLayer = ({GeoPathShape shape, PaintStyle style});

/// 一个 Feature 保留一个交互节点，同时为集合内的点线面分别绘制样式
final class GeoFeatureShape extends Shape with ShapeMixin {
  final List<GeoShapeLayer> layers;
  final RTree<GeoPathShape>? _layerIndex;
  final bool useLayerStyle;
  final Offset? centroid;
  Path? _mergedPath;

  GeoFeatureShape(
    this.layers, {
    required this.useLayerStyle,
    this.centroid,
    super.dash,
  }) : _layerIndex = layers.length <= 8
           ? null
           : (RTree<GeoPathShape>((shape) => shape.boundary.asRect)
               ..addAll(layers.map((layer) => layer.shape)));

  // 阴影由各几何图层绘制，避免组合层重复绘制
  @override
  void onDrawShadow(
    Canvas2 canvas,
    List<BoxShadow> shadowList,
    double animateT,
  ) {}

  PaintStyle get defaultStyle => layers
      .map((layer) => layer.style)
      .firstWhere((style) => style.canDraw, orElse: () => PaintStyle.empty);

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    final index = _layerIndex;
    if (index == null) {
      return layers.any(
        (layer) => layer.shape.contains(point, accuracy: accuracy),
      );
    }
    final region = Rect.fromCircle(
      center: point,
      radius: math.max(0, accuracy),
    );
    return index.searchSingle(
          region,
          (shape) => shape.contains(point, accuracy: accuracy),
        ) !=
        null;
  }

  @override
  bool get supportsInlineAlpha =>
      layers.length == 1 &&
      fillStyleFilter == null &&
      strokeStyleFilter == null;

  @override
  bool hasSameMorphGeometry(Shape end) {
    if (end is! GeoFeatureShape || layers.length != end.layers.length) {
      return false;
    }
    for (var i = 0; i < layers.length; i++) {
      final a = layers[i].shape;
      final b = end.layers[i].shape;
      if (a.geometry == null ||
          !identical(a.geometry, b.geometry) ||
          a.offset != b.offset ||
          a.radius != b.radius) {
        return false;
      }
    }
    return true;
  }

  @override
  void onDashChanged() {
    for (final layer in layers) {
      layer.shape.dash = dash;
    }
  }

  @override
  Path? Function(double) prepareLerp(covariant Shape end) {
    if (hasSameMorphGeometry(end)) {
      final staticPath = getPath();
      return (_) => staticPath;
    }
    final morph = preparePathMorph(end);
    return (t) => morph?.lerp(t);
  }

  @override
  PaintStyle morphStyle(PaintStyle style) => super.morphStyle(
    layers.length == 1 && !layers.single.shape.isClosed
        ? GeoPathShape.lineStyle(style)
        : style,
  );

  @override
  bool get supportsMorphFill =>
      layers.length == 1 && layers.single.shape.supportsMorphFill;

  @override
  bool get supportsMorphStroke =>
      layers.length == 1 && layers.single.shape.supportsMorphStroke;

  @override
  bool get supportsPathMorph =>
      layers.length == 1 && layers.single.shape.supportsPathMorph;

  @override
  void onDraw(
    Canvas2 canvas,
    Boundary? viewport,
    PaintStyle style,
    double animateT,
  ) {
    final singleUsePassedStyle = layers.length == 1 && style.canDraw;
    for (final layer in layers) {
      layer.shape
        ..fillStyleFilter = fillStyleFilter
        ..strokeStyleFilter = strokeStyleFilter;
      layer.shape
        ..animationT = animationT
        ..pathWidth = pathWidth;
      final effectiveStyle = singleUsePassedStyle || !useLayerStyle
          ? style
          : layer.style;
      layer.shape.draw(canvas, viewport, effectiveStyle);
    }
  }

  @override
  Boundary onBoundary() => RectBoundary.fromRect(
    layers
        .map((layer) => layer.shape.boundary.asRect)
        .reduce((a, b) => a.expandToInclude(b)),
  );

  @override
  LabelResult labelPosition(LabelPosition pos) {
    final center = centroid;
    if (center != null &&
        (pos == LabelPosition.center || pos == LabelPosition.inside)) {
      return LabelResult(center, Alignment.center);
    }
    return super.labelPosition(pos);
  }

  @override
  List<Curve> onBuildSegments() => const [];

  @override
  Path getPath() {
    final cached = _mergedPath;
    if (cached != null) return cached;
    final path = Path();
    for (final layer in layers) {
      path.addPath(layer.shape.path, Offset.zero);
    }
    return _mergedPath = path;
  }

  @override
  void dispose() {
    for (final layer in layers) {
      layer.shape.dispose();
    }
    super.dispose();
  }
}
