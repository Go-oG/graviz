import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

import '../basic_tree.dart';
import '../runtime.dart';
import 'tree_interaction.dart';

/// 每个交互只释放自己添加的状态，多种高亮可以共同持有同一状态
abstract class TreeStateInteraction<D> extends TreeInteraction<D> {
  final NodeState activeState;
  final NodeState inactiveState;
  final bool dimOthers;
  final _targets = <BaseTreeView<D, BaseTreeMark<D>>, Set<String>>{};
  final _owned = HashMap<MarkElement, NodeState>.identity();
  static final _owners = Expando<Map<NodeState, _StateOwners>>();

  // 增量高亮缓存：单视图 dimOthers=true 在未发生布局/下钻/LOD 变化时仅差量更新活跃集合
  BaseTreeView<D, BaseTreeMark<D>>? _dimmedView;
  TreeLayoutRuntime<D, LayoutAttr, LayoutAttr>? _dimmedRuntime;
  int _dimmedInteractionVersion = -1;
  Set<TreeNode<D>>? _dimmedRenderNodes;
  Set<MarkElement>? _activeOwned;

  TreeStateInteraction({
    super.markId,
    super.selection,
    super.hitStrategy,
    super.enable,
    required super.events,
    this.activeState = NodeState.active,
    this.inactiveState = NodeState.inactive,
    this.dimOthers = true,
  }) : assert(activeState != inactiveState);

  void setHighlightedNodes(BaseTreeView<D, BaseTreeMark<D>> view, Iterable<TreeNode<D>> nodes) {
    final runtime = view.renderData;
    if (runtime == null) return;
    _targets[view] = _extractNodeIds(runtime, nodes);
    refreshHighlight();
  }

  /// 原子替换单视图高亮目标并直接差量刷新，避免先 clear 再 set 引发全量失效抖动
  @protected
  void replaceHighlightedNodes(BaseTreeView<D, BaseTreeMark<D>> view, Iterable<TreeNode<D>> nodes) {
    final runtime = view.renderData;
    if (runtime == null) {
      clearHighlight();
      return;
    }
    final ids = _extractNodeIds(runtime, nodes);
    if (_targets.length == 1 && _targets.containsKey(view)) {
      _targets[view] = ids;
    } else {
      invalidateHighlightCache();
      _targets
        ..clear()
        ..[view] = ids;
    }
    refreshHighlight();
  }

  /// 批量写入视图高亮目标（由调用方统一调用 refreshHighlight）
  @protected
  void putHighlightedNodes(BaseTreeView<D, BaseTreeMark<D>> view, Iterable<TreeNode<D>> nodes) {
    final runtime = view.renderData;
    if (runtime == null) return;
    _targets[view] = _extractNodeIds(runtime, nodes);
  }

  Set<String> _extractNodeIds(TreeLayoutRuntime<D, LayoutAttr, LayoutAttr> runtime, Iterable<TreeNode<D>> nodes) {
    final data = runtime.data;
    final idGetter = runtime.nodeIdGetter;
    final ids = <String>{};
    for (final node in nodes) {
      if (identical(node.tree, data)) {
        ids.add(idGetter(node));
      }
    }
    return ids;
  }

  @protected
  void invalidateHighlightCache() {
    _dimmedView = null;
    _dimmedRuntime = null;
    _dimmedInteractionVersion = -1;
    _dimmedRenderNodes = null;
    _activeOwned = null;
  }

  @override
  void onInit(Context context) {
    invalidateHighlightCache();
    super.onInit(context);
    refreshHighlight();
  }

  void clearHighlight() {
    invalidateHighlightCache();
    _targets.clear();
    refreshHighlight();
  }

  @override
  void onTreeLayoutChanged(BaseTreeView<D, BaseTreeMark<D>> view) {
    invalidateHighlightCache();
    if (view.isDisposed) _targets.remove(view);
    refreshHighlight();
  }

