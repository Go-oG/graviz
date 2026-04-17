import 'dart:ui';

import 'package:collection/collection.dart';
import 'package:flutter/painting.dart' show MatrixUtils;
import 'package:graviz/graviz.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4;

/// 绘制两个关键帧之间预先准备的元素过渡
class KeyframeTransitionScene {
  /// 低于该透明度的内容对最终像素没有可见贡献，直接跳过
  static const double _alphaEpsilon = 0.5 / 255.0;

  final KeyframeMatchResult<KeyframeVisualElement> matchResult;
  final Map<MarkView, _ViewPaintContext> _contexts = Map.identity();
  final List<_Visual> _sources = [];
  final List<_Visual> _targets = [];
  final List<_DrawTask> _tasks = [];
  final Map<(_ViewPaintContext, _ViewPaintContext), _MorphSpace> _spaces = {};
  final List<_TaskSpatialIndex> _spatialIndices = [];
  final List<_DrawTask> _unindexedTasks = [];
  int _drawVersion = 0;

  KeyframeTransitionScene(this.matchResult) {
    final visuals = Map<KeyframeVisualElement, _Visual>.identity();
    final layers = Map<KeyframeFrame, Map<MarkView, int>>.identity();
    _Visual visual(KeyframeVisualElement value, bool source) => visuals.putIfAbsent(value, () {
      final context = _contexts.putIfAbsent(value.view, () => _ViewPaintContext(value.view));
      final frameLayers = layers.putIfAbsent(value.frame, () {
        final result = Map<MarkView, int>.identity();
        for (final view in value.frame.markViews) {
          result[view] = result.length;
        }
        return result;
      });
      final item = _Visual(value, context, frameLayers[value.view] ?? value.view.zIndex, visuals.length);
      (source ? _sources : _targets).add(item);
      if (_hasLabels(value.element)) (source ? context.sourceLabels : context.targetLabels).add(item);
      return item;
    });

    void pair(_Visual source, _Visual target) {
      final space = _spaces.putIfAbsent((
        source.context,
        target.context,
      ), () => _MorphSpace(source.context, target.context));
      _tasks.add(_DrawTask(source, target, space));
    }

    for (final transition in matchResult.transitions) {
      final from = [for (final item in transition.from) visual(item.value, true)];
      final to = [for (final item in transition.to) visual(item.value, false)];
      switch (transition.type) {
        case KeyframeTransitionType.update:
          pair(from.single, to.single);
        case KeyframeTransitionType.split:
          for (final target in to) {
            pair(from.single, target);
          }
        case KeyframeTransitionType.merge:
          for (final source in from) {
            pair(source, to.single);
          }
        case KeyframeTransitionType.enter:
          _tasks.add(_DrawTask(null, to.single, null));
        case KeyframeTransitionType.exit:
          _tasks.add(_DrawTask(from.single, null, null));
      }
    }
    _sources.sort(_compareVisuals);
    _targets.sort(_compareVisuals);
    _tasks.sort((a, b) => _compareVisuals(a.target ?? a.source!, b.target ?? b.source!));
    final groups = <_MorphSpace, List<_DrawTask>>{};
    for (var index = 0; index < _tasks.length; index++) {
      final task = _tasks[index];
      task.order = index;
      final space = task.space;
      if (space == null) {
        _unindexedTasks.add(task);
      } else {
        groups.putIfAbsent(space, () => []).add(task);
      }
    }
    for (final entry in groups.entries) {
      if (entry.value.length >= 512) {
        _spatialIndices.add(_TaskSpatialIndex(entry.key, entry.value));
      } else {
        _unindexedTasks.addAll(entry.value);
      }
    }
  }

