// Dart port of Mapbox Earcut
//
// Source: https://github.com/mapbox/earcut/blob/main/src/earcut.js
// Original license: ISC, Copyright (c) 2024, Mapbox

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

final class Earcut {
  List<Offset> earcut(List<Offset> points, {List<int>? holeIndices}) {
    final data = Float64List(points.length * 2);

    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      data[i * 2] = p.dx;
      data[i * 2 + 1] = p.dy;
    }

    final triangles = earcutOf(data, holeIndices: holeIndices);
    final result = List<Offset>.filled(triangles.length, Offset.zero);
    for (var i = 0; i < triangles.length; i++) {
      result[i] = points[triangles[i]];
    }
    return result;
  }

  /// 将扁平坐标数组三角剖分为顶点索引列表
  ///
  /// [data] 是扁平坐标数组，例如 `[x0, y0, x1, y1, ...]`
  /// [holeIndices] 是每个孔洞起始顶点索引
  /// [dim] 是每个顶点的坐标维度，默认使用二维坐标
  ///
  /// 返回值表示每连续 3 个整数表示一个三角形的3个顶点索引
  /// 例如返回 `[2, 3, 0, 0, 1, 2]`
  /// 表示两个三角形：
  /// (`data[2 * dim]`, `data[2 * dim + 1]`)
  /// (`data[3 * dim]`, `data[3 * dim + 1]`)
  /// (`data[0 * dim]`, `data[0 * dim + 1]`)
  ///
  /// (`data[0 * dim]`, `data[0 * dim + 1]`)
  /// (`data[1 * dim]`, `data[1 * dim + 1]`)
  /// (`data[2 * dim]`, `data[2 * dim + 1]`)
  List<int> earcutOf(List<num> data, {List<int>? holeIndices, int dim = 2}) {
    final hasHoles = holeIndices != null && holeIndices.isNotEmpty;
    final outerLen = hasHoles ? holeIndices[0] * dim : data.length;
    var outerNode = _linkedList(data, 0, outerLen, dim, true);
    final triangles = <int>[];

    if (outerNode == null || identical(outerNode.next, outerNode.prev)) {
      return triangles;
    }

    double? minX;
    double? minY;
    double? invSize;

    if (hasHoles) {
      outerNode = _eliminateHoles(data, holeIndices, outerNode, dim);
    }

    // 对复杂多边形预先计算包围盒，后续用 z-order 哈希加速
    if (data.length > 80 * dim) {
      var localMinX = data[0].toDouble();
      var localMinY = data[1].toDouble();
      var maxX = localMinX;
      var maxY = localMinY;

      for (var i = dim; i < outerLen; i += dim) {
        final x = data[i].toDouble();
        final y = data[i + 1].toDouble();
        if (x < localMinX) localMinX = x;
        if (y < localMinY) localMinY = y;
        if (x > maxX) maxX = x;
        if (y > maxY) maxY = y;
      }

      minX = localMinX;
      minY = localMinY;
      final size = maxX - localMinX > maxY - localMinY ? maxX - localMinX : maxY - localMinY;
      invSize = size != 0 ? 32767 / size : 0;
    }

    _earcutLinked(outerNode, triangles, dim, minX, minY, invSize, 0);

    return triangles;
  }

  // 按指定绕向从多边形点创建循环双向链表
  _Node? _linkedList(List<num> data, int start, int end, int dim, bool clockwise) {
    _Node? last;

    if (clockwise == (_signedArea(data, start, end, dim) > 0)) {
      for (var i = start; i < end; i += dim) {
        last = _insertNode(i ~/ dim, data[i], data[i + 1], last);
      }
    } else {
      for (var i = end - dim; i >= start; i -= dim) {
        last = _insertNode(i ~/ dim, data[i], data[i + 1], last);
      }
    }

    if (last != null && _equals(last, last.next)) {
      _removeNode(last);
      last = last.next;
    }

    return last;
  }

  // 移除共线点和重复点
  _Node? _filterPoints(_Node? start, [_Node? end]) {
    if (start == null) return start;
    end ??= start;

    var p = start;
    var again = false;
    do {
      again = false;

      if (!p.steiner && (_equals(p, p.next) || _area(p.prev, p, p.next) == 0)) {
        _removeNode(p);
        p = p.prev;
        end = p;
        if (identical(p, p.next)) break;
        again = true;
      } else {
        p = p.next;
      }
    } while (again || !identical(p, end));

    return end;
  }

  // 主耳切循环，用链表形式的多边形执行三角剖分
  void _earcutLinked(_Node? ear, List<int> triangles, int dim, double? minX, double? minY, double? invSize, int pass) {
    if (ear == null) return;

    // 在 z-order 中连接多边形节点
    if (pass == 0 && invSize != null && invSize != 0) {
      _indexCurve(ear, minX!, minY!, invSize);
    }

    var stop = ear;

    // 逐个寻找并切除耳朵
    while (!identical(ear!.prev, ear.next)) {
      final prev = ear.prev;
      final next = ear.next;

      if (invSize != null && invSize != 0 ? _isEarHashed(ear, minX!, minY!, invSize) : _isEar(ear)) {
        triangles.add(prev.i);
        triangles.add(ear.i);
        triangles.add(next.i);
        _removeNode(ear);
        ear = next.next;
        stop = next.next;

        continue;
      }

      ear = next;
      // 完整绕行一圈仍找不到耳朵时，逐步尝试修复输入几何
      if (identical(ear, stop)) {
        if (pass == 0) {
          _earcutLinked(_filterPoints(ear), triangles, dim, minX, minY, invSize, 1);
        } else if (pass == 1) {
          ear = _cureLocalIntersections(_filterPoints(ear), triangles);
          _earcutLinked(ear, triangles, dim, minX, minY, invSize, 2);
        } else if (pass == 2) {
          _splitEarcut(ear, triangles, dim, minX, minY, invSize);
        }

        break;
      }
    }
  }

  // 判断当前多边形节点是否与相邻节点组成有效耳朵
  bool _isEar(_Node ear) {
    final a = ear.prev;
    final b = ear;
    final c = ear.next;

    if (_area(a, b, c) >= 0) return false;

    final ax = a.x;
    final ay = a.y;
    final bx = b.x;
    final by = b.y;
    final cx = c.x;
    final cy = c.y;

    final x0 = _min3(ax, bx, cx);
    final y0 = _min3(ay, by, cy);
    final x1 = _max3(ax, bx, cx);
    final y1 = _max3(ay, by, cy);

    var p = c.next;
    while (!identical(p, a)) {
      if (p.x >= x0 &&
          p.x <= x1 &&
          p.y >= y0 &&
          p.y <= y1 &&
          _pointInTriangleExceptFirst(ax, ay, bx, by, cx, cy, p.x, p.y) &&
          _area(p.prev, p, p.next) >= 0) {
        return false;
      }
      p = p.next;
    }

    return true;
  }

  bool _isEarHashed(_Node ear, double minX, double minY, double invSize) {
    final a = ear.prev;
    final b = ear;
    final c = ear.next;

    if (_area(a, b, c) >= 0) return false;

    final ax = a.x;
    final ay = a.y;
    final bx = b.x;
    final by = b.y;
    final cx = c.x;
    final cy = c.y;

    final x0 = _min3(ax, bx, cx);
    final y0 = _min3(ay, by, cy);
    final x1 = _max3(ax, bx, cx);
    final y1 = _max3(ay, by, cy);

    final minZ = _zOrder(x0, y0, minX, minY, invSize);
    final maxZ = _zOrder(x1, y1, minX, minY, invSize);

    var p = ear.prevZ;
    var n = ear.nextZ;

    // 在两个方向查找三角形内部点
    while (p != null && p.z >= minZ && n != null && n.z <= maxZ) {
      if (p.x >= x0 &&
          p.x <= x1 &&
          p.y >= y0 &&
          p.y <= y1 &&
          !identical(p, a) &&
          !identical(p, c) &&
          _pointInTriangleExceptFirst(ax, ay, bx, by, cx, cy, p.x, p.y) &&
          _area(p.prev, p, p.next) >= 0) {
        return false;
      }
      p = p.prevZ;

      if (n.x >= x0 &&
          n.x <= x1 &&
          n.y >= y0 &&
          n.y <= y1 &&
          !identical(n, a) &&
          !identical(n, c) &&
          _pointInTriangleExceptFirst(ax, ay, bx, by, cx, cy, n.x, n.y) &&
          _area(n.prev, n, n.next) >= 0) {
        return false;
      }
      n = n.nextZ;
    }

    while (p != null && p.z >= minZ) {
      if (p.x >= x0 &&
          p.x <= x1 &&
          p.y >= y0 &&
          p.y <= y1 &&
          !identical(p, a) &&
          !identical(p, c) &&
          _pointInTriangleExceptFirst(ax, ay, bx, by, cx, cy, p.x, p.y) &&
          _area(p.prev, p, p.next) >= 0) {
        return false;
      }
      p = p.prevZ;
    }

    while (n != null && n.z <= maxZ) {
      if (n.x >= x0 &&
          n.x <= x1 &&
          n.y >= y0 &&
          n.y <= y1 &&
          !identical(n, a) &&
          !identical(n, c) &&
          _pointInTriangleExceptFirst(ax, ay, bx, by, cx, cy, n.x, n.y) &&
          _area(n.prev, n, n.next) >= 0) {
        return false;
      }
      n = n.nextZ;
    }

    return true;
  }

  // 修复局部的小型自相交
  _Node? _cureLocalIntersections(_Node? start, List<int> triangles) {
    if (start == null) return null;

    var p = start;
    do {
      final a = p.prev;
      final b = p.next.next;

      if (!_equals(a, b) && _intersects(a, p, p.next, b) && _locallyInside(a, b) && _locallyInside(b, a)) {
        triangles.add(a.i);
        triangles.add(p.i);
        triangles.add(b.i);

        // 移除参与局部相交的两个节点
        _removeNode(p);
        _removeNode(p.next);

        p = b;
        start = b;
      }
      p = p.next;
    } while (!identical(p, start));

    return _filterPoints(p);
  }

  // 尝试把多边形拆成两部分并分别三角剖分
  void _splitEarcut(_Node start, List<int> triangles, int dim, double? minX, double? minY, double? invSize) {
    var a = start;
    do {
      var b = a.next.next;
      while (!identical(b, a.prev)) {
        if (a.i != b.i && _isValidDiagonal(a, b)) {
          var c = _splitPolygon(a, b);

          a = _filterPoints(a, a.next)!;
          c = _filterPoints(c, c.next)!;

          _earcutLinked(a, triangles, dim, minX, minY, invSize, 0);
          _earcutLinked(c, triangles, dim, minX, minY, invSize, 0);
          return;
        }
        b = b.next;
      }
      a = a.next;
    } while (!identical(a, start));
  }

  // 把所有孔洞连接到外环，生成单环多边形
  _Node _eliminateHoles(List<num> data, List<int> holeIndices, _Node outerNode, int dim) {
    final queue = <_Node>[];

    for (var i = 0; i < holeIndices.length; i++) {
      final start = holeIndices[i] * dim;
      final end = i < holeIndices.length - 1 ? holeIndices[i + 1] * dim : data.length;
      final list = _linkedList(data, start, end, dim, false);
      if (list == null) continue;
      if (identical(list, list.next)) list.steiner = true;
      queue.add(_getLeftmost(list));
    }

    queue.sort(_compareXYSlope);

    for (final hole in queue) {
      outerNode = _eliminateHole(hole, outerNode);
    }

    return outerNode;
  }

  int _compareXYSlope(_Node a, _Node b) {
    var result = a.x.compareTo(b.x);
    if (result == 0) {
      result = a.y.compareTo(b.y);
      if (result == 0) {
        final aSlope = (a.next.y - a.y) / (a.next.x - a.x);
        final bSlope = (b.next.y - b.y) / (b.next.x - b.x);
        result = aSlope.compareTo(bSlope);
      }
    }
    return result;
  }

  // 找到孔洞和外环之间的桥，并把孔洞连接进外环
  _Node _eliminateHole(_Node hole, _Node outerNode) {
    final bridge = _findHoleBridge(hole, outerNode);
    if (bridge == null) return outerNode;

    final bridgeReverse = _splitPolygon(bridge, hole);

    _filterPoints(bridgeReverse, bridgeReverse.next);
    return _filterPoints(bridge, bridge.next)!;
  }

  // David Eberly 算法，用于在孔洞和外环之间寻找桥
  _Node? _findHoleBridge(_Node hole, _Node outerNode) {
    var p = outerNode;
    final hx = hole.x;
    final hy = hole.y;
    var qx = double.negativeInfinity;
    _Node? m;

    // 从孔洞最左点向左发射射线，寻找被射线穿过的外环线段
    if (_equals(hole, p)) return p;
    do {
      if (_equals(hole, p.next)) {
        return p.next;
      } else if (hy <= p.y && hy >= p.next.y && p.next.y != p.y) {
        final x = p.x + (hy - p.y) * (p.next.x - p.x) / (p.next.y - p.y);
        if (x <= hx && x > qx) {
          qx = x;
          m = p.x < p.next.x ? p : p.next;
          if (x == hx) return m;
        }
      }
      p = p.next;
    } while (!identical(p, outerNode));

    if (m == null) return null;

    final stop = m;
    final mx = m.x;
    final my = m.y;
    var tanMin = double.infinity;

    p = m;

    do {
      if (hx >= p.x &&
          p.x >= mx &&
          hx != p.x &&
          _pointInTriangle(hy < my ? hx : qx, hy, mx, my, hy < my ? qx : hx, hy, p.x, p.y)) {
        final tan = ((hy - p.y) / (hx - p.x)).abs();
        final currentM = m!;

        if (_locallyInside(p, hole) &&
            (tan < tanMin ||
                (tan == tanMin && (p.x > currentM.x || (p.x == currentM.x && _sectorContainsSector(currentM, p)))))) {
          m = p;
          tanMin = tan;
        }
      }

      p = p.next;
    } while (!identical(p, stop));

    return m;
  }

  // 判断同坐标下顶点 m 的扇区是否包含顶点 p 的扇区
  bool _sectorContainsSector(_Node m, _Node p) {
    return _area(m.prev, m, p.prev) < 0 && _area(p.next, m, m.next) < 0;
  }

  // 在 z-order 中连接多边形节点
  void _indexCurve(_Node start, double minX, double minY, double invSize) {
    var p = start;
    do {
      if (p.z == 0) p.z = _zOrder(p.x, p.y, minX, minY, invSize);
      p.prevZ = p.prev;
      p.nextZ = p.next;
      p = p.next;
    } while (!identical(p, start));

    p.prevZ!.nextZ = null;
    p.prevZ = null;

    _sortLinked(p);
  }

  // Simon Tatham 链表归并排序算法
  // http://www.chiark.greenend.org.uk/~sgtatham/algorithms/listsort.html
  _Node? _sortLinked(_Node? list) {
    var inSize = 1;
    var numMerges = 0;

    do {
      var p = list;
      _Node? e;
      list = null;
      _Node? tail;
      numMerges = 0;

      while (p != null) {
        numMerges++;
        _Node? q = p;
        var pSize = 0;
        for (var i = 0; i < inSize; i++) {
          pSize++;
          q = q!.nextZ;
          if (q == null) break;
        }
        var qSize = inSize;

        while (pSize > 0 || (qSize > 0 && q != null)) {
          if (pSize != 0 && (qSize == 0 || q == null || p!.z <= q.z)) {
            final currentP = p!;
            e = currentP;
            p = currentP.nextZ;
            pSize--;
          } else {
            e = q!;
            q = q.nextZ;
            qSize--;
          }

          if (tail != null) {
            tail.nextZ = e;
          } else {
            list = e;
          }

          e.prevZ = tail;
          tail = e;
        }

        p = q;
      }

      tail!.nextZ = null;
      inSize *= 2;
    } while (numMerges > 1);

    return list;
  }

  // 基于数据包围盒长边倒数计算点的 z-order 值
  int _zOrder(double x, double y, double minX, double minY, double invSize) {
    var ix = ((x - minX) * invSize).toInt();
    var iy = ((y - minY) * invSize).toInt();

    ix = (ix | (ix << 8)) & 0x00ff00ff;
    ix = (ix | (ix << 4)) & 0x0f0f0f0f;
    ix = (ix | (ix << 2)) & 0x33333333;
    ix = (ix | (ix << 1)) & 0x55555555;

    iy = (iy | (iy << 8)) & 0x00ff00ff;
    iy = (iy | (iy << 4)) & 0x0f0f0f0f;
    iy = (iy | (iy << 2)) & 0x33333333;
    iy = (iy | (iy << 1)) & 0x55555555;

    return ix | (iy << 1);
  }

  // 查找多边形环最左侧节点
  _Node _getLeftmost(_Node start) {
    var p = start;
    var leftmost = start;
    do {
      if (p.x < leftmost.x || (p.x == leftmost.x && p.y < leftmost.y)) {
        leftmost = p;
      }
      p = p.next;
    } while (!identical(p, start));

    return leftmost;
  }

  // 判断点是否位于凸三角形内
  bool _pointInTriangle(double ax, double ay, double bx, double by, double cx, double cy, double px, double py) {
    return (cx - px) * (ay - py) >= (ax - px) * (cy - py) &&
        (ax - px) * (by - py) >= (bx - px) * (ay - py) &&
        (bx - px) * (cy - py) >= (cx - px) * (by - py);
  }

  // 判断点是否位于凸三角形内，但与三角形首点相同时返回 false
  bool _pointInTriangleExceptFirst(
    double ax,
    double ay,
    double bx,
    double by,
    double cx,
    double cy,
    double px,
    double py,
  ) {
    return !(ax == px && ay == py) && _pointInTriangle(ax, ay, bx, by, cx, cy, px, py);
  }

  // 判断两个多边形节点之间的对角线是否有效
  bool _isValidDiagonal(_Node a, _Node b) {
    return a.next.i != b.i &&
        a.prev.i != b.i &&
        !_intersectsPolygon(a, b) &&
        (_locallyInside(a, b) &&
                _locallyInside(b, a) &&
                _middleInside(a, b) &&
                (_area(a.prev, a, b.prev) != 0 || _area(a, b.prev, b) != 0) ||
            _equals(a, b) && _area(a.prev, a, a.next) > 0 && _area(b.prev, b, b.next) > 0);
  }

  double _area(_Node p, _Node q, _Node r) {
    return (q.y - p.y) * (r.x - q.x) - (q.x - p.x) * (r.y - q.y);
  }

  bool _equals(_Node p1, _Node p2) {
    return p1.x == p2.x && p1.y == p2.y;
  }

  // 判断两条线段是否相交
  bool _intersects(_Node p1, _Node q1, _Node p2, _Node q2) {
    final o1 = _sign(_area(p1, q1, p2));
    final o2 = _sign(_area(p1, q1, q2));
    final o3 = _sign(_area(p2, q2, p1));
    final o4 = _sign(_area(p2, q2, q1));

    if (o1 != o2 && o3 != o4) return true;

    if (o1 == 0 && _onSegment(p1, p2, q1)) return true;
    if (o2 == 0 && _onSegment(p1, q2, q1)) return true;
    if (o3 == 0 && _onSegment(p2, p1, q2)) return true;
    if (o4 == 0 && _onSegment(p2, q1, q2)) return true;

    return false;
  }

  // 对共线点 p、q、r 判断 q 是否在线段 pr 上
  bool _onSegment(_Node p, _Node q, _Node r) {
    return q.x <= max(p.x, r.x) && q.x >= min(p.x, r.x) && q.y <= max(p.y, r.y) && q.y >= min(p.y, r.y);
  }

  int _sign(double num) {
    return num > 0 ? 1 : (num < 0 ? -1 : 0);
  }

  // 判断多边形对角线是否与任意多边形边相交
  bool _intersectsPolygon(_Node a, _Node b) {
    var p = a;
    do {
      if (p.i != a.i && p.next.i != a.i && p.i != b.i && p.next.i != b.i && _intersects(p, p.next, a, b)) {
        return true;
      }
      p = p.next;
    } while (!identical(p, a));

    return false;
  }

  // 判断多边形对角线是否局部位于多边形内部
  bool _locallyInside(_Node a, _Node b) {
    return _area(a.prev, a, a.next) < 0
        ? _area(a, b, a.next) >= 0 && _area(a, a.prev, b) >= 0
        : _area(a, b, a.prev) < 0 || _area(a, a.next, b) < 0;
  }

  // 判断多边形对角线中点是否在多边形内部
  bool _middleInside(_Node a, _Node b) {
    var p = a;
    var inside = false;
    final px = (a.x + b.x) / 2;
    final py = (a.y + b.y) / 2;
    do {
      if (((p.y > py) != (p.next.y > py)) &&
          p.next.y != p.y &&
          (px < (p.next.x - p.x) * (py - p.y) / (p.next.y - p.y) + p.x)) {
        inside = !inside;
      }
      p = p.next;
    } while (!identical(p, a));

    return inside;
  }

  // 用桥连接两个多边形顶点，同环会拆分多边形，不同环会合并成单环
  _Node _splitPolygon(_Node a, _Node b) {
    final a2 = _createNode(a.i, a.x, a.y);
    final b2 = _createNode(b.i, b.x, b.y);
    final an = a.next;
    final bp = b.prev;

    a.next = b;
    b.prev = a;

    a2.next = an;
    an.prev = a2;

    b2.next = a2;
    a2.prev = b2;

    bp.next = b2;
    b2.prev = bp;

    return b2;
  }

  // 创建节点，并按需连接到循环双向链表的上一个节点之后
  _Node _insertNode(int i, num x, num y, _Node? last) {
    final p = _createNode(i, x.toDouble(), y.toDouble());

    if (last == null) {
      p.prev = p;
      p.next = p;
    } else {
      p.next = last.next;
      p.prev = last;
      last.next.prev = p;
      last.next = p;
    }
    return p;
  }

  void _removeNode(_Node p) {
    p.next.prev = p.prev;
    p.prev.next = p.next;

    if (p.prevZ != null) p.prevZ!.nextZ = p.nextZ;
    if (p.nextZ != null) p.nextZ!.prevZ = p.prevZ;
  }

  _Node _createNode(int i, double x, double y) {
    return _Node(i, x, y);
  }

  /// 计算多边形面积和三角剖分面积之间的比例偏差，用于校验三角剖分正确性
  double deviation(List<num> data, List<int>? holeIndices, int dim, List<int> triangles) {
    final hasHoles = holeIndices != null && holeIndices.isNotEmpty;
    final outerLen = hasHoles ? holeIndices[0] * dim : data.length;

    var polygonArea = _signedArea(data, 0, outerLen, dim).abs();
    if (hasHoles) {
      for (var i = 0; i < holeIndices.length; i++) {
        final start = holeIndices[i] * dim;
        final end = i < holeIndices.length - 1 ? holeIndices[i + 1] * dim : data.length;
        polygonArea -= _signedArea(data, start, end, dim).abs();
      }
    }

    var trianglesArea = 0.0;
    for (var i = 0; i < triangles.length; i += 3) {
      final a = triangles[i] * dim;
      final b = triangles[i + 1] * dim;
      final c = triangles[i + 2] * dim;
      trianglesArea +=
          ((data[a] - data[c]) * (data[b + 1] - data[a + 1]) - (data[a] - data[b]) * (data[c + 1] - data[a + 1]))
              .abs()
              .toDouble();
    }

    return polygonArea == 0 && trianglesArea == 0 ? 0 : ((trianglesArea - polygonArea) / polygonArea).abs();
  }

  double _signedArea(List<num> data, int start, int end, int dim) {
    var sum = 0.0;
    for (var i = start, j = end - dim; i < end; i += dim) {
      sum += (data[j] - data[i]).toDouble() * (data[i + 1] + data[j + 1]).toDouble();
      j = i;
    }
    return sum;
  }
}

class _Node {
  _Node(this.i, this.x, this.y);

  // 顶点在坐标数组中的索引
  final int i;

  // 顶点坐标
  final double x;
  final double y;

  // 多边形环中的前后节点
  late _Node prev;
  late _Node next;

  // z-order 曲线值
  int z = 0;

  // z-order 中的前后节点
  _Node? prevZ;
  _Node? nextZ;

  // 标识该点是否为 Steiner 点
  bool steiner = false;
}

double _min3(double a, double b, double c) => min(min(a, b), c);

double _max3(double a, double b, double c) => max(max(a, b), c);
