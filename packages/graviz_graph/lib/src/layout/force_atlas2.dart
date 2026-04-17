import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';
import 'package:vector_math/vector_math.dart';

extension Vector2Ext on Vector2 {
  double get magnitude => sqrt(x * x + y * y);
}

class FALayoutAttr extends LayoutAttr {
  final String id;
  Size size;
  Vector2 position;
  Vector2 force;
  Vector2 oldForce;

  ///通常为度加一
  double mass;

  FALayoutAttr({required this.size, required this.id, double x = double.nan, double y = double.nan, this.mass = 1.0})
    : position = Vector2(x, y),
      force = Vector2(0, 0),
      oldForce = Vector2(0, 0);

  @override
  Future<Shape> toShape(view, element, shapeType, lineStyle, List<double> dash) async {
    Offset c = offsetPosition(Offset(position.x, position.y));
    final boundary = RectBoundary.fromCenter(center: c, width: size.width, height: size.height);
    var s = await chartFactory.createShape(
      view,
      shapeType,
      ShapeDesc(element: element, boundary: boundary, dash: dash, lineStyle: lineStyle),
    );
    s ??= CircleShape(center: c, radius: size.shortestSide / 2, dash: dash);
    return s;
  }
}

class _FACache<V, E> {
  final GraphLayoutRuntime<V, E, FALayoutAttr, LineLayoutAttr> runtime;
  final List<Vertex<V>> nodes;
  final List<FALayoutAttr> attrs;
  final Int32List edgeFrom;
  final Int32List edgeTo;
  final Float64List edgeWeights;
  final Float64List swingings;
  final Uint8List pinnedFlags;

  _FACache(
    this.runtime,
    this.nodes,
    this.attrs,
    this.edgeFrom,
    this.edgeTo,
    this.edgeWeights,
  ) : swingings = Float64List(attrs.length),
      pinnedFlags = Uint8List(attrs.length);
}

class ForceAtlas2Layout<V, E> extends DynamicGraphLayout<Size, V, E, FALayoutAttr, LineLayoutAttr> {
  ///重力：防止图飞出视野
  /// 默认为1.0
  final double gravity;

  ///斥力系数 决定图的大小。值越大，节点越稀疏。
  ///推荐 10.0 ~ 30.0 之间。
  final double scalingRatio;

  /// 抖动容忍度：
  /// 1.0 = 平衡（默认值）
  /// < 0.5 = 布局质量高，收敛慢
  /// > 2.0 = 速度快，可能导致最终节点轻微抖动
  final double jitterTolerance;

  ///false-线性模式  适合展示整体结构。
  ///true-LinLog模式 适合展示聚类/社区。
  final bool useLinLogMode;

  /// 基础速度 控制整体快慢 默认1.0
  ///如果图很大(>1000节点)，可以设为 2-5
  final double speed;

  ///单帧最大移动比例 (相对于屏幕较短边)
  ///0.05 表示一帧最多移动屏幕的 5%
  final double maxDisplacementRatio;

  ///Barnes-Hut精度 越大性能更好但精度更低
  final double theta;

  _FACache<V, E>? _cache;

  // Barnes-Hut 遍历复用状态，避免每节点每帧分配闭包与临时 Vector2
  late FALayoutAttr _bhNode;
  double _bhX = 0;
  double _bhY = 0;
  double _bhMass = 0;
  double _bhFx = 0;
  double _bhFy = 0;
  late final double _theta2 = theta * theta;

  ForceAtlas2Layout({
    this.scalingRatio = 20.0,
    this.gravity = 1.0,
    this.jitterTolerance = 1.0,
    this.speed = 1.0,
    this.useLinLogMode = false,
    this.maxDisplacementRatio = 0.05,
    this.theta = 0.8,
    Fun2<Vertex<V>, Size>? sizeFun,
    super.fpsRatio,
    super.maxFrameBudget,
    super.maxIterations,
    super.maxLayoutDuration,
    super.nodeSpaceFun,
    super.nodeSizeFun,
  });

  @override
  LineLayoutAttr buildEdgeAttr(Edge<E> edge) => LineLayoutAttr();

