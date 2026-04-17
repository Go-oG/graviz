import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

import '../graph_view.dart';
import '../dp/data_provider.dart';
import 'hit_test.dart';
import 'selection.dart';

/// 图交互共用的视图筛选、命中和布局生命周期
abstract class GraphInteraction<V, E> extends Interaction {
  final String? markId;
  final GSelectionModel<V, E>? selection;
  Context? _boundContext;
  final _viewListeners = <GraphView<V, E>, VoidCallback>{};

  GraphInteraction({this.markId, this.selection, required super.events, super.enable});

  @protected
  Context? get interactionContext => _boundContext;

  @protected
  Iterable<GraphView<V, E>> graphViews(Context c) =>
      c.viewManager.markViewMap.values.whereType<GraphView<V, E>>().where(
        (view) =>
            !view.isDisposed &&
            (markId == null || view.mark.id == markId) &&
            (selection == null ||
                identical(
                  view.renderData?.data ?? (view.mark.dataProvider as GraphDataProvider<V, E>).graph,
                  selection!.graph,
                )),
      );

  @protected
  GraphNodeHitResult<V, E>? hitNode(Context c, Offset position) =>
      GraphHitTester<V, E>(markId: markId).hitTestNode(graphViews(c), position);

  @override
  bool hitTest(Context c, Offset globalOffset) =>
      enable &&
      !isDisposed &&
      graphViews(
        c,
      ).any((view) => view.isInteractive && view.hasSize && view.globalBox.contains(globalOffset));

  @override
  void onInit(Context context) {
    _unbindViews();
    _boundContext = context;
    super.onInit(context);
    for (final view in graphViews(context)) {
      void listener() => onGraphLayoutChanged(view);
      _viewListeners[view] = listener;
      view.versionChanges.addListener(listener);
    }
  }

  @protected
  void onGraphLayoutChanged(GraphView<V, E> view) {}

  void _unbindViews() {
    for (final entry in _viewListeners.entries) {
      entry.key.versionChanges.removeListener(entry.value);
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
