import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import 'constraint_set.dart';
import 'engine/constraint_node.dart';
import 'engine/measurement.dart';
import 'engine/types.dart';
import 'motion.dart';
import 'motion_binding.dart';

/// 为关系图中的顶点配置约束，辅助节点仅参与计算
class GraphConstraintLayout<V, E> extends RectStaticGraphLayout<V, E> {
  final void Function(Vertex<V> vertex, ConstraintNode node) configure;
  final List<ConstraintNode> helpers;
  final ConstraintSet? constraintSet;
  final TextDirection textDirection;
  final SizeMode parentWidthMode;
  final SizeMode parentHeightMode;

  GraphConstraintLayout({
    required this.configure,
    List<ConstraintNode> helpers = const [],
    this.constraintSet,
    this.textDirection = TextDirection.ltr,
    this.parentWidthMode = SizeMode.fixed,
    this.parentHeightMode = SizeMode.fixed,
    super.nodeSizeFun,
    super.nodeSpaceFun,
    super.sort,
  }) : helpers = List.unmodifiable(helpers);

  MotionGraphConstraintLayout<V, E> animated(MotionController controller) =>
      MotionGraphConstraintLayout(this, controller);

  @override
  GRectRuntime<V, E> invert(
    Context context,
    Mark mark,
    Graph<V, E> data,
    List<LeafElement> nodeList,
    GRectRuntime<V, E>? oldDR,
  ) => _runtime(context, mark, data, nodeList, animated: false);

  ConstraintGraphLayoutRuntime<V, E> _runtime(
    Context context,
    Mark mark,
    Graph<V, E> data,
    List<LeafElement> nodeList, {
    required bool animated,
  }) {
    final nodes = <String, ConstraintNode>{};
    final elements = <Vertex<V>, LeafElement>{};
    for (final element in nodeList) {
      final vertex = element.datum.origin as Vertex<V>;
      final node = ConstraintNode(
        id: vertex.id,
        rawNode: vertex,
        intrinsicSize: getNodeSize(element, vertex),
      );
      configure(vertex, node);
      constraintSet?.applyTo(node);
      nodes[node.id] = node;
      elements[vertex] = element;
    }
    final helperNodes = [
      for (final helper in helpers) helper.copyWith(),
      if (constraintSet != null)
        for (final data in constraintSet!.allHelpers)
          createConstraintNode(data, null),
    ];
    for (final helper in helperNodes) {
      constraintSet?.applyTo(helper);
    }
    if (!animated) {
      prepareConstraintNodes([...nodes.values, ...helperNodes], textDirection);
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
      helpers: helperNodes,
    );
    // 在布局差异计算前创建边，保证新增边也参与生命周期和动画
    for (final edge in runtime.edgeList) {
      final source = nodes[edge.from];
      final target = nodes[edge.to];
      if (source != null &&
          target != null &&
          (animated || (source.isVisible && target.isVisible))) {
        runtime.edgeAttr(edge);
      }
    }
    return runtime;
  }

  @override
  void onLayout(
    CoreMarkView view,
    GRectRuntime<V, E> layout,
    LayoutCallback callback,
  ) {
    final runtime = layout as ConstraintGraphLayoutRuntime<V, E>;
    final measured = measureConstraintNodes(
      [...runtime.nodes.values, ...runtime.helpers],
      textDirection: textDirection,
      parentWidthMode: parentWidthMode,
      parentHeightMode: parentHeightMode,
      constraints: BoxConstraints(maxWidth: view.width, maxHeight: view.height),
    );
    runtime.parentSize = measured.size;
    _applyGeometry(runtime);
  }

  void _applyGeometry(ConstraintGraphLayoutRuntime<V, E> runtime) {
    final result = runtime.nodes;
    final vertices = runtime.vertexNodeMap.keys.toList();
    sortIfNeed(vertices);
    for (final vertex in vertices) {
      runtime[vertex].fill(result[vertex.id]!.rect);
    }
    for (final edge in runtime.edgeMap.keys) {
      final source = result[edge.from];
      final target = result[edge.to];
      if (source == null ||
          target == null ||
          !source.isVisible ||
          !target.isVisible) {
        continue;
      }
      runtime.edgeAttr(edge)
        ..startX = Normalized(source.rect.center.dx)
        ..startY = Normalized(source.rect.center.dy)
        ..endX = Normalized(target.rect.center.dx)
        ..endY = Normalized(target.rect.center.dy);
    }
  }
}

class ConstraintGraphLayoutRuntime<V, E>
    extends GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> {
  final Map<String, ConstraintNode> nodes;
  final List<ConstraintNode> helpers;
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
    this.helpers = const [],
  });

  @override
  Iterable<LeafElement> get vertexElementList => vertexNodeMap.entries
      .where((entry) => nodes[entry.key.id]!.isVisible)
      .map((entry) => entry.value);

  @override
  Iterable<MarkElement> get edgeElementList => edgeMap.entries
      .where(
        (entry) =>
            nodes[entry.key.from]?.isVisible == true &&
            nodes[entry.key.to]?.isVisible == true,
      )
      .map((entry) => entry.value);

  @override
  Iterable<MarkElement> get ownedElementList => edgeMap.values;
}

/// 逐帧更新顶点、关联边端点和可见集合。
class MotionGraphConstraintLayout<V, E>
    extends GraphLayout<V, E, Rect2LayoutAttr, LineLayoutAttr> {
  final GraphConstraintLayout<V, E> layout;
  final MotionBinding _binding;

  MotionGraphConstraintLayout(this.layout, MotionController controller)
    : _binding = MotionBinding(controller),
      super(
        nodeSizeFun: layout.nodeSizeFun,
        nodeSpaceFun: layout.nodeSpaceFun,
        sort: layout.sort,
      );

  @override
  bool get isDynamicLayout => true;

  @override
  Rect2LayoutAttr buildVertexAttr(LeafElement element, Vertex<V> vertex) =>
      layout.buildVertexAttr(element, vertex);

  @override
  LineLayoutAttr buildEdgeAttr(Edge<E> edge) => layout.buildEdgeAttr(edge);

  @override
  GRectRuntime<V, E> invert(
    Context context,
    Mark mark,
    Graph<V, E> data,
    List<LeafElement> nodeList,
    GRectRuntime<V, E>? oldDR,
  ) => layout._runtime(context, mark, data, nodeList, animated: true);

  @override
  void doLayout(
    CoreMarkView view,
    GRectRuntime<V, E> dr,
    LayoutCallback refresher,
  ) {
    final runtime = dr as ConstraintGraphLayoutRuntime<V, E>;
    _binding.start(
      view: view,
      callback: refresher,
      templates: [...runtime.nodes.values, ...runtime.helpers],
      elements: {
        for (final item in runtime.vertexNodeMap.entries)
          runtime.nodes[item.key.id]!: item.value,
      },
      textDirection: layout.textDirection,
      parentWidthMode: layout.parentWidthMode,
      parentHeightMode: layout.parentHeightMode,
      apply: (frame) {
        runtime.parentSize = frame.size;
        layout._applyGeometry(runtime);
      },
      afterBuild: (frame) {
        for (final entry in runtime.edgeMap.entries) {
          final edge = entry.key;
          entry.value.shape.alpha = math.min(
            frame[edge.from].opacity,
            frame[edge.to].opacity,
          );
        }
      },
    );
  }

  @override
  void stopLayout() => _binding.stop();
}
