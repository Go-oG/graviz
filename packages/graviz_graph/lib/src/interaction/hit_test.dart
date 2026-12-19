import 'dart:ui';

import 'package:graviz/graviz.dart';

import '../core/runtime.dart';
import '../graph_view.dart';

enum GraphHitType { node, edge }

/// 图元素命中快照，坐标沿用图表事件使用的全局坐标系
sealed class GraphHitResult<V, E> {
  final GraphView<V, E> view;
  final GraphLayoutRuntime<V, E, LayoutAttr, LayoutAttr> runtime;
  final Offset globalPosition;
  final Offset localPosition;

  const GraphHitResult({
    required this.view,
    required this.runtime,
    required this.globalPosition,
    required this.localPosition,
  });

  GraphHitType get type;
  MarkElement get element;

  /// 布局重建、视图销毁或元素被替换后命中结果失效
  bool get isCurrent =>
      !view.isDisposed &&
      !element.removed &&
      identical(view.renderData, runtime) &&
      _containsElement;

  bool get _containsElement;
}

final class GraphNodeHitResult<V, E> extends GraphHitResult<V, E> {
  final Vertex<V> node;
  @override
  final LeafElement element;

  const GraphNodeHitResult({
    required super.view,
    required super.runtime,
    required super.globalPosition,
    required super.localPosition,
    required this.node,
    required this.element,
  });

  @override
  GraphHitType get type => GraphHitType.node;

  @override
  bool get _containsElement =>
      identical(runtime.data.vertexOfNull(node.id), node) &&
      identical(runtime.element(node), element);
}

final class GraphEdgeHitResult<V, E> extends GraphHitResult<V, E> {
  final Edge<E> edge;
  @override
  final MarkElement element;

  const GraphEdgeHitResult({
    required super.view,
    required super.runtime,
    required super.globalPosition,
    required super.localPosition,
    required this.edge,
    required this.element,
  });

  @override
  GraphHitType get type => GraphHitType.edge;

  @override
  bool get _containsElement =>
      identical(runtime.data.edgeOfNull(edge.id), edge) &&
      identical(runtime.edgeMap[edge], element);
}

/// 统一解析图节点与边，高层视图优先，同一视图内节点优先
class GraphHitTester<V, E> {
  final String? markId;

  const GraphHitTester({this.markId});

  GraphHitResult<V, E>? hitTest(
    Iterable<MarkView> views,
    Offset globalPosition,
  ) {
    final hits = hitTestAll(views, globalPosition);
    return hits.isEmpty ? null : hits.first;
  }

  /// 仅解析命中的最高层有效图节点，避免构造和反查全部边结果
  GraphNodeHitResult<V, E>? hitTestNode(
    Iterable<MarkView> views,
    Offset globalPosition,
  ) {
    final graphViews = _sortedGraphViews(views);
    if (graphViews.isEmpty) return null;
    final hits = InteractionUtil.hitElementsByView(graphViews, globalPosition);
    if (hits.isEmpty) return null;
    final entries = hits.entries.toList(growable: false);
    for (var i = entries.length - 1; i >= 0; i--) {
      final entry = entries[i];
      final view = entry.key as GraphView<V, E>;
      final runtime = view.renderData;
      if (runtime == null) continue;
      Offset? local;
      for (final element in entry.value) {
        if (element is! LeafElement || element.removed) continue;
        final node = element.datum.origin;
        if (node is Vertex<V> && identical(runtime.element(node), element)) {
          local ??= view.globalToLocal(globalPosition, includeScroll: true);
          final hit = GraphNodeHitResult<V, E>(
            view: view,
            runtime: runtime,
            globalPosition: globalPosition,
            localPosition: local,
            node: node,
            element: element,
          );
          if (hit.isCurrent) return hit;
        }
      }
    }
    return null;
  }

  List<GraphView<V, E>> _sortedGraphViews(Iterable<MarkView> views) {
    final graphViews = <GraphView<V, E>>[];
    for (final view in views) {
      if (view is GraphView<V, E> &&
          !view.isDisposed &&
          (markId == null || view.mark.id == markId)) {
        graphViews.add(view);
      }
    }
    if (graphViews.length > 1) {
      final order = <GraphView<V, E>, int>{
        for (var i = 0; i < graphViews.length; i++) graphViews[i]: i,
      };
      graphViews.sort((a, b) {
        final zOrder = a.zIndex.compareTo(b.zIndex);
        return zOrder == 0 ? order[a]!.compareTo(order[b]!) : zOrder;
      });
    }
    return graphViews;
  }

  /// 局部坐标包含视口的缩放和平移，元素顺序沿用视图的命中顺序
  List<GraphHitResult<V, E>> hitTestAll(
    Iterable<MarkView> views,
    Offset globalPosition,
  ) {
    final graphViews = _sortedGraphViews(views);
    if (graphViews.isEmpty) return const [];
    final hits = InteractionUtil.hitElementsByView(graphViews, globalPosition);
    if (hits.isEmpty) return const [];
    final result = <GraphHitResult<V, E>>[];
    final entries = hits.entries.toList(growable: false);
    for (var i = entries.length - 1; i >= 0; i--) {
      final entry = entries[i];
      final view = entry.key as GraphView<V, E>;
      final runtime = view.renderData;
      if (runtime == null) continue;
      final local = view.globalToLocal(globalPosition, includeScroll: true);
      final edges = <GraphEdgeHitResult<V, E>>[];
      for (final element in entry.value) {
        if (element is! MarkElement || element.removed) continue;
        if (element is LeafElement) {
          final node = element.datum.origin;
          if (node is Vertex<V> && identical(runtime.element(node), element)) {
            final hit = GraphNodeHitResult<V, E>(
              view: view,
              runtime: runtime,
              globalPosition: globalPosition,
              localPosition: local,
              node: node,
              element: element,
            );
            if (hit.isCurrent) result.add(hit);
            continue;
          }
        }
        final edge = _edgeOfElement(runtime, element);
        if (edge != null) {
          final hit = GraphEdgeHitResult<V, E>(
            view: view,
            runtime: runtime,
            globalPosition: globalPosition,
            localPosition: local,
            edge: edge,
            element: element,
          );
          if (hit.isCurrent) edges.add(hit);
        }
      }
      result.addAll(edges);
    }
    return result;
  }

  Edge<E>? _edgeOfElement(
    GraphLayoutRuntime<V, E, LayoutAttr, LayoutAttr> runtime,
    MarkElement element,
  ) {
    final edge = runtime.data.edgeOfNull(element.id);
    if (edge != null && identical(runtime.edgeMap[edge], element)) return edge;
    // 自定义边元素的标识可能不同于图数据中的边标识，使用 O(1) 反向索引表
    return runtime.edgeOfElement(element);
  }
}