  void refreshHighlight() {
    _targets.removeWhere((view, _) => view.isDisposed);
    final c = interactionContext;
    final views = c == null || c.isDisposed ? <BaseTreeView<D, BaseTreeMark<D>>>[] : treeViews(c).toList();

    // 增量快路径：单视图 dimOthers=true 切换高亮目标时，O(|oldActive| + |newActive|) 差量更新
    if (enable && dimOthers && views.length == 1 && _targets.length == 1) {
      final view = views.first;
      final runtime = view.renderData;
      final ids = _targets[view];
      if (runtime != null && ids != null && ids.isNotEmpty) {
        final renderNodes = view.activeRenderNodes(runtime);
        if (identical(_dimmedView, view) &&
            identical(_dimmedRuntime, runtime) &&
            _dimmedInteractionVersion == view.interactionVersion &&
            identical(_dimmedRenderNodes, renderNodes) &&
            _activeOwned != null) {
          _incrementalRefreshDimmed(view, runtime, ids, renderNodes);
          return;
        }
      }
    }

    invalidateHighlightCache();
    final desired = HashMap<MarkElement, NodeState>.identity();
    Set<MarkElement>? singleViewActive;
    BaseTreeView<D, BaseTreeMark<D>>? singleDimView;
    TreeLayoutRuntime<D, LayoutAttr, LayoutAttr>? singleDimRuntime;
    Set<TreeNode<D>>? singleDimRenderNodes;

    if (enable) {
      final canCacheDim = dimOthers && views.length == 1 && _targets.length == 1;
      for (final view in views) {
        final runtime = view.renderData;
        final ids = _targets[view];
        if (runtime == null || ids == null || ids.isEmpty) continue;

        final activeNodes = HashSet<TreeNode<D>>.identity();
        for (final id in ids) {
          final node = runtime.nodeOfId(id);
          if (node != null) activeNodes.add(node);
        }

        if (!dimOthers) {
          if (activeNodes.isEmpty) continue;
          final activeElements = _collectActiveElements(view, runtime, activeNodes);
          for (final element in activeElements) {
            desired[element] = activeState;
          }
          continue;
        }

        final tree = runtime.data;
        final renderNodes = view.activeRenderNodes(runtime);
        final activeSet = canCacheDim ? HashSet<MarkElement>.identity() : null;
        for (final element in view.getAllElements()) {
          if (element.removed) continue;
          final bool active;
          if (element is LeafElement) {
            final origin = element.datum.origin;
            active = origin is TreeNode<D> && identical(origin.tree, tree) && activeNodes.contains(origin);
          } else if (element is TreeEdge<D, LayoutAttr>) {
            active = activeNodes.contains(element.from) && activeNodes.contains(element.to);
          } else {
            continue;
          }
          if (active) {
            desired[element] = activeState;
            activeSet?.add(element);
          } else {
            desired[element] = inactiveState;
          }
        }
        if (canCacheDim) {
          singleDimView = view;
          singleDimRuntime = runtime;
          singleDimRenderNodes = renderNodes;
          singleViewActive = activeSet;
        }
      }
    }

    List<MarkElement>? toRemove;
    Set<MarkElement>? needsInvalidate;
    for (final entry in _owned.entries) {
      final nextState = desired[entry.key];
      if (nextState != entry.value) {
        final deferred = nextState != null;
        final removed = _release(entry.key, entry.value, invalidate: !deferred);
        if (deferred && removed) {
          (needsInvalidate ??= HashSet<MarkElement>.identity()).add(entry.key);
        }
        (toRemove ??= <MarkElement>[]).add(entry.key);
      }
    }
    if (toRemove != null) {
      for (var i = 0; i < toRemove.length; i++) {
        _owned.remove(toRemove[i]);
      }
    }
    for (final entry in desired.entries) {
      if (_owned[entry.key] == entry.value) continue;
      final added = _acquire(entry.key, entry.value, invalidate: false);
      if (added || (needsInvalidate != null && needsInvalidate.contains(entry.key))) {
        entry.key.invalidate();
      }
      _owned[entry.key] = entry.value;
    }

    if (singleDimView != null && singleDimRuntime != null && singleViewActive != null) {
      _dimmedView = singleDimView;
      _dimmedRuntime = singleDimRuntime;
      _dimmedInteractionVersion = singleDimView.interactionVersion;
      _dimmedRenderNodes = singleDimRenderNodes;
      _activeOwned = singleViewActive;
    }
  }

