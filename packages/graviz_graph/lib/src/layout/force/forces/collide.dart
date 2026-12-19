import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

///碰撞力节点用于避免节点重叠。
///碰撞力将节点视为具有给定半径的圆，使得节点a 和 b 之间的距离至少为 radius(a) + radius(b)。
///为了减少抖动，默认情况下这是一个具有可配置强度和迭代的“软”约束
class CollideForce<V, E> extends GForce<V, E> {
  /// 强度值，范围为`[0,1]` 默认为1
  ///重叠节点通过迭代松弛来解决。
  ///对于每个节点，先找出在下一个刻于该点重叠的其他节点（使用预期位置 ⟨x + vx,y + vy⟩）；
  ///对每个节点，修改节点的速度以将节点推出重叠区域。
  ///力的强度会抑制速度的变化，因此可以同时将不同的[GForceSimulation]混合在共同使用。
  final double strength;

  ///要迭代的次数，默认为2
  ///增加迭代次数会增加约束的刚性并避免节点部分重叠，但也会增加运行时间。
  final int iterations;

  ///半径函数，返回每个节点的半径大小
  GForceFun _radiusFun = (node, i, viewSize) {
    return 1;
  };

  //============布局过程中的临时变量=====================
  LCG _random = DefaultLCG();
  List<Vertex<V>> _nodes = const [];
  List<GForceVertexAttr> _attrs = const [];
  Float64List _radii = Float64List(0);
  Float64List _radiiSq = Float64List(0);

  // 遍历复用状态，消除每节点闭包与 HashMap 查找
  late GForceVertexAttr _curAttr;
  int _curIndex = 0;
  double _ri = 0;
  double _ri2 = 0;
  double _xi = 0;
  double _yi = 0;

  CollideForce({GForceFun? radiusFun, this.iterations = 2, this.strength = 1}) {
    if (radiusFun != null) {
      _radiusFun = radiusFun;
    }
  }

  @override
  void initialize(
    Context context,
    ForceGraph<V, E> graph,
    LCG lcg,
    Size viewSize,
  ) {
    super.initialize(context, graph, lcg, viewSize);
    _nodes = graph.vertices;
    _attrs = graph.vertexAttrs;
    _random = lcg;
    _initialize();
  }

  void _initialize() {
    final n = _nodes.length;
    if (n == 0) {
      _radii = Float64List(0);
      _radiiSq = Float64List(0);
      return;
    }
    final radii = Float64List(n);
    final radiiSq = Float64List(n);
    for (var i = 0; i < n; ++i) {
      final r = _radiusFun(_nodes[i], i, viewSize);
      radii[i] = r;
      radiiSq[i] = r * r;
    }
    _radii = radii;
    _radiiSq = radiiSq;
  }

  static double _predX(GForceVertexAttr lr) => lr.x + lr.vx;

  static double _predY(GForceVertexAttr lr) => lr.y + lr.vy;

  @override
  void force([double alpha = 1]) {
    final attrs = _attrs;
    final n = attrs.length;
    if (n == 0) {
      return;
    }
    final radii = _radii;
    final radiiSq = _radiiSq;
    for (int k = 0; k < iterations; ++k) {
      final tree = QuadTree.fromList<GForceVertexAttr>(_predX, _predY, attrs)
        ..visitAfter(_prepare);

      for (var i = 0; i < n; ++i) {
        final nodeLR = attrs[i];
        _curAttr = nodeLR;
        _curIndex = nodeLR.index;
        _ri = radii[i];
        _ri2 = radiiSq[i];
        _xi = nodeLR.x + nodeLR.vx;
        _yi = nodeLR.y + nodeLR.vy;
        tree.visit(_apply);
      }
    }
  }

