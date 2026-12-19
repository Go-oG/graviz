import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

class GraphForceDirectedLayout<V, E>
    extends RectDynamicGraphLayout<ForceDirectData, V, E> {
  final List<Num> center;
  final Fun2<Vertex<V>, Offset?>? fixedPosFun;
  final double linkDistance;
  final double repulsion;
  final double gravity;
  final double theta;
  final double coolingFactor;

  // Barnes-Hut 遍历复用状态，消除每节点闭包分配
  double _bhPx = 0;
  double _bhPy = 0;
  double _bhFx = 0;
  double _bhFy = 0;
  double _theta2 = 0;

  GraphForceDirectedLayout({
    this.center = const [Num.percent(0.5), Num.percent(0.5)],
    this.linkDistance = 100,
    this.repulsion = 2000,
    this.gravity = 0.1,
    this.theta = 0.8,
    this.coolingFactor = 0.95,
    this.fixedPosFun,
    super.fpsRatio,
    super.maxFrameBudget,
    super.maxIterations,
    super.maxLayoutDuration,
    super.nodeSpaceFun,
    super.nodeSizeFun,
    super.sort,
  });

  @override
  bool onInterceptTick(view, dr, LayoutCallback refresher) {
    final nodes = dr.unmodifiedVertices;
    if (nodes.isEmpty) {
      return true;
    }
    if (nodes.length == 1) {
      final lr = dr[nodes.first];
      final fix = _fixedPosition(dr, nodes.first);
      if (fix != null) {
        lr.x = fix.dx;
        lr.y = fix.dy;
      } else {
        lr.x = center[0].resolve(view.width);
        lr.y = center[1].resolve(view.height);
      }
      return true;
    }
    return false;
  }

  @override
  ForceDirectData onBuildTickData(
    CoreMarkView view,
    GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> layout,
  ) {
    final Offset centerPt = Offset(
      center[0].resolve(view.width),
      center[1].resolve(view.height),
    );
    final cx = centerPt.dx;
    final cy = centerPt.dy;

    final nodes = layout.unmodifiedVertices;
    final n = nodes.length;
    final Random rand = Random();
    final attrs = List<Rect2LayoutAttr>.generate(
      n,
      (i) => layout[nodes[i]],
      growable: false,
    );
    final presetFixed = List<Offset?>.generate(
      n,
      (i) => fixedPosFun?.call(nodes[i]),
      growable: false,
    );
    final fixed = List<Offset?>.filled(n, null);
    final posX = Float64List(n);
    final posY = Float64List(n);
    final positions = List<Offset>.filled(n, Offset.zero);

    for (var i = 0; i < n; i++) {
      final node = nodes[i];
      final fix =
          layout.pinnedPositions[node.id] ??
          (layout.releasedPins.contains(node.id) ? null : presetFixed[i]);
      fixed[i] = fix;
      double px, py;
      if (fix != null) {
        px = fix.dx - cx;
        py = fix.dy - cy;
      } else {
        final lr = attrs[i];
        if (lr.hasPosition) {
          px = lr.x - cx;
          py = lr.y - cy;
        } else {
          px = (rand.nextDouble() - 0.5) * linkDistance;
          py = (rand.nextDouble() - 0.5) * linkDistance;
        }
      }
      posX[i] = px;
      posY[i] = py;
      positions[i] = Offset(px, py);
    }

    final nodeIndexMap = {for (int i = 0; i < n; i++) nodes[i].id: i};
    final List<List<int>> edgeIndices = [];
    final flatEdgeList = <int>[];
    for (var e in layout.unmodifiedEdges) {
      final s = nodeIndexMap[e.from];
      final t = nodeIndexMap[e.to];
      if (s != null && t != null && s != t) {
        edgeIndices.add([s, t]);
        flatEdgeList.add(s);
        flatEdgeList.add(t);
      }
    }

    return ForceDirectData._internal(
      centerPt,
      edgeIndices,
      positions,
      fixed,
      attrs: attrs,
      presetFixed: presetFixed,
      posX: posX,
      posY: posY,
      flatEdges: Int32List.fromList(flatEdgeList),
    );
  }

  @override
  HandleResult onTickLayout(
    CoreMarkView view,
    GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> layout,
    int tickIndex,
    double deltaTime,
    ForceDirectData tickData,
  ) {
    if (!identical(view.renderData, layout)) return HandleResult.stopped;
    final nodes = layout.unmodifiedVertices;
    final int n = nodes.length;
    if (n <= 1) {
      return HandleResult.stopped;
    }

    final posX = tickData._posX;
    final posY = tickData._posY;
    final dispX = tickData._dispX;
    final dispY = tickData._dispY;
    final fixed = tickData.fixed;
    final presetFixed = tickData._presetFixed;
    final attrs = tickData._attrs;
    final hasCachedAttrs = attrs.length == n;
    final cx = tickData.center.dx;
    final cy = tickData.center.dy;
    final pinnedPositions = layout.pinnedPositions;
    final releasedPins = layout.releasedPins;
    final hasDynamicPins =
        pinnedPositions.isNotEmpty || releasedPins.isNotEmpty;

    if (hasDynamicPins || tickData._hadDynamicPins) {
      tickData._hadDynamicPins = hasDynamicPins;
      for (var i = 0; i < n; i++) {
        final id = nodes[i].id;
        final fix =
            pinnedPositions[id] ??
            (releasedPins.contains(id) ? null : presetFixed[i]);
        fixed[i] = fix;
        if (fix != null) {
          posX[i] = fix.dx - cx;
          posY[i] = fix.dy - cy;
        }
      }
    }

    // 清零位移缓冲
    dispX.fillRange(0, n, 0.0);
    dispY.fillRange(0, n, 0.0);

    // Barnes-Hut 斥力。按当前阈值计算平方值，供本步的所有四叉树遍历复用。
    _theta2 = theta * theta;
    final tree = QuadTree<int>((i) => posX[i], (i) => posY[i]);
    tree.addAll(tickData._nodeIndices);
    _accumulateMass(tree);
    for (int i = 0; i < n; i++) {
      if (fixed[i] != null) continue;
      _bhPx = posX[i];
      _bhPy = posY[i];
      _bhFx = 0;
      _bhFy = 0;
      tree.visit(_visitBarnesHut);
      dispX[i] = _bhFx;
      dispY[i] = _bhFy;
    }

    // 边弹簧引力（扁平 Int32List，零 Offset 分配）
    final flatEdges = tickData._flatEdges;
    final edgeLen = flatEdges.length;
    for (var e = 0; e < edgeLen; e += 2) {
      final u = flatEdges[e];
      final v = flatEdges[e + 1];
      final fixU = fixed[u] != null;
      final fixV = fixed[v] != null;
      if (fixU && fixV) continue;

      final dx = posX[v] - posX[u];
      final dy = posY[v] - posY[u];
      final dist = sqrt(dx * dx + dy * dy) + 0.0001;
      final k = (dist - linkDistance) * 0.05 / dist;
      final fx = dx * k;
      final fy = dy * k;

      if (!fixU) {
        dispX[u] += fx;
        dispY[u] += fy;
      }
      if (!fixV) {
        dispX[v] -= fx;
        dispY[v] -= fy;
      }
    }

    // 重力 + 限速 + 回写布局结果合并为单趟循环
    final gScale = -gravity * 0.01;
    final alpha = tickData.alpha;
    final maxSpeed = linkDistance * 0.5;
    final maxSpeedSq = maxSpeed * maxSpeed;
    for (int i = 0; i < n; i++) {
      final fix = fixed[i];
      final lr = hasCachedAttrs ? attrs[i] : layout[nodes[i]];
      if (fix != null) {
        lr.x = fix.dx;
        lr.y = fix.dy;
        continue;
      }
      final px = posX[i];
      final py = posY[i];
      var dx = dispX[i];
      var dy = dispY[i];
      if (px != 0 || py != 0) {
        dx += px * gScale;
        dy += py * gScale;
      }
      dx *= alpha;
      dy *= alpha;
      final distSq = dx * dx + dy * dy;
      if (distSq > maxSpeedSq) {
        final scale = maxSpeed / sqrt(distSq);
        dx *= scale;
        dy *= scale;
      }
      final nx = px + dx;
      final ny = py + dy;
      posX[i] = nx;
      posY[i] = ny;
      lr.x = nx + cx;
      lr.y = ny + cy;
    }

    tickData.alpha *= coolingFactor;
    if (tickData.alpha < 0.001) {
      tickData.alpha = 0.001;
      return HandleResult.stopped;
    }

    return HandleResult.continuance;
  }

  Offset? _fixedPosition(
    GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> runtime,
    Vertex<V> node,
  ) =>
      runtime.pinnedPositions[node.id] ??
      (runtime.releasedPins.contains(node.id) ? null : fixedPosFun?.call(node));

  @override
  bool isNodePinned(
    GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> runtime,
    Vertex<V> node,
  ) => _fixedPosition(runtime, node) != null;

  @override
  bool unpinNode(
    GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> runtime,
    Vertex<V> node,
  ) {
    final changed = isNodePinned(runtime, node);
    super.unpinNode(runtime, node);
    if (fixedPosFun?.call(node) != null) runtime.releasedPins.add(node.id);
    return changed;
  }

  VisitResult _visitBarnesHut(
    QuadNode<int> node,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    final mass = node.value;
    if (mass == 0) return VisitResult.skipChildren;

    final dx = _bhPx - node.x;
    final dy = _bhPy - node.y;
    final dist2 = dx * dx + dy * dy;
    final width = x1 - x0;

    if (!node.isInternal || (dist2 > 0 && width * width < _theta2 * dist2)) {
      if (dist2 > 0) {
        final dist = sqrt(dist2);
        final factor = repulsion * mass / ((dist2 + 0.1) * dist);
        _bhFx += dx * factor;
        _bhFy += dy * factor;
      }
      return VisitResult.skipChildren;
    }
    return VisitResult.continueVisit;
  }

  static void _accumulateMass(QuadTree<int> tree) {
    tree.visitAfter((node, x0, y0, x1, y1) {
      if (node.isInternal) {
        double sumMass = 0;
        double sumX = 0;
        double sumY = 0;
        for (int i = 0; i < 4; i++) {
          final c = node[i];
          if (c == null || c.value == 0) continue;
          final m = c.value;
          sumMass += m;
          sumX += c.x * m;
          sumY += c.y * m;
        }

        node.value = sumMass;
        if (sumMass > 0) {
          node.x = sumX / sumMass;
          node.y = sumY / sumMass;
        } else {
          node.x = (x0 + x1) * 0.5;
          node.y = (y0 + y1) * 0.5;
        }
      } else {
        node.value = 1;
      }
      return VisitResult.continueVisit;
    });
  }
}

