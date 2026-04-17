import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:graviz/graviz.dart';

final class AdaptiveTileConfig {
  /// 小内容的最大宽度，在此宽度以下的内容视为小内容
  final double smallContentMaxWidth;

  /// 小内容的最大高度，在此高度以下的内容视为小内容
  final double smallContentMaxHeight;

  /// 小数据元素数量阈值，不超过此值时使用直接绘制模式
  final int smallDataThreshold;

  /// 分页 atlas 相对当前视口的放大倍数
  final double pageScale;

  /// 预渲染页面扩展层数，在可见区域周围提前构建 atlas
  final int preRenderPageExtent;

  /// 每帧最多预渲染页面数，控制预渲染的帧分布
  final int maxPreRenderPagesPerFrame;

  /// 每帧最多补建的脏图片数，防止单帧耗时过长
  final int maxDirtyPicturesPerPaint;

  /// 脏 tile 占比阈值，达到时触发 atlas 全量重建
  final double dirtyRatioThreshold;

  /// 脏 tile 数量阈值，达到时触发 atlas 全量重建
  final int dirtyCountThreshold;

  /// 脏状态持续帧数阈值，超过时触发 atlas 全量重建
  final int dirtyFrameThreshold;

  /// atlas 图像最大像素数，超过时不构建 atlas 而回退到直接绘制，null 表示不限制
  final int? atlasMaxPixel;

  const AdaptiveTileConfig({
    this.smallContentMaxWidth = 300,
    this.smallContentMaxHeight = 500,
    this.smallDataThreshold = 200,
    this.pageScale = 1,
    this.preRenderPageExtent = 1,
    this.maxPreRenderPagesPerFrame = 1,
    this.maxDirtyPicturesPerPaint = 24,
    this.dirtyRatioThreshold = 0.4,
    this.dirtyCountThreshold = 240,
    this.dirtyFrameThreshold = 300,
    this.atlasMaxPixel = 4096 * 4096,
  });
}

final class AdaptiveTileCacher extends TileCacher {
  final double devicePixelRatio;
  final int dataCount;
  final TilePainter tilePainter;
  final AdaptiveTileConfig config;

  late final _CacherImpl _impl;

  AdaptiveTileCacher({
    required super.meta,
    required this.devicePixelRatio,
    required this.dataCount,
    required this.tilePainter,
    this.config = const AdaptiveTileConfig(),
    super.maxCachedTileCount,
  }) {
    assert(devicePixelRatio > 0);
    assert(dataCount >= 0);
    assert(config.smallContentMaxWidth > 0);
    assert(config.smallContentMaxHeight > 0);
    assert(config.smallDataThreshold >= 0);
    assert(config.pageScale >= 1);
    assert(config.preRenderPageExtent >= 0);
    assert(config.maxPreRenderPagesPerFrame >= 0);
    assert(config.maxDirtyPicturesPerPaint >= 0);
    assert(config.dirtyRatioThreshold >= 0 && config.dirtyRatioThreshold <= 1);
    assert(config.dirtyCountThreshold >= 0);
    assert(config.dirtyFrameThreshold >= 0);
    assert(config.atlasMaxPixel == null || config.atlasMaxPixel! > 0);

    final region = Offset.zero & meta.contentSize;
    if (dataCount <= config.smallDataThreshold) {
      _impl = _DirectRegionCacher(regionRect: region, tilePainter: tilePainter);
      return;
    }
    if (_isSmallContent(meta.contentSize)) {
      _impl = _AtlasRegionCacher(
        regionRect: region,
        meta: meta,
        devicePixelRatio: devicePixelRatio,
        tilePainter: tilePainter,
        config: config,
      );
      return;
    }
    _impl = _PagedAtlasCacher(
      meta: meta,
      devicePixelRatio: devicePixelRatio,
      tilePainter: tilePainter,
      config: config,
      maxCachedPageCount: math.min(maxCachedTileCount, 16),
    );
  }

  bool _isSmallContent(Size size) =>
      size.width <= config.smallContentMaxWidth && size.height <= config.smallContentMaxHeight;

  @override
  void paint(Canvas2 canvas, Rect drawArea, TilePainter painter) {
    _impl.paint(canvas, drawArea);
  }

  @override
  void invalidateAll() {
    _impl.invalidateAll();
  }

  @override
  void invalidate(Iterable<Rect> dirtyList) {
    _impl.invalidate(dirtyList);
  }

  @override
  void dispose() {
    _impl.dispose();
  }
}

abstract interface class _CacherImpl {
  void paint(Canvas2 canvas, Rect drawArea);

  void invalidateAll();

  void invalidate(Iterable<Rect> dirtyList);

  void dispose();
}

