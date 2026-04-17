import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

class AtlasTileCacher extends TileCacher {
  final double devicePixelRatio;
  final TilePainter tilePainter;

  /// 是否允许 paint 阶段少量补建 dirty Picture
  final bool buildMissingDirtyPictures;

  /// 每帧最多补建多少个 dirty Picture
  final int maxDirtyPicturesPerPaint;

  /// dirty tile 占比达到该阈值时触发 atlas 重建
  final double dirtyRatioThreshold;

  /// dirty tile 数量达到该阈值时触发 atlas 重建
  final int dirtyCountThreshold;

  /// dirty 状态持续帧数达到该阈值时触发 atlas 重建
  final int dirtyFrameThreshold;

  /// 允许生成 atlas image 的最大像素数，null 表示不限制
  final int? maxAtlasPixelCount;

  /// 子区域 rect，null 表示全量内容
  final Rect? regionRect;

  /// 实际生效的区域 rect（regionRect ?? 全量内容）
  late final Rect _region;

  AtlasTileCacher({
    required super.meta,
    required this.devicePixelRatio,
    required this.tilePainter,
    this.regionRect,
    this.buildMissingDirtyPictures = true,
    this.maxDirtyPicturesPerPaint = 24,
    this.dirtyRatioThreshold = 0.4,
    this.dirtyCountThreshold = 240,
    this.dirtyFrameThreshold = 300,
    this.maxAtlasPixelCount,
    super.maxCachedTileCount,
  }) {
    assert(devicePixelRatio > 0);
    assert(maxDirtyPicturesPerPaint >= 0);
    assert(dirtyRatioThreshold >= 0 && dirtyRatioThreshold <= 1);
    assert(dirtyCountThreshold >= 0);
    assert(dirtyFrameThreshold >= 0);
    assert(maxAtlasPixelCount == null || maxAtlasPixelCount! > 0);

    _region = regionRect ?? (Offset.zero & meta.contentSize);
    _pixelRect = Rect.fromLTWH(
      0,
      0,
      math.max(1, (_region.width * devicePixelRatio).ceilToDouble()),
      math.max(1, (_region.height * devicePixelRatio).ceilToDouble()),
    );
    _paint = Paint()..isAntiAlias = false;
    _initEntries();
  }

  late final Paint _paint;
  late final Rect _pixelRect;

  Image? _atlas;
  Picture? _fullPicture;
  Picture? _buildingPicture;

  /// 存储 _entries 列表中 dirty 条目的索引
  final Set<int> _dirtySet = {};

  final List<RSTransform> _atlasTransforms = [];
  final List<Rect> _atlasSourceRects = [];
  final List<int> _visibleDirtyIndices = [];

  /// 按 cellList 顺序存储当前 region 内的 entry
  final List<_AtlasEntry> _entries = [];

  /// cell.index → _entries 列表索引的 O(1) 映射
  final Map<int, int> _entryIndexByCellIndex = {};

  bool _disposed = false;
  bool _buildingAtlas = false;
  int _dirtyVersion = 0;
  int _dirtyFrameCount = 0;

  bool get hasAtlas => _atlas != null;

  /// atlas 覆盖的逻辑像素区域
  Rect get atlasRect => _region;

  /// atlas 覆盖的像素区域
  Rect get atlasPixelRect => _pixelRect;

  /// 异步预渲染 atlas，适用于分页场景
  bool preRender(VoidCallback repaint) {
    if (_disposed || _atlas != null || _buildingAtlas || !_canBuildAtlasImage()) {
      return false;
    }
    final fullPicture = _recordRegionPicture(repaint, _region, scale: true);
    _startFullImageBuild(fullPicture, repaint);
    return true;
  }

  @override
  void paint(Canvas2 canvas, Rect viewportRect, TilePainter painter) {
    final atlasImage = _atlas;
    if (atlasImage == null) {
      if (!_canBuildAtlasImage()) {
        final visible = viewportRect.intersect(_region);
        if (!visible.isEmpty) {
          meta.visit(visible, (cell) => _paintFallbackCell(canvas: canvas, cell: cell));
        }
        return;
      }

      var picture = _fullPicture;
      if (picture == null) {
        picture = _recordRegionPicture(canvas.repaintCall, _region, scale: true);
        _fullPicture = picture;
      }
      if (!_buildingAtlas) {
        _startFullImageBuild(picture, canvas.repaintCall);
      }

      canvas.save();
      canvas.clipRect(viewportRect);
      canvas.translate(_region.left, _region.top);
      canvas.scale(1 / devicePixelRatio);
      canvas.drawPicture(picture);
      canvas.restore();
      return;
    }

    final visible = viewportRect.intersect(_region);
    if (visible.isEmpty) {
      return;
    }
    _drawAtlasCells(
      canvas: canvas,
      image: atlasImage,
      visibleRect: visible,
      skipDirty: true,
      cullRect: viewportRect,
    );
    if (_visibleDirtyIndices.isNotEmpty) {
      _paintDirtyCells(canvas: canvas, entryIndices: _visibleDirtyIndices);
    }
    _maybeRebuildAtlas(canvas);
  }

