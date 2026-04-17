import 'dart:ui';

import 'package:graviz/graviz.dart';

final class PictureTileCacher extends TileCacher with DisposerMixin {
  final bool pictureOp;

  final Map<TileCell, Picture> _tileMaps = {};

  final Map<TileCell, PaintResult> _tilePaintMap = {};

  PictureTileCacher({required super.meta, super.maxCachedTileCount, this.pictureOp = true});

  void clear() {
    for (final buffer in _tileMaps.values) {
      buffer.dispose();
    }
    _tileMaps.clear();
    _tilePaintMap.clear();
  }

  @override
  void invalidateAll() => clear();

  @override
  void invalidate(Iterable<Rect> dirtyList) {
    dirtyMerger.clear();
    dirtyMerger.markDirtyAll(dirtyList);
    final result = dirtyMerger.build();
    if (result.mode == DirtyMode.partial) {
      for (final tile in result.dirtyTiles) {
        _tileMaps.remove(tile)?.dispose();
        _tilePaintMap.remove(tile);
      }
      return;
    }
    if (result.mode == DirtyMode.full) {
      clear();
    }
  }

  @override
  void paint(Canvas2 canvas, Rect dirtyArea, TilePainter painter) {
    meta.visit(dirtyArea, (cell) {
      final picture = _pictureOf(canvas, cell, painter);
      if (picture == null) {
        return;
      }
      canvas.drawPicture(picture);
    });
  }

  Picture? _pictureOf(Canvas2 rawCanvas, TileCell cell, TilePainter painter) {
    if (pictureOp) {
      final result = _tilePaintMap[cell];
      if (result == PaintResult.none) {
        return null;
      }
    }
    final buffer = _tileMaps.remove(cell);
    if (buffer != null) {
      _tileMaps[cell] = buffer;
      return buffer;
    }
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.save();
    canvas.clipRect(cell.optClipRect, doAntiAlias: false);
    final paintResult = painter(Canvas2.from(rawCanvas.repaintCall, canvas), cell.rect);
    canvas.restore();
    final picture = recorder.endRecording();
    _tilePaintMap[cell] = paintResult;
    if (pictureOp && paintResult == PaintResult.none) {
      picture.dispose();
      return null;
    }
    _tileMaps[cell] = picture;
    if (maxCachedTileCount > 0) {
      while (_tileMaps.length > maxCachedTileCount) {
        final oldest = _tileMaps.keys.first;
        _tileMaps.remove(oldest)?.dispose();
        _tilePaintMap.remove(oldest);
      }
    }
    return picture;
  }

  @override
  void dispose() {
    clear();
    super.dispose();
  }
}
