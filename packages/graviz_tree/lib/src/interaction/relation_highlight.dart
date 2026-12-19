import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

import '../basic_tree.dart';
import 'models.dart';
import 'state_interaction.dart';

/// 根据祖先、后代或兄弟关系高亮节点与关联边
class TreeRelationHighlightInteraction<D> extends TreeStateInteraction<D> {
  final TreeRelationScope scope;
  BaseTreeView<D, BaseTreeMark<D>>? _targetView;
  String? _rootId;
  Timer? _gapTimer;
  BaseTreeView<D, BaseTreeMark<D>>? _overlayView;

  /// Above this many elements, use a transient layer instead of per-element
  /// inactive states. Set to null when observing individual hover states.
  final int? overlayThreshold;
  final Duration hoverGapDelay;

  TreeRelationHighlightInteraction({
    super.markId,
    super.enable,
    super.hitStrategy,
    super.activeState,
    super.inactiveState,
    super.dimOthers,
    super.events = const [TriggerEvent.hover],
    this.scope = TreeRelationScope.ancestors,
    this.overlayThreshold = 256,
    this.hoverGapDelay = const Duration(milliseconds: 36),
  });

  void highlightNode(BaseTreeView<D, BaseTreeMark<D>> view, TreeNode<D> node) {
    _cancelGapTimer();
    if (!enable || !view.isRenderNode(node)) return;
    final id = view.renderData!.nodeIdGetter(node);
    if (identical(_targetView, view) && _rootId == id) return;
    _targetView = view;
    _rootId = id;
    _apply(view, node);
  }

  void _apply(BaseTreeView<D, BaseTreeMark<D>> view, TreeNode<D> node) {
    final Iterable<TreeNode<D>> nodes = switch (scope) {
      TreeRelationScope.ancestors => [node, ...node.ancestors],
      TreeRelationScope.descendants => treeSelectionNodes(
        node,
        TreeSelectionScope.subtree,
      ),
      TreeRelationScope.siblings => node.parent?.children ?? [node],
    };
    final useOverlay =
        dimOthers &&
        activeState == NodeState.active &&
        inactiveState == NodeState.inactive &&
        view.mark.stateResolver == StateResolvers.defaultResolver &&
        overlayThreshold != null &&
        view.elementStore.elementAllCount > overlayThreshold!;
    if (!identical(view, _overlayView) || !useOverlay) _clearOverlay();
    if (useOverlay) {
      if (_overlayView == null) clearHighlight();
      _overlayView = view;
      view.setHighlightLayer(
        this,
        Set<TreeNode<D>>.identity()..addAll(nodes.where(view.isRenderNode)),
      );
    } else {
      replaceHighlightedNodes(view, nodes.where(view.isRenderNode));
    }
  }

  void _cancelGapTimer() {
    _gapTimer?.cancel();
    _gapTimer = null;
  }

  void _clearOverlay() {
    _overlayView?.setHighlightLayer(this, {});
    _overlayView = null;
  }

  @override
  void clearHighlight() {
    _cancelGapTimer();
    _clearOverlay();
    super.clearHighlight();
  }

  void clear() {
    _targetView = null;
    _rootId = null;
    clearHighlight();
  }

  void _handle(Context c, Offset position, {bool hover = false}) {
    if (!enable || isDisposed) return;
    final hit = hitNode(c, position);
    if (hit == null) {
      if (hover &&
          dimOthers &&
          _targetView != null &&
          hoverGapDelay > Duration.zero) {
        _gapTimer ??= Timer(hoverGapDelay, clear);
      } else {
        clear();
      }
    } else {
      highlightNode(hit.view, hit.node);
    }
  }

  @override
  void onHoverStart(Context c, GestureEvent event) =>
      _handle(c, event.position);

  @override
  void onHoverUpdate(Context c, GestureEvent event) =>
      _handle(c, event.position, hover: true);

  @override
  void onHoverEnd(Context c, GestureEvent event) => clear();

  @override
  void onTap(Context c, GestureEvent event) => _handle(c, event.position);

  @override
  void onLongPressStart(Context c, GestureEvent event) =>
      _handle(c, event.position);

  @override
  void onDetach(Context context) {
    _targetView = null;
    _rootId = null;
    super.onDetach(context);
  }

  @override
  void onTreeLayoutChanged(BaseTreeView<D, BaseTreeMark<D>> view) {
    if (identical(view, _targetView)) {
      invalidateHighlightCache();
      final rootId = _rootId;
      final node = rootId == null ? null : view.renderData?.nodeOfId(rootId);
      if (view.isDisposed || node == null || !view.isRenderNode(node)) {
        clear();
        return;
      }
      _apply(view, node);
      return;
    }
    super.onTreeLayoutChanged(view);
  }
}
