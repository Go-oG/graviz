part of 'geo_tile.dart';

/// 将水平射线可能穿过的边段预先索引到查询点所在的范围
final class _PolygonIndex {
  final List<_EdgeSpan> _small;
  final RTree<_EdgeSpan>? _tree;

  factory _PolygonIndex(List<_Block> blocks) {
    final spans = <_EdgeSpan>[];
    for (var start = 0; start < blocks.length;) {
      final ring = blocks[start];
      for (var b = start; b < ring.ringEnd; b++) {
        final block = blocks[b];
        final last = block.coordinates.length - 2;
        // 每组最多检查十六条边，各组共用投影坐标缓冲
        for (var first = 0; first < last; first += 32) {
          spans.add(
            _EdgeSpan(
              block,
              first,
              math.min(first + 32, last),
              ring.ringBounds.left,
            ),
          );
        }
      }
      start = ring.ringEnd;
    }
    if (spans.length <= 8) return _PolygonIndex._(spans, null);
    return _PolygonIndex._(
      const [],
      RTree<_EdgeSpan>(_boundsOf)..addAll(spans),
    );
  }

  _PolygonIndex._(this._small, this._tree);

  static Rect _boundsOf(_EdgeSpan span) => span.bounds;

  bool? contains(Offset point) {
    final query = Rect.fromLTRB(point.dx, point.dy, point.dx, point.dy);
    final spans = _tree?.search(query) ?? _small;
    if (spans.isEmpty) return false;
    final hit = _Winding();
    for (final span in spans) {
      if (_tree != null || _Index._touches(span.bounds, query)) {
        span.crossings(point, hit);
      }
    }
    if (hit.value != 0 || (hit.boundary?.isNotEmpty ?? false)) return true;
    return hit.touchedBoundary ? null : false;
  }
}

final class _EdgeSpan {
  final _Block block;
  final int first, last;
  late final Rect bounds;
  late final double minX;
  late final double lastX, lastY;

  _EdgeSpan(this.block, this.first, this.last, double ringLeft) {
    final xy = block.coordinates;
    final origin = block.origin;
    final end = last == xy.length - 2 ? block.polygonEnd : null;
    lastX = end == null ? xy[last] : end.dx - origin.dx;
    lastY = end == null ? xy[last + 1] : end.dy - origin.dy;
    var left = xy[first], right = left, top = xy[first + 1], bottom = top;
    for (var i = first + 2; i < last; i += 2) {
      left = math.min(left, xy[i]);
      right = math.max(right, xy[i]);
      top = math.min(top, xy[i + 1]);
      bottom = math.max(bottom, xy[i + 1]);
    }
    minX = math.min(left, lastX);
    // 查询点在环的最左端以外时，整个闭环对绕数的贡献为零
    bounds = Rect.fromLTRB(
      ringLeft,
      origin.dy + math.min(top, lastY),
      origin.dx + math.max(right, lastX),
      origin.dy + math.max(bottom, lastY),
    );
  }

  void crossings(Offset point, _Winding hit) {
    final xy = block.coordinates;
    final x = point.dx - block.origin.dx, y = point.dy - block.origin.dy;
    var ax = xy[first], ay = xy[first + 1];
    if (x < minX) {
      // 整组都在射线右侧，内部顶点的进出相消，只需比较首尾
      hit.value += (lastY > y ? 1 : 0) - (ay > y ? 1 : 0);
      return;
    }
    for (var i = first + 2; i <= last; i += 2) {
      final bx = i == last ? lastX : xy[i], by = i == last ? lastY : xy[i + 1];
      if ((ay <= y && y <= by) || (by <= y && y <= ay)) {
        final dx = bx - ax, dy = by - ay;
        final side = dx * (y - ay) - dy * (x - ax);
        if (side == 0 && x >= math.min(ax, bx) && x <= math.max(ax, bx)) {
          hit.touchedBoundary = true;
          if (x != ax || y != ay) hit.addBoundary(-dx, -dy, -1);
          if (x != bx || y != by) hit.addBoundary(dx, dy, 1);
        } else if (ay <= y && by > y && side > 0) {
          hit.value++;
        } else if (by <= y && ay > y && side < 0) {
          hit.value--;
        }
      }
      ax = bx;
      ay = by;
    }
  }
}

final class _Winding {
  int value = 0;
  bool touchedBoundary = false;
  Map<(double, double), int>? boundary;

  // 边界也参与命中，重合的反向边和退化环按方向抵消
  void addBoundary(double dx, double dy, int sign) {
    final rays = boundary ??= {};
    final scale = math.max(dx.abs(), dy.abs());
    final direction = (dx / scale, dy / scale);
    final count = (rays[direction] ?? 0) + sign;
    if (count == 0) {
      rays.remove(direction);
    } else {
      rays[direction] = count;
    }
  }
}