  Iterable<_DrawTask> _visibleTasks(Rect rootClip) {
    if (_spatialIndices.isEmpty) return _tasks;
    final selections = <List<_DrawTask>?>[];
    var filtered = false;
    for (final index in _spatialIndices) {
      final selected = index.select(rootClip);
      selections.add(selected);
      filtered = filtered || selected != null;
    }
    if (!filtered) return _tasks;
    final result = <_DrawTask>[..._unindexedTasks];
    for (var i = 0; i < selections.length; i++) {
      result.addAll(selections[i] ?? _spatialIndices[i].tasks);
    }
    // 空间查询不保证顺序，按既有绘制序号恢复遮挡关系
    result.sort((a, b) => a.order.compareTo(b.order));
    return result;
  }

  void draw(Canvas2 canvas, ViewNode coordinateRoot, double progress) {
    final t = progress.clamp(0.0, 1.0);
    _drawVersion++;
    for (final context in _contexts.values) {
      context.update(coordinateRoot);
    }
    final rootClip = canvas.getLocalClipBounds();
    Map<_MorphSpace, Rect?>? spaceViewports;
    Object? batch;
    Boundary? viewport;
    void endBatch() {
      if (batch != null) canvas.restore();
      batch = null;
    }

    void beginBatch(Object key) {
      if (identical(batch, key)) return;
      endBatch();
      canvas.save();
      batch = key;
      final context = key is _MorphSpace ? key.source : key as _ViewPaintContext;
      if (key is _MorphSpace) {
        key.applyClips(canvas);
      } else {
        context.applyClips(canvas);
      }
      canvas.transform((key is _MorphSpace ? key.matrix : context.matrix).storage);
      viewport = RectBoundary.fromRect(canvas.getLocalClipBounds());
    }

    void drawNode(_Visual visual, double alpha) {
      if (alpha <= _alphaEpsilon ||
          visual.value.element.removed ||
          visual.drawVersion == _drawVersion ||
          visual.context.opacity <= 0) {
        return;
      }
      beginBatch(visual.context);
      _drawLocalNode(canvas, visual, alpha, viewport!);
    }

    try {
      if (t <= 0 || t >= 1) {
        for (final item in t <= 0 ? _sources : _targets) {
          drawNode(item, 1);
        }
      } else {
        for (final space in _spaces.values) {
          space.update(t);
        }
        final visibleTasks = _spatialIndices.isEmpty ? _tasks : _visibleTasks(rootClip);
        for (final task in visibleTasks) {
          final source = task.source;
          final target = task.target;
          if (source == null) {
            drawNode(target!, t);
          } else if (target == null) {
            drawNode(source, 1 - t);
          } else {
            final a = source.value.element;
            final b = target.value.element;
            final space = task.space!;
            // 在开启裁剪和变换前先用空间的保守视口剔除，避免为不可见元素付出状态切换
            final viewports = spaceViewports ??= <_MorphSpace, Rect?>{};
            final spaceViewport = viewports.putIfAbsent(space, () => space.contentViewport(rootClip));
            if (spaceViewport != null && !task.isVisible(spaceViewport, _drawVersion)) {
              continue;
            }
            if (a.removed ||
                b.removed ||
                a.shape is EmptyShape ||
                b.shape is EmptyShape ||
                !space.compatible ||
                !_sameShapeTransform(a.shape, b.shape)) {
              drawNode(source, 1 - t);
              drawNode(target, t);
              continue;
            }
            final opacity = lerpDouble(
              a.shape.alpha * source.context.opacity,
              b.shape.alpha * target.context.opacity,
              t,
            )!;
            if (opacity <= _alphaEpsilon) continue;
            beginBatch(space);
            if (task.sameGeometry) {
              b.shape.drawGeometry(canvas, task.styleAt(t, _drawVersion), opacity);
              continue;
            }
            final native = task.nativeTweenAt(_drawVersion);
            if (native != null && b.shape.drawNativeTween(canvas, native, t, task.styleAt(t, _drawVersion), opacity)) {
              continue;
            }
            final path = task.interpolate(t, _drawVersion);
            if (path == null) {
              drawNode(source, 1 - t);
              drawNode(target, t);
            } else {
              // 任务已经用两端保守边界做过剔除，绘制时不再重复计算插值路径边界
              b.shape.drawMorph(
                canvas,
                MorphState(path: path, style: task.styleAt(t, _drawVersion)),
                opacity: opacity,
                cull: false,
                paintBounds: task.paintBounds,
              );
            }
          }
        }
      }
    } finally {
      endBatch();
    }

    // 标签按逻辑元素分组绘制，拆分和合并不会重复叠加同一个标签
    for (final context in _contexts.values) {
      _drawLabels(canvas, context, t);
    }
  }

