import 'dart:ui';

import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import 'constraint_layout.dart';
import 'engine/constraint_node.dart';
import 'engine/measurement.dart';
import 'engine/types.dart';

/// 为关系图中的顶点配置约束，辅助节点仅参与计算
class GraphConstraintLayout<V, E> extends RectStaticGraphLayout<V, E> {
  final void Function(Vertex<V> vertex, ConstraintNode node) configure;
  final List<ConstraintNode> helpers;
  final TextDirection textDirection;
  final SizeMode parentWidthMode;
  final SizeMode parentHeightMode;

  GraphConstraintLayout({
    required this.configure,
    List<ConstraintNode> helpers = const [],
    this.textDirection = TextDirection.ltr,
    this.parentWidthMode = SizeMode.fixed,
    this.parentHeightMode = SizeMode.fixed,
    super.nodeSizeFun,
    super.nodeSpaceFun,
    super.sort,
  }) : helpers = List.unmodifiable(helpers);

  @override
  GRectRuntime<V, E> invert(
    Context context,
    Mark mark,
    Graph<V, E> data,
    List<LeafElement> nodeList,
    GRectRuntime<V, E>? oldDR,
  ) {
    final nodes = <String, ConstraintNode>{};
    final elements = <Vertex<V>, LeafElement>{};
    for (final element in nodeList) {
      final vertex = element.datum.origin as Vertex<V>;
      final node = ConstraintNode(id: vertex.id, rawNode: vertex, intrinsicSize: getNodeSize(element, vertex));
      configure(vertex, node);
      nodes[node.id] = node;
      elements[vertex] = element;
    }
    final runtime = ConstraintGraphLayoutRuntime<V, E>(
      context: context,
      mark: mark,
      data: data,
      vertexNodeMap: elements,
      edgeMap: {},
      vertexBuilder: buildVertexAttr,
      edgeBuilder: buildEdgeAttr,
      nodes: nodes,
    );
    // 在布局差异计算前创建边，保证新增边也参与生命周期和动画
    for (final edge in runtime.edgeList) {
      final source = nodes[edge.from];
      final target = nodes[edge.to];
      if (source != null &&
          target != null &&
          constraintVisibility(source) == Visibility.visible &&
          constraintVisibility(target) == Visibility.visible) {
        runtime.edgeAttr(edge);
      }
    }
    return runtime;
  }

  @override
  void onLayout(CoreMarkView view, GRectRuntime<V, E> layout, LayoutCallback callback) {
    final runtime = layout as ConstraintGraphLayoutRuntime<V, E>;
    final measured = measureConstraintNodes(
      [...runtime.nodes.values, ...helpers.map((node) => node.copyWith())],
      textDirection: textDirection,
      parentWidthMode: parentWidthMode,
      parentHeightMode: parentHeightMode,
      constraints: BoxConstraints(maxWidth: view.width, maxHeight: view.height),
    );
    runtime.parentSize = measured.size;
    final result = measured.nodes;
    final vertices = runtime.vertexNodeMap.keys.toList();
    sortIfNeed(vertices);
    for (final vertex in vertices) {
      layout[vertex].fill(result[vertex.id]!.rect);
    }
    for (final edge in runtime.edgeMap.keys) {
      final source = result[edge.from];
      final target = result[edge.to];
      if (source == null || target == null || !source.isVisible || !target.isVisible) {
        continue;
      }
      layout.edgeAttr(edge)
        ..startX = Normalized(source.rect.center.dx)
        ..startY = Normalized(source.rect.center.dy)
        ..endX = Normalized(target.rect.center.dx)
        ..endY = Normalized(target.rect.center.dy);
    }
  }
}

class ConstraintGraphLayoutRuntime<V, E> extends GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> {
  final Map<String, ConstraintNode> nodes;
  Size parentSize = Size.zero;

  ConstraintGraphLayoutRuntime({
    required super.context,
    required super.mark,
    required super.data,
    required super.vertexNodeMap,
    required super.edgeMap,
    required super.vertexBuilder,
    required super.edgeBuilder,
    required this.nodes,
  });

  @override
  Iterable<LeafElement> get vertexElementList => vertexNodeMap.entries
      .where((entry) => constraintVisibility(nodes[entry.key.id]!) == Visibility.visible)
      .map((entry) => entry.value);
}