  VisitResult _apply(
    QuadNode<GForceVertexAttr> quad,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    final rj = quad.extra;
    final r = _ri + rj;
    final data = quad.data;
    if (data == null) {
      if (x0 > _xi + r || x1 < _xi - r || y0 > _yi + r || y1 < _yi - r) {
        return VisitResult.skipChildren;
      }
      return VisitResult.continueVisit;
    }

    final radii = _radii;
    final radiiSq = _radiiSq;
    final nodeLR = _curAttr;
    QuadNode<GForceVertexAttr>? leaf = quad;
    while (leaf != null) {
      final dataLR = leaf.data!;
      if (dataLR.index > _curIndex) {
        double x = _xi - dataLR.x - dataLR.vx;
        double y = _yi - dataLR.y - dataLR.vy;
        double l = x * x + y * y;
        final dj = radii[dataLR.index];
        final sumR = _ri + dj;
        if (l < sumR * sumR) {
          if (x == 0) {
            x = jiggle(_random.lcg());
            l += x * x;
          }
          if (y == 0) {
            y = jiggle(_random.lcg());
            l += y * y;
          }
          final dist = sqrt(l);
          final push = (sumR - dist) / dist * strength;
          final rj2 = radiiSq[dataLR.index];
          final denom = _ri2 + rj2;
          final ratio = denom > 0 ? rj2 / denom : 0.5;
          final px = x * push;
          final py = y * push;
          nodeLR.vx += px * ratio;
          nodeLR.vy += py * ratio;
          final inv = 1.0 - ratio;
          dataLR.vx -= px * inv;
          dataLR.vy -= py * inv;
          _xi = nodeLR.x + nodeLR.vx;
          _yi = nodeLR.y + nodeLR.vy;
        }
      }
      leaf = leaf.next;
    }
    return VisitResult.skipChildren;
  }

  VisitResult _prepare(
    QuadNode<GForceVertexAttr> quad,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    final data = quad.data;
    if (data != null) {
      final radii = _radii;
      double maxR = radii[data.index];
      QuadNode<GForceVertexAttr>? leaf = quad.next;
      while (leaf != null) {
        final r = radii[leaf.data!.index];
        if (r > maxR) maxR = r;
        leaf = leaf.next;
      }
      quad.extra = maxR;
      return maxR != 0 ? VisitResult.skipChildren : VisitResult.continueVisit;
    }
    double maxR = 0;
    for (int i = 0; i < 4; ++i) {
      final node = quad[i];
      if (node != null && node.extra > maxR) {
        maxR = node.extra;
      }
    }
    quad.extra = maxR;
    return VisitResult.continueVisit;
  }
}

class RectCollideForce<V, E> extends GForce<V, E> {
  double _strength = 1;
  int _iterations = 1;
  Fun2<Vertex<V>, Size> _sizeFun = (node) => const Size(10, 10);
  List<Vertex<V>> _nodes = const [];
  List<GForceVertexAttr> _attrs = const [];
  Float64List _widths = Float64List(0);
  Float64List _heights = Float64List(0);
  Float64List _masses = Float64List(0);

  // 遍历复用状态，消除闭包与 QuadNode 上的 Size 对象分配
  late GForceVertexAttr _curAttr;
  int _curIndex = 0;
  double _nodeW = 0;
  double _nodeH = 0;
  double _nodeMass = 0;
  double _xi = 0;
  double _yi = 0;

  RectCollideForce({
    Fun2<Vertex<V>, Size>? sizeFun,
    int? iterations,
    double? strength,
  }) {
    if (sizeFun != null) _sizeFun = sizeFun;
    if (iterations != null) _iterations = iterations;
    if (strength != null) _strength = strength;
  }

  @override
  void initialize(Context context, graph, LCG lcg, Size viewSize) {
    super.initialize(context, graph, lcg, viewSize);
    _nodes = graph.vertices;
    _attrs = graph.vertexAttrs;
    _initialize();
  }

  void _initialize() {
    final n = _nodes.length;
    if (n == 0) {
      _widths = Float64List(0);
      _heights = Float64List(0);
      _masses = Float64List(0);
      return;
    }
    final widths = Float64List(n);
    final heights = Float64List(n);
    final masses = Float64List(n);
    for (var i = 0; i < n; ++i) {
      final s = _sizeFun(_nodes[i]);
      widths[i] = s.width;
      heights[i] = s.height;
      masses[i] = s.width * s.height;
    }
    _widths = widths;
    _heights = heights;
    _masses = masses;
  }

  static double _predX(GForceVertexAttr lr) => lr.x + lr.vx;

  static double _predY(GForceVertexAttr lr) => lr.y + lr.vy;

