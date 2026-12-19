import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

import '../core/runtime.dart';
import '../graph_view.dart';
import 'graph_interaction.dart';
import 'selection.dart';

/// 选择模型 驱动节点和边的高亮状态
abstract class GSelectHighlightInteraction<V, E>
    extends GraphInteraction<V, E> {
  final NodeState activeState;
  final NodeState inactiveState;
  final _owned = HashMap<MarkElement, NodeState>.identity();
  final _syncedRuntimes = HashMap<GraphView<V, E>, GRuntime<V, E>?>.identity();
  static final _owners = Expando<Map<NodeState, _StateOwners>>();

  GSelectHighlightInteraction({
    required GSelectionModel<V, E> selection,
    super.markId,
    super.enable,
    required super.events,
    this.activeState = NodeState.active,
    this.inactiveState = NodeState.inactive,
  }) : assert(activeState != inactiveState),
       super(selection: selection);

  GSelectionModel<V, E> get highlighted => selection!;

  @protected
  bool get hasOwnedStates => _owned.isNotEmpty;

  @protected
  bool isViewRuntimeSynced(GraphView<V, E> view) =>
      _syncedRuntimes.containsKey(view) &&
      identical(_syncedRuntimes[view], view.renderData);

  @override
  void onInit(Context context) {
    _syncedRuntimes.clear();
    super.onInit(context);
    highlighted.removeListener(refreshHighlight);
    highlighted.addListener(refreshHighlight);
    refreshHighlight();
  }

  @override
  void onEnableChanged(bool enabled) {
    refreshHighlight();
  }

  @override
  void onGraphLayoutChanged(GraphView<V, E> view) {
    if (isViewRuntimeSynced(view)) return;
    refreshHighlight();
  }

  void refreshHighlight() {
    final c = contextOrNull;
    if (!enable || highlighted.isEmpty || c == null || c.isDisposed) {
      if (_owned.isNotEmpty) {
        _owned.forEach(_release);
        _owned.clear();
      }
      if (c != null && !c.isDisposed) {
        _syncedRuntimes.clear();
        for (final view in graphViews(c)) {
          _syncedRuntimes[view] = view.renderData;
        }
      }
      return;
    }

    final desired = HashMap<MarkElement, NodeState>.identity();
    _syncedRuntimes.clear();
    for (final view in graphViews(c)) {
      final runtime = view.renderData;
      _syncedRuntimes[view] = runtime;
      if (runtime == null) continue;
      for (final entry in runtime.vertexNodeMap.entries) {
        desired[entry.value] = highlighted.containsNode(entry.key)
            ? activeState
            : inactiveState;
      }
      for (final entry in runtime.edgeMap.entries) {
        desired[entry.value] = highlighted.containsEdge(entry.key)
            ? activeState
            : inactiveState;
      }
    }

    if (_owned.isNotEmpty) {
      List<MarkElement>? toRemove;
      for (final entry in _owned.entries) {
        if (desired[entry.key] != entry.value) {
          _release(entry.key, entry.value);
          (toRemove ??= []).add(entry.key);
        }
      }
      if (toRemove != null) {
        for (final key in toRemove) {
          _owned.remove(key);
        }
      }
    }

    for (final entry in desired.entries) {
      if (_owned[entry.key] == entry.value) continue;
      final states = _owners[entry.key] ??= {};
      final owners = states.putIfAbsent(
        entry.value,
        () => _StateOwners(entry.key.containsState(entry.value)),
      );
      owners.owners.add(this);
      if (entry.key.addState(entry.value)) entry.key.invalidate();
      _owned[entry.key] = entry.value;
    }
  }

  void _release(MarkElement element, NodeState state) {
    final states = _owners[element];
    final owners = states?[state];
    if (owners == null) {
      return;
    }

    owners.owners.remove(this);
    if (owners.owners.isEmpty) {
      if (!owners.preexisting && element.removeState(state)) {
        element.invalidate();
      }
      states!.remove(state);
    }
  }

  @override
  void onDetach(Context context) {
    highlighted.removeListener(refreshHighlight);
    _owned.forEach(_release);
    _owned.clear();
    _syncedRuntimes.clear();
    super.onDetach(context);
  }
}

class _StateOwners {
  final bool preexisting;
  final Set<Object> owners = {};

  _StateOwners(this.preexisting);
}
