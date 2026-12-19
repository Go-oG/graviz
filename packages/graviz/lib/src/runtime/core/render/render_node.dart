import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';
import 'package:vector_math/vector_math_64.dart';

abstract class RenderNode extends AbstractDisposable
    with PaddingMixin, BoundsMixin, ScrollMixin, NodeVersionMixin
    implements ContextProvider {
  bool _dirtyFull = false;
  List<Rect>? _dirtyRects;
  bool _nodeDisposed = false;

  bool get isNodeDisposed => _nodeDisposed;

  @protected
  RenderState mRState = RenderState.idle;

  ViewParent? get parent => mParent;

  @protected
  ViewParent? mParent;

  set parent(ViewParent? p) => mParent = p;

  int _zIndex = 0;

  ///绘制层级
  int get zIndex => _zIndex;

  set zIndex(int value) {
    if (_zIndex == value) {
      return;
    }
    final old = _zIndex;
    _zIndex = value;
    final p = mParent;
    if (p is ViewGroupNode && this is ViewNode) {
      p.onChildZIndexChanged(this as ViewNode, old, value);
    }
  }

  AttachInfo get attachInfo {
    return mAttachInfo!;
  }

  bool get isCreated => mAttachInfo != null;

  @protected
  AttachInfo? mAttachInfo;

  @protected
  set attachInfo(AttachInfo info) {
    mAttachInfo = info;
  }

  double opacity = 1;

  /// 逐级检查父视图是否允许该分支参与交互
  bool get isInteractive {
    final p = parent;
    if (p is! RenderNode) return true;
    final node = p as RenderNode;
    return node.isInteractive && node.allowsChildInteraction(this);
  }

  bool allowsChildInteraction(RenderNode child) => true;

  bool get isDirty => mRState == RenderState.dirty;

  @override
  @mustCallSuper
  void dispose() {
    _nodeDisposed = true;
    _dirtyFull = false;
    _dirtyRects = null;
    mAttachInfo = null;
    mParent = null;
    super.dispose();
  }

  void created(AttachInfo attachInfo) {
    if (isCreated) {
      return;
    }
    mAttachInfo = attachInfo;
    onCreated();
  }

  @protected
  void onCreated() {}

  void themeChange(ChartTheme oldTheme, ChartTheme newTheme) {
    onThemeChange(oldTheme, newTheme);
  }

  @protected
  void onThemeChange(ChartTheme oldTheme, ChartTheme newTheme) {}

  void memoryPressure() {
    onMemoryPressure();
  }

  @protected
  void onMemoryPressure() {}

  @nonVirtual
  void draw(Canvas2 context) {
    if (!_canDraw(context)) return;
    if (context.isCapture) {
      _drawWithVisualEffects(context);
      return;
    }
    if (_dirtyFull) {
      _dirtyFull = false;
      _dirtyRects = null;
      onConsumeDirtyArea(const DirtyArea.full());
    } else {
      final rects = _dirtyRects;
      if (rects != null && rects.isNotEmpty) {
        _dirtyRects = null;
        onConsumeDirtyArea(DirtyArea.partial(dirtyList: rects));
      }
    }
    _drawWithVisualEffects(context);
    if (mRState == RenderState.dirty) {
      mRState = RenderState.stable;
    }
  }

  bool _canDraw(Canvas2 canvas) => !_nodeDisposed && hasSize && opacity > 0 && canvas.nodeFilter?.call(this) != false;

  /// Draw only the selected branch, applying ancestor effects without consuming live dirty regions.
  @internal
  void drawCapturePath(Canvas2 canvas, Iterator<RenderNode> descendants) {
    if (!_canDraw(canvas)) return;
    if (descendants.moveNext()) {
      final child = descendants.current;
      _drawWithVisualEffects(
        canvas,
        includeBackground: false,
        drawDescendant: () => child.drawCapturePath(canvas, descendants),
      );
    } else {
      _drawWithVisualEffects(canvas, includeBackground: false);
    }
  }

  /// 是否需要接收并变换子节点的局部脏区。
  ///
  /// 默认关闭以避免未消费脏区的父容器逐层分配与变换脏区列表；
  /// 重写 [onConsumeDirtyArea] 且依赖子节点局部脏区的容器可覆写为 true。
  @protected
  bool get tracksChildDirtyRegions => false;

  @protected
  void onConsumeDirtyArea(DirtyArea dirtyArea) {}

  late final _layerPaint = Paint();

  void _drawWithVisualEffects(Canvas2 canvas, {bool includeBackground = true, VoidCallback? drawDescendant}) {
    final viewClipper = clipper;
    final viewTransform = transform;
    final viewColorFilter = colorFilter;
    final viewOpacity = opacity.isNaN ? 0.0 : opacity.clamp(0.0, 1.0);
    final hasOffset = mPosOffset != Offset.zero;
    final hasTransform = viewTransform != null && !viewTransform.isIdentity();
    final needsLayer = viewColorFilter != null || viewOpacity < 1;

    if (!hasOffset && !hasTransform && viewClipper == null && !needsLayer) {
      _drawContents(canvas, includeBackground, drawDescendant);
      return;
    }

    final needsStateSave = hasOffset || hasTransform || viewClipper != null;
    if (needsStateSave) {
      canvas.save();
    }
    try {
      if (hasOffset) {
        canvas.translate(mPosOffset.dx, mPosOffset.dy);
      }
      if (hasTransform) {
        canvas.transform(viewTransform.storage);
      }
      viewClipper?.apply(canvas);

      if (needsLayer) {
        _layerPaint
          ..isAntiAlias = true
          ..color = Color.from(alpha: viewOpacity, red: 1, green: 1, blue: 1)
          ..colorFilter = viewColorFilter;
        canvas.saveLayer(null, _layerPaint);
        try {
          _drawContents(canvas, includeBackground, drawDescendant);
        } finally {
          canvas.restore();
        }
      } else {
        _drawContents(canvas, includeBackground, drawDescendant);
      }
    } finally {
      if (needsStateSave) {
        canvas.restore();
      }
    }
  }

  void _drawContents(Canvas2 canvas, bool includeBackground, VoidCallback? drawDescendant) {
    if (includeBackground) drawBackground(canvas);
    final hasScroll = scrollX != 0 || scrollY != 0;
    if (hasScroll) {
      canvas.save();
      canvas.translate(-scrollX, -scrollY);
    }
    try {
      if (drawDescendant != null) {
        drawDescendant();
      } else {
        onDraw(canvas);
        dispatchDraw(canvas);
        drawForeground(canvas);
        drawOverlay(canvas);
      }
    } finally {
      if (hasScroll) canvas.restore();
    }
  }

  @protected
  void markDirtyRegion(Rect dirty) {
    if (!hasSize || _dirtyFull) {
      return;
    }
    final existing = _dirtyRects;
    if (existing != null && existing.length + 1 > _maxDirtyRegions) {
      _dirtyFull = true;
      _dirtyRects = null;
    } else if (existing == null) {
      _dirtyRects = [dirty];
    } else {
      existing.add(dirty);
    }
    if (mRState.order >= RenderState.dirty.order) {
      mRState = RenderState.dirty;
    }
  }

  ///单帧内最多的脏区数量，超过后标记全量失效以避免列表无界增长
  static const int _maxDirtyRegions = 256;

  bool get hasDirty {
    return _dirtyFull || (_dirtyRects != null && _dirtyRects!.isNotEmpty);
  }

  @protected
  void markDirtyRegions(List<Rect> dirtyList) {
    if (!hasSize || dirtyList.isEmpty || _dirtyFull) {
      return;
    }
    final existing = _dirtyRects;
    if (dirtyList.length + (existing?.length ?? 0) > _maxDirtyRegions) {
      _dirtyFull = true;
      _dirtyRects = null;
    } else if (existing == null) {
      _dirtyRects = List<Rect>.of(dirtyList);
    } else {
      existing.addAll(dirtyList);
    }
    if (mRState.order >= RenderState.dirty.order) {
      mRState = RenderState.dirty;
    }
  }

  void repaint({List<Rect>? dirty}) {
    incrementPaintVersion();
    if (!hasSize) {
      return;
    }
    final regions = dirty == null || dirty.isEmpty ? null : dirty;
    if (regions == null) {
      _dirtyFull = true;
      _dirtyRects = null;
      if (mRState.order >= RenderState.dirty.order) mRState = RenderState.dirty;
    } else {
      markDirtyRegions(regions);
    }
    repaintParent(regions);
  }

  /// 将已登记的脏区传递给父级，子类可在此转换坐标
  @protected
  void repaintParent(List<Rect>? dirty) {
    mParent?.repaintChild(this, dirty);
  }

  @protected
  void drawBackground(Canvas2 canvas) {
    onDrawBackground(canvas);
  }

  @protected
  void onDrawBackground(Canvas2 canvas) {}

  @protected
  void onDraw(Canvas2 canvas) {}

  @protected
  void dispatchDraw(Canvas2 canvas) {}

  @protected
  void drawForeground(Canvas2 canvas) {}

  @protected
  void drawOverlay(Canvas2 canvas) {}

  @override
  Offset resolveGlobalOffset(Offset offset) {
    final parent = mParent;
    if (parent is RenderNode) {
      final node = parent as RenderNode;
      return node.mGlobalOffset + offset;
    }
    return offset;
  }

  /// 当节点自身跳过 onLayout 但全局偏移发生变化时，由子类向下同步后代全局坐标
  @protected
  void onGlobalOffsetChanged(Offset delta) {}

  /// 增量平移当前节点及后代的全局偏移
  @internal
  void propagateGlobalOffset(Offset delta) {
    shiftGlobalOffset(delta);
  }

  ///将本地内容坐标转换为全局内容坐标
  Offset localToGlobal(Offset point, {required bool includeScroll}) {
    var global = point;
    if (includeScroll && (scrollX != 0 || scrollY != 0)) {
      global = point.translate(-scrollX, -scrollY);
    }
    return global + globalOffset;
  }

  ///将全局内容坐标转换为本地内容坐标
  Offset globalToLocal(Offset point, {required bool includeScroll}) {
    var local = point - mGlobalOffset;
    if (includeScroll && (scrollX != 0 || scrollY != 0)) {
      local = local.translate(scrollX, scrollY);
    }
    return local;
  }

  Clipper? get clipper => null;

  Matrix4? get transform => null;

  ColorFilter? get colorFilter => null;

  Rect get selfScrollBox => Rect.fromLTWH(scrollX, scrollY, width, height);
}

