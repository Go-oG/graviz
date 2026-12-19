import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

/// 使用 Mapbox Polylabel 算法计算多边形（含孔洞与多面体）的视觉中心（最大内切圆圆心）
///
/// 对多面体自动优先选取投影面积最大的外环作为主陆地区域，保证标签稳稳落在区域内部。
final class GeoPolylabel {
  const GeoPolylabel._();

  /// [rings] 为同一特征的投影闭合环列表，每个环为交错的 `[x0, y0, x1, y1, ...]`
  static Offset? compute(List<Float64List> rings, {double precision = 1.0}) {
    if (rings.isEmpty) return null;

    // 计算各环有向面积，区分外环与孔洞，选取绝对面积最大的主外环
    final areas = List<double>.filled(rings.length, 0.0);
    var bestRingIndex = -1;
    var bestAbsArea = 0.0;
    for (var i = 0; i < rings.length; i++) {
      final area = _signedArea(rings[i]);
      areas[i] = area;
      final absArea = area.abs();
      if (absArea > bestAbsArea) {
        bestAbsArea = absArea;
        bestRingIndex = i;
      }
    }
    if (bestRingIndex < 0 || bestAbsArea == 0) return null;

    final mainRing = rings[bestRingIndex];
    final mainSign = areas[bestRingIndex] >= 0 ? 1.0 : -1.0;
    final mainBounds = _boundsOf(mainRing);
    if (!mainBounds.isFinite) return null;

    // 收集与主外环包围盒相交的相反绕序孔洞环
    final polygon = <Float64List>[mainRing];
    for (var i = 0; i < rings.length; i++) {
      if (i == bestRingIndex) continue;
      if (areas[i] * mainSign < 0 && _boundsOf(rings[i]).overlaps(mainBounds)) {
        polygon.add(rings[i]);
      }
    }

    final width = mainBounds.width;
    final height = mainBounds.height;
    final cellSize = math.min(width, height);
    if (cellSize <= 0) {
      return mainBounds.center;
    }
    var h = cellSize / 2.0;

    final queue = _MaxHeap();
    for (var x = mainBounds.left; x < mainBounds.right; x += cellSize) {
      for (var y = mainBounds.top; y < mainBounds.bottom; y += cellSize) {
        queue.push(_Cell(x + h, y + h, h, polygon));
      }
    }

    // 以主外环质心作为初始候选，避免退化情况下落到格点外
    var bestCell = _centroidCell(mainRing, polygon);
    final bboxCell = _Cell(
      mainBounds.center.dx,
      mainBounds.center.dy,
      0,
      polygon,
    );
    if (bboxCell.d > bestCell.d) {
      bestCell = bboxCell;
    }

    final eps = math.max(precision, cellSize * 1e-4);
    var iterations = 0;
    const maxIterations = 2048;
    while (queue.isNotEmpty && iterations < maxIterations) {
      iterations++;
      final cell = queue.pop();
      if (cell.d > bestCell.d) {
        bestCell = cell;
      }
      if (cell.max - bestCell.d <= eps) continue;
      h = cell.h / 2.0;
      queue
        ..push(_Cell(cell.x - h, cell.y - h, h, polygon))
        ..push(_Cell(cell.x + h, cell.y - h, h, polygon))
        ..push(_Cell(cell.x - h, cell.y + h, h, polygon))
        ..push(_Cell(cell.x + h, cell.y + h, h, polygon));
    }

    return Offset(bestCell.x, bestCell.y);
  }

  static double _signedArea(Float64List ring) {
    if (ring.length < 6) return 0;
    final ox = ring[0];
    final oy = ring[1];
    var sum = 0.0;
    var ax = 0.0;
    var ay = 0.0;
    for (var i = 2; i < ring.length; i += 2) {
      final bx = ring[i] - ox;
      final by = ring[i + 1] - oy;
      sum += ax * by - bx * ay;
      ax = bx;
      ay = by;
    }
    return sum * 0.5;
  }