  static final Paint _layerPaint = Paint();

  void _drawLocalNode(Canvas2 canvas, _Visual visual, double alpha, Boundary viewport) {
    final element = visual.value.element;
    visual.drawVersion = _drawVersion;
    final context = visual.context;
    final shape = element.shape;
    final filter = context.colorFilter;
    if (filter != null) {
      _layerPaint
        ..color = const Color(0xFFFFFFFF)
        ..colorFilter = filter;
      canvas.saveLayer(_layerBounds(element), _layerPaint);
    }
    shape.drawWithOpacity(canvas, _hasShapeTransform(shape) ? null : viewport, element.style, alpha * context.opacity);
    if (filter != null) canvas.restore();
  }

  /// 颜色滤镜与标签层使用紧致边界，避免全屏离屏合成
  Rect? _layerBounds(MarkElement element) {
    final shape = element.shape;
    if (_hasShapeTransform(shape)) return null;
    var rect = element.boundary.asRect;
    if (!rect.isFinite) return null;
    rect = rect.inflate(element.style.strokeWidth.abs());
    for (final shadow in element.style.shadow) {
      final spread = shadow.spreadRadius > 0 ? shadow.spreadRadius : 0;
      rect = rect.expandToInclude(
        rect.shift(shadow.offset).inflate(shadow.blurRadius * 3 + spread + element.style.strokeWidth.abs()),
      );
    }
    return rect.isEmpty ? null : rect;
  }

  void _drawLabels(Canvas2 canvas, _ViewPaintContext context, double t) {
    if (context.opacity <= 0) return;
    final sourceAlpha = 1 - t;
    final targetAlpha = t;
    final drawSource = sourceAlpha > _alphaEpsilon && context.sourceLabels.isNotEmpty;
    final drawTarget = targetAlpha > _alphaEpsilon && context.targetLabels.isNotEmpty;
    if (!drawSource && !drawTarget) return;
    canvas.save();
    context.applyClips(canvas);
    canvas.transform(context.matrix.storage);
    final viewport = RectBoundary.fromRect(canvas.getLocalClipBounds());
    if (drawSource) {
      _drawLabelSide(
        canvas,
        context,
        context.sourceLabels,
        sourceAlpha * context.opacity,
        source: true,
        viewport: viewport,
      );
    }
    if (drawTarget) {
      _drawLabelSide(
        canvas,
        context,
        context.targetLabels,
        targetAlpha * context.opacity,
        source: false,
        viewport: viewport,
      );
    }
    canvas.restore();
  }

  void _drawLabelSide(
    Canvas2 canvas,
    _ViewPaintContext context,
    List<_Visual> visuals,
    double opacity, {
    required bool source,
    required Boundary viewport,
  }) {
    final layered = opacity < 1 || context.colorFilter != null;
    if (layered) {
      _layerPaint
        ..color = const Color(0xFFFFFFFF).withValues(alpha: opacity)
        ..colorFilter = context.colorFilter;
      canvas.saveLayer(context.labelLayerBounds(source), _layerPaint);
    }
    for (final visual in visuals) {
      final element = visual.value.element;
      if (!element.removed) element.drawLabel(canvas, viewport);
    }
    if (layered) canvas.restore();
  }
}

