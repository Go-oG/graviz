import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

import 'graph_interaction.dart';

/// 聚焦节点或所选子图，缩放遵循坐标相机的范围限制
class GFocusInteraction<V, E> extends GraphInteraction<V, E> {
  final double padding;
  final bool focusOnSelectionChange;

  GFocusInteraction({
    super.markId,
    super.selection,
    super.enable,
    super.events = const [TriggerEvent.tap, TriggerEvent.doubleTap],
    this.padding = 24,
    this.focusOnSelectionChange = false,
  }) {
    if (!padding.isFinite || padding < 0) {
      throw ArgumentError.value(padding, 'padding');
    }
  }

  @override
  void onInit(Context context) {
    super.onInit(context);
    selection?.removeListener(_onSelectionChanged);
    if (focusOnSelectionChange) selection?.addListener(_onSelectionChanged);
  }

  void _onSelectionChanged() {
    if (enable) focusSelection();
  }

  bool focusNode(Vertex<V> node) => _focus(nodes: [node]);

  bool focusSelection() {
    final selected = selection;
    if (selected == null || selected.isEmpty) return false;
    return _focus(nodes: selected.selectedNodes, edges: selected.selectedEdges);
  }

  /// 根据当前几何重新适配全图，不改变布局与选择
  bool fitAll() => _focus(all: true);

  bool _focus({
    Iterable<Vertex<V>> nodes = const [],
    Iterable<Edge<E>> edges = const [],
    bool all = false,
  }) {
    final c = contextOrNull;
    if (!enable || c == null || c.isDisposed) return false;
    final requestedNodes = nodes.toList();
    final requestedEdges = edges.toList();
    final bounds = <CoordView, Rect>{};
    for (final view in graphViews(c)) {
      final runtime = view.renderData;
      if (runtime == null || !view.hasSize || !view.isInteractive) continue;
      final coord = c.viewManager.coordViewOfMark(view.mark);
      if (coord?.worldCamera == null) continue;
      final elements = <MarkElement>[
        if (all)
          ...runtime.vertexElementList
        else
          for (final node in requestedNodes)
            if (identical(runtime.data.vertexOfNull(node.id), node) &&
                runtime.element(node) != null)
              runtime.element(node)!,
        if (all)
          ...runtime.edgeElementList
        else
          for (final edge in requestedEdges)
            if (identical(runtime.data.edgeOfNull(edge.id), edge) &&
                runtime.edgeMap[edge] != null)
              runtime.edgeMap[edge]!,
      ];
      final offset =
          view.globalOffset - coord!.globalOffset - coord.windowBox.topLeft;
      for (final element in elements) {
        if (element.removed || element.shape is EmptyShape) continue;
        final rect = element.boundary.asRect.shift(offset);
        if (!rect.isFinite) continue;
        bounds[coord] = bounds[coord]?.expandToInclude(rect) ?? rect;
        for (final label in element.labels) {
          final labelRect = label.boundary.shift(offset);
          if (labelRect.isFinite) {
            bounds[coord] = bounds[coord]!.expandToInclude(labelRect);
          }
        }
      }
    }
    var changed = false;
    for (final entry in bounds.entries) {
      final camera = entry.key.worldCamera!;
      final width = camera.x.viewSize;
      final height = camera.y.viewSize;
      if (width <= padding * 2 || height <= padding * 2) continue;
      final rect = entry.value;
      final zoom = math.min(
        (width - padding * 2) / math.max(rect.width, 1),
        (height - padding * 2) / math.max(rect.height, 1),
      );
      final minZoom = math.max(camera.x.minZoom, camera.y.minZoom);
      final maxZoom = math.min(camera.x.maxZoom, camera.y.maxZoom);
      if (minZoom > maxZoom) continue;
      camera.batch(() {
        changed =
            camera.zoomAtView(zoom.clamp(minZoom, maxZoom), Offset.zero) ||
            changed;
        changed =
            camera.scrollTo(
              rect.center -
                  Offset(
                    width / (2 * camera.x.zoom),
                    height / (2 * camera.y.zoom),
                  ),
            ) ||
            changed;
      });
      entry.key.repaint();
    }
    return changed;
  }

  @override
  void onTap(Context c, GestureEvent event) {
    final hit = hitNode(c, event.position);
    if (!enable || hit == null) return;
    if (selection?.containsNode(hit.node) ?? false) {
      focusSelection();
    } else {
      focusNode(hit.node);
    }
  }

  @override
  void onDoubleTap(Context c, GestureEvent event) {
    if (!enable) return;
    final hit = hitNode(c, event.position);
    if (hit == null) {
      fitAll();
    } else {
      focusNode(hit.node);
    }
  }

  @override
  void onDetach(Context context) {
    selection?.removeListener(_onSelectionChanged);
    super.onDetach(context);
  }
}
