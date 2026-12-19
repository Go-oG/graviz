import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:graviz/graviz.dart';

/// 在无界世界坐标中按缩放层级录制瓦片
class GeoTileCacher extends TileCacher {
  static const int _defaultMaxTilesPerFrame = 4;
  static const int _frameBudgetMicros = 8000;
  static const int _maxAncestorFallbackDepth = 4;
  static const double _levelHysteresis = 0.6;

  final double devicePixelRatio;
  final double Function() cameraScale;
  final bool rasterize;
  final int maxTextureBytes;
  final int tilePixels;
  final int maxTilesPerFrame;
  final _tiles = <_TileKey, _Tile>{};
  final _imagePaint = Paint()..filterQuality = FilterQuality.low;
  int _bytes = 0;
  int? _lastLevel;
  bool _hasDeferred = false;
  bool _queued = false;
  bool _disposed = false;

  GeoTileCacher({
    required super.meta,
    required this.devicePixelRatio,
    required this.cameraScale,
    required this.rasterize,
    required super.maxCachedTileCount,
    this.maxTextureBytes = 32 << 20,
    this.tilePixels = 256,
    this.maxTilesPerFrame = _defaultMaxTilesPerFrame,
  });

  int get tileCount => _tiles.length;

  int get textureBytes => _bytes;

  int _resolveLevel(double scale) {
    final raw = math.log(scale) / math.ln2;
    final last = _lastLevel;
    final int level;
    if (last != null && (raw - last).abs() < _levelHysteresis) {
      level = last;
    } else {
      level = raw.round().clamp(-30, 30);
    }
    _lastLevel = level;
    return level;
  }