  static Rect _boundsOf(Float64List ring) {
    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    for (var i = 0; i < ring.length; i += 2) {
      final x = ring[i];
      final y = ring[i + 1];
      if (x < left) left = x;
      if (x > right) right = x;
      if (y < top) top = y;
      if (y > bottom) bottom = y;
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  static _Cell _centroidCell(Float64List ring, List<Float64List> polygon) {
    final ox = ring[0];
    final oy = ring[1];
    var area = 0.0;
    var x = 0.0;
    var y = 0.0;
    var ax = 0.0;
    var ay = 0.0;
    for (var i = 2; i < ring.length; i += 2) {
      final bx = ring[i] - ox;
      final by = ring[i + 1] - oy;
      final f = ax * by - bx * ay;
      x += (ax + bx) * f;
      y += (ay + by) * f;
      area += f * 3.0;
      ax = bx;
      ay = by;
    }
    if (area == 0) {
      return _Cell(ox, oy, 0, polygon);
    }
    return _Cell(ox + x / area, oy + y / area, 0, polygon);
  }

  /// 点到多边形边界的有符号距离（内部为正，外部为负）
  static double _pointToPolygonDist(
    double x,
    double y,
    List<Float64List> polygon,
  ) {
    var inside = false;
    var minDistSq = double.infinity;
    for (final ring in polygon) {
      final len = ring.length;
      if (len < 4) continue;
      var bx = ring[len - 2];
      var by = ring[len - 1];
      for (var i = 0; i < len; i += 2) {
        final ax = ring[i];
        final ay = ring[i + 1];
        if ((ay > y) != (by > y) && x < (bx - ax) * (y - ay) / (by - ay) + ax) {
          inside = !inside;
        }
        final d2 = _segDistSq(x, y, ax, ay, bx, by);
        if (d2 < minDistSq) minDistSq = d2;
        bx = ax;
        by = ay;
      }
    }
    if (minDistSq == 0) return 0;
    final dist = math.sqrt(minDistSq);
    return inside ? dist : -dist;
  }

  static double _segDistSq(
    double px,
    double py,
    double ax,
    double ay,
    double bx,
    double by,
  ) {
    var x = ax;
    var y = ay;
    var dx = bx - x;
    var dy = by - y;
    if (dx != 0 || dy != 0) {
      final t = ((px - x) * dx + (py - y) * dy) / (dx * dx + dy * dy);
      if (t > 1) {
        x = bx;
        y = by;
      } else if (t > 0) {
        x += dx * t;
        y += dy * t;
      }
    }
    dx = px - x;
    dy = py - y;
    return dx * dx + dy * dy;
  }
}

final class _Cell {
  final double x;
  final double y;
  final double h;
  final double d;
  final double max;

  factory _Cell(double x, double y, double h, List<Float64List> polygon) {
    final d = GeoPolylabel._pointToPolygonDist(x, y, polygon);
    return _Cell._(x, y, h, d, d + h * math.sqrt2);
  }

  const _Cell._(this.x, this.y, this.h, this.d, this.max);
}

final class _MaxHeap {
  final _items = <_Cell>[];

  bool get isNotEmpty => _items.isNotEmpty;

  void push(_Cell item) {
    _items.add(item);
    var idx = _items.length - 1;
    while (idx > 0) {
      final parent = (idx - 1) >> 1;
      if (_items[parent].max >= _items[idx].max) break;
      final tmp = _items[parent];
      _items[parent] = _items[idx];
      _items[idx] = tmp;
      idx = parent;
    }
  }

  _Cell pop() {
    final top = _items.first;
    final last = _items.removeLast();
    if (_items.isNotEmpty) {
      _items[0] = last;
      var idx = 0;
      final n = _items.length;
      while (true) {
        final left = (idx << 1) + 1;
        final right = left + 1;
        var largest = idx;
        if (left < n && _items[left].max > _items[largest].max) largest = left;
        if (right < n && _items[right].max > _items[largest].max) {
          largest = right;
        }
        if (largest == idx) break;
        final tmp = _items[idx];
        _items[idx] = _items[largest];
        _items[largest] = tmp;
        idx = largest;
      }
    }
    return top;
  }
}