bool _hasShapeTransform(Shape shape) =>
    shape.translateX != 0 ||
    shape.translateY != 0 ||
    !shape.rotation.isZero ||
    shape.scaleX != 1 ||
    shape.scaleY != 1 ||
    shape.clipBox != null;

bool _hasLabels(MarkElement element) =>
    element.labels.isNotEmpty || element is ElementGroup && element.elementList.any((child) => child.labels.isNotEmpty);

int _compareVisuals(_Visual a, _Visual b) {
  final layer = a.layer.compareTo(b.layer);
  if (layer != 0) return layer;
  final order = a.value.element.drawOrder.compareTo(b.value.element.drawOrder);
  return order == 0 ? a.serial.compareTo(b.serial) : order;
}

bool _sameShapeTransform(Shape a, Shape b) =>
    a.translateX == b.translateX &&
    a.translateY == b.translateY &&
    a.rotation == b.rotation &&
    a.scaleX == b.scaleX &&
    a.scaleY == b.scaleY &&
    a.transformOrigin == b.transformOrigin &&
    a.clipBox == b.clipBox &&
    a.fillStyleFilter == b.fillStyleFilter &&
    a.strokeStyleFilter == b.strokeStyleFilter &&
    const ListEquality<double>().equals(a.dash, b.dash) &&
    (a.rotation.isZero && a.scaleX == 1 && a.scaleY == 1 ||
        a.transformOrigin != null ||
        a.boundary.boxCenter == b.boundary.boxCenter);

class _Visual {
  final KeyframeVisualElement value;
  final _ViewPaintContext context;
  final int layer;
  final int serial;
  int drawVersion = -1;

  _Visual(this.value, this.context, this.layer, this.serial);
}

class _DrawTask {
  int order = 0;
  final _Visual? source;
  final _Visual? target;
  final _MorphSpace? space;
  MorphNode? _morph;
  PaintStyle? _sourceStyle;
  PaintStyle? _targetStyle;
  PaintStyle? _beginStyle;
  PaintStyle? _endStyle;
  int _beginStyleVersion = -1;
  int _endStyleVersion = -1;
  bool _sameStyle = false;
  Shape? _beginShape;
  Shape? _endShape;
  Rect? _paintBounds;
  bool _sameGeometry = false;
  NativeShapeTween? _nativeTween;
  bool _nativePrepared = false;
  int _beginElementStyleVersion = -1;
  int _endElementStyleVersion = -1;
  int _refreshToken = -1;

  _DrawTask(this.source, this.target, this.space);

  Rect? get paintBounds => _paintBounds;

  void _refresh([int? token]) {
    if (token != null) {
      if (_refreshToken == token) return;
      _refreshToken = token;
    }
    final a = source!.value.element;
    final b = target!.value.element;
    final geometryChanged =
        !identical(_beginShape, a.shape) ||
        !identical(_endShape, b.shape) ||
        _beginStyleVersion != a.shape.geometryVersion ||
        _endStyleVersion != b.shape.geometryVersion;
    if (geometryChanged ||
        !identical(_sourceStyle, a.style) ||
        !identical(_targetStyle, b.style) ||
        _beginElementStyleVersion != a.styleVersion ||
        _endElementStyleVersion != b.styleVersion) {
      if (geometryChanged) {
        _beginShape = a.shape;
        _endShape = b.shape;
        _morph = null;
        _nativeTween = null;
        _nativePrepared = false;
        _sameGeometry = a.shape.hasSameMorphGeometry(b.shape);
      }
      _sourceStyle = a.style;
      _targetStyle = b.style;
      _beginElementStyleVersion = a.styleVersion;
      _endElementStyleVersion = b.styleVersion;
      _beginStyleVersion = a.shape.geometryVersion;
      _endStyleVersion = b.shape.geometryVersion;
      _beginStyle = a.shape.morphStyle(a.style);
      _endStyle = b.shape.morphStyle(b.style);
      _sameStyle = _beginStyle == _endStyle;
      final bounds = a.shape.morphBoundsTo(b.shape);
      _paintBounds = bounds;
      if (bounds != null) {
        final maxStroke = _beginStyle!.strokeWidth > _endStyle!.strokeWidth
            ? _beginStyle!.strokeWidth
            : _endStyle!.strokeWidth;
        final stroke = maxStroke > 0 ? maxStroke : 0.0;
        // 默认斜接描边和阴影都计入保守边界
        var expanded = bounds.inflate(stroke * 2);
        for (final style in [_beginStyle!, _endStyle!]) {
          for (final shadow in style.shadow) {
            final spread = shadow.spreadRadius > 0 ? shadow.spreadRadius : 0;
            expanded = expanded.expandToInclude(
              bounds.shift(shadow.offset).inflate(shadow.blurRadius * 3 + spread + stroke * 2),
            );
          }
        }
        _paintBounds = expanded;
      }
    }
  }

