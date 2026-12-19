import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

import 'models.dart';
import 'tree_interaction.dart';

/// 根据当前可见几何聚焦，相机缩放遵循坐标系的范围限制
class TreeFocusInteraction<D> extends TreeInteraction<D> {
  final double padding;
  final bool focusSubtreeOnHit;
  final bool focusOnSelectionChange;

  TreeFocusInteraction({
    super.markId,
    super.selection,
    super.enable,
    super.hitStrategy,
    super.events = const [TriggerEvent.doubleTap],
    this.padding = 24,
    this.focusSubtreeOnHit = false,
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

  bool focusNode(TreeNode<D> node) => _focus([node]);

  bool focusSubtree(TreeNode<D> node) =>
      _focus(treeSelectionNodes(node, TreeSelectionScope.subtree));

  bool focusSelection() => _focus(selection?.selectedNodes ?? const []);

  bool fitAll() => _focus(const [], all: true);

  bool _focus(Iterable<TreeNode<D>> nodes, {bool all = false}) {
    final c = interactionContext;
    if (!enable || isDisposed || c == null || c.isDisposed) return false;
    final requested = nodes.toSet();
    final bounds = <CoordView, Rect>{};
    for (final view in treeViews(c)) {
      final runtime = view.renderData;
      if (runtime == null || !view.hasSize || !view.isInteractive) continue;
      final coord = view.coord;
      if (coord.worldCamera == null) continue;
      final offset =
          view.globalOffset - coord.globalOffset - coord.windowBox.topLeft;
      final elements = all
          ? view.getAllElements().whereType<LeafElement>()
          : requested
                .where(view.isRenderNode)
                .map(runtime.element)
                .whereType<LeafElement>();
      for (final element in elements) {
        if (element.removed) continue;
        // 仅绘制叶节点时，隐藏父节点仍使用布局几何支持聚焦
        final boundary = element.shape is EmptyShape
            ? (view.onlyDrawLeaves ? element.attr?.createBoundary(view) : null)
            : element.boundary;
        if (boundary == null) continue;
        final rect = boundary.asRect.shift(offset);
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

  void _handle(Context c, GestureEvent event) {
    if (!hitTest(c, event.position)) return;
    final hit = hitNode(c, event.position);
    if (hit == null) {
      fitAll();
    } else if (focusSubtreeOnHit) {
      focusSubtree(hit.node);
    } else {
      focusNode(hit.node);
    }
  }

  @override
  void onTap(Context c, GestureEvent event) => _handle(c, event);

  @override
  void onDoubleTap(Context c, GestureEvent event) => _handle(c, event);

  @override
  void onLongPressStart(Context c, GestureEvent event) => _handle(c, event);

  @override
  void onDetach(Context context) {
    selection?.removeListener(_onSelectionChanged);
    super.onDetach(context);
  }
}
