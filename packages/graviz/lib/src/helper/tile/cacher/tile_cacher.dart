import 'dart:ui';

import 'package:graviz/graviz.dart';

typedef TilePainter = PaintResult Function(Canvas2 canvas, Rect drawArea);

abstract class TileCacher implements Disposable {
  final TileMeta meta;
  final int maxCachedTileCount;

  late final DirtyMerger dirtyMerger;

  TileCacher({required this.meta, this.maxCachedTileCount = 512}) {
    dirtyMerger = DirtyMerger(meta: meta, tileVisitor: _search);
  }

  void _search(Rect area, void Function(TileCell tile) visit) => meta.visit(area, visit);

  void paint(Canvas2 canvas, Rect drawArea, TilePainter painter);

  void invalidateAll();

  void invalidate(Iterable<Rect> dirtyList);

  @override
  void dispose() {}
}