  @override
  FALayoutAttr buildVertexAttr(ele, Vertex<V> vertex) => FALayoutAttr(id: vertex.id, size: getNodeSize(ele, vertex));

  @override
  Offset? nodeDragPosition(GraphLayoutRuntime<V, E, FALayoutAttr, LineLayoutAttr> runtime, Vertex<V> node) {
    final attr = runtime[node];
    final off = attr.layoutOffset;
    final dx = attr.position.x + (off?.dx ?? 0);
    final dy = attr.position.y + (off?.dy ?? 0);
    return dx.isFinite && dy.isFinite ? Offset(dx, dy) : null;
  }

  @override
  void dragNode(
    GraphView<V, E> view,
    GraphLayoutRuntime<V, E, FALayoutAttr, LineLayoutAttr> runtime,
    Vertex<V> node,
    Offset position,
  ) {
    final attr = runtime[node];
    final off = attr.layoutOffset;
    final px = position.dx - (off?.dx ?? 0);
    final py = position.dy - (off?.dy ?? 0);
    attr.position.setValues(px, py);
    attr.force.setZero();
    attr.oldForce.setZero();
    if (runtime.pinnedPositions.containsKey(node.id)) runtime.pinnedPositions[node.id] = position;
  }

  _FACache<V, E> _buildCache(GraphLayoutRuntime<V, E, FALayoutAttr, LineLayoutAttr> layout) {
    final nodes = layout.unmodifiedVertices;
    final edges = layout.unmodifiedEdges;
    final n = nodes.length;
    final attrs = List<FALayoutAttr>.generate(n, (i) => layout[nodes[i]], growable: false);
    final indexMap = <String, int>{for (var i = 0; i < n; i++) nodes[i].id: i};
    final validFrom = <int>[];
    final validTo = <int>[];
    final validWeights = <double>[];
    for (final edge in edges) {
      final s = indexMap[edge.from];
      final t = indexMap[edge.to];
      if (s != null && t != null) {
        validFrom.add(s);
        validTo.add(t);
        validWeights.add(edge.weight);
      }
    }
    return _FACache<V, E>(
      layout,
      nodes,
      attrs,
      Int32List.fromList(validFrom),
      Int32List.fromList(validTo),
      Float64List.fromList(validWeights),
    );
  }

  @override
  Size onBuildTickData(CoreMarkView view, GraphLayoutRuntime<V, E, FALayoutAttr, LineLayoutAttr> layout) {
    final graph = layout.data;
    final cache = _buildCache(layout);
    _cache = cache;
    final nodes = cache.nodes;
    final attrs = cache.attrs;
    final center = _viewCenter(view.size);
    final initialStep = _initialStep(view.size);
    const goldenAngle = pi * (3 - 2.23606797749979);
    for (int i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      final lr = attrs[i];
      final degree = graph.degreeOf(node.id);
      lr.mass = degree.total + 1.0;
      if (!lr.position.x.isFinite || !lr.position.y.isFinite) {
        final radius = initialStep * sqrt(i + 0.5);
        final angle = i * goldenAngle;
        lr.position.setValues(center.x + radius * cos(angle), center.y + radius * sin(angle));
      }
    }
    return view.size;
  }