final class _DirectRegionCacher implements _CacherImpl {
  final Rect regionRect;
  final TilePainter tilePainter;

  _DirectRegionCacher({required this.regionRect, required this.tilePainter});

  @override
  void paint(Canvas2 canvas, Rect drawArea) {
    final target = drawArea.intersect(regionRect);
    if (target.isEmpty) {
      return;
    }
    canvas.save();
    canvas.clipRect(target);
    tilePainter(canvas, target);
    canvas.restore();
  }

  @override
  void invalidateAll() {}

  @override
  void invalidate(Iterable<Rect> dirtyList) {}

  @override
  void dispose() {}
}

final class _AtlasRegionCacher implements _CacherImpl {
  final AtlasTileCacher _inner;

  _AtlasRegionCacher({
    required Rect regionRect,
    required TileMeta meta,
    required double devicePixelRatio,
    required TilePainter tilePainter,
    required AdaptiveTileConfig config,
  }) : _inner = AtlasTileCacher(
         meta: meta,
         devicePixelRatio: devicePixelRatio,
         tilePainter: tilePainter,
         regionRect: regionRect,
         buildMissingDirtyPictures: true,
         maxDirtyPicturesPerPaint: config.maxDirtyPicturesPerPaint,
         dirtyRatioThreshold: config.dirtyRatioThreshold,
         dirtyCountThreshold: config.dirtyCountThreshold,
         dirtyFrameThreshold: config.dirtyFrameThreshold,
         maxAtlasPixelCount: config.atlasMaxPixel,
       );

  @override
  void paint(Canvas2 canvas, Rect drawArea) {
    _inner.paint(canvas, drawArea, _inner.tilePainter);
  }

  @override
  void invalidateAll() => _inner.invalidateAll();

  @override
  void invalidate(Iterable<Rect> dirtyList) => _inner.invalidate(dirtyList);

  @override
  void dispose() => _inner.dispose();

  bool get hasAtlas => _inner.hasAtlas;

  bool preRender(VoidCallback repaint) => _inner.preRender(repaint);
}

final class _PagedAtlasCacher implements _CacherImpl {
  final TileMeta meta;
  final double devicePixelRatio;
  final TilePainter tilePainter;
  final AdaptiveTileConfig config;
  final int maxCachedPageCount;

  final Map<_PageKey, _AtlasRegionCacher> _pages = {};
  Set<_PageKey> _visibleKeys = const {};
  late final _preRenderQueue = _PreRenderQueue(
    config: config,
    pageProvider: _pageOf,
    isPageVisible: (key) => _visibleKeys.contains(key),
  );

  late final Rect _contentRect = Offset.zero & meta.contentSize;
  Rect? _lastViewport;
  Size? _pageSizeValue;
  bool _disposed = false;

  _PagedAtlasCacher({
    required this.meta,
    required this.devicePixelRatio,
    required this.tilePainter,
    required this.config,
    required this.maxCachedPageCount,
  });

  @override
  void paint(Canvas2 canvas, Rect drawArea) {
    if (_disposed) return;
    final viewport = drawArea.intersect(_contentRect);
    if (viewport.isEmpty) {
      return;
    }
    _syncPageSizeIfNeeded(viewport.size);

    final viewportChanged = _lastViewport != viewport;
    final visibleKeys = viewportChanged ? _keysForRect(viewport) : _visibleKeys;
    _visibleKeys = visibleKeys;
    for (final key in visibleKeys) {
      _pageOf(key).paint(canvas, viewport);
    }
    if (viewportChanged) {
      _schedulePreRender(canvas, viewport, visibleKeys);
      _disposeFarPages(viewport, visibleKeys);
      _lastViewport = viewport;
    }
  }

  void _syncPageSizeIfNeeded(Size viewportSize) {
    final current = _pageSizeValue;
    if (current == null) {
      _pageSizeValue = _buildPageSize(viewportSize);
      return;
    }
    final next = _buildPageSize(viewportSize);
    final wRatio = next.width / math.max(1.0, current.width);
    final hRatio = next.height / math.max(1.0, current.height);
    if (wRatio > 2.0 || wRatio < 0.5 || hRatio > 2.0 || hRatio < 0.5) {
      _preRenderQueue.reset();
      for (final page in _pages.values) {
        page.dispose();
      }
      _pages.clear();
      _lastViewport = null;
      _visibleKeys = const {};
      _pageSizeValue = next;
    }
  }

  @override
  void invalidateAll() {
    if (_disposed) return;
    for (final page in _pages.values) {
      page.invalidateAll();
    }
  }

