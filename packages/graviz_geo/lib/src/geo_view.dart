import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:geotypes/geotypes.dart' as gt;
import 'package:graviz/graviz.dart';

import 'geo_layout.dart';
import 'geo_mark.dart';
import 'geo_parser.dart';
import 'geo_path_builder.dart';
import 'geo_projection.dart';
import 'geo_roam.dart';
import 'geo_shape.dart';
import 'geo_tile.dart';
import 'geo_tile_cache.dart';

enum _BatchKind { none, pointFill, pointStroked, line, polygon }

/// 复用核心视图的数据节点、动画和瓦片缓存生命周期
class GeoView
    extends
        CoreMarkView<
          List<GeoFeature>,
          GeoFeature,
          MarkLayoutRuntime<GeoFeature>,
          GeoMark
        > {
  GeoView(super.context, super.mark);

  Rect? _contentBounds;
  Rect? _fittedBounds;
  GeoProjection? _resolvedProjection;
  GeoPathBuilder? _fittedBuilder;
  List<double>? _runtimeRotate;
  bool _geometryDirty = true;
  String? _layerCacheKey;
  final Map<gt.GeometryObject?, GeoTileLayer> _layerCache = Map.identity();

  /// 当前图层投影后的内容包围盒（用于漫游边界约束与视角聚焦）
  Rect? get contentBounds => _contentBounds;

  void setContentBounds(Rect? bounds) {
    _contentBounds = bounds;
  }

  /// 当前已完成拟合的投影配置（含 scale 与 translate）
  GeoProjection? get resolvedProjection => _resolvedProjection;

  /// 基于拟合后投影参数的运行时坐标换算器（供 GeoController 使用）
  GeoPathBuilder? get fittedBuilder {
    final cached = _fittedBuilder;
    if (cached != null) return cached;
    final proj = _resolvedProjection;
    final bounds = _fittedBounds;
    if (proj == null || bounds == null) return null;
    return _fittedBuilder = GeoPathBuilder(
      bounds: bounds,
      features: const [],
      padding: mark.padding,
      projection: proj,
      normalizeWinding: mark.normalizeWinding,
    );
  }

  void setResolvedProjection(GeoProjection? projection, Rect bounds) {
    _resolvedProjection = projection;
    _fittedBounds = bounds;
    _fittedBuilder = null;
  }

  /// 获取与当前投影签名匹配的几何层缓存，用于筛选与专题图属性更新时跳过重复投影
  Map<gt.GeometryObject?, GeoTileLayer> layerCacheFor(String key) {
    if (_layerCacheKey != key) {
      _layerCacheKey = key;
      _layerCache.clear();
    }
    return _layerCache;
  }

  void clearLayerCache() {
    _layerCacheKey = null;
    _layerCache.clear();
  }

  @override
  void releaseKeyframeResources() {
    clearLayerCache();
    _fittedBuilder = null;
    super.releaseKeyframeResources();
  }

  @override
  void dispose() {
    clearLayerCache();
    _fittedBuilder = null;
    _resolvedProjection = null;
    super.dispose();
  }

  /// 当前生效的球面旋转角 [lambda, phi, gamma]
  List<double> get effectiveRotate =>
      _runtimeRotate ?? mark.projection.rotate ?? const [0.0, 0.0, 0.0];

  /// 当前生效的投影配置（叠加运行时球面旋转）
  GeoProjection get effectiveProjection => _runtimeRotate == null
      ? mark.projection
      : mark.projection.copyWith(rotate: _runtimeRotate);

  /// 运行时更新球面旋转角并触发重新投影（如正射地球拖拽旋转）
  void setRuntimeRotate(List<double> rotate) {
    _runtimeRotate = List<double>.of(rotate, growable: false);
    _geometryDirty = true;
    requestLayout(LayoutReason.forceLayout);
  }

  @override
  int get zIndex => mark.zIndex == 0 ? super.zIndex : mark.zIndex;

  @override
  bool get isInteractive => mark.interactive && super.isInteractive;

  @override
  bool get enableTileCache =>
      !inAnimation &&
      mark.tileCache &&
      contextNull?.option.advanceConfig.enableMarkTiling == true;

  double get cameraScale =>
      math.max(coord.contentScale.dx.abs(), coord.contentScale.dy.abs());

  @override
  TileCacher createTileCacher(TileMeta meta) => GeoTileCacher(
    meta: meta,
    devicePixelRatio: context.devicePixelRatio,
    cameraScale: () => cameraScale,
    maxTextureBytes: mark.maxTextureBytes,
    rasterize: mark.useImageTileCache,
    maxCachedTileCount: context.option.advanceConfig.maxCacheMarkTiles,
  );

  late final _points = Float32List(4096);

  @override
  void setNodeSet(Iterable<Element> newSet) {
    _geometryDirty = true;
    super.setNodeSet(newSet);
  }

  @override
  void onElementRepaintRequested(Element element) {
    _geometryDirty = true;
    super.onElementRepaintRequested(element);
  }

  @override
  Future<void> onUpdateShapePosition({
    List<MarkElement>? nodes,
    List<MarkElement>? edges,
  }) {
    _geometryDirty = true;
    return super.onUpdateShapePosition(nodes: nodes, edges: edges);
  }

  @override
  void onThemeChange(ChartTheme oldTheme, ChartTheme newTheme) {
    _geometryDirty = true;
    super.onThemeChange(oldTheme, newTheme);
  }

  @override
  void onConsumeDirtyArea(DirtyArea dirtyArea) {
    // 动静分离：悬停/选中高亮与独立标签刷新不击穿底层静态几何瓦片缓存
    if (dirtyArea.isFull || _geometryDirty || !enableTileCache) {
      _geometryDirty = false;
      super.onConsumeDirtyArea(dirtyArea);
    }
  }

  @override
  Element? hitTestElement(Offset offset) {
    if (!isInteractive) return null;
    final radius = 4.0 / math.max(cameraScale, 1e-6);
    final rect = Rect.fromCircle(center: offset, radius: radius);
    final result = elementStore.search(rect);
    if (result.length > 1) {
      result.sort((a, b) => a.drawOrder.compareTo(b.drawOrder));
    }
    for (var i = result.length - 1; i >= 0; i--) {
      final node = result[i];
      if (node.contains(offset)) {
        return node;
      }
    }
    return null;
  }

  @override
  List<Element> hitTestElements(Offset localPosition) {
    if (!isInteractive) return [];
    final resultList = <Element>[];
    final radius = 4.0 / math.max(cameraScale, 1e-6);
    final rect = Rect.fromCircle(center: localPosition, radius: radius);
    final result = elementStore.search(rect);
    if (result.length > 1) {
      result.sort((a, b) => a.drawOrder.compareTo(b.drawOrder));
    }
    for (var i = result.length - 1; i >= 0; i--) {
      final node = result[i];
      if (node.contains(localPosition)) {
        resultList.add(node);
      }
    }
    return resultList;
  }

  @override
  void onDraw(Canvas2 canvas) {
    super.onDraw(canvas);
    if (inAnimation) return;
    final viewport = RectBoundary.fromRect(visibleContentBox);
    List<Element>? visible;

    // 1. 瓦片模式下在静态瓦片之上独立矢量叠画高亮/选中/失活要素（0 瓦片失效且置顶防压边）
    if (enableTileCache) {
      visible = queryDrawElements(viewport);
      List<MarkElement>? secondary;
      List<MarkElement>? elevated;
      for (final element in visible) {
        if (element is! MarkElement ||
            element.removed ||
            !vertexElementSet.contains(element)) {
          continue;
        }
        final isElevated = _isElevatedElement(element);
        if (isElevated) {
          (elevated ??= <MarkElement>[]).add(element);
        } else if (_hasDynamicVisualState(element)) {
          (secondary ??= <MarkElement>[]).add(element);
        }
      }
      if (secondary != null || elevated != null) {
        coord.paintContent(canvas, () {
          if (secondary != null) {
            for (final element in secondary) {
              element.drawNode(canvas, viewport);
            }
          }
          if (elevated != null) {
            for (final element in elevated) {
              element.drawNode(canvas, viewport);
            }
          }
        });
      }
    }

    // 2. 标签在几何与高亮之上独立绘制，默认保持屏幕恒定字号
    if (mark.label == null) return;
    visible ??= queryDrawElements(viewport);
    _drawLabels(canvas, viewport, visible);
  }

  void _drawLabels(Canvas2 canvas, Boundary viewport, List<Element> elements) {
    final mode = mark.labelScaleMode;
    if (mode == GeoScaleMode.world) {
      coord.paintContent(canvas, () {
        for (final element in elements) {
          if (element is MarkElement &&
              !element.removed &&
              vertexElementSet.contains(element)) {
            element.drawLabel(canvas, viewport);
          }
        }
      });
      return;
    }

    final zoom = cameraScale;
    final labelScale = mode == GeoScaleMode.screen
        ? 1.0
        : math.sqrt(math.max(zoom, 1e-6));
    final clipRect = mark.label?.ignoreViewportClip == true || !mark.clip
        ? null
        : selfBox;
    for (final element in elements) {
      if (element is! MarkElement ||
          element.removed ||
          !vertexElementSet.contains(element)) {
        continue;
      }
      for (final label in element.labels) {
        if (!label.show || label.alpha <= 0) continue;
        final anchor = label.offset;
        final viewAnchor = coord.contentToView(anchor);
        if (clipRect != null) {
          final rawBounds = label.paintBounds;
          final dx = viewAnchor.dx - anchor.dx;
          final dy = viewAnchor.dy - anchor.dy;
          final viewBounds = labelScale == 1.0
              ? rawBounds.shift(Offset(dx, dy))
              : Rect.fromCenter(
                  center: viewAnchor + (rawBounds.center - anchor) * labelScale,
                  width: rawBounds.width * labelScale,
                  height: rawBounds.height * labelScale,
                );
          if (!clipRect.overlaps(viewBounds)) continue;
        }
        canvas.save();
        canvas.translate(viewAnchor.dx, viewAnchor.dy);
        if (labelScale != 1.0) {
          canvas.scale(labelScale, labelScale);
        }
        canvas.translate(-anchor.dx, -anchor.dy);
        label.draw(canvas, null);
        canvas.restore();
      }
    }
  }

  static bool _isElevatedElement(MarkElement element) =>
      element.containsState(NodeState.active) ||
      element.containsState(NodeState.selected);

  static bool _hasDynamicVisualState(MarkElement element) {
    final shape = element.shape;
    return element.status.isNotEmpty ||
        shape.fillStyleFilter != null ||
        shape.strokeStyleFilter != null ||
        shape.scaleX != 1 ||
        shape.scaleY != 1 ||
        shape.translateX != 0 ||
        shape.translateY != 0 ||
        !shape.rotation.isZero;
  }

  @override
  PaintResult onDrawEdges(Canvas2 canvas, Boundary viewPort) =>
      edgeElementSet.isEmpty
      ? PaintResult.none
      : super.onDrawEdges(canvas, viewPort);

  @override
  PaintResult onDrawNodes(Canvas2 canvas, Boundary viewPort) {
    if (inAnimation) {
      return super.onDrawNodes(canvas, viewPort);
    }
    final candidates = queryDrawElements(viewPort);
    if (candidates.isEmpty) return PaintResult.none;
    final recordingStatic = enableTileCache;
    final origin = viewPort.asRect.topLeft;
    final zoom = cameraScale;
    var used = 0;
    Path? batchPath;
    PaintStyle? batchStyle;
    var batchKind = _BatchKind.none;
    var diameter = 0.0;
    var batchStrokeWidth = 0.0;
    var painted = false;
    List<MarkElement>? elevated;

    void flush() {
      if (batchStyle == null || batchKind == _BatchKind.none) return;
      switch (batchKind) {
        case _BatchKind.pointFill:
          if (used > 0) {
            canvas.save();
            canvas.translate(origin.dx, origin.dy);
            final paint = batchStyle!.asPaint(true, strokeWidth: diameter)
              ..color = batchStyle!.fillColor!
              ..strokeCap = StrokeCap.round;
            canvas.drawRawPoints(
              PointMode.points,
              Float32List.sublistView(_points, 0, used),
              paint,
            );
            canvas.restore();
            used = 0;
            painted = true;
          }
        case _BatchKind.pointStroked:
          if (used > 0) {
            final points = Float32List.sublistView(_points, 0, used);
            canvas.save();
            canvas.translate(origin.dx, origin.dy);
            final outerPaint =
                batchStyle!.asPaint(
                    true,
                    strokeWidth: diameter + batchStrokeWidth,
                  )
                  ..color = batchStyle!.strokeColor!
                  ..strokeCap = StrokeCap.round;
            canvas.drawRawPoints(PointMode.points, points, outerPaint);
            final innerPaint = batchStyle!.asPaint(true, strokeWidth: diameter)
              ..color = batchStyle!.fillColor!
              ..strokeCap = StrokeCap.round;
            canvas.drawRawPoints(PointMode.points, points, innerPaint);
            canvas.restore();
            used = 0;
            painted = true;
          }
        case _BatchKind.line:
          if (batchPath != null) {
            canvas.save();
            canvas.translate(origin.dx, origin.dy);
            canvas.drawPath(
              batchPath!,
              batchStyle!.asPaint(true, strokeWidth: batchStrokeWidth),
            );
            canvas.restore();
            batchPath = null;
            painted = true;
          }
        case _BatchKind.polygon:
          if (batchPath != null) {
            canvas.save();
            canvas.translate(origin.dx, origin.dy);
            if (batchStyle!.canDrawArea) {
              canvas.drawPath(batchPath!, batchStyle!.asPaint(false));
            }
            if (batchStyle!.canDrawStroke) {
              canvas.drawPath(
                batchPath!,
                batchStyle!.asPaint(true, strokeWidth: batchStrokeWidth),
              );
            }
            canvas.restore();
            batchPath = null;
            painted = true;
          }
        case _BatchKind.none:
          break;
      }
      batchStyle = null;
      batchKind = _BatchKind.none;
    }

    for (final element in candidates) {
      if (element is! MarkElement ||
          element.removed ||
          !vertexElementSet.contains(element)) {
        continue;
      }
      if (!recordingStatic && _isElevatedElement(element)) {
        (elevated ??= <MarkElement>[]).add(element);
        continue;
      }
      final shape = element.shape;
      final part = shape is GeoFeatureShape && shape.layers.length == 1
          ? shape.layers.single
          : null;
      final style =
          shape is GeoFeatureShape && shape.useLayerStyle && part != null
          ? part.style
          : element.style;
      final data = part?.shape.geometry;
      final plain =
          data != null &&
          shape.alpha == 1 &&
          shape.morphState == null &&
          shape.animationT == null &&
          shape.clipBox == null &&
          shape.translateX == 0 &&
          shape.translateY == 0 &&
          shape.rotation.isZero &&
          shape.scaleX == 1 &&
          shape.scaleY == 1 &&
          shape.dash.isEmpty &&
          shape.pathWidth == null &&
          (recordingStatic ||
              (shape.fillStyleFilter == null &&
                  shape.strokeStyleFilter == null)) &&
          element.colorFilter == null &&
          style.shadow.isEmpty &&
          style.fillGradient == null &&
          style.strokeGradient == null;

      final _BatchKind kind;
      if (!plain) {
        kind = _BatchKind.none;
      } else if (data.kind == GeoPartKind.points && style.fillColor?.a == 1) {
        if (!style.canDrawStroke) {
          kind = _BatchKind.pointFill;
        } else if (style.strokeColor?.a == 1) {
          kind = _BatchKind.pointStroked;
        } else {
          kind = _BatchKind.none;
        }
      } else if (data.kind == GeoPartKind.line &&
          style.canDrawStroke &&
          style.strokeColor?.a == 1 &&
          !style.canDrawArea) {
        kind = _BatchKind.line;
      } else if (data.kind == GeoPartKind.polygon &&
          (!style.canDrawArea || style.fillColor?.a == 1) &&
          (!style.canDrawStroke || style.strokeColor?.a == 1)) {
        kind = _BatchKind.polygon;
      } else {
        kind = _BatchKind.none;
      }

      if (kind == _BatchKind.none) {
        flush();
        if (recordingStatic &&
            (shape.fillStyleFilter != null ||
                shape.strokeStyleFilter != null)) {
          final prevFill = shape.fillStyleFilter;
          final prevStroke = shape.strokeStyleFilter;
          shape
            ..fillStyleFilter = null
            ..strokeStyleFilter = null;
          try {
            element.drawNode(canvas, viewPort);
          } finally {
            shape
              ..fillStyleFilter = prevFill
              ..strokeStyleFilter = prevStroke;
          }
        } else {
          element.drawNode(canvas, viewPort);
        }
        painted = true;
        continue;
      }

      final child = part!.shape;
      final tol = child.worldTolerance;
      if (kind == _BatchKind.polygon &&
          tol > 0 &&
          data!.bounds!.longestSide < (style.canDrawStroke ? tol * 0.5 : tol)) {
        continue;
      }
      final effectiveRadius = child.effectiveRadius;
      final effectiveStroke = resolveGeoScaledSize(
        style.strokeWidth,
        zoom,
        mark.strokeScaleMode,
      );
      final isPoint =
          kind == _BatchKind.pointFill || kind == _BatchKind.pointStroked;
      final size = isPoint ? effectiveRadius * 2 : 0.0;
      if (batchKind != kind ||
          batchStyle != style ||
          diameter != size ||
          batchStrokeWidth != effectiveStroke) {
        flush();
      }
      batchKind = kind;
      batchStyle = style;
      diameter = size;
      batchStrokeWidth = effectiveStroke;
      final visible = viewPort.asRect
          .shift(-child.offset)
          .inflate(effectiveRadius + effectiveStroke * 2 + 1);
      if (isPoint) {
        data!.drawPoints((base, coords) {
          final dx = base.dx + child.offset.dx - origin.dx,
              dy = base.dy + child.offset.dy - origin.dy;
          for (var i = 0; i < coords.length; i += 2) {
            if (used == _points.length) {
              flush();
              batchKind = kind;
              batchStyle = style;
              diameter = size;
              batchStrokeWidth = effectiveStroke;
            }
            _points[used++] = dx + coords[i];
            _points[used++] = dy + coords[i + 1];
          }
        }, visible);
      } else {
        final pathTol = kind == _BatchKind.polygon ? tol * 0.5 : tol;
        data!.path(
          radius: 0,
          region: visible,
          origin: origin - child.offset,
          tolerance: pathTol,
          into: batchPath ??= Path(),
        );
      }
    }
    flush();

    if (elevated != null) {
      for (final element in elevated) {
        element.drawNode(canvas, viewPort);
        painted = true;
      }
    }
    return painted ? PaintResult.painted : PaintResult.none;
  }

  @override
  void requestLayout(LayoutReason reason) {
    if (reason == LayoutReason.dataChange) {
      final ctx = contextNull;
      if (ctx != null) {
        GeoLayout.invalidateCoordFitCache(ctx, ctx.coordKeyOfMark(mark));
      }
      if (parent is CoordView) {
        final coord = parent as CoordView;
        for (final view in coord.children.whereType<GeoView>()) {
          if (!identical(view, this) && view.mark.fitFeatures == null) {
            view.markSelfDirtyLayout(reason);
          }
        }
      }
    }
    super.requestLayout(reason);
  }
}