  @override
  HandleResult onTickLayout(
    CoreMarkView view,
    GraphLayoutRuntime<V, E, FALayoutAttr, LineLayoutAttr> layout,
    int tickIndex,
    double deltaTime,
    Size tickData,
  ) {
    if (!identical(view.renderData, layout)) return HandleResult.stopped;
    final cache = identical(_cache?.runtime, layout) ? _cache! : (_cache = _buildCache(layout));
    final nodes = cache.nodes;
    final attrs = cache.attrs;
    final n = attrs.length;
    if (n == 0) return HandleResult.stopped;

    // 1. 交换并原地清零力向量，零堆分配
    for (var i = 0; i < n; i++) {
      final lr = attrs[i];
      final prev = lr.oldForce;
      lr.oldForce = lr.force;
      prev.setZero();
      lr.force = prev;
    }

    // 2. 计算斥力 (Barnes-Hut)，零 Vector2 与 _BHMass 分配，代数消除 sqrt
    final quadTree = QuadTree.fromList<FALayoutAttr>(_getX, _getY, attrs);
    quadTree.visitAfter(_prepareBH);
    for (var i = 0; i < n; i++) {
      final attr = attrs[i];
      _bhNode = attr;
      _bhX = attr.position.x;
      _bhY = attr.position.y;
      _bhMass = attr.mass;
      _bhFx = 0;
      _bhFy = 0;
      quadTree.visit(_visitBH);
      attr.force.x += _bhFx;
      attr.force.y += _bhFy;
    }

    // 3. 计算引力（线性模式下距离约分，完全跳过 sqrt）
    final edgeFrom = cache.edgeFrom;
    final edgeTo = cache.edgeTo;
    final edgeWeights = cache.edgeWeights;
    final edgeCount = edgeFrom.length;
    if (useLinLogMode) {
      for (var i = 0; i < edgeCount; i++) {
        final n1 = attrs[edgeFrom[i]];
        final n2 = attrs[edgeTo[i]];
        final dx = n1.position.x - n2.position.x;
        final dy = n1.position.y - n2.position.y;
        var dist = sqrt(dx * dx + dy * dy);
        if (dist < 0.1) dist = 0.1;
        final mult = edgeWeights[i] * log(1 + dist) / dist;
        final fx = dx * mult;
        final fy = dy * mult;
        n1.force.x -= fx;
        n1.force.y -= fy;
        n2.force.x += fx;
        n2.force.y += fy;
      }
    } else {
      for (var i = 0; i < edgeCount; i++) {
        final n1 = attrs[edgeFrom[i]];
        final n2 = attrs[edgeTo[i]];
        final factor = edgeWeights[i];
        final fx = (n1.position.x - n2.position.x) * factor;
        final fy = (n1.position.y - n2.position.y) * factor;
        n1.force.x -= fx;
        n1.force.y -= fy;
        n2.force.x += fx;
        n2.force.y += fy;
      }
    }

    // 4. 计算重力（纯标量）
    if (gravity > 0) {
      final cx = (tickData.width > 0 && tickData.height > 0 && tickData.width.isFinite && tickData.height.isFinite)
          ? tickData.width / 2
          : 0.0;
      final cy = (tickData.width > 0 && tickData.height > 0 && tickData.width.isFinite && tickData.height.isFinite)
          ? tickData.height / 2
          : 0.0;
      final gFactor = gravity * 0.01;
      for (var i = 0; i < n; i++) {
        final lr = attrs[i];
        final k = gFactor * lr.mass;
        lr.force.x -= (lr.position.x - cx) * k;
        lr.force.y -= (lr.position.y - cy) * k;
      }
    }

    // 5. 计算 Global Speed，并缓存每节点 swinging 供下一步复用
    double totalSwinging = 0.0;
    double totalEffectiveTraction = 0.0;
    final swingings = cache.swingings;
    final pinnedFlags = cache.pinnedFlags;
    final hasPins = layout.pinnedPositions.isNotEmpty;

    for (var i = 0; i < n; i++) {
      final lr = attrs[i];
      if (hasPins && isNodePinned(layout, nodes[i])) {
        pinnedFlags[i] = 1;
        applyNodePin(view as GraphView<V, E>, layout, nodes[i]);
        continue;
      }
      pinnedFlags[i] = 0;
      final curFx = lr.force.x;
      final curFy = lr.force.y;
      final oldFx = lr.oldForce.x;
      final oldFy = lr.oldForce.y;
      final sdx = curFx - oldFx;
      final sdy = curFy - oldFy;
      final tdx = curFx + oldFx;
      final tdy = curFy + oldFy;

      final swinging = sqrt(sdx * sdx + sdy * sdy);
      final traction = sqrt(tdx * tdx + tdy * tdy);
      swingings[i] = swinging;

      totalSwinging += lr.mass * swinging;
      totalEffectiveTraction += lr.mass * 0.5 * traction;
    }

    double globalSpeed = totalSwinging > 0
        ? jitterTolerance * (totalEffectiveTraction / totalSwinging)
        : double.infinity;
    if (globalSpeed > 10.0) globalSpeed = 10.0;

    if (globalSpeed < 1e-4) {
      return HandleResult.stopped;
    }

    final maxMove = _deltaCap(tickData);
    final maxMoveSq = maxMove * maxMove;
    for (var i = 0; i < n; i++) {
      if (pinnedFlags[i] != 0) continue;
      final lr = attrs[i];
      final localSpeedFactor = globalSpeed / (1.0 + sqrt(globalSpeed * swingings[i]));
      final totalSpeed = speed * localSpeedFactor;
      var dispX = lr.force.x * totalSpeed;
      var dispY = lr.force.y * totalSpeed;
      final disMagSq = dispX * dispX + dispY * dispY;
      if (disMagSq > maxMoveSq) {
        final scale = maxMove / sqrt(disMagSq);
        dispX *= scale;
        dispY *= scale;
      }
      lr.position.x += dispX;
      lr.position.y += dispY;
    }
    return HandleResult.continuance;
  }