  void _incrementalRefreshDimmed(
    BaseTreeView<D, BaseTreeMark<D>> view,
    TreeLayoutRuntime<D, LayoutAttr, LayoutAttr> runtime,
    Set<String> ids,
    Set<TreeNode<D>> renderNodes,
  ) {
    final activeNodes = HashSet<TreeNode<D>>.identity();
    for (final id in ids) {
      final node = runtime.nodeOfId(id);
      if (node != null) activeNodes.add(node);
    }
    final nextActive = _collectActiveElements(view, runtime, activeNodes, renderNodes: renderNodes);
    final oldActive = _activeOwned!;

    for (final element in oldActive) {
      if (nextActive.contains(element)) continue;
      final prev = _owned[element];
      if (element.removed) {
        if (prev != null) _release(element, prev);
        _owned.remove(element);
      } else {
        final removed = prev != null && _release(element, prev, invalidate: false);
        final added = _acquire(element, inactiveState, invalidate: false);
        if (removed || added) element.invalidate();
        _owned[element] = inactiveState;
      }
    }

    for (final element in nextActive) {
      if (oldActive.contains(element)) continue;
      final prev = _owned[element];
      if (prev == activeState) continue;
      final removed = prev != null && _release(element, prev, invalidate: false);
      final added = _acquire(element, activeState, invalidate: false);
      if (removed || added) element.invalidate();
      _owned[element] = activeState;
    }

    _activeOwned = nextActive;
  }

  Set<MarkElement> _collectActiveElements(
    BaseTreeView<D, BaseTreeMark<D>> view,
    TreeLayoutRuntime<D, LayoutAttr, LayoutAttr> runtime,
    Set<TreeNode<D>> activeNodes, {
    Set<TreeNode<D>>? renderNodes,
  }) {
    final result = HashSet<MarkElement>.identity();
    if (activeNodes.isEmpty) return result;
    final tree = runtime.data;
    final visible = renderNodes ?? view.activeRenderNodes(runtime);
    final onlyLeaf = view.onlyDrawLeaves;
    final depthLimit = onlyLeaf ? view.maxVisibleDepth : null;
    final root = depthLimit != null ? (view.effectiveStartRenderNode(runtime) ?? tree.root) : null;
    final rootDepth = root?.depth ?? 0;
    final expansion = view.mark.expansionController;
    final checkExpand = onlyLeaf && view.mark.transformLayout.supportExpandCollapse && !expansion.isAllExpanded;

    for (final node in activeNodes) {
      if (!identical(node.tree, tree) || !visible.contains(node)) continue;
      if (onlyLeaf &&
          !node.isLeaf &&
          !(checkExpand && !expansion.isExpanded(node)) &&
          !(depthLimit != null && root != null && node.depth - rootDepth >= depthLimit)) {
        continue;
      }
      final element = runtime.element(node);
      if (element != null && !element.removed) {
        result.add(element);
      }
    }

    for (final edge in runtime.edgesWithin(activeNodes)) {
      if (!edge.removed &&
          identical(edge.from.tree, tree) &&
          identical(edge.to.tree, tree) &&
          visible.contains(edge.from) &&
          visible.contains(edge.to)) {
        result.add(edge);
      }
    }
    return result;
  }

  bool _acquire(MarkElement element, NodeState state, {bool invalidate = true}) {
    final states = _owners[element] ??= {};
    final owners = states.putIfAbsent(state, () => _StateOwners(element.containsState(state)));
    owners.owners.add(this);
    final changed = element.addState(state);
    if (changed && invalidate) element.invalidate();
    return changed;
  }

  bool _release(MarkElement element, NodeState state, {bool invalidate = true}) {
    final states = _owners[element];
    final owners = states?[state];
    if (owners == null) return false;
    owners.owners.remove(this);
    if (owners.owners.isEmpty) {
      final changed = !owners.preexisting && element.removeState(state);
      if (changed && invalidate) element.invalidate();
      states!.remove(state);
      return changed;
    }
    return false;
  }

  @override
  void onDetach(Context context) {
    clearHighlight();
    super.onDetach(context);
  }
}

class _StateOwners {
  final bool preexisting;
  final Set<Object> owners = {};

  _StateOwners(this.preexisting);
}