final class AttachInfo {
  const AttachInfo();
}

mixin PaddingMixin {
  double _left = 0;

  double get leftPadding => _left;

  set leftPadding(double v) {
    if (v != _left) {
      _left = v;
      paddingChange();
    }
  }

  double _top = 0;

  double get topPadding => _top;

  set topPadding(double v) {
    if (v != _top) {
      _top = v;
      paddingChange();
    }
  }

  double _right = 0;

  double get rightPadding => _right;

  set rightPadding(double v) {
    if (v != _right) {
      _right = v;
      paddingChange();
    }
  }

  double _bottom = 0;

  double get bottomPadding => _bottom;

  set bottomPadding(double v) {
    if (v != _bottom) {
      _bottom = v;
      paddingChange();
    }
  }

  void setPadding({double? left, double? top, double? right, double? bottom}) {
    bool hasChange = false;
    if (left != null && _left != left) {
      _left = left;
      hasChange = true;
    }
    if (top != null && _top != top) {
      _top = top;
      hasChange = true;
    }
    if (right != null && _right != right) {
      _right = right;
      hasChange = true;
    }
    if (bottom != null && _bottom != bottom) {
      _bottom = bottom;
      hasChange = true;
    }
    if (hasChange) {
      paddingChange();
    }
  }

  @protected
  void paddingChange() {
    onPaddingChange();
  }

  void onPaddingChange() {}
}

