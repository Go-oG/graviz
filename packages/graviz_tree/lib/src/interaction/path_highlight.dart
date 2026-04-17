import 'package:graviz/graviz.dart';

import '../basic_tree.dart';
import 'models.dart';
import 'state_interaction.dart';

/// 连续选择两个节点，高亮经过最近公共祖先的唯一路径
class TreePathHighlightInteraction<D> extends TreeStateInteraction<D> {
  BaseTreeView<D, BaseTreeMark<D>>? _targetView;
  String? _startId;
  String? _endId;
  List<TreeNode<D>> _path = const [];

  TreePathHighlightInteraction({
    super.markId,
    super.enable,
    super.hitStrategy,
    super.activeState,
    super.inactiveState,
    super.dimOthers,
    super.events = const [TriggerEvent.tap],
  });

  List<TreeNode<D>> get path => List.unmodifiable(_path);

  bool showPath(BaseTreeView<D, BaseTreeMark<D>> view, TreeNode<D> start, TreeNode<D> end) {
    if (!enable || !view.isRenderNode(start) || !view.isRenderNode(end)) return false;
    final nodes = treeNodePath(start, end);
    if (nodes.isEmpty) return false;
    _targetView = view;
    _startId = view.renderData!.nodeIdGetter(start);
    _endId = view.renderData!.nodeIdGetter(end);
    _path = nodes;
    replaceHighlightedNodes(view, nodes.where(view.isRenderNode));
    return true;
  }

  void clear() {
    _targetView = null;
    _startId = null;
    _endId = null;
    _path = const [];
    clearHighlight();
  }

  @override
  void onTap(Context c, GestureEvent event) {
    if (!hitTest(c, event.position)) return;
    final hit = hitNode(c, event.position);
    if (hit == null) {
      clear();
      return;
    }
    final start = identical(hit.view, _targetView) && _startId != null && _endId == null
        ? hit.runtime.nodeOfId(_startId!)
        : null;
    if (start == null) {
      _targetView = hit.view;
      _startId = hit.runtime.nodeIdGetter(hit.node);
      _endId = null;
      _path = [hit.node];
      replaceHighlightedNodes(hit.view, _path);
    } else {
      showPath(hit.view, start, hit.node);
    }
  }

  @override
  void onTreeLayoutChanged(BaseTreeView<D, BaseTreeMark<D>> view) {
    if (identical(view, _targetView)) {
      invalidateHighlightCache();
      final start = view.renderData?.nodeOfId(_startId!);
      final end = _endId == null ? null : view.renderData?.nodeOfId(_endId!);
      if (view.isDisposed ||
          start == null ||
          !view.isRenderNode(start) ||
          (_endId != null && (end == null || !view.isRenderNode(end)))) {
        clear();
        return;
      }
      _path = end == null ? [start] : treeNodePath(start, end);
      replaceHighlightedNodes(view, _path.where(view.isRenderNode));
      return;
    }
    super.onTreeLayoutChanged(view);
  }
}
