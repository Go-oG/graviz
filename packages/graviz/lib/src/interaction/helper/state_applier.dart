import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 通用图元状态应用器：负责切换图元状态并计算变更前后的合并脏区
class ElementStateApplier {
  const ElementStateApplier();

  bool clear(Element element) => element.removeStates(const [NodeState.active, NodeState.inactive]);

  bool setActive(Element element) => element.addAndRemoveState(NodeState.active, NodeState.inactive);

  bool setInactive(Element element) => element.addAndRemoveState(NodeState.inactive, NodeState.active);

  /// 应用元素状态并返回状态变化覆盖的脏区（包含描边、阴影和标签范围）
  Rect? applyState(Element element, bool Function(Element element) apply) {
    final oldBounds = InteractionUtil.elementBoundsOf(element);
    if (!apply(element)) {
      return null;
    }
    final nextBounds = InteractionUtil.elementBoundsOf(element);
    return InteractionUtil.unionDirtyBounds(oldBounds, nextBounds);
  }

  /// 应用元素状态并将产生的脏区追加到按 [MarkView] 分组的脏区表中
  void applyToDirty(
    Map<MarkView, List<Rect>> dirty,
    MarkView? view,
    Element element,
    bool Function(Element element) apply,
  ) {
    if (view == null) return;
    final dirtyRect = applyState(element, apply);
    if (dirtyRect != null) {
      dirty.putIfAbsent(view, () => <Rect>[]).add(dirtyRect);
    }
  }
}