  Rect? _indexBounds([int? token]) {
    _refresh(token);
    final a = _beginShape!;
    final b = _endShape!;
    if (_hasShapeTransform(a) ||
        _hasShapeTransform(b) ||
        a.pathWidth != null ||
        b.pathWidth != null ||
        a.fillStyleFilter != null ||
        a.strokeStyleFilter != null ||
        b.fillStyleFilter != null ||
        b.strokeStyleFilter != null) {
      return null;
    }
    return _paintBounds;
  }

  Rect? get indexBounds => _indexBounds();

  bool isVisible(Rect viewport, [int? token]) {
    final bounds = _indexBounds(token);
    return bounds == null || viewport.overlaps(bounds);
  }

  bool get sameGeometry =>
      _sameGeometry &&
      _beginShape!.morphState == null &&
      _endShape!.morphState == null &&
      (_beginShape!.animationT ?? 1) == 1 &&
      (_endShape!.animationT ?? 1) == 1 &&
      _beginShape!.pathWidth == null &&
      _endShape!.pathWidth == null;

  NativeShapeTween? nativeTweenAt(int token) {
    _refresh(token);
    final a = _beginShape!;
    final b = _endShape!;
    if (_hasShapeTransform(a) ||
        _hasShapeTransform(b) ||
        a.dash.isNotEmpty ||
        b.dash.isNotEmpty ||
        a.fillStyleFilter != null ||
        a.strokeStyleFilter != null ||
        b.fillStyleFilter != null ||
        b.strokeStyleFilter != null ||
        a.morphState != null ||
        b.morphState != null ||
        (a.animationT ?? 1) != 1 ||
        (b.animationT ?? 1) != 1 ||
        a.pathWidth != null ||
        b.pathWidth != null ||
        _beginStyle!.shadow.isNotEmpty ||
        _endStyle!.shadow.isNotEmpty ||
        _beginStyle!.fillGradient != null ||
        _endStyle!.fillGradient != null ||
        _beginStyle!.strokeGradient != null ||
        _endStyle!.strokeGradient != null) {
      return null;
    }
    if (!_nativePrepared) {
      _nativeTween = a.prepareNativeTween(b);
      _nativePrepared = true;
    }
    return _nativeTween;
  }

  PaintStyle styleAt(double t, [int? token]) {
    _refresh(token);
    return _sameStyle ? _endStyle! : PaintStyle.lerp(_beginStyle!, _endStyle!, t);
  }

  Path? interpolate(double t, [int? token]) {
    _refresh(token);
    final morph = _morph ??= MorphNode(begin: _beginShape!, end: _endShape!);
    return morph.lerp(t);
  }
}

class _TaskSpatialIndex {
  final _MorphSpace space;
  final List<_DrawTask> tasks;
  final Map<BoundsVersion, int> _versions = Map.identity();
  final List<_IndexedTask> _bounded = [];
  final List<_DrawTask> _unbounded = [];
  final Matrix4 _inverse = Matrix4.identity();
  RTree<_IndexedTask>? _tree;
  Rect? _allBounds;
  Rect? _denseViewport;
  bool _built = false;