mixin BoundsMixin {
  @protected
  Size? mSize;

  /// 上次提交布局的尺寸，测量结果不覆盖此值
  Size? _layoutSize;
  @protected
  Offset mPosOffset = Offset.zero;
  @protected
  Offset mGlobalOffset = Offset.zero;

  Rect? _boundsCache;
  Rect? _selfBoxCache;
  Rect? _globalBoxCache;

  void _invalidateRectCache() {
    _boundsCache = null;
    _selfBoxCache = null;
    _globalBoxCache = null;
  }

  Offset get globalOffset => mGlobalOffset;

  bool get hasSize => mSize != null;

  Rect get bounds => _boundsCache ??= mPosOffset & mSize!;

  Rect get selfBox => _selfBoxCache ??= Offset.zero & mSize!;

  Rect get globalBox => _globalBoxCache ??= mGlobalOffset & mSize!;

  Size get size => mSize!;

  double get width => mSize!.width;

  double get height => mSize!.height;

  Offset get positionOffset => mPosOffset;

  double get left => mPosOffset.dx;

  double get top => mPosOffset.dy;

  double get right => mPosOffset.dx + size.width;

  double get bottom => mPosOffset.dy + size.height;

  @protected
  void setMeasuredSize(Size measureSize) {
    if (mSize != measureSize) {
      mSize = measureSize;
      _invalidateRectCache();
    }
  }

  double get centerX => width / 2.0;

  double get centerY => height / 2.0;

  double get shortSide {
    return width > height ? height : width;
  }

  double get longSide {
    return width >= height ? width : height;
  }

  @protected
  Offset resolveGlobalOffset(Offset offset) => offset;

  @protected
  void shiftGlobalOffset(Offset delta) {
    if (delta == Offset.zero) {
      return;
    }
    mGlobalOffset += delta;
    _globalBoxCache = null;
  }

  @protected
  bool setBounds(Offset offset, Size size) {
    final oldSize = _layoutSize;
    final oldOffset = mPosOffset;
    final newGlobalOffset = resolveGlobalOffset(offset);
    final changed = oldSize == null || oldSize != size || oldOffset != offset;
    mSize = size;
    _layoutSize = size;
    mPosOffset = offset;
    mGlobalOffset = newGlobalOffset;
    _invalidateRectCache();
    if (changed) {
      final oldBound = oldSize == null
          ? Rect.zero
          : Rect.fromLTWH(oldOffset.dx, oldOffset.dy, oldSize.width, oldSize.height);
      onBoundsChange(oldBound, bounds);
    }
    if (size != oldSize) {
      onSizeChange(oldSize ?? Size.zero, size);
    }
    return changed;
  }

  @protected
  void onBoundsChange(Rect old, Rect newBounds) {}

  @protected
  void onSizeChange(Size oldSize, Size newSize) {}
}