  @override
  void paint(Canvas2 canvas, Rect drawArea, TilePainter painter) {
    final scale = cameraScale();
    if (drawArea.isEmpty ||
        !drawArea.isFinite ||
        !scale.isFinite ||
        scale <= 0) {
      return;
    }
    var level = _resolveLevel(scale);
    var extent = tilePixels / math.pow(2, level);
    final maxVisibleTiles = math.max(
      16,
      math.min(256, math.max(1, maxCachedTileCount) * 2),
    );
    // 两轴缩放差异过大时降低层级以限制一次遍历的瓦片数
    while ((drawArea.width / extent + 2) * (drawArea.height / extent + 2) >
        maxVisibleTiles) {
      level--;
      extent *= 2;
    }

    final minY = (drawArea.top / extent).floor();
    final maxY = (drawArea.bottom / extent).ceil();
    final minX = (drawArea.left / extent).floor();
    final maxX = (drawArea.right / extent).ceil();

    final center = drawArea.center;
    final entries = <(_TileKey, Rect, double)>[];
    for (var y = minY; y < maxY; y++) {
      for (var x = minX; x < maxX; x++) {
        final key = _TileKey(level: level, x: x, y: y);
        final rect = Rect.fromLTWH(x * extent, y * extent, extent, extent);
        final dx = rect.center.dx - center.dx;
        final dy = rect.center.dy - center.dy;
        entries.add((key, rect, dx * dx + dy * dy));
      }
    }
    // 优先处理靠近视口中心的瓦片
    if (entries.length > 1) {
      entries.sort((a, b) => a.$3.compareTo(b.$3));
    }

    final protected = <_TileKey>{for (final entry in entries) entry.$1};
    _hasDeferred = false;
    var built = 0;
    final watch = Stopwatch()..start();

    for (final (key, rect, _) in entries) {
      var tile = _tiles.remove(key);
      if (tile == null) {
        final overBudget =
            built >= maxTilesPerFrame ||
            (built > 0 && watch.elapsedMicroseconds >= _frameBudgetMicros);
        if (overBudget && _drawFallback(canvas, key, rect, protected)) {
          _hasDeferred = true;
          continue;
        }
        // 在分配新纹理前先释放非保护区陈旧瓦片，避免本帧可见瓦片触发自驱逐
        _evictToBudget(
          protected,
          reserveBytes: rasterize ? _tileTextureBytes : 0,
        );
        built++;
        final allowRaster =
            rasterize && (_bytes + _tileTextureBytes <= maxTextureBytes);
        tile = _record(canvas, rect, painter, allowRaster: allowRaster);
        _bytes += tile.bytes;
      }
      _tiles[key] = tile;
      _draw(canvas, tile, rect);
      _evictToBudget(protected);
    }

    if (_hasDeferred && !_queued) {
      _queued = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _queued = false;
        if (!_disposed && _hasDeferred) canvas.repaintCall();
      });
    }
  }

  int get _tilePixelsScaled =>
      (tilePixels * devicePixelRatio).ceil().clamp(1, 2046);

  int get _tileTextureBytes {
    final size = _tilePixelsScaled + 2;
    return size * size * 4;
  }

  /// 尝试使用祖先瓦片（放大）或子瓦片（缩小）作为渐进回退，并刷新其 LRU 保活
  bool _drawFallback(
    Canvas2 canvas,
    _TileKey key,
    Rect rect,
    Set<_TileKey> protected,
  ) {
    // 1. 放大时向上逐级查找祖先瓦片
    for (var depth = 1; depth <= _maxAncestorFallbackDepth; depth++) {
      final parentKey = _TileKey(
        level: key.level - depth,
        x: key.x >> depth,
        y: key.y >> depth,
      );
      final parent = _tiles.remove(parentKey);
      if (parent != null) {
        _tiles[parentKey] = parent;
        protected.add(parentKey);
        if (!parent.isEmpty) {
          _draw(canvas, parent, rect);
        }
        return true;
      }
    }
    // 2. 缩小时查找已缓存的下一级子瓦片拼合回退
    final childLevel = key.level + 1;
    final baseX = key.x << 1;
    final baseY = key.y << 1;
    var foundChild = false;
    for (var dy = 0; dy < 2; dy++) {
      for (var dx = 0; dx < 2; dx++) {
        final childKey = _TileKey(
          level: childLevel,
          x: baseX + dx,
          y: baseY + dy,
        );
        final child = _tiles.remove(childKey);
        if (child != null) {
          _tiles[childKey] = child;
          protected.add(childKey);
          foundChild = true;
          if (!child.isEmpty) {
            _draw(canvas, child, rect);
          }
        }
      }
    }
    return foundChild;
  }

  void _evictToBudget(Set<_TileKey> protected, {int reserveBytes = 0}) {
    final maxCount = math.max(0, maxCachedTileCount);
    final targetBytes = math.max(0, maxTextureBytes - reserveBytes);
    while (_tiles.length > maxCount || _bytes > targetBytes) {
      _TileKey? victim;
      for (final candidate in _tiles.keys) {
        if (!protected.contains(candidate)) {
          victim = candidate;
          break;
        }
      }
      if (victim == null) {
        // 仅当调用方显式配置 maxCachedTileCount == 0 时才允许驱逐当前可见瓦片
        if (maxCount == 0 && _tiles.isNotEmpty) {
          _evict(_tiles.keys.first);
          continue;
        }
        break;
      }
      _evict(victim);
    }
  }

  void _draw(Canvas2 canvas, _Tile tile, Rect rect) {
    if (tile.isEmpty) return;
    canvas.save();
    try {
      canvas.clipRect(rect, doAntiAlias: false);
      final image = tile.image;
      if (image != null) {
        try {
          canvas.drawImageRect(image, tile.source, tile.region, _imagePaint);
        } on PictureRasterizationException {
          _bytes -= tile.bytes;
          image.dispose();
          tile.image = null;
          if (tile.picture != null) {
            canvas.drawPicture(tile.picture!);
          }
        }
      } else if (tile.picture != null) {
        canvas.drawPicture(tile.picture!);
      }
    } finally {
      canvas.restore();
    }
  }

  _Tile _record(
    Canvas2 canvas,
    Rect rect,
    TilePainter painter, {
    required bool allowRaster,
  }) {
    final pixels = _tilePixelsScaled;
    final ratio = pixels / rect.width;
    final region = rect.inflate(1 / ratio);
    final size = pixels + 2;

    if (allowRaster && size * size * 4 <= maxTextureBytes) {
      // 直接在像素坐标系录制并栅格化，避免二次 PictureRecorder 与双份 Picture+Image 内存驻留
      final recorder = PictureRecorder();
      final recording =
          Canvas(
              recorder,
              Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
            )
            ..scale(ratio)
            ..translate(-region.left, -region.top)
            ..clipRect(region, doAntiAlias: false);
      late PaintResult result;
      try {
        result = painter(
          Canvas2.from(canvas.repaintCall, recording, counter: canvas.counter),
          region,
        );
      } catch (_) {
        recorder.endRecording().dispose();
        rethrow;
      }
      final local = recorder.endRecording();
      if (result == PaintResult.none) {
        local.dispose();
        return _Tile(region, null, null, 0);
      }
      try {
        final image = local.toImageSync(size, size);
        local.dispose();
        return _Tile(region, null, image, size);
      } on PictureRasterizationException {
        local.dispose();
        // 栅格化失败时降级为世界坐标矢量瓦片
      }
    }

    final recorder = PictureRecorder();
    final recording = Canvas(recorder, region)
      ..clipRect(region, doAntiAlias: false);
    late PaintResult result;
    try {
      result = painter(
        Canvas2.from(canvas.repaintCall, recording, counter: canvas.counter),
        region,
      );
    } catch (_) {
      recorder.endRecording().dispose();
      rethrow;
    }
    final picture = recorder.endRecording();
    if (result == PaintResult.none) {
      picture.dispose();
      return _Tile(region, null, null, 0);
    }
    return _Tile(region, picture, null, size);
  }

  void _evict(_TileKey key) {
    final tile = _tiles.remove(key)!;
    _bytes -= tile.bytes;
    tile.image?.dispose();
    tile.picture?.dispose();
  }

  @override
  void invalidate(Iterable<Rect> dirtyList) {
    final dirty = dirtyList is List<Rect>
        ? dirtyList
        : dirtyList.toList(growable: false);
    if (dirty.isEmpty || _tiles.isEmpty) return;
    final toRemove = <_TileKey>[];
    for (final entry in _tiles.entries) {
      final region = entry.value.region;
      for (final rect in dirty) {
        if (region.overlaps(rect)) {
          toRemove.add(entry.key);
          break;
        }
      }
    }
    for (final key in toRemove) {
      _evict(key);
    }
  }

  @override
  void invalidateAll() {
    _hasDeferred = false;
    for (final key in _tiles.keys.toList(growable: false)) {
      _evict(key);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    invalidateAll();
  }
}

class _Tile {
  final Rect region;
  final Picture? picture;
  Image? image;
  final int size;

  _Tile(this.region, this.picture, this.image, this.size);

  bool get isEmpty => picture == null && image == null;

  Rect get source => Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble());

  int get bytes => image == null ? 0 : size * size * 4;
}

class _TileKey {
  final int level;
  final int x;
  final int y;

  const _TileKey({required this.level, required this.x, required this.y});

  @override
  bool operator ==(Object other) =>
      other is _TileKey && level == other.level && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(level, x, y);
}