  _TaskSpatialIndex(this.space, this.tasks) {
    for (final task in tasks) {
      _versions[task.source!.value.element.morphBoundsRevision] = -1;
      _versions[task.target!.value.element.morphBoundsRevision] = -1;
    }
  }

  void _synchronize() {
    var changed = !_built;
    for (final entry in _versions.entries) {
      if (entry.key.version != entry.value) changed = true;
    }
    if (!changed) return;
    _built = true;
    _versions.updateAll((revision, _) => revision.version);
    _bounded.clear();
    _unbounded.clear();
    _tree = null;
    _allBounds = null;
    _denseViewport = null;
    for (final task in tasks) {
      final bounds = task.indexBounds;
      if (bounds == null || bounds.isEmpty || !bounds.isFinite) {
        _unbounded.add(task);
      } else {
        _bounded.add(_IndexedTask(task, bounds));
        _allBounds = _allBounds?.expandToInclude(bounds) ?? bounds;
      }
    }
  }

  List<_DrawTask>? select(Rect rootClip) {
    if (!space.compatible || !_isAffine2D(space.matrix)) return null;
    _synchronize();
    var clipped = rootClip;
    for (final clip in space.source.clips) {
      clipped = clipped.intersect(clip.bounds);
    }
    if (clipped.isEmpty) return const [];
    _inverse.setFrom(space.matrix);
    final determinant = _inverse.invert();
    if (determinant == 0 || !determinant.isFinite) return null;
    final viewport = MatrixUtils.transformRect(_inverse, clipped);
    if (!viewport.isFinite) return null;
    final all = _allBounds;
    if (all == null || _contains(viewport, all) || _denseViewport == viewport) return null;
    var tree = _tree;
    if (tree == null) {
      tree = RTree<_IndexedTask>((entry) => entry.bounds, maxEntries: 16);
      tree.addAll(_bounded);
      _tree = tree;
    }
    final hits = tree.search(viewport);
    if (hits.length + _unbounded.length >= tasks.length * 0.6) {
      // 高可见比例继续线性遍历，同一视口不再重复查询和排序
      _denseViewport = viewport;
      return null;
    }
    return [for (final hit in hits) hit.task, ..._unbounded];
  }

  static bool _contains(Rect outer, Rect inner) =>
      outer.left <= inner.left && outer.top <= inner.top && outer.right >= inner.right && outer.bottom >= inner.bottom;
}

class _IndexedTask {
  final _DrawTask task;
  final Rect bounds;

  _IndexedTask(this.task, this.bounds);
}

class _ViewPaintContext {
  final MarkView view;
  final Matrix4 matrix = Matrix4.identity();
  final List<_Visual> sourceLabels = [];
  final List<_Visual> targetLabels = [];
  final List<_ClipState> clips = [];
  List<ViewNode> _ancestors = [];
  ViewNode? _root;
  double opacity = 1;
  ColorFilter? colorFilter;
  Rect? _sourceLabelBounds;
  Rect? _targetLabelBounds;
  bool _sourceLabelBoundsReady = false;
  bool _targetLabelBoundsReady = false;

  _ViewPaintContext(this.view);

