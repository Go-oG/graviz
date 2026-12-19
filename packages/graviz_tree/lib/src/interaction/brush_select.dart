import 'dart:ui';

import 'package:graviz/graviz.dart';

import '../basic_tree.dart';
import 'hit_test.dart';
import 'models.dart';
import 'select.dart';
import 'selection.dart';

/// 复用图表框选组件，将命中节点转换为层级选择
class TreeBrushSelectInteraction<D> extends AbstractBrushInteraction {
  final TreeSelectionModel<D> selection;
  final String? markId;
  final TreeHitStrategy hitStrategy;
  final TreeSelectionScope scope;
  final bool leavesOnly;
  final bool mergeBranches;
  late final TreeSelectInteraction<D> _selectionInteraction;

  TreeBrushSelectInteraction({
    required this.selection,
    required super.brush,
    this.markId,
    this.hitStrategy = TreeHitStrategy.deepest,
    this.scope = TreeSelectionScope.node,
    this.leavesOnly = true,
    this.mergeBranches = true,
    super.extentGetter,
    super.enable,
    super.events,
  }) {
    _selectionInteraction = TreeSelectInteraction<D>(
      selection: selection,
      markId: markId,
      events: const [],
    );
  }

  @override
  void onInit(Context context) {
    super.onInit(context);
    _selectionInteraction.init(context);
  }

  @override
  bool hitTest(Context c, Offset globalOffset) =>
      enable && !isDisposed && _selectionInteraction.hitTest(c, globalOffset);

  @override
  List<CoordView> searchCoords(
    Context c,
    Offset globalOffset, {
    bool useContainerBox = true,
  }) => super
      .searchCoords(c, globalOffset, useContainerBox: useContainerBox)
      .where(
        (coord) =>
            coord.markViews.whereType<BaseTreeView<D, BaseTreeMark<D>>>().any(
              (view) =>
                  (markId == null || view.mark.id == markId) &&
                  identical(view.renderData?.data, selection.tree),
            ),
      )
      .toList();

  @override
  void onScrollStart(Context c, GestureEvent event) {
    if (hitTest(c, event.position)) super.onScrollStart(c, event);
  }

  @override
  void onScrollUpdate(Context c, GestureEvent event) {
    if (enable && !isDisposed) super.onScrollUpdate(c, event);
  }

  @override
  void onScrollEnd(Context c, GestureEvent event) {
    if (enable && !isDisposed) super.onScrollEnd(c, event);
  }

  @override
  void onTap(Context c, GestureEvent event) {
    if (hitTest(c, event.position)) super.onTap(c, event);
  }

  /// 使用全局选区更新模型，可供外部框选组件直接调用
  void selectRect(Context c, CoordView coord, Rect globalRect) {
    if (!enable || isDisposed || c.isDisposed) return;
    final views = coord.markViews
        .whereType<BaseTreeView<D, BaseTreeMark<D>>>()
        .where((view) => identical(view.renderData?.data, selection.tree));
    final hits = TreeHitTester<D>(markId: markId, strategy: hitStrategy)
        .hitTestRect(
          views,
          globalRect,
          strategy: brush.strategy,
          leavesOnly: leavesOnly,
        );
    final nodes = hits
        .where((hit) => hit.isCurrent)
        .map((hit) => hit.node)
        .toSet();
    if (mergeBranches && nodes.length > 1) {
      nodes.removeWhere((node) {
        var parent = node.parent;
        while (parent != null) {
          if (nodes.contains(parent)) return true;
          parent = parent.parent;
        }
        return false;
      });
    }
    selection.replace(nodes: nodes, scope: scope);
  }

  @override
  void didUpdateBrush(Context c, CoordView coord, Rect rect) {
    if (brush.emitChangeDuringUpdate) selectRect(c, coord, rect);
  }

  @override
  void didEndBrush(Context c, CoordView coord, Rect rect) =>
      selectRect(c, coord, rect);

  @override
  void didSyncBrush(Context c, CoordView coord, Rect rect) =>
      selectRect(c, coord, rect);

  @override
  void didCancelBrush(Context c, CoordView coord) => selection.clear();

  @override
  void didRemoveBrush(Context? c, CoordView? coord, bool emit) =>
      selection.clear();

  @override
  void onDetach(Context context) {
    _selectionInteraction.detach(context);
    super.onDetach(context);
  }
}