  @override
  void invalidate(Iterable<Rect> dirtyList) {
    if (_disposed) return;
    if (_pages.isEmpty) return;

    // 只把 dirty rect 分发给实际命中的已缓存页面，避免页数和脏区数相乘的扫描
    final dirtyByPage = <_PageKey, List<Rect>>{};
    for (final dirty in dirtyList) {
      if (!_isValidDirtyRect(dirty)) {
        continue;
      }
      final clippedDirty = dirty.intersect(_contentRect);
      for (final key in _keysForRect(clippedDirty)) {
        if (!_pages.containsKey(key)) {
          continue;
        }
        final pageDirty = clippedDirty.intersect(_rectOfKey(key));
        if (pageDirty.isEmpty) {
          continue;
        }
        (dirtyByPage[key] ??= <Rect>[]).add(pageDirty);
      }
    }
    for (final entry in dirtyByPage.entries) {
      _pages[entry.key]?.invalidate(entry.value);
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _preRenderQueue.clear();
    for (final page in _pages.values) {
      page.dispose();
    }
    _pages.clear();
  }

  _AtlasRegionCacher _pageOf(_PageKey key) {
    final existing = _pages[key];
    if (existing != null) {
      return existing;
    }
    final page = _AtlasRegionCacher(
      regionRect: _rectOfKey(key),
      meta: meta,
      devicePixelRatio: devicePixelRatio,
      tilePainter: tilePainter,
      config: config,
    );
    _pages[key] = page;
    return page;
  }

  void _schedulePreRender(Canvas2 canvas, Rect viewport, Set<_PageKey> visibleKeys) {
    final candidates = _preRenderKeys(viewport, visibleKeys);
    if (candidates.isEmpty) {
      return;
    }
    _preRenderQueue.enqueue(candidates);
    _preRenderQueue.schedule(canvas);
  }

  List<_PageKey> _preRenderKeys(Rect viewport, Set<_PageKey> visibleKeys) {
    final extent = config.preRenderPageExtent;
    if (extent <= 0) {
      return const [];
    }
    final expanded = _expandedByPages(viewport, extent);
    final keys = _keysForRect(
      expanded,
    ).where((key) => !visibleKeys.contains(key) && !(_pages[key]?.hasAtlas ?? false)).toList(growable: false);
    if (keys.isEmpty) {
      return const [];
    }

    final last = _lastViewport;
    if (last == null) {
      keys.sort((a, b) => _distanceToViewport(a, viewport).compareTo(_distanceToViewport(b, viewport)));
      return keys;
    }

    final delta = viewport.center - last.center;
    keys.sort((a, b) {
      final forward = _forwardScore(b, viewport, delta).compareTo(_forwardScore(a, viewport, delta));
      if (forward != 0) return forward;
      return _distanceToViewport(a, viewport).compareTo(_distanceToViewport(b, viewport));
    });
    return keys;
  }

  double _forwardScore(_PageKey key, Rect viewport, Offset delta) {
    if (delta.distanceSquared <= 0) {
      return 0;
    }
    final pageCenter = _rectOfKey(key).center;
    final offset = pageCenter - viewport.center;
    return offset.dx * delta.dx + offset.dy * delta.dy;
  }

  double _distanceToViewport(_PageKey key, Rect viewport) {
    final offset = _rectOfKey(key).center - viewport.center;
    return offset.distanceSquared;
  }

  void _disposeFarPages(Rect viewport, Set<_PageKey> visibleKeys) {
    if (_pages.isEmpty) return;
    final keepRect = _expandedByPages(viewport, config.preRenderPageExtent + 1);
    final keepKeys = _keysForRect(keepRect);
    keepKeys.addAll(visibleKeys);
    _preRenderQueue.retain(keepKeys);
    final removeKeys = <_PageKey>[];
    for (final entry in _pages.entries) {
      if (!keepKeys.contains(entry.key)) {
        removeKeys.add(entry.key);
      }
    }

    final cacheLimit = math.max(math.max(1, maxCachedPageCount), visibleKeys.length);
    if (removeKeys.isEmpty && _pages.length <= cacheLimit) {
      return;
    }
    for (final key in removeKeys) {
      _pages.remove(key)?.dispose();
    }

    if (_pages.length <= cacheLimit) {
      return;
    }
    final sorted = _pages.keys.where((key) => !visibleKeys.contains(key)).toList(growable: false)
      ..sort((a, b) => _distanceToViewport(b, viewport).compareTo(_distanceToViewport(a, viewport)));
    for (final key in sorted.take(_pages.length - cacheLimit)) {
      _pages.remove(key)?.dispose();
    }
  }

  Set<_PageKey> _keysForRect(Rect rect) {
    final clipped = rect.intersect(_contentRect);
    if (clipped.isEmpty) return const {};
    final pageSize = _pageSize;
    final left = (clipped.left / pageSize.width).floor();
    final top = (clipped.top / pageSize.height).floor();
    final right = _endPageIndex(clipped.right, pageSize.width);
    final bottom = _endPageIndex(clipped.bottom, pageSize.height);
    final keys = <_PageKey>{};
    for (var row = top; row <= bottom; row++) {
      for (var col = left; col <= right; col++) {
        final key = _PageKey(col, row);
        final pageRect = _rectOfKey(key);
        if (!pageRect.isEmpty && pageRect.overlaps(clipped)) {
          keys.add(key);
        }
      }
    }
    return keys;
  }

  Rect _expandedByPages(Rect rect, int extent) {
    final pageSize = _pageSize;
    return Rect.fromLTRB(
      rect.left - pageSize.width * extent,
      rect.top - pageSize.height * extent,
      rect.right + pageSize.width * extent,
      rect.bottom + pageSize.height * extent,
    ).intersect(_contentRect);
  }

  Rect _rectOfKey(_PageKey key) {
    final pageSize = _pageSize;
    final left = key.col * pageSize.width;
    final top = key.row * pageSize.height;
    final rect = Rect.fromLTWH(left, top, pageSize.width, pageSize.height);
    return rect.intersect(_contentRect);
  }

  Size get _pageSize => _pageSizeValue ?? _buildPageSize(meta.contentSize);

  Size _buildPageSize(Size viewportSize) {
    final contentSize = meta.contentSize;
    final viewportWidth = _safeExtent(viewportSize.width, contentSize.width);
    final viewportHeight = _safeExtent(viewportSize.height, contentSize.height);
    final width = math.max(config.smallContentMaxWidth, viewportWidth) * config.pageScale;
    final height = math.max(config.smallContentMaxHeight, viewportHeight) * config.pageScale;

    // 页尺寸按视口放大，避免大内容退化为单页 atlas
    return Size(math.max(1, math.min(contentSize.width, width)), math.max(1, math.min(contentSize.height, height)));
  }

  double _safeExtent(double value, double fallback) {
    if (value.isFinite && value > 0) {
      return value;
    }
    if (fallback.isFinite && fallback > 0) {
      return fallback;
    }
    return 1;
  }

  bool _isValidDirtyRect(Rect rect) => !rect.isEmpty && rect.isFinite && rect.overlaps(_contentRect);

  int _endPageIndex(double exclusiveEnd, double pageExtent) => (exclusiveEnd / pageExtent).ceil() - 1;
}

final class _PreRenderQueue {
  final AdaptiveTileConfig config;
  final _AtlasRegionCacher Function(_PageKey key) pageProvider;
  final bool Function(_PageKey key) isPageVisible;

