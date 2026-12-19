import 'dart:ui';

import 'package:graviz/graviz.dart';

import '../graph_view.dart';
import 'runtime.dart';

abstract class GraphLayout<RV, RE, VL extends LayoutAttr, EL extends LayoutAttr>
    extends
        MarkLayout<
          Graph<RV, RE>,
          Vertex<RV>,
          Edge<RE>,
          GraphLayoutRuntime<RV, RE, VL, EL>
        > {
  final Fun2<Vertex<RV>, Size>? nodeSizeFun;
  final Fun2<List<Vertex<RV>>, Map<Vertex<RV>, double>>? sort;
  final Fun2<Vertex<RV>, double>? nodeSpaceFun;

  const GraphLayout({this.sort, this.nodeSpaceFun, this.nodeSizeFun});

  EL buildEdgeAttr(Edge<RE> edge);

  VL buildVertexAttr(LeafElement ele, Vertex<RV> vertex);

  /// 获取节点在视图内容坐标系中的拖拽位置，返回空时不参与拖拽
  Offset? nodeDragPosition(
    GraphLayoutRuntime<RV, RE, VL, EL> runtime,
    Vertex<RV> node,
  ) {
    final attr = runtime[node];
    if (attr is! OffsetLayoutAttr || !attr.hasPosition) return null;
    final off = attr.layoutOffset;
    if (off == null) {
      final center = attr.center;
      return center.dx.isFinite && center.dy.isFinite ? center : null;
    }
    final center = attr.center;
    final dx = center.dx + off.dx;
    final dy = center.dy + off.dy;
    return dx.isFinite && dy.isFinite ? Offset(dx, dy) : null;
  }

  /// 开始拖拽时暂停布局和过渡动画，默认保留手动调整的位置
  void startNodeDrag(
    GraphView<RV, RE> view,
    GraphLayoutRuntime<RV, RE, VL, EL> runtime,
    Vertex<RV> node,
  ) {
    stopLayout();
    view.cancelLayoutRun();
    view.inAnimation = false;
  }

  /// 将内容坐标写入节点布局，自定义坐标属性可重写此方法
  void dragNode(
    GraphView<RV, RE> view,
    GraphLayoutRuntime<RV, RE, VL, EL> runtime,
    Vertex<RV> node,
    Offset position,
  ) {
    final attr = runtime[node];
    if (attr is! OffsetLayoutAttr) return;
    final point = position - (attr.layoutOffset ?? Offset.zero);
    attr.x = point.dx;
    attr.y = point.dy;
    if (runtime.pinnedPositions.containsKey(node.id)) {
      runtime.pinnedPositions[node.id] = position;
    }
  }

  /// 释放或取消拖拽时恢复布局特有的状态
  void endNodeDrag(
    GraphView<RV, RE> view,
    GraphLayoutRuntime<RV, RE, VL, EL> runtime,
    Vertex<RV> node,
  ) {}

  bool isNodePinned(
    GraphLayoutRuntime<RV, RE, VL, EL> runtime,
    Vertex<RV> node,
  ) => runtime.pinnedPositions.containsKey(node.id);

  /// 固定节点时保存内容坐标，布局重建后仍然有效
  bool pinNode(
    GraphView<RV, RE> view,
    GraphLayoutRuntime<RV, RE, VL, EL> runtime,
    Vertex<RV> node,
  ) {
    final position = nodeDragPosition(runtime, node);
    if (position == null) return false;
    runtime.releasedPins.remove(node.id);
    runtime.pinnedPositions[node.id] = position;
    applyNodePin(view, runtime, node);
    return true;
  }

  bool unpinNode(GraphLayoutRuntime<RV, RE, VL, EL> runtime, Vertex<RV> node) =>
      runtime.pinnedPositions.remove(node.id) != null;

  /// 视图内是否存在通过交互固定的节点，用于热路径快速跳过
  bool hasNodePins(GraphLayoutRuntime<RV, RE, VL, EL> runtime) =>
      runtime.pinnedPositions.isNotEmpty;

  /// 布局迭代和形状刷新时重新应用固定位置
  void applyNodePin(
    GraphView<RV, RE> view,
    GraphLayoutRuntime<RV, RE, VL, EL> runtime,
    Vertex<RV> node,
  ) {
    final position = runtime.pinnedPositions[node.id];
    if (position != null) dragNode(view, runtime, node, position);
  }

  /// 固定状态改变后由动态布局决定是否重新启动模拟
  void onNodePinChanged(
    GraphView<RV, RE> view,
    GraphLayoutRuntime<RV, RE, VL, EL> runtime,
  ) {
    if (isDynamicLayout) view.requestLayout(LayoutReason.other);
  }

  @override
  GraphLayoutRuntime<RV, RE, VL, EL> invert(
    Context context,
    Mark mark,
    Graph<RV, RE> data,
    List<LeafElement> nodeList,
    GraphLayoutRuntime<RV, RE, VL, EL>? oldDR,
  ) {
    Map<Vertex<RV>, LeafElement> vertexMap = {};
    for (var ele in nodeList) {
      final vertex = ele.datum.origin;
      if (vertex is Vertex<RV>) {
        vertexMap[vertex] = ele;
      }
    }

    final dr = GraphLayoutRuntime<RV, RE, VL, EL>(
      context: context,
      mark: mark,
      data: data,
      vertexNodeMap: vertexMap,
      edgeMap: <Edge<RE>, MarkElement>{},
      vertexBuilder: buildVertexAttr,
      edgeBuilder: buildEdgeAttr,
    );

    for (var e in data.edgeIterator) {
      final oldAttr = oldDR?.edgeMap[e]?.attr;
      dr.setEdgeAttr(
        e,
        oldAttr is EL ? (oldAttr..updateNode(e)) : buildEdgeAttr(e),
      );
    }

    if (oldDR == null) {
      return dr;
    }

    for (final entry in oldDR.pinnedPositions.entries) {
      if (data.hasVertex(entry.key)) {
        dr.pinnedPositions[entry.key] = entry.value;
      }
    }
    dr.releasedPins.addAll(oldDR.releasedPins.where(data.hasVertex));

    for (var v in data.vertexIterator) {
      final oldAttr = oldDR.vertexNodeMap[v]?.attr;
      if (oldAttr is VL) {
        dr[v] = oldAttr..updateNode(v);
      }
    }
    return dr;
  }

  void sortIfNeed(List<Vertex<RV>> list) {
    if (sort != null) {
      final Map<Vertex<RV>, double> sortMap = sort!.call(list);
      list.sort((a, b) {
        return (sortMap[a] ?? 0).compareTo((sortMap[b] ?? 0));
      });
    }
  }

  double getNodeSpace(Vertex<RV> node, [double defaultValue = 0]) {
    return nodeSpaceFun?.call(node) ?? defaultValue;
  }

  Size getNodeSize(
    LeafElement ele,
    Vertex<RV> node, [
    Size defaultValue = const Size.square(24),
  ]) {
    if (nodeSizeFun != null) {
      return nodeSizeFun!.call(node);
    }

    final datum = ele.datum;
    final size = datum.size;
    if (size != null) {
      return size;
    }
    if (datum.width == null && datum.height == null) {
      return defaultValue;
    }
    double width, height;
    if (datum.width != null && datum.width! > 0) {
      width = datum.width!;
    } else {
      width = defaultValue.width;
    }
    if (datum.height != null && datum.height! > 0) {
      height = datum.height!;
    } else {
      height = defaultValue.height;
    }

    return Size(width, height);
  }
}

Size graphDefaultSizeFun<V>(Vertex<V> v) => const Size.square(24);
