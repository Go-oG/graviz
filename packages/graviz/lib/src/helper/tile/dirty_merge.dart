import 'dart:ui';

import 'package:graviz/graviz.dart';

enum DirtyMode { none, partial, full }

typedef DirtyTileVisitor = void Function(Rect dirty, void Function(TileCell tile) visit);

final class DirtyMerger {
  static const int defaultMaxMergedCount = 24;
  static const int defaultMaxDirtyRectCount = 96;
  static const double defaultFullInvalidateRatio = 0.5;

  final int maxMergedCount;
  final int maxDirtyRectCount;
  final double fullInvalidateRatio;
  final TileMeta meta;
  final DirtyTileVisitor? tileVisitor;
  final List<Rect> _dirtyList = [];
  bool _fullRequested = false;

  final _merger = _BoundaryMerger();

  DirtyMerger({
    required this.meta,
    this.tileVisitor,
    this.maxMergedCount = defaultMaxMergedCount,
    this.maxDirtyRectCount = defaultMaxDirtyRectCount,
    this.fullInvalidateRatio = defaultFullInvalidateRatio,
  });

  void clear() {
    _dirtyList.clear();
    _fullRequested = false;
  }

  void requestFull() {
    _fullRequested = true;
    _dirtyList.clear();
  }

  void markDirty(Rect dirty) {
    if (_fullRequested) return;
    if (dirty.isEmpty || !_isFiniteRect(dirty)) return;

    if (maxDirtyRectCount > 0 && _dirtyList.length >= maxDirtyRectCount) {
      requestFull();
      return;
    }
    _dirtyList.add(dirty);
  }

  void markDirtyAll(Iterable<Rect> dirtyList) {
    if (_fullRequested) return;
    for (final dirty in dirtyList) {
      markDirty(dirty);
    }
  }

  DirtyResult build() {
    if (_fullRequested) {
      return const DirtyResult.full();
    }
    if (_dirtyList.isEmpty) {
      return const DirtyResult.none();
    }

    final merged = _merger.merge(_dirtyList);
    final dirtyTiles = <TileCell>{};
    for (final rect in merged) {
      final visitor = tileVisitor;
      if (visitor != null) {
        visitor(rect, dirtyTiles.add);
        if (_shouldFullByTileRatio(dirtyTiles.length)) {
          return const DirtyResult.full();
        }
        continue;
      }
      dirtyTiles.addAll(meta.search(rect));
      if (_shouldFullByTileRatio(dirtyTiles.length)) {
        return const DirtyResult.full();
      }
    }
    if (dirtyTiles.isEmpty) {
      return const DirtyResult.none();
    }
    if (maxMergedCount > 0 && dirtyTiles.length >= maxMergedCount) {
      return const DirtyResult.full();
    }
    return DirtyResult.partial(dirtyTiles);
  }

  bool _shouldFullByTileRatio(int dirtyTileCount) {
    final c = meta.allCount;
    if (c <= 0) return false;
    final ratio = fullInvalidateRatio.clamp(0.0, 1.0);
    if (ratio <= 0) return dirtyTileCount > 0;
    return dirtyTileCount / c >= ratio;
  }

  bool _isFiniteRect(Rect rect) {
    return rect.left.isFinite && rect.top.isFinite && rect.right.isFinite && rect.bottom.isFinite;
  }
}

final class DirtyResult {
  final DirtyMode mode;
  final Set<TileCell> dirtyTiles;

  const DirtyResult._({required this.mode, required this.dirtyTiles});

  const DirtyResult.none() : mode = DirtyMode.none, dirtyTiles = const {};

  factory DirtyResult.partial(Set<TileCell> dirtyTiles) {
    return DirtyResult._(mode: DirtyMode.partial, dirtyTiles: dirtyTiles);
  }

  const DirtyResult.full() : mode = DirtyMode.full, dirtyTiles = const {};

  @override
  String toString() {
    return "Mode:$mode\ndirtyTiles:${dirtyTiles.toString()}";
  }
}

final class _BoundaryMerger {
  /// 脏区安全扩张，避免描边/阴影/抗锯齿漏刷
  final double safetyInflate = TileCell.defaultQueryPadding;

  _BoundaryMerger();

  List<Rect> merge(List<Rect> dirtyList) {
    final rects = <Rect>[];
    for (final b in dirtyList) {
      rects.add(b.inflate(safetyInflate));
    }
    return _mergeRects(rects);
  }

  List<Rect> _mergeRects(List<Rect> rects) {
    if (rects.isEmpty) return const [];
    rects.sort((a, b) {
      final t = a.top.compareTo(b.top);
      if (t != 0) return t;
      return a.left.compareTo(b.left);
    });
    bool changed = true;
    while (changed) {
      changed = false;
      final result = <Rect>[];
      final used = List<bool>.filled(rects.length, false);
      for (int i = 0; i < rects.length; i++) {
        if (used[i]) continue;
        Rect current = rects[i];
        used[i] = true;
        bool merged;
        do {
          merged = false;
          for (int j = i + 1; j < rects.length; j++) {
            if (used[j]) continue;
            final candidate = rects[j];
            if (!_shouldMerge(current, candidate)) continue;
            current = _union(current, candidate);
            used[j] = true;
            merged = true;
            changed = true;
          }
        } while (merged);
        result.add(current);
      }
      rects
        ..clear()
        ..addAll(result);
    }
    return rects;
  }

  bool _shouldMerge(Rect a, Rect b) => a.overlaps(b);

  Rect _union(Rect a, Rect b) => Rect.fromLTRB(
    a.left < b.left ? a.left : b.left,
    a.top < b.top ? a.top : b.top,
    a.right > b.right ? a.right : b.right,
    a.bottom > b.bottom ? a.bottom : b.bottom,
  );
}