mixin ScrollMixin {
  double _scrollX = 0;
  double _scrollY = 0;

  double get scrollX => _scrollX;

  set scrollX(double sx) {
    if (sx == scrollX) {
      return;
    }
    final old = scrollX;
    _scrollX = sx;
    scrollChange(old, _scrollY, sx, _scrollY);
  }

  double get scrollY => _scrollY;

  set scrollY(double sy) {
    if (sy == scrollY) {
      return;
    }
    final old = scrollY;
    _scrollY = sy;
    scrollChange(_scrollX, old, _scrollX, sy);
  }

  bool scrollTo(double x, double y) {
    final oldX = _scrollX;
    final oldY = _scrollY;
    bool change = false;
    if (x != _scrollX) {
      _scrollX = x;
      change = true;
    }
    if (y != _scrollY) {
      _scrollY = y;
      change = true;
    }
    if (change) {
      scrollChange(oldX, oldY, _scrollX, _scrollY);
    }
    return change;
  }

  void scrollBy(double dx, double dy) {
    scrollTo(_scrollX + dx, _scrollY + dy);
  }

  double _scaleX = 1;

  double get scaleX => _scaleX;

  set scaleX(double sx) {
    _scaleX = sx;
  }

  double _scaleY = 1;

  double get scaleY => _scaleY;

  set scaleY(double sy) {
    _scaleY = sy;
  }

  set scale(double scale) {
    scaleX = scaleY = scale;
  }

  @protected
  void scrollChange(double oldSx, double oldSy, double newSx, double newSy) {
    onScrollChange(oldSx, oldSy, newSx, newSy);
  }

  void onScrollChange(double oldSx, double oldSy, double newSx, double newSy) {}
}

mixin NodeVersionMixin {
  ///记录当前布局的版本
  int _layoutVersion = 0;

  ///记录当前绘制的版本
  int _paintVersion = 0;

  //记录当前交互的版本
  int _interactionVersion = 0;

  int get paintVersion => _paintVersion;

  /// 递增绘制版本 并返回新版本号
  int incrementPaintVersion() {
    _paintVersion += 1;
    return _paintVersion;
  }

  void resetPaintVersion() {
    _paintVersion = 0;
  }

  int get layoutVersion => _layoutVersion;

  /// 递增布局版本 并返回新版本号
  int incrementLayoutVersion() {
    _layoutVersion += 1;
    return _layoutVersion;
  }

  void resetLayoutVersion() {
    _layoutVersion = 0;
  }

  int get interactionVersion => _interactionVersion;

  int incrementInteractionVersion() {
    _interactionVersion += 1;
    return _interactionVersion;
  }

  void resetInteractionVersion() {
    _interactionVersion = 0;
  }
}

final class DirtyArea {
  final List<Rect> dirtyList;
  final bool isFull;

  const DirtyArea.partial({required this.dirtyList}) : isFull = false;

  const DirtyArea.full() : isFull = true, dirtyList = const [];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DirtyArea &&
          runtimeType == other.runtimeType &&
          isFull == other.isFull &&
          listEquals(dirtyList, other.dirtyList);

  @override
  int get hashCode => Object.hash(Object.hashAll(dirtyList), isFull);
}
