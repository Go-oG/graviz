import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

mixin TileMixin<T extends Mark> on MarkView<T> {
  TileCacher? _tileCacher;
  Rect? _projectedTileBounds;

  @override
  void clearNodeSet() {
    _disposeTileCacher();
    super.clearNodeSet();
  }

  @override
  void setNodeSet(Iterable<Element> newSet) {
    super.setNodeSet(newSet);
    if (_projectedTileBounds != null) {
      _disposeTileCacher();
    } else {
      _tileCacher?.invalidateAll();
    }
    _syncTileCacher();
  }

  @override
  void onViewportChanged(CoordViewportEvent e) {
    if (coord.viewportChangeNeedsLayout(e)) {
      _disposeTileCacher();
    }
    super.onViewportChanged(e);
  }

  void _syncTileCacher() {
    if (!enableTileCache) {
      _disposeTileCacher();
      return;
    }
    final count = elementStore.elementAllCount;
    if (count <= 0) {
      _disposeTileCacher();
      return;
    }
    if (_tileCacher != null) {
      return;
    }
    final projectedBounds = coord.viewport is ProjectedCoordViewport ? _projectedPaintBounds() : null;
    _projectedTileBounds = projectedBounds;
    final TileMeta meta;
    if (count <= smallDataSingleTileThreshold) {
      final contentSize = _resolveSmallContentSize(projectedBounds);
      meta = TileMeta(
        contentSize: contentSize,
        colCount: 1,
        rowCount: 1,
        cellWidth: contentSize.width.ceil().clamp(1, 1 << 30),
        cellHeight: contentSize.height.ceil().clamp(1, 1 << 30),
      );
    } else {
      meta = TileCellPlanner.build(
        TileBuildContext.of(this, count, projectedBounds ?? visibleContentBox, projectedBounds: projectedBounds),
      );
    }
    _tileCacher = createTileCacher(meta);
  }

  Size _resolveSmallContentSize(Rect? projectedBounds) {
    final viewport = coord.viewport;
    if (projectedBounds != null && TilePlanUtil.isUsableSize(projectedBounds.size)) {
      return projectedBounds.size;
    }
    if (viewport is ProjectedCoordViewport && TilePlanUtil.isUsableSize(viewport.contentViewSize)) {
      return viewport.contentViewSize;
    }
    final paintRect = coord.paintBoundary?.asRect;
    if (paintRect != null && TilePlanUtil.isUsableSize(paintRect.size)) {
      return paintRect.size;
    }
    final coordSize = coord.contentSize;
    if (TilePlanUtil.isUsableSize(coordSize)) {
      return coordSize;
    }
    if (TilePlanUtil.isUsableSize(visibleContentBox.size)) {
      return visibleContentBox.size;
    }
    if (hasSize && TilePlanUtil.isUsableSize(size)) {
      return size;
    }
    return const Size(1, 1);
  }

  /// 投影坐标的图元和标签可以延伸到几何视口之外
  Rect _projectedPaintBounds() {
    var bounds = visibleContentBox;
    for (final element in elementStore.values()) {
      final paintBounds = element is MarkElement ? elementStore.getBounds(element) : element.boundary.asRect;
      if (paintBounds != null && paintBounds.isFinite && !paintBounds.isEmpty) {
        bounds = bounds.expandToInclude(paintBounds);
      }
    }
    return _clipProjectedRect(bounds);
  }

  Rect _clipProjectedRect(Rect rect) => mark.clip ? rect.intersect(coord.contentClipRect) : rect;

  void _disposeTileCacher() {
    _tileCacher?.dispose();
    _tileCacher = null;
    _projectedTileBounds = null;
  }

  ///释放已缓存的瓦片位图与图片；收到系统内存压力时由渲染层调用
  void releaseTileCache() {
    _disposeTileCacher();
  }

  @override
  void onMemoryPressure() {
    super.onMemoryPressure();
    releaseTileCache();
  }

  @override
  set inAnimation(bool v) {
    super.inAnimation = v;
    if (v) {
      _disposeTileCacher();
    }
  }

  @override
  void onConsumeDirtyArea(DirtyArea dirtyArea) {
    final bounds = _projectedTileBounds;
    if (dirtyArea.isFull) {
      if (bounds != null && bounds != _projectedPaintBounds()) {
        _disposeTileCacher();
        return;
      }
      _tileCacher?.invalidateAll();
    } else if (bounds == null) {
      _tileCacher?.invalidate(dirtyArea.dirtyList);
    } else {
      final rects = dirtyArea.dirtyList.map(_clipProjectedRect).where((rect) => !rect.isEmpty);
      if (rects.any((rect) => rect.intersect(bounds) != rect)) {
        _disposeTileCacher();
        return;
      }
      _tileCacher?.invalidate(rects.map((rect) => rect.shift(-bounds.topLeft)));
    }
  }

  @override
  @nonVirtual
  void onDrawContent(Canvas2 canvas) {
    if (canvas.isCapture || inAnimation || !enableTileCache) {
      super.onDrawContent(canvas);
      return;
    }
    _syncTileCacher();
    final cacher = _tileCacher;
    if (cacher == null) {
      super.onDrawContent(canvas);
      return;
    }
    final bounds = _projectedTileBounds;
    if (bounds == null) {
      cacher.paint(canvas, currentDrawArea, _drawTileContent);
      return;
    }
    // 画布已有裁剪仍会生效。Web 的录制画布可能低估裁剪范围，
    // 因此使用投影后的绘制边界计算瓦片范围。
    final origin = bounds.topLeft;
    if (origin != Offset.zero) {
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
    }
    try {
      cacher.paint(canvas, Offset.zero & bounds.size, _drawTileContent);
    } finally {
      if (origin != Offset.zero) {
        canvas.restore();
      }
    }
  }

  Rect get currentDrawArea => visibleContentBox;

  @nonVirtual
  int get tileCount {
    final meta = _tileCacher?.meta;
    if (meta == null) {
      return 0;
    }
    final c = meta.colCount * meta.rowCount;
    if (c <= 0) {
      return 0;
    }
    return c;
  }

  bool get enableTileCache {
    if (inAnimation) {
      return false;
    }
    if (!mark.tileCache || coord.hasUnboundedContent) {
      return false;
    }
    return contextNull?.option.advanceConfig.enableMarkTiling == true;
  }

  PaintResult _drawTileContent(Canvas2 canvas, Rect rect) {
    final origin = _projectedTileBounds?.topLeft ?? Offset.zero;
    if (origin != Offset.zero) {
      canvas.save();
      canvas.translate(-origin.dx, -origin.dy);
    }
    final contentRect = rect.shift(origin);
    try {
      if (context.option.advanceConfig.debugShowTileBounds) {
        debugDrawRect(canvas, contentRect, color: RandomUtil.randomColor(), fill: true, ignoreMode: true);
      }
      return onDrawElements(canvas, RectBoundary.fromRect(contentRect));
    } finally {
      if (origin != Offset.zero) canvas.restore();
    }
  }

  @protected
  TileCacher? createTileCacher(TileMeta meta) {
    return AdaptiveTileCacher(
      meta: meta,
      devicePixelRatio: context.devicePixelRatio,
      dataCount: elementStore.elementAllCount,
      tilePainter: _drawTileContent,
      maxCachedTileCount: context.option.advanceConfig.maxCacheMarkTiles,
    );
  }
}