  void update(ViewNode root) {
    if (!identical(_root, root)) {
      _root = root;
      _ancestors = [];
      ViewNode? node = view;
      while (node != null && !identical(node, root)) {
        _ancestors.add(node);
        final parent = node.parent;
        node = parent is ViewNode ? parent as ViewNode : null;
      }
      _ancestors = _ancestors.reversed.toList(growable: false);
    }
    matrix.setIdentity();
    var clipIndex = 0;
    opacity = 1;
    colorFilter = null;
    for (final node in _ancestors) {
      matrix.translateByDouble(node.positionOffset.dx, node.positionOffset.dy, 0, 1);
      final transform = node.transform;
      if (transform != null) matrix.multiply(transform);
      final clip = node.clipper;
      if (clip != null) {
        if (clipIndex >= clips.length) {
          clips.add(_ClipState(clip, matrix.clone(), node.paintVersion));
        } else if (!clips[clipIndex].matches(clip, matrix, node.paintVersion)) {
          clips[clipIndex] = _ClipState(clip, matrix.clone(), node.paintVersion);
        }
        clipIndex++;
      }
      matrix.translateByDouble(-node.scrollX, -node.scrollY, 0, 1);
      opacity *= node.opacity;
      colorFilter = node.colorFilter ?? colorFilter;
    }
    if (clips.length > clipIndex) clips.removeRange(clipIndex, clips.length);
    final coord = view.parent;
    if (coord is CoordView) {
      matrix.translateByDouble(coord.contentTranslation.dx, coord.contentTranslation.dy, 0, 1);
      matrix.scaleByDouble(coord.contentScale.dx, coord.contentScale.dy, 1, 1);
    }
  }

  void applyClips(Canvas2 canvas) {
    for (final clip in clips) {
      clip.apply(canvas);
    }
  }

  /// 标签层使用所有标签边界的并集，标签在场景生命周期内保持稳定
  Rect? labelLayerBounds(bool source) {
    if (source) {
      if (_sourceLabelBoundsReady) return _sourceLabelBounds;
      _sourceLabelBoundsReady = true;
      return _sourceLabelBounds = _computeLabelBounds(sourceLabels);
    }
    if (_targetLabelBoundsReady) return _targetLabelBounds;
    _targetLabelBoundsReady = true;
    return _targetLabelBounds = _computeLabelBounds(targetLabels);
  }

  static Rect? _computeLabelBounds(List<_Visual> visuals) {
    Rect? union;
    for (final visual in visuals) {
      final element = visual.value.element;
      if (element.removed) continue;
      for (final label in element.labels) {
        final bounds = label.boundary;
        if (!bounds.isFinite) continue;
        // 旋转后的文字可能超出未旋转边界，用外接圆覆盖
        final rect = label.labelStyle.rotate.isZero
            ? bounds
            : Rect.fromCenter(
                center: bounds.center,
                width: Offset(bounds.width, bounds.height).distance,
                height: Offset(bounds.width, bounds.height).distance,
              );
        union = union?.expandToInclude(rect) ?? rect;
      }
    }
    if (union == null || union.isEmpty) return null;
    return union;
  }
}

class _MorphSpace {
  final _ViewPaintContext source;
  final _ViewPaintContext target;
  final Matrix4 matrix = Matrix4.identity();
  final Matrix4 _inverse = Matrix4.identity();
  final List<_ClipState> _clips = [];
  bool compatible = false;

  _MorphSpace(this.source, this.target);

  void update(double t) {
    compatible = source.colorFilter == null && target.colorFilter == null && source.clips.length == target.clips.length;
    for (var i = 0; i < 16; i++) {
      final a = source.matrix.storage[i];
      final b = target.matrix.storage[i];
      if (i != 12 && i != 13 && (a - b).abs() > 1e-9) compatible = false;
      matrix.storage[i] = lerpDouble(a, b, t)!;
    }
    _clips.clear();
    if (compatible) {
      for (var i = 0; i < source.clips.length; i++) {
        final clip = source.clips[i].lerpTo(target.clips[i], t);
        if (clip == null) {
          compatible = false;
          break;
        }
        _clips.add(clip);
      }
    }
  }

  void applyClips(Canvas2 canvas) {
    for (final clip in _clips) {
      clip.apply(canvas);
    }
  }