  @override
  void invalidate(Iterable<Rect> dirtyList) {
    if (_disposed) return;

    dirtyMerger.clear();
    dirtyMerger.markDirtyAll(dirtyList);

    final result = dirtyMerger.build();
    if (result.mode == DirtyMode.full) {
      invalidateAll();
      return;
    }

    if (result.mode == DirtyMode.partial) {
      for (final tile in result.dirtyTiles) {
        final idx = _entryIndexByCellIndex[tile.index];
        if (idx != null) {
          _markDirtyEntry(idx);
        }
      }
    }
  }

  @override
  void invalidateAll() {
    if (_disposed) return;
    _dirtyVersion++;
    _disposeFullPicture();
    for (var i = 0; i < _entries.length; i++) {
      final entry = _entries[i];
      _dirtySet.add(i);
      entry.empty = false;
      entry.picture?.dispose();
      entry.picture = null;
    }
  }

  void markDirty(TileCell cell) {
    if (_disposed) return;
    final idx = _entryIndexByCellIndex[cell.index];
    if (idx == null) return;
    _markDirtyEntry(idx);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _disposeAllNow();
    super.dispose();
  }

  // ---- 内部实现 ----

  void _initEntries() {
    _entries.clear();
    _entryIndexByCellIndex.clear();
    for (final cell in meta.cellList) {
      if (!cell.rect.overlaps(_region)) {
        continue;
      }
      final drawRect = cell.rect.intersect(_region);
      if (drawRect.isEmpty) {
        continue;
      }
      final localRect = drawRect.translate(-_region.left, -_region.top);
      final sourceRect = Rect.fromLTWH(
        localRect.left * devicePixelRatio,
        localRect.top * devicePixelRatio,
        localRect.width * devicePixelRatio,
        localRect.height * devicePixelRatio,
      );
      final transform = RSTransform.fromComponents(
        rotation: 0,
        scale: 1 / devicePixelRatio,
        anchorX: 0,
        anchorY: 0,
        translateX: drawRect.left,
        translateY: drawRect.top,
      );

      _entryIndexByCellIndex[cell.index] = _entries.length;
      _entries.add(_AtlasEntry(cell: cell, drawRect: drawRect, atlasTransform: transform, atlasSourceRect: sourceRect));
    }
  }

  void _markDirtyEntry(int entryIdx) {
    final entry = _entries[entryIdx];
    _dirtyVersion++;
    _dirtySet.add(entryIdx);
    entry.empty = false;
    entry.picture?.dispose();
    entry.picture = null;
    _disposeFullPicture();
  }

  bool _canBuildAtlasImage() {
    final limit = maxAtlasPixelCount;
    if (limit == null) return true;
    return (_pixelRect.width.ceil() * _pixelRect.height.ceil()) <= limit;
  }

  Picture _recordRegionPicture(VoidCallback repaint, Rect rect, {required bool scale}) {
    final recorder = PictureRecorder();
    final cullRect = scale ? Rect.fromLTWH(0, 0, rect.width * devicePixelRatio, rect.height * devicePixelRatio) : rect;
    final canvas = Canvas2.from(repaint, Canvas(recorder, cullRect));
    canvas.save();
    if (scale) {
      canvas.scale(devicePixelRatio);
      canvas.translate(-rect.left, -rect.top);
    }
    canvas.clipRect(rect);
    tilePainter(canvas, rect);
    canvas.restore();
    return recorder.endRecording();
  }

  void _startFullImageBuild(Picture fullPicture, VoidCallback repaint) async {
    if (_buildingAtlas || _disposed) return;
    if (!_canBuildAtlasImage()) return;

    _buildingAtlas = true;
    _buildingPicture = fullPicture;
    final buildVersion = _dirtyVersion;
    final width = math.max(1, _pixelRect.width.ceil());
    final height = math.max(1, _pixelRect.height.ceil());

    try {
      final image = await fullPicture.toImage(width, height);
      if (_disposed) {
        image.dispose();
      } else if (buildVersion != _dirtyVersion) {
        image.dispose();
        repaint();
      } else {
        final oldAtlas = _atlas;
        _atlas = image;
        oldAtlas?.dispose();
        for (final idx in _dirtySet) {
          final entry = _entries[idx];
          entry.picture?.dispose();
          entry.picture = null;
          entry.empty = false;
        }
        _dirtySet.clear();
        _dirtyFrameCount = 0;
        _disposeFullPicture();
        repaint();
      }
    } catch (e) {
      if (!_disposed) {
        _disposeFullPicture();
        repaint();
      }
    } finally {
      if (identical(_buildingPicture, fullPicture)) {
        _buildingPicture = null;
      }
      fullPicture.dispose();
      _buildingAtlas = false;
    }
  }

