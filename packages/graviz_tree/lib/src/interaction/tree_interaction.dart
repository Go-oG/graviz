import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

import '../basic_tree.dart';
import '../dp/data_provider.dart';
import 'hit_test.dart';
import 'models.dart';
import 'selection.dart';

/// 共用目标筛选、坐标命中与布局生命周期
abstract class TreeInteraction<D> extends Interaction {
  final String? markId;
  final TreeHitStrategy hitStrategy;
  final TreeSelectionModel<D>? selection;
  Context? _boundContext;
  final _viewListeners = <BaseTreeView<D, BaseTreeMark<D>>, VoidCallback>{};

  TreeInteraction({
    this.markId,
    this.selection,
    this.hitStrategy = TreeHitStrategy.deepest,
    required super.events,
    super.enable,
  });

  @protected
  Context? get interactionContext => _boundContext;

  @protected
  Iterable<BaseTreeView<D, BaseTreeMark<D>>> treeViews(Context c) =>
      c.viewManager.markViewMap.values.whereType<BaseTreeView<D, BaseTreeMark<D>>>().where(
        (view) =>
            !view.isDisposed &&
            (markId == null || view.mark.id == markId) &&
            (selection == null ||
                markId != null ||
                _viewListeners.containsKey(view) ||
                identical(
                  view.renderData?.data ?? (view.mark.dataProvider as TreeDataProvider<D>).tree,
                  selection!.tree,
                )),
      );

  @protected
  TreeNodeHitResult<D>? hitNode(Context c, Offset position) {
    _bindViews(c);
    return TreeHitTester<D>(
      markId: markId,
      strategy: hitStrategy,
    ).hitTestAll(treeViews(c), position).whereType<TreeNodeHitResult<D>>().firstOrNull;
  }

  @override
  bool hitTest(Context c, Offset globalOffset) =>
      enable &&
      !isDisposed &&
      treeViews(c).any((view) => view.isInteractive && view.hasSize && view.globalBox.contains(globalOffset));

  @override
  void onInit(Context context) {
    _unbindViews();
    _boundContext = context;
    super.onInit(context);
    _bindViews(context);
  }

  void _bindViews(Context c) {
    for (final view in treeViews(c).toList()) {
      if (_viewListeners.containsKey(view)) continue;
      void listener() {
        if (!view.isDisposed && selection != null && view.renderData != null) {
          selection!.bindTree(view.renderData!.data);
        }
        onTreeLayoutChanged(view);
      }

      _viewListeners[view] = listener;
      view.layoutChanges.addListener(listener);
      if (view.renderData != null && view.isKeyframeReady) listener();
    }
  }

  @protected
  void onTreeLayoutChanged(BaseTreeView<D, BaseTreeMark<D>> view) {}

  void _unbindViews() {
    for (final entry in _viewListeners.entries) {
      entry.key.layoutChanges.removeListener(entry.value);
    }
    _viewListeners.clear();
  }

  @override
  void onDetach(Context context) {
    _unbindViews();
    _boundContext = null;
    super.onDetach(context);
  }
}
