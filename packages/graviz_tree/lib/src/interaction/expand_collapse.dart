import 'package:graviz/graviz.dart';

import '../basic_tree.dart';
import '../tree/node_shape.dart';
import 'tree_interaction.dart';

/// 仅对声明支持展开折叠的布局生效
class TreeExpandCollapseInteraction<D> extends TreeInteraction<D> {
  final bool badgeOnly;

  TreeExpandCollapseInteraction.badge({super.markId, super.enable})
    : badgeOnly = true,
      super(events: const [TriggerEvent.tap]);

  TreeExpandCollapseInteraction({
    this.badgeOnly = false,
    super.markId,
    super.enable,
    super.hitStrategy,
    super.events = const [TriggerEvent.doubleTap],
  });

  @override
  Iterable<BaseTreeView<D, BaseTreeMark<D>>> treeViews(Context c) => super
      .treeViews(c)
      .where((view) => view.mark.transformLayout.supportExpandCollapse);

  bool toggleNode(TreeNode<D> node) {
    final c = interactionContext;
    if (!enable || c == null || c.isDisposed) return false;
    for (final view in treeViews(c)) {
      if (view.isRenderNode(node)) {
        return view.mark.expansionController.toggle(node);
      }
    }
    return false;
  }

  void _handle(Context c, GestureEvent event) {
    if (!hitTest(c, event.position)) return;
    final hit = hitNode(c, event.position);
    if (hit == null) return;
    if (badgeOnly) {
      final shape = hit.element.shape;
      if (shape is! TreeNodeShape || !shape.hitsBadge(hit.localPosition)) {
        return;
      }
    }
    hit.view.mark.expansionController.toggle(hit.node);
  }

  @override
  void onTap(Context c, GestureEvent event) => _handle(c, event);

  @override
  void onDoubleTap(Context c, GestureEvent event) => _handle(c, event);

  @override
  void onLongPressStart(Context c, GestureEvent event) => _handle(c, event);
}
