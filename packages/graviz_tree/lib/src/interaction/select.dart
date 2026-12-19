import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart';

import '../basic_tree.dart';
import 'models.dart';
import 'selection.dart';
import 'state_interaction.dart';

/// 使用选择模型驱动节点与分支选择，支持修饰键追加选择
class TreeSelectInteraction<D> extends TreeStateInteraction<D> {
  final TreeSelectionScope scope;
  final bool multiSelect;
  final bool toggleOnHit;
  final bool clearOnMiss;
  final bool additiveOnModifier;

  TreeSelectInteraction({
    required TreeSelectionModel<D> selection,
    super.markId,
    super.enable,
    super.hitStrategy,
    super.dimOthers,
    super.events = const [TriggerEvent.tap],
    super.activeState = NodeState.selected,
    super.inactiveState = NodeState.unselected,
    this.scope = TreeSelectionScope.node,
    this.multiSelect = false,
    this.toggleOnHit = true,
    this.clearOnMiss = true,
    this.additiveOnModifier = true,
  }) : super(selection: selection);

  TreeSelectionModel<D> get model => selection!;

  @override
  void onInit(Context context) {
    super.onInit(context);
    model.removeListener(refreshSelection);
    model.addListener(refreshSelection);
    refreshSelection();
  }

  void refreshSelection() {
    final c = interactionContext;
    if (c == null || c.isDisposed) return;
    final selected = model.selectedNodes;
    var hasView = false;
    for (final view in treeViews(c)) {
      putHighlightedNodes(view, selected);
      hasView = true;
    }
    if (hasView) {
      refreshHighlight();
    }
  }

  void _handle(Context c, GestureEvent event) {
    if (!hitTest(c, event.position)) return;
    final hit = hitNode(c, event.position);
    if (hit == null) {
      if (clearOnMiss) model.clear();
      return;
    }
    final keyboard = HardwareKeyboard.instance;
    final additive =
        multiSelect ||
        (additiveOnModifier &&
            (keyboard.isControlPressed || keyboard.isMetaPressed));
    if (additive) {
      if (toggleOnHit) {
        model.toggle(nodes: [hit.node], scope: scope);
      } else {
        model.add(nodes: [hit.node], scope: scope);
      }
    } else if (toggleOnHit &&
        model.selectedRoots.length == 1 &&
        model.selectedRoots.contains(hit.node)) {
      model.clear();
    } else {
      model.selectHit(hit, scope: scope);
    }
  }

  @override
  void onTap(Context c, GestureEvent event) => _handle(c, event);

  @override
  void onDoubleTap(Context c, GestureEvent event) => _handle(c, event);

  @override
  void onLongPressStart(Context c, GestureEvent event) => _handle(c, event);

  @override
  void onTreeLayoutChanged(BaseTreeView<D, BaseTreeMark<D>> view) {
    invalidateHighlightCache();
    final c = interactionContext;
    if (c != null && !c.isDisposed) {
      final selected = model.selectedNodes;
      for (final v in treeViews(c)) {
        putHighlightedNodes(v, selected);
      }
    }
    super.onTreeLayoutChanged(view);
  }

  @override
  void onDetach(Context context) {
    model.removeListener(refreshSelection);
    super.onDetach(context);
  }
}
