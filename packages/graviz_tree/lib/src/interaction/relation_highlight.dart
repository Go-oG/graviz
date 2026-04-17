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

  TreeRelationHighlightInteraction({
    super.markId,
    super.enable,
    super.hitStrategy,
    super.activeState,
    super.inactiveState,
    super.dimOthers,
    super.events = const [TriggerEvent.hover],
    this.scope = TreeRelationScope.ancestors,
  });

  void highlightNode(BaseTreeView<D, BaseTreeMark<D>> view, TreeNode<D> node) {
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
      TreeRelationScope.descendants => treeSelectionNodes(node, TreeSelectionScope.subtree),
      TreeRelationScope.siblings => node.parent?.children ?? [node],
    };
    replaceHighlightedNodes(view, nodes.where(view.isRenderNode));
  }

  void clear() {
    _targetView = null;
    _rootId = null;
    clearHighlight();
  }

  void _handle(Context c, Offset position) {
    if (!enable || isDisposed) return;
    final hit = hitNode(c, position);
    if (hit == null) {
      clear();
    } else {
      highlightNode(hit.view, hit.node);
    }
  }

  @override
  void onHoverStart(Context c, GestureEvent event) => _handle(c, event.position);

  @override
  void onHoverUpdate(Context c, GestureEvent event) => _handle(c, event.position);

  @override
  void onHoverEnd(Context c, GestureEvent event) => clear();

  @override
  void onTap(Context c, GestureEvent event) => _handle(c, event.position);

  @override
  void onLongPressStart(Context c, GestureEvent event) => _handle(c, event.position);

  @override
  void onTreeLayoutChanged(BaseTreeView<D, BaseTreeMark<D>> view) {
    if (identical(view, _targetView)) {
      invalidateHighlightCache();
      final node = view.renderData?.nodeOfId(_rootId!);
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