  static double _getX(FALayoutAttr n) => n.position.x;

  static double _getY(FALayoutAttr n) => n.position.y;

  double _deltaCap(Size viewSize) {
    final side = viewSize.shortestSide;
    if (side <= 0 || side.isInfinite || side.isNaN) {
      return scalingRatio * 5.0;
    }
    return side * maxDisplacementRatio;
  }

  Vector2 _viewCenter(Size viewSize) {
    if (viewSize.width <= 0 || viewSize.height <= 0 || !viewSize.width.isFinite || !viewSize.height.isFinite) {
      return Vector2.zero();
    }
    return Vector2(viewSize.width / 2, viewSize.height / 2);
  }

  double _initialStep(Size viewSize) {
    final side = viewSize.shortestSide;
    if (side <= 0 || !side.isFinite) {
      return scalingRatio;
    }
    return max(1.0, min(scalingRatio, side * 0.05));
  }

  VisitResult _visitBH(QuadNode<FALayoutAttr> quad, double x0, double y0, double x1, double y1) {
    final mass = quad.value;
    if (mass == 0) return VisitResult.skipChildren;

    if (quad.data != null) {
      QuadNode<FALayoutAttr>? leaf = quad;
      final target = _bhNode;
      final tx = _bhX;
      final ty = _bhY;
      final base = scalingRatio * _bhMass;
      while (leaf != null) {
        final other = leaf.data;
        if (other != null && !identical(other, target)) {
          final dx = tx - other.position.x;
          final dy = ty - other.position.y;
          final distSq = dx * dx + dy * dy;
          if (distSq >= 1e-12) {
            final factor = base * other.mass / distSq;
            _bhFx += dx * factor;
            _bhFy += dy * factor;
          }
        }
        leaf = leaf.next;
      }
      return VisitResult.skipChildren;
    }

    final dx = _bhX - quad.x;
    final dy = _bhY - quad.y;
    final distSq = dx * dx + dy * dy;
    if (distSq < 1e-4) {
      return VisitResult.continueVisit;
    }

    final width = x1 - x0;
    if (width * width < _theta2 * distSq) {
      final factor = scalingRatio * _bhMass * mass / distSq;
      _bhFx += dx * factor;
      _bhFy += dy * factor;
      return VisitResult.skipChildren;
    }
    return VisitResult.continueVisit;
  }

  static VisitResult _prepareBH(QuadNode<FALayoutAttr> quad, double x0, double y0, double x1, double y1) {
    double mass = 0;
    double cx = 0;
    double cy = 0;

    if (quad.data != null) {
      QuadNode<FALayoutAttr>? leaf = quad;
      while (leaf != null) {
        final n = leaf.data!;
        final m = n.mass;
        mass += m;
        cx += n.position.x * m;
        cy += n.position.y * m;
        leaf = leaf.next;
      }
    }

    if (quad.isInternal) {
      for (int i = 0; i < 4; i++) {
        final child = quad[i];
        if (child != null && child.value > 0) {
          final m = child.value;
          mass += m;
          cx += child.x * m;
          cy += child.y * m;
        }
      }
    }

    quad.value = mass;
    if (mass > 0) {
      quad.x = cx / mass;
      quad.y = cy / mass;
    } else {
      quad.x = (x0 + x1) * 0.5;
      quad.y = (y0 + y1) * 0.5;
    }
    return VisitResult.continueVisit;
  }
}