  void _drawAtlasCells({
    required Canvas2 canvas,
    required Image image,
    required Rect visibleRect,
    required bool skipDirty,
    required Rect? cullRect,
  }) {
    _visibleDirtyIndices.clear();
    _atlasTransforms.clear();
    _atlasSourceRects.clear();
    meta.visit(visibleRect, (cell) {
      final entryIdx = _entryIndexByCellIndex[cell.index];
      if (entryIdx == null) return;
      final isDirty = _dirtySet.contains(entryIdx);
      if (isDirty) {
        _visibleDirtyIndices.add(entryIdx);
      }
      if (skipDirty && isDirty) {
        return;
      }
      final entry = _entries[entryIdx];
      if (entry.empty) {
        return;
      }
      _atlasSourceRects.add(entry.atlasSourceRect);
      _atlasTransforms.add(entry.atlasTransform);
    });
    if (_atlasSourceRects.isNotEmpty) {
      canvas.drawAtlas(image, _atlasTransforms, _atlasSourceRects, null, null, cullRect, _paint);
    }
  }

  void _paintDirtyCells({required Canvas2 canvas, required List<int> entryIndices}) {
    var builtCount = 0;
    for (final idx in entryIndices) {
      final entry = _entries[idx];
      final picture = entry.picture;
      if (picture != null) {
        canvas.drawPicture(picture);
        continue;
      }
      if (entry.empty) {
        continue;
      }
      if (!buildMissingDirtyPictures || builtCount >= maxDirtyPicturesPerPaint) {
        _paintFallbackCell(canvas: canvas, cell: entry.cell);
        continue;
      }
      final newPicture = _recordCellPicture(canvas, entry);
      if (newPicture == null) {
        entry.empty = true;
        continue;
      }
      canvas.drawPicture(newPicture);
      entry.picture = newPicture;
      builtCount++;
    }
  }

  Picture? _recordCellPicture(Canvas2 rawCanvas, _AtlasEntry entry) {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.save();
    canvas.clipRect(entry.drawRect, doAntiAlias: false);
    final result = tilePainter(Canvas2.from(rawCanvas.repaintCall, canvas), entry.drawRect);
    canvas.restore();
    final picture = recorder.endRecording();
    if (result == PaintResult.none) {
      picture.dispose();
      return null;
    }
    return picture;
  }

  void _paintFallbackCell({required Canvas2 canvas, required TileCell cell}) {
    canvas.save();
    final entryIdx = _entryIndexByCellIndex[cell.index];
    final drawRect = entryIdx != null ? _entries[entryIdx].drawRect : cell.rect;
    canvas.clipRect(drawRect);
    tilePainter(canvas, drawRect);
    canvas.restore();
  }

  void _maybeRebuildAtlas(Canvas2 canvas) {
    if (_dirtySet.isEmpty) {
      _dirtyFrameCount = 0;
      return;
    }
    _dirtyFrameCount++;
    if (_buildingAtlas || !_canBuildAtlasImage()) {
      return;
    }
    if (!_shouldRebuildAtlas()) {
      return;
    }
    _startFullImageBuild(_recordRegionPicture(canvas.repaintCall, _region, scale: true), canvas.repaintCall);
  }

  bool _shouldRebuildAtlas() {
    final dirtyCount = _dirtySet.length;
    if (dirtyCount <= 0) return false;
    if (dirtyCount >= dirtyCountThreshold) return true;
    if (_dirtyFrameCount >= dirtyFrameThreshold) return true;
    return dirtyCount / math.max(1, _entries.length) >= dirtyRatioThreshold;
  }

  void _disposeFullPicture() {
    final picture = _fullPicture;
    _fullPicture = null;
    if (picture != null && !identical(picture, _buildingPicture)) {
      picture.dispose();
    }
  }

  void _disposeAllNow() {
    _atlas?.dispose();
    _atlas = null;
    _disposeFullPicture();
    _buildingPicture = null;

    for (final entry in _entries) {
      entry.picture?.dispose();
      entry.picture = null;
    }
    _entries.clear();
    _entryIndexByCellIndex.clear();
    _atlasTransforms.clear();
    _atlasSourceRects.clear();
    _visibleDirtyIndices.clear();
  }
}

final class _AtlasEntry {
  _AtlasEntry({
    required this.cell,
    required this.drawRect,
    required this.atlasTransform,
    required this.atlasSourceRect,
  });

  final TileCell cell;
  final Rect drawRect;
  final RSTransform atlasTransform;
  final Rect atlasSourceRect;

  Picture? picture;
  bool empty = false;
}