  @override
  void force([double alpha = 1]) {
    final attrs = _attrs;
    final n = attrs.length;
    if (n == 0) return;

    final widths = _widths;
    final heights = _heights;
    final masses = _masses;
    for (int iter = 0; iter < _iterations; iter++) {
      final tree = QuadTree.fromList<GForceVertexAttr>(_predX, _predY, attrs)
        ..visitAfter(_prepare);

      for (int j = 0; j < n; j++) {
        final attr = attrs[j];
        _curAttr = attr;
        _curIndex = attr.index;
        _nodeW = widths[j];
        _nodeH = heights[j];
        _nodeMass = masses[j];
        _xi = attr.x + attr.vx;
        _yi = attr.y + attr.vy;
        tree.visit(_apply);
      }
    }
  }

  VisitResult _apply(
    QuadNode<GForceVertexAttr> quad,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    // quad.value 存 maxW，quad.extra 存 maxH，完全避免为每个四叉树节点分配 Size
    final rWidth = (_nodeW + quad.value) * 0.5;
    final rHeight = (_nodeH + quad.extra) * 0.5;

    if (x0 > _xi + rWidth ||
        x1 < _xi - rWidth ||
        y0 > _yi + rHeight ||
        y1 < _yi - rHeight) {
      return VisitResult.skipChildren;
    }

    final data = quad.data;
    if (data != null) {
      final widths = _widths;
      final heights = _heights;
      final masses = _masses;
      final nodeLR = _curAttr;
      QuadNode<GForceVertexAttr>? leaf = quad;
      while (leaf != null) {
        final dataLR = leaf.data!;
        final dIdx = dataLR.index;
        if (dIdx > _curIndex) {
          final dx = _xi - (dataLR.x + dataLR.vx);
          final dy = _yi - (dataLR.y + dataLR.vy);

          final minDistX = (_nodeW + widths[dIdx]) * 0.5;
          final minDistY = (_nodeH + heights[dIdx]) * 0.5;

          final absX = dx.abs();
          final absY = dy.abs();

          if (absX < minDistX && absY < minDistY) {
            final overlapX = minDistX - absX;
            final overlapY = minDistY - absY;

            final dataMass = masses[dIdx];
            final totalMass = _nodeMass + dataMass;
            final mRatio = totalMass > 0 ? dataMass / totalMass : 0.5;
            if (overlapX < overlapY) {
              var sepX = overlapX * _strength;
              if (dx < 0) sepX = -sepX;

              nodeLR.vx += sepX * mRatio;
              dataLR.vx -= sepX * (1.0 - mRatio);
              _xi = nodeLR.x + nodeLR.vx;
            } else {
              var sepY = overlapY * _strength;
              if (dy < 0) sepY = -sepY;

              nodeLR.vy += sepY * mRatio;
              dataLR.vy -= sepY * (1.0 - mRatio);
              _yi = nodeLR.y + nodeLR.vy;
            }
          }
        }
        leaf = leaf.next;
      }
      return VisitResult.skipChildren;
    }

    return VisitResult.continueVisit;
  }

  VisitResult _prepare(
    QuadNode<GForceVertexAttr> quad,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    final data = quad.data;
    if (data != null) {
      final widths = _widths;
      final heights = _heights;
      double maxW = widths[data.index];
      double maxH = heights[data.index];
      QuadNode<GForceVertexAttr>? leaf = quad.next;
      while (leaf != null) {
        final idx = leaf.data!.index;
        final w = widths[idx];
        final h = heights[idx];
        if (w > maxW) maxW = w;
        if (h > maxH) maxH = h;
        leaf = leaf.next;
      }
      quad.value = maxW;
      quad.extra = maxH;
      return VisitResult.continueVisit;
    }

    double maxW = 0;
    double maxH = 0;
    for (int i = 0; i < 4; ++i) {
      final child = quad[i];
      if (child != null) {
        if (child.value > maxW) maxW = child.value;
        if (child.extra > maxH) maxH = child.extra;
      }
    }

    quad.value = maxW;
    quad.extra = maxH;
    return VisitResult.continueVisit;
  }

  RectCollideForce<V, E> setIterations(int count) {
    _iterations = count;
    return this;
  }

  RectCollideForce<V, E> setStrength(double v) {
    _strength = v;
    return this;
  }

  RectCollideForce<V, E> setSize(Fun2<Vertex<V>, Size> fun) {
    _sizeFun = fun;
    _initialize();
    return this;
  }
}