  /// 将根节点裁剪区域反变换到形变空间，用于绘制前的保守剔除
  Rect? contentViewport(Rect rootClip) {
    if (!compatible || !_isAffine2D(matrix)) return null;
    var clipped = rootClip;
    for (final clip in _clips) {
      clipped = clipped.intersect(clip.bounds);
    }
    if (clipped.isEmpty) return Rect.zero;
    _inverse.setFrom(matrix);
    final determinant = _inverse.invert();
    if (determinant == 0 || !determinant.isFinite) return null;
    final viewport = MatrixUtils.transformRect(_inverse, clipped);
    return viewport.isFinite ? viewport : null;
  }
}

bool _isAffine2D(Matrix4 matrix) {
  final m = matrix.storage;
  return m[2] == 0 &&
      m[3] == 0 &&
      m[6] == 0 &&
      m[7] == 0 &&
      m[8] == 0 &&
      m[9] == 0 &&
      m[11] == 0 &&
      m[14] == 0 &&
      m[15] == 1;
}

class _ClipState {
  final Clipper clip;
  final Matrix4 matrix;
  final int paintVersion;
  late final Path path = _pathOf(clip).transform(matrix.storage);
  late final Clipper rootClip = _rootClip();

  _ClipState(this.clip, this.matrix, this.paintVersion);

  void apply(Canvas2 canvas) => rootClip.apply(canvas);

  Rect get bounds => switch (rootClip) {
    RectClipper clip => clip.rect,
    RRectClipper clip => clip.rect.outerRect,
    PathClipper clip => clip.path.getBounds(),
    RSuperellipseClipper() => path.getBounds(),
  };

  bool matches(Clipper other, Matrix4 transform, int version) =>
      paintVersion == version &&
      const ListEquality<double>().equals(matrix.storage, transform.storage) &&
      _sameClip(clip, other);

  bool equivalent(_ClipState other) {
    if (!const ListEquality<double>().equals(matrix.storage, other.matrix.storage)) return false;
    return _sameClip(clip, other.clip);
  }

  /// 在根坐标系中插值矩形裁剪，让分面与整图之间保持连续形变
  _ClipState? lerpTo(_ClipState other, double t) {
    if (equivalent(other)) return this;
    final from = rootClip;
    final to = other.rootClip;
    if (from is RectClipper && to is RectClipper) {
      return _ClipState(RectClipper(Rect.lerp(from.rect, to.rect, t)!), Matrix4.identity(), 0);
    }
    return null;
  }

  static bool _sameClip(Clipper a, Clipper b) => switch ((a, b)) {
    (RectClipper a, RectClipper b) => a.rect == b.rect,
    (RRectClipper a, RRectClipper b) => a.rect == b.rect,
    (RSuperellipseClipper a, RSuperellipseClipper b) => a.rSuperellipse == b.rSuperellipse,
    (PathClipper a, PathClipper b) => identical(a.path, b.path),
    _ => false,
  };

  Clipper _rootClip() {
    if (matrix.isIdentity()) return clip;
    final m = matrix.storage;
    final axisAligned =
        m[1] == 0 &&
        m[2] == 0 &&
        m[3] == 0 &&
        m[4] == 0 &&
        m[6] == 0 &&
        m[7] == 0 &&
        m[8] == 0 &&
        m[9] == 0 &&
        m[11] == 0 &&
        m[14] == 0 &&
        m[15] == 1;
    if (clip is RectClipper && axisAligned) {
      final rect = (clip as RectClipper).rect;
      return RectClipper(
        Rect.fromPoints(
          Offset(rect.left * m[0] + m[12], rect.top * m[5] + m[13]),
          Offset(rect.right * m[0] + m[12], rect.bottom * m[5] + m[13]),
        ),
      );
    }
    return PathClipper(path);
  }

  static Path _pathOf(Clipper clip) => switch (clip) {
    RectClipper c => Path()..addRect(c.rect),
    RRectClipper c => Path()..addRRect(c.rect),
    RSuperellipseClipper c => Path()..addRSuperellipse(c.rSuperellipse),
    PathClipper c => c.path,
  };
}
