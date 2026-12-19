import 'dart:collection';
import 'dart:ui';

import 'package:graviz/graviz.dart';

import '../basic_tree.dart';
import '../runtime.dart';
import 'models.dart';

/// 命中快照在运行时、显示根或展开状态改变后失效
sealed class TreeHitResult<D> {
  final BaseTreeView<D, BaseTreeMark<D>> view;
  final TreeLayoutRuntime<D, LayoutAttr, LayoutAttr> runtime;
  final Offset globalPosition;
  final Offset localPosition;
  final int interactionVersion;

  const TreeHitResult({
    required this.view,
    required this.runtime,
    required this.globalPosition,
    required this.localPosition,
    required this.interactionVersion,
  });

  MarkElement get element;

  bool get isCurrent =>
      !view.isDisposed &&
      !element.removed &&
      identical(view.renderData, runtime) &&
      view.interactionVersion == interactionVersion &&
      containsElement;

  bool get containsElement;
}

final class TreeNodeHitResult<D> extends TreeHitResult<D> {
  final TreeNode<D> node;
  @override
  final LeafElement element;

  const TreeNodeHitResult({
    required super.view,
    required super.runtime,
    required super.globalPosition,
    required super.localPosition,
    required super.interactionVersion,
    required this.node,
    required this.element,
  });

  @override
  bool get containsElement =>
      identical(runtime.element(node), element) && view.isRenderNode(node);
}

final class TreeEdgeHitResult<D> extends TreeHitResult<D> {
  @override
  final TreeEdge<D, LayoutAttr> element;

  const TreeEdgeHitResult({
    required super.view,
    required super.runtime,
    required super.globalPosition,
    required super.localPosition,
    required super.interactionVersion,
    required this.element,
  });

  @override
  bool get containsElement =>
      identical(runtime.edgeMap[element.from]?[element.to], element) &&
      view.isRenderElement(element);
}

/// 高层视图优先，节点优先于边，分组命中可提升到当前根的直接子节点
class TreeHitTester<D> {
  final String? markId;
  final TreeHitStrategy strategy;
  final bool includeEdges;

  const TreeHitTester({
    this.markId,
    this.strategy = TreeHitStrategy.deepest,
    this.includeEdges = false,
  });

  TreeNode<D> _target(TreeNode<D> node, TreeNode<D>? root) {
    if (strategy != TreeHitStrategy.directChild) return node;
    while (node.parent != null &&
        !identical(node.parent, root) &&
        !identical(node, root)) {
      node = node.parent!;
    }
    return node;
  }

  TreeHitResult<D>? hitTest(Iterable<MarkView> views, Offset position) {
    if (includeEdges || views.length != 1) {
      return hitTestAll(views, position).firstOrNull;
    }
    final view = views.first;
    if (view is! BaseTreeView<D, BaseTreeMark<D>> ||
        view.isDisposed ||
        (markId != null && markId != view.mark.id)) {
      return null;
    }
    final runtime = view.renderData;
    if (runtime == null ||
        !view.isInteractive ||
        !view.hasSize ||
        !view.globalBox.contains(position)) {
      return null;
    }
    final local = view.globalToLocal(position, includeScroll: true);
    final root = strategy == TreeHitStrategy.directChild
        ? view.effectiveStartRenderNode(runtime) ?? runtime.data.root
        : null;
    // A single pointer target needs no sorting, result list or deduplication set.
    TreeNode<D>? best;
    LeafElement? target;
    for (final element in view.hitTestElements(local)) {
      if (element is! LeafElement || element.removed) continue;
      final source = runtime.nodeOfElement(element);
      if (source == null) continue;
      final node = _target(source, root);
      if (best != null && best.depth >= node.depth) continue;
      final selected = identical(source, node)
          ? element
          : runtime.element(node);
      if (selected == null || selected.removed || !view.isRenderNode(node)) {
        continue;
      }
      best = node;
      target = selected;
      if (strategy == TreeHitStrategy.topmost) break;
    }
    if (best == null || target == null) return null;
    return TreeNodeHitResult(
      view: view,
      runtime: runtime,
      globalPosition: position,
      localPosition: local,
      interactionVersion: view.interactionVersion,
      node: best,
      element: target,
    );
  }