class ForceDirectData {
  final Offset center;
  final List<List<int>> edgeIndices;
  final List<Offset> positions;
  final List<Offset?> fixed;

  final List<Rect2LayoutAttr> _attrs;
  final List<Offset?> _presetFixed;
  final Float64List _posX;
  final Float64List _posY;
  final Float64List _dispX;
  final Float64List _dispY;
  final Int32List _flatEdges;
  final List<int> _nodeIndices;

  double alpha = 1.0;
  bool _hadDynamicPins = false;

  ForceDirectData(this.center, this.edgeIndices, this.positions, this.fixed)
    : _attrs = const [],
      _presetFixed = fixed,
      _posX = Float64List.fromList([for (final p in positions) p.dx]),
      _posY = Float64List.fromList([for (final p in positions) p.dy]),
      _dispX = Float64List(positions.length),
      _dispY = Float64List(positions.length),
      _flatEdges = Int32List.fromList([for (final e in edgeIndices) ...e]),
      _nodeIndices = List<int>.generate(
        positions.length,
        (i) => i,
        growable: false,
      );

  ForceDirectData._internal(
    this.center,
    this.edgeIndices,
    this.positions,
    this.fixed, {
    required List<Rect2LayoutAttr> attrs,
    required List<Offset?> presetFixed,
    required Float64List posX,
    required Float64List posY,
    required Int32List flatEdges,
  }) : _attrs = attrs,
       _presetFixed = presetFixed,
       _posX = posX,
       _posY = posY,
       _dispX = Float64List(posX.length),
       _dispY = Float64List(posX.length),
       _flatEdges = flatEdges,
       _nodeIndices = List<int>.generate(
         posX.length,
         (i) => i,
         growable: false,
       );
}
