import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

abstract class MarkElement extends ShapeElement {
  Mark get mark;

  LayoutAttr? _attr;
  int _shapeVersion = 0;
  int _styleVersion = 0;
  bool _disposed = false;

  // 缓存不含标签的节点绘制边界，避免绘制热路径重复计算并消除对 getStrokePaint/ShaderCacher 的误触
  Shape? _boundsShape;
  int _boundsGeoVersion = -1;
  int _boundsStyleVersion = -1;
  int _boundsMorphVersion = -1;
  Rect? _cachedNodePaintBounds;

  ///数据或布局切换时使尚未完成的异步结果失效
  void invalidatePendingSync() {
    _shapeVersion++;
    _styleVersion++;
  }

  List<Text2> labels = [];

  MarkElement(Context context) : super(context: context);

  String get id;

  @override
  Boundary get boundary => shape.boundary;

  /// 仅包含节点图形本身（描边、阴影与图形变换）的绘制范围，供 drawNode 剔除并按版本缓存
  Rect get nodePaintBounds {
    final s = shape;
    final geoVer = s.geometryVersion;
    final styVer = styleVersion;
    final morphVer = morphBoundsRevision.version;
    final cached = _cachedNodePaintBounds;
    if (cached != null &&
        identical(_boundsShape, s) &&
        _boundsGeoVersion == geoVer &&
        _boundsStyleVersion == styVer &&
        _boundsMorphVersion == morphVer) {
      return cached;
    }

    var bounds = s.boundary.asRect;
    final double width = _resolveStrokeWidth(s, style);
    bounds = bounds.inflate((width.isFinite ? width.abs() / 2 : 0) + 1);
    for (final shadow in style.shadow) {
      bounds = bounds.expandToInclude(bounds.shift(shadow.offset).inflate(shadow.blurRadius * 3 + shadow.spreadRadius));
    }
    if (s.scaleX != 1 || s.scaleY != 1 || !s.rotation.isZero || s.translateX != 0 || s.translateY != 0) {
      final origin = s.transformOrigin ?? s.boundary.boxCenter;
      final cos = s.rotation.cos;
      final sin = s.rotation.sin;
      final sx = s.scaleX;
      final sy = s.scaleY;
      final tx = s.translateX;
      final ty = s.translateY;
      final ox = origin.dx;
      final oy = origin.dy;

      double minX = double.infinity;
      double minY = double.infinity;
      double maxX = double.negativeInfinity;
      double maxY = double.negativeInfinity;

      void expandCorner(double px, double py) {
        final dx = (px - ox) * sx;
        final dy = (py - oy) * sy;
        final rx = ox + dx * cos - dy * sin + tx;
        final ry = oy + dx * sin + dy * cos + ty;
        if (rx < minX) minX = rx;
        if (rx > maxX) maxX = rx;
        if (ry < minY) minY = ry;
        if (ry > maxY) maxY = ry;
      }

      expandCorner(bounds.left, bounds.top);
      expandCorner(bounds.right, bounds.top);
      expandCorner(bounds.left, bounds.bottom);
      expandCorner(bounds.right, bounds.bottom);
      bounds = Rect.fromLTRB(minX, minY, maxX, maxY);
    }

    _boundsShape = s;
    _boundsGeoVersion = geoVer;
    _boundsStyleVersion = styVer;
    _boundsMorphVersion = morphVer;
    _cachedNodePaintBounds = bounds;
    return bounds;
  }

  double _resolveStrokeWidth(Shape s, PaintStyle style) {
    final filter = s.strokeStyleFilter;
    if (filter == null || filter is ColorMatrixFilter || filter is TintFilter) {
      final pw = s.pathWidth;
      if (pw != null && pw >= 0) {
        return pw;
      }
      return style.strokeWidth;
    }
    return style.asPaint(true, styleFilter: filter, strokeWidth: s.pathWidth).strokeWidth;
  }

  /// 空间索引同时包含标签、描边、阴影与图形变换
  Rect get paintBounds {
    var bounds = nodePaintBounds;
    for (final label in labels) {
      if (label.show) bounds = bounds.expandToInclude(label.paintBounds);
    }
    return bounds;
  }

  @override
  void dispose() {
    _disposed = true;
    invalidatePendingSync();
    disposeLabel();
    clearAttr();
    cleanState();
    super.dispose();
  }