  /// 框选沿用 Brush 的包围盒策略，默认仅筛选当前显示的末端节点
  List<TreeNodeHitResult<D>> hitTestRect(
    Iterable<MarkView> views,
    Rect globalRect, {
    BrushHitStrategy strategy = BrushHitStrategy.intersect,
    bool leavesOnly = true,
  }) {
    final result = <TreeNodeHitResult<D>>[];
    if (globalRect.isEmpty) return result;
    for (final view in views.whereType<BaseTreeView<D, BaseTreeMark<D>>>()) {
      final runtime = view.renderData;
      if (runtime == null ||
          view.isDisposed ||
          !view.isInteractive ||
          !view.hasSize ||
          (markId != null && view.mark.id != markId) ||
          !view.globalBox.overlaps(globalRect)) {
        continue;
      }
      final rect = InteractionUtil.globalRectToLocal(view, globalRect);
      if (rect.isEmpty) continue;

      final tree = runtime.data;
      final activeNodes = view.activeRenderNodes(runtime);
      final checkLeaf = leavesOnly && !view.onlyDrawLeaves;
      final root = view.effectiveStartRenderNode(runtime) ?? tree.root;
      final interactionVersion = view.interactionVersion;
      final globalCenter = globalRect.center;
      final localCenter = rect.center;
      final seen = HashSet<TreeNode<D>>.identity();

      // 利用空间索引按矩形查询候选元素，避免 O(N) 全表扫描
      final candidates = view.queryDrawElements(RectBoundary.fromRect(rect));
      for (var i = 0; i < candidates.length; i++) {
        final element = candidates[i];
        if (element is! LeafElement || element.removed) continue;
        var node = runtime.nodeOfElement(element);
        if (node == null ||
            !view.isDrawableNode(node, activeNodes: activeNodes)) {
          continue;
        }
        if (checkLeaf && !runtime.isDisplayLeaf(node)) continue;
        final bounds = element.boundary.asRect;
        if (bounds.isEmpty) continue;
        final matches = switch (strategy) {
          BrushHitStrategy.intersect => bounds.overlaps(rect),
          BrushHitStrategy.center => rect.contains(bounds.center),
          BrushHitStrategy.contain =>
            rect.contains(bounds.topLeft) && rect.contains(bounds.bottomRight),
        };
        if (!matches) continue;
        node = _target(node, root);
        if (!seen.add(node)) continue;
        final target = identical(node, element.datum.origin)
            ? element
            : runtime.element(node);
        if (target == null || target.removed || !activeNodes.contains(node)) {
          continue;
        }
        result.add(
          TreeNodeHitResult(
            view: view,
            runtime: runtime,
            globalPosition: globalCenter,
            localPosition: localCenter,
            interactionVersion: interactionVersion,
            node: node,
            element: target,
          ),
        );
      }
    }
    return result;
  }

  List<TreeHitResult<D>> hitTestAll(Iterable<MarkView> views, Offset position) {
    final candidates = <BaseTreeView<D, BaseTreeMark<D>>>[];
    for (final view in views) {
      if (view is BaseTreeView<D, BaseTreeMark<D>> &&
          !view.isDisposed &&
          (markId == null || view.mark.id == markId)) {
        candidates.add(view);
      }
    }
    if (candidates.length > 1) {
      final order = HashMap<BaseTreeView<D, BaseTreeMark<D>>, int>.identity();
      for (var i = 0; i < candidates.length; i++) {
        order[candidates[i]] = i;
      }
      candidates.sort((a, b) {
        final z = b.zIndex.compareTo(a.zIndex);
        return z == 0 ? order[b]!.compareTo(order[a]!) : z;
      });
    }
    final result = <TreeHitResult<D>>[];
    for (var vi = 0; vi < candidates.length; vi++) {
      final view = candidates[vi];
      final runtime = view.renderData;
      if (runtime == null ||
          !view.isInteractive ||
          !view.hasSize ||
          !view.globalBox.contains(position)) {
        continue;
      }
      final local = view.globalToLocal(position, includeScroll: true);
      final hitElements = view.hitTestElements(local);
      if (hitElements.isEmpty) continue;

      final nodes = <TreeNodeHitResult<D>>[];
      final edges = <TreeEdgeHitResult<D>>[];
      final seen = HashSet<TreeNode<D>>.identity();
      final activeNodes = view.activeRenderNodes(runtime);
      final root = strategy == TreeHitStrategy.directChild
          ? (view.effectiveStartRenderNode(runtime) ?? runtime.data.root)
          : null;
      final interactionVersion = view.interactionVersion;

      for (var i = 0; i < hitElements.length; i++) {
        final element = hitElements[i];
        if (element is LeafElement && !element.removed) {
          var node = runtime.nodeOfElement(element);
          if (node == null) continue;
          node = _target(node, root);
          if (!seen.add(node)) continue;
          final target = identical(node, element.datum.origin)
              ? element
              : runtime.element(node);
          if (target == null || target.removed || !activeNodes.contains(node)) {
            continue;
          }
          nodes.add(
            TreeNodeHitResult(
              view: view,
              runtime: runtime,
              globalPosition: position,
              localPosition: local,
              interactionVersion: interactionVersion,
              node: node,
              element: target,
            ),
          );
        } else if (includeEdges &&
            element is TreeEdge<D, LayoutAttr> &&
            !element.removed) {
          if (identical(runtime.edgeMap[element.from]?[element.to], element)) {
            edges.add(
              TreeEdgeHitResult(
                view: view,
                runtime: runtime,
                globalPosition: position,
                localPosition: local,
                interactionVersion: interactionVersion,
                element: element,
              ),
            );
          }
        }
      }
      if (strategy != TreeHitStrategy.topmost && nodes.length > 1) {
        final hitOrder = HashMap<TreeNodeHitResult<D>, int>.identity();
        for (var i = 0; i < nodes.length; i++) {
          hitOrder[nodes[i]] = i;
        }
        nodes.sort((a, b) {
          final depth = b.node.depth.compareTo(a.node.depth);
          return depth == 0 ? hitOrder[a]!.compareTo(hitOrder[b]!) : depth;
        });
      }
      result.addAll(nodes);
      result.addAll(edges);
    }
    return result;
  }
}