  final Queue<_PageKey> _queue = Queue<_PageKey>();
  final Set<_PageKey> _queued = {};
  bool _scheduled = false;
  bool _canceled = false;

  _PreRenderQueue({required this.config, required this.pageProvider, required this.isPageVisible});

  void enqueue(Iterable<_PageKey> keys) {
    if (_canceled) return;
    for (final key in keys) {
      if (_queued.add(key)) {
        _queue.addLast(key);
      }
    }
  }

  void schedule(Canvas2 canvas) {
    _scheduleDrain(canvas.repaintCall);
  }

  void _scheduleDrain(VoidCallback repaint) {
    if (_canceled || _scheduled || config.maxPreRenderPagesPerFrame <= 0 || _queue.isEmpty) {
      return;
    }
    _scheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (_canceled) {
        return;
      }
      var attempted = 0;
      while (_queue.isNotEmpty && attempted < config.maxPreRenderPagesPerFrame) {
        final key = _queue.removeFirst();
        _queued.remove(key);
        final page = pageProvider(key);
        page.preRender(() {
          if (!_canceled && isPageVisible(key)) {
            repaint();
          }
        });
        attempted++;
      }
      if (_queue.isNotEmpty) {
        _scheduleDrain(repaint);
        SchedulerBinding.instance.scheduleFrame();
      }
    });
  }

  void reset() {
    _queue.clear();
    _queued.clear();
  }

  void retain(Set<_PageKey> keepKeys) {
    if (_canceled) return;
    _queue.removeWhere((key) {
      final remove = !keepKeys.contains(key);
      if (remove) {
        _queued.remove(key);
      }
      return remove;
    });
  }

  void clear() {
    _canceled = true;
    _queue.clear();
    _queued.clear();
    _scheduled = false;
  }
}

final class _PageKey {
  final int col;
  final int row;

  const _PageKey(this.col, this.row);

  @override
  bool operator ==(Object other) => identical(this, other) || other is _PageKey && col == other.col && row == other.row;

  @override
  int get hashCode => Object.hash(col, row);
}
