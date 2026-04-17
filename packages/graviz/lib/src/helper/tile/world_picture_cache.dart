import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 支持负坐标和缩放级别的世界坐标绘制指令缓存
final class WorldPictureCache implements Disposable {
  final int capacity;
  final double tileExtent;
  final _tiles = <(int, int, int), _WorldPicture>{};

  WorldPictureCache({this.capacity = 256, this.tileExtent = 512}) : assert(capacity > 0), assert(tileExtent > 0);

  int get tileCount => _tiles.length;

  PaintResult paint(Canvas2 canvas, Rect viewport, double scale, TilePainter painter) {
    if (!viewport.isFinite || viewport.isEmpty || !scale.isFinite || scale <= 0) return PaintResult.none;
    var level = (math.log(scale) / math.ln2).floor().clamp(-30, 30);
    var extent = tileExtent / math.pow(2, level);
    // 非等比缩放或超大视口也限制录制数量，避免单帧遍历无界瓦片
    while (((viewport.right / extent).ceil() - (viewport.left / extent).floor()) *
            ((viewport.bottom / extent).ceil() - (viewport.top / extent).floor()) >
        math.max(4, capacity)) {
      level--;
      extent *= 2;
    }
    var painted = false;
    for (var row = (viewport.top / extent).floor(); row < (viewport.bottom / extent).ceil(); row++) {
      for (var col = (viewport.left / extent).floor(); col < (viewport.right / extent).ceil(); col++) {
        final key = (level, col, row);
        var tile = _tiles.remove(key);
        if (tile == null) {
          final rect = Rect.fromLTWH(col * extent, row * extent, extent, extent);
          final recorder = PictureRecorder();
          final recording = Canvas2.from(canvas.repaintCall, Canvas(recorder), counter: canvas.counter);
          final result = painter(recording, rect);
          final picture = recorder.endRecording();
          if (result == PaintResult.none) {
            picture.dispose();
            tile = _WorldPicture(rect, null, result);
          } else {
            tile = _WorldPicture(rect, picture, result);
          }
        }
        _tiles[key] = tile;
        final picture = tile.picture;
        if (tile.result == PaintResult.painted && picture != null) {
          canvas.save();
          // 每块只覆盖自己的区域，避免跨块图元重复混合
          canvas.clipRect(tile.rect, doAntiAlias: false);
          canvas.drawPicture(picture);
          canvas.restore();
          painted = true;
        }
        while (_tiles.length > capacity) {
          _tiles.remove(_tiles.keys.first)!.picture?.dispose();
        }
      }
    }
    return painted ? PaintResult.painted : PaintResult.none;
  }

  void invalidate(Iterable<Rect> regions) {
    final dirty = regions is List<Rect> ? regions : regions.toList(growable: false);
    if (dirty.isEmpty || _tiles.isEmpty) return;
    final keys = _tiles.keys.where((key) => dirty.any(_tiles[key]!.rect.overlaps)).toList(growable: false);
    for (final key in keys) {
      _tiles.remove(key)!.picture?.dispose();
    }
  }

  @override
  void dispose() {
    for (final tile in _tiles.values) {
      tile.picture?.dispose();
    }
    _tiles.clear();
  }
}

final class _WorldPicture {
  final Rect rect;
  final Picture? picture;
  final PaintResult result;
  _WorldPicture(this.rect, this.picture, this.result);
}