  void disposeLabel() {
    disposeList(labels);
    labels = [];
  }

  @override
  void onStateChange() {
    applyStateResolver();
  }

  void applyStateResolver() {
    shape.setStyleFilter(mark.stateResolver(status));
  }

  @override
  void draw(Canvas2 canvas, [Boundary? viewPort]) {
    if (removed) {
      return;
    }
    drawNode(canvas, viewPort);
    drawLabel(canvas, viewPort);
  }

  void drawNode(Canvas2 canvas, [Boundary? viewPort]) {
    if (viewPort != null && !viewPort.asRect.overlaps(nodePaintBounds)) return;
    shape.draw(canvas, null, style);
  }

  void drawLabel(Canvas2 canvas, [Boundary? viewPort]) {
    final labelViewport = mark.label?.ignoreViewportClip == true || !mark.clip ? null : viewPort;
    for (var label in labels) {
      label.draw(canvas, labelViewport);
    }
  }

  LayoutAttr? get attr => _attr;

  set attr(LayoutAttr? v) {
    if (identical(v, _attr)) {
      return;
    }
    _attr?.dispose();
    _attr = v;
    invalidatePendingSync();
  }

  void clearAttr() {
    invalidatePendingSync();
    _attr?.dispose();
    _attr = null;
  }

  ///转移布局属性所有权时解除当前元素的引用
  @internal
  LayoutAttr? detachAttr() {
    final result = _attr;
    _attr = null;
    return result;
  }

  ///同步构建 Shape；只有异步 ShapeBuilder 才会返回 Future
  FutureOr<void> syncShape(MarkView view, {List<double>? dash, ShapeSpec? type, LineStyle? lineStyle}) {
    if (_disposed) return Future<void>.value();
    final version = ++_shapeVersion;
    final result = onSyncShape(view, dash: dash, type: type, lineStyle: lineStyle);
    if (result is Future<Shape>) {
      return result.then((shape) {
        if (_disposed || version != _shapeVersion) {
          if (!identical(shape, this.shape)) shape.dispose();
          return;
        }
        this.shape = shape;
        applyStateResolver();
      });
    }
    shape = result;
    applyStateResolver();
  }

  @protected
  FutureOr<Shape> onSyncShape(MarkView view, {List<double>? dash, ShapeSpec? type, LineStyle? lineStyle}) {
    final a = attr;
    if (a == null) {
      return EmptyShape();
    }
    type ??= generateShapeType();
    return a.toShape(view, this, type, lineStyle ?? mark.lineStyle, dash ?? const []);
  }

  /// 几何更新保留现有图形，自定义构建器仍走完整构建流程
  bool updateShapePosition(MarkView view) {
    if (_disposed || mark.shapeBuilder != null || view.context.option.shapeBuilders.isNotEmpty) return false;
    if (updateElementPositions(view)) {
      _shapeVersion++;
      applyStateResolver();
      return true;
    }
    return false;
  }

  @protected
  bool updateElementPositions(MarkView view) => attr?.updateShapePosition(view, this) ?? false;

  FutureOr<void> syncShapePosition(MarkView view, {LineStyle? lineStyle}) {
    if (updateShapePosition(view)) return null;
    return syncShape(view, lineStyle: lineStyle);
  }

  ///同步解析样式；只有样式来源异步时才返回 Future
  FutureOr<void> syncStyle() {
    if (_disposed) return Future<void>.value();
    final version = ++_styleVersion;
    final result = onSyncStyle();
    if (result is Future<PaintStyle>) {
      return result.then((style) {
        if (_disposed || version != _styleVersion) return;
        this.style = style;
        applyStateResolver();
      });
    }
    style = result;
    applyStateResolver();
  }

  @protected
  FutureOr<PaintStyle> onSyncStyle();

  TooltipItem? buildTooltipItem(MarkView view, Tooltip toolTip);

  ShapeSpec generateShapeType() {
    ShapeSpec shapeType;
    final node = this;
    if (node is LeafElement) {
      shapeType = node.datum.shape?.type ?? mark.defaultShape;
    } else {
      shapeType = mark.defaultShape;
    }
    return shapeType;
  }

  AnimData? animSpecOf(AnimationSpec? config, DiffType type) {
    return config?.specOf(type);
  }

  CoordView? get coord => context.viewManager.coordViewOfMark(mark);
}
