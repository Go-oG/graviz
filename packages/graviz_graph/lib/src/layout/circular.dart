import 'dart:math' as m;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

/// 环形/螺旋布局
class GCircularLayout<V, E> extends RectStaticGraphLayout<V, E> {
  final List<Num> center;

  /// 当设置了 fixedRadius 时，startRadius 和 endRadius 将被忽略
  /// 如果为 null，则使用 start/end 进行螺旋布局
  final Num? radius;
  final Num? startRadius;
  final Num? endRadius;
  final Angle startAngle;
  final Angle sweepAngle;

  /// 是否根据拓扑结构排序（让相连的节点相邻）
  /// 如果为 false，且没有提供 sort 函数，则默认按度数排序
  /// 默认为 true，视觉效果更好
  final bool topologySort;

  GCircularLayout({
    this.center = const [Num.percent(0.5), Num.percent(0.5)],
    this.radius,
    this.startRadius,
    this.endRadius,
    this.startAngle = Angle.zero,
    this.sweepAngle = Angle.full,
    this.topologySort = true,
    super.nodeSpaceFun,
    super.sort,
    super.nodeSizeFun,
  });

  @override
  void onLayout(CoreMarkView view, layout, _) {
    final width = view.width;
    final height = view.height;
    final Offset centerOffset = Offset(
      center[0].resolve(width).toDouble(),
      center[1].resolve(height).toDouble(),
    );

    var layoutNodes = layout.vertexList;
    int nodeCount = layoutNodes.length;
    if (nodeCount == 0) return;

    if (nodeCount == 1) {
      final lr = layout[layoutNodes.first];
      lr.x = centerOffset.dx;
      lr.y = centerOffset.dy;
      return;
    }

    if (sort != null) {
      sortIfNeed(layoutNodes);
    } else if (topologySort) {
      layoutNodes = _bfsTopologySort(layout.data, layoutNodes);
    } else {
      _sortByDegree(layout.data, layoutNodes);
    }

    double minDim = m.min(width, height).toDouble();
    double rStart, rEnd;

    if (radius != null) {
      double r = radius!.resolve(minDim).toDouble();
      rStart = rEnd = r;
    } else {
      rStart = startRadius?.resolve(minDim).toDouble() ?? minDim * 0.5;
      rEnd = endRadius?.resolve(minDim).toDouble() ?? minDim * 0.5;
    }

    final bool isFullCircle = sweepAngle.radians.abs() >= 2 * m.pi - 0.01;
    final double stepDivisor = (isFullCircle || nodeCount <= 1)
        ? nodeCount.toDouble()
        : (nodeCount - 1).toDouble();
    final double startRad = startAngle.radians;
    final double stepRad = sweepAngle.radians / stepDivisor;
    final double cx = centerOffset.dx;
    final double cy = centerOffset.dy;
    final bool spiral = nodeCount > 1 && rStart != rEnd;
    final double rStep = spiral ? (rEnd - rStart) / (nodeCount - 1) : 0.0;

    for (int i = 0; i < nodeCount; i++) {
      final node = layoutNodes[i];
      final currentR = spiral ? (rStart + rStep * i) : rStart;
      final angle = startRad + stepRad * i;
      final lr = layout[node];
      lr.x = cx + currentR * m.cos(angle);
      lr.y = cy + currentR * m.sin(angle);
    }
  }

  /// 拓扑排序：使用 BFS 遍历，使相连的节点在列表中尽可能相邻
  List<Vertex<V>> _bfsTopologySort(
    Graph<V, E> graph,
    List<Vertex<V>> originalNodes,
  ) {
    if (originalNodes.isEmpty) return [];

    // 预缓存节点度数避免排序比较器内 O(N log N) 次重复查询，且不原地修改 vertexList
    final nodes = originalNodes.toList(growable: false);
    final degrees = <Vertex<V>, int>{
      for (final node in nodes) node: graph.degreeOf(node.id).total,
    };
    nodes.sort((a, b) => degrees[b]!.compareTo(degrees[a]!));

    final visited = <Vertex<V>>{};
    final sorted = <Vertex<V>>[];

    for (final startNode in nodes) {
      if (!visited.add(startNode)) continue;
      final queue = <Vertex<V>>[startNode];
      sorted.add(startNode);

      int head = 0;
      while (head < queue.length) {
        for (final v in graph.neighbours(queue[head++].id)) {
          if (visited.add(v)) {
            sorted.add(v);
            queue.add(v);
          }
        }
      }
    }
    return sorted;
  }

  void _sortByDegree(Graph<V, E> graph, List<Vertex<V>> nodes) {
    Map<Vertex<V>, int> degrees = {};
    for (var node in nodes) {
      degrees[node] = graph.degreeOf(node.id).total;
    }
    nodes.sort((a, b) {
      return degrees[b]!.compareTo(degrees[a]!);
    });
  }
}
