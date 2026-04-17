import 'dart:async';
import 'dart:collection';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

import '../graviz_tree.dart';

abstract class BaseTreeMark<RD> extends TransformMark<Tree<RD>, TreeNode<RD>, TreeEdge<RD, LayoutAttr>, TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr>> {
  final int? maxVisibleDepth;
  final bool onlyDrawLeaf;
  final Fun2<MarkElement, PaintStyle>? style;
  final TreeDrillController<RD> drillController;
  final TreeExpansionController<RD> expansionController;

  TreeDataProvider<RD> get _treeDataProvider => dataProvider as TreeDataProvider<RD>;

  BaseTreeMark({
    required HierarchicalLayout<RD, LayoutAttr, LayoutAttr> layout,
    required TreeDataProvider<RD> dataProvider,
    TreeDrillController<RD>? drillController,
    TreeExpansionController<RD>? expansionController,
    this.maxVisibleDepth,
    this.onlyDrawLeaf = false,
    this.style,
    super.drawEdge,
    super.edgeStyle,
    super.transforms,
    super.tooltip,
    super.animation,
    super.backgroundColor,
    super.id,
    super.clip,
    super.encoders,
    super.label,
    super.shapeBuilder,
    super.stateResolver,
    super.coordId,
    super.expectedStyleType,
    super.lineStyle,
    super.dash,
    super.defaultShape = ShapeSpec.circle,
    super.tileCache,
  }) : drillController = drillController ?? TreeDrillController<RD>(),
       expansionController = expansionController ?? TreeExpansionController<RD>(nodeIdGetter: dataProvider.nodeIdGetter),
       super(dataProvider: dataProvider, transformLayout: layout);

  @override
  HierarchicalLayout<RD, LayoutAttr, LayoutAttr> get transformLayout => super.transformLayout as HierarchicalLayout<RD, LayoutAttr, LayoutAttr>;

  @override
  Tree<RD> layoutData(List<TreeNode<RD>> data) => _treeDataProvider.tree;

  @override
  PaintStyle? getEdgeStyle(Object? obj) {
    if (edgeStyle == null || obj is! TreeEdge<RD, LayoutAttr>) {
      return null;
    }
    return edgeStyle!(obj);
  }

  @override
  PaintStyle defaultNodeStyle(MarkElement node) {
    final styleFun = style;
    if (styleFun == null) {
      return super.defaultNodeStyle(node);
    }
    return styleFun(node);
  }
}

abstract class BaseTreeView<RD, G extends BaseTreeMark<RD>> extends CoreMarkView<Tree<RD>, TreeNode<RD>, TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr>, G> {
  late final VoidCallback _drillListener = _onDrillChanged;
  final _layoutChanges = ValueNotifier<int>(0);
  TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr>? _notifiedRuntime;

  Set<TreeNode<RD>>? _renderNodes;

  /// 布局、下钻和深度限制内的节点，父节点排在子节点之前
  @protected
  Set<TreeNode<RD>> get visibleRenderNodes {
    final cached = _renderNodes;
    if (cached != null) {
      return cached;
    }
    final nodes = LinkedHashSet<TreeNode<RD>>.identity();
    final data = renderData;
    if (data == null) {
      return nodes;
    }
    final root = effectiveStartRenderNode(data) ?? data.data.root;
    if (root == null || !data.isLayoutNode(root)) {
      return nodes;
    }
    final depth = maxVisibleDepth;
    final rootDepth = root.depth;
    final stack = <TreeNode<RD>>[root];
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      nodes.add(node);
      if (depth == null || node.depth - rootDepth < depth) {
        final children = data.childrenOf(node);
        if (children.isNotEmpty) {
          stack.addAll(children);
        }
      }
    }
    return _renderNodes = nodes;
  }

  /// 当前绘制/命中生效的可见节点集合，子类可覆盖以提供 LOD 集合
  Set<TreeNode<RD>> activeRenderNodes(TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr> data) => visibleRenderNodes;

  /// 布局与动画完成后通知交互重新绑定元素
  Listenable get layoutChanges => _layoutChanges;

  bool get onlyDrawLeaves => mark.onlyDrawLeaf;

  int? get maxVisibleDepth => mark.maxVisibleDepth;

  BaseTreeView(super.context, super.mark);

  TreeNode<RD>? get startRenderNode => mark.drillController.currentRoot;

  set startRenderNode(TreeNode<RD>? node) {
    mark.drillController.setRoot(node);
  }

  @override
  bool get drawsEdgeLabels => mark.drawEdge && mark.label != null;

  @override
  void onCreated() {
    super.onCreated();
    mark.drillController.addListener(_drillListener);
    mark.expansionController.addListener(_drillListener);
  }

  @override
  void dispose() {
    if (isDisposed) return;
    mark.drillController.removeListener(_drillListener);
    mark.expansionController.removeListener(_drillListener);
    super.dispose();
    _layoutChanges.value++;
    _layoutChanges.dispose();
    _renderNodes = null;
  }

  void _onDrillChanged() {
    _renderNodes = null;
    incrementInteractionVersion();
    requestLayout(LayoutReason.childMounted);
  }

  @override
  void notifyKeyframeChanged() {
    super.notifyKeyframeChanged();
    final runtime = renderData;
    if (!isDisposed && isKeyframeReady && runtime != null && !identical(runtime, _notifiedRuntime)) {
      _notifiedRuntime = runtime;
      final rendered = runtime.renderNodes;
      for (final entry in runtime.vertexNodeMap.entries) {
        if (!rendered.contains(entry.key)) {
          entry.value.shape = EmptyShape();
          entry.value.disposeLabel();
        }
      }
      _layoutChanges.value++;
    }
  }

  @override
  void onLayoutData(TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr> data, LayoutReason reason) {
    _renderNodes = null;
    if (mark.drillController.synchronize(data.data, data.nodeIdGetter, notify: false)) {
      incrementInteractionVersion();
    }
    final node = effectiveStartRenderNode(data);
    if (node == null || !mark.transformLayout.supportChildLayout) {
      super.onLayoutData(data, reason);
      return;
    }

    mark.transformLayout.stopLayout();
    final callback = createLayoutCallback(reason);
    unawaited(() async {
      try {
        mark.transformLayout.onLayoutChildren(this, data, callback, node, false);
        await callback.rebuildShapes();
        if (isDisposed || !identical(renderData, data)) return;
        callback.layoutEnd();
      } catch (e, s) {
        logE(e, s);
      }
    }());
  }

  TreeNode<RD>? effectiveStartRenderNode([TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr>? data]) {
    final node = mark.drillController.currentRoot;
    if (node == null) {
      return null;
    }
    final layoutData = data ?? renderData;
    if (layoutData?.element(node) == null) {
      return null;
    }
    return node;
  }

  bool isRenderNode(TreeNode<RD> node) => identical(node.tree, renderData?.data) && visibleRenderNodes.contains(node);

  bool isDisplayLeaf(TreeNode<RD> node) {
    final root = effectiveStartRenderNode() ?? renderData?.data.root;
    return node.isLeaf ||
        (mark.transformLayout.supportExpandCollapse && !mark.expansionController.isExpanded(node)) ||
        (maxVisibleDepth != null && root != null && node.depth - root.depth >= maxVisibleDepth!);
  }

  bool isDrawableNode(TreeNode<RD> node) => isRenderNode(node) && (!onlyDrawLeaves || isDisplayLeaf(node));

  bool isRenderElement(Element element) {
    if (element is LeafElement) {
      final node = element.datum.origin;
      return node is TreeNode<RD> && isDrawableNode(node);
    }
    if (element is TreeEdge<RD, LayoutAttr>) {
      return isRenderNode(element.from) && isRenderNode(element.to);
    }
    return false;
  }

  ({Boundary viewport, List<Element> elements})? _drawQuery;

  @protected
  bool get isDrawingTreeElements => _drawQuery != null;

  @override
  PaintResult onDrawElements(Canvas2 canvas, Boundary viewport) {
    final previous = _drawQuery;
    _drawQuery = (viewport: viewport, elements: queryDrawElements(viewport));
    try {
      return super.onDrawElements(canvas, viewport);
    } finally {
      _drawQuery = previous;
    }
  }

  List<Element> _candidatesFor(Boundary viewport) {
    final query = _drawQuery;
    if (query != null && identical(query.viewport, viewport)) return query.elements;
    return queryDrawElements(viewport);
  }

  List<LeafElement> visibleNodeElements(Boundary viewPort, {bool onlyDrawLeaf = false}) {
    final data = renderData;
    if (data == null) {
      return const [];
    }

    final candidates = _candidatesFor(viewPort);
    if (candidates.isEmpty) {
      return const [];
    }
    final tree = data.data;
    final activeNodes = activeRenderNodes(data);
    final depthLimit = onlyDrawLeaf ? maxVisibleDepth : null;
    final root = depthLimit != null ? (effectiveStartRenderNode(data) ?? tree.root) : null;
    final rootDepth = root?.depth ?? 0;
    final expansion = mark.expansionController;
    final checkExpand = onlyDrawLeaf && mark.transformLayout.supportExpandCollapse && !expansion.isAllExpanded;

    final list = <LeafElement>[];
    for (final element in candidates) {
      if (element is! LeafElement) {
        continue;
      }
      final node = element.datum.origin;
      if (node is! TreeNode<RD> || !identical(node.tree, tree) || !activeNodes.contains(node)) {
        continue;
      }
      if (onlyDrawLeaf &&
          !node.isLeaf &&
          !(checkExpand && !expansion.isExpanded(node)) &&
          !(depthLimit != null && root != null && node.depth - rootDepth >= depthLimit)) {
        continue;
      }
      list.add(element);
    }
    return list;
  }

  List<TreeEdge<RD, LayoutAttr>> visibleEdgeElements(Boundary viewPort) {
    final data = renderData;
    if (data == null) {
      return const [];
    }

    final candidates = _candidatesFor(viewPort);
    if (candidates.isEmpty) {
      return const [];
    }
    final tree = data.data;
    final activeNodes = activeRenderNodes(data);
    final list = <TreeEdge<RD, LayoutAttr>>[];
    for (final element in candidates) {
      if (element is TreeEdge<RD, LayoutAttr> &&
          identical(element.from.tree, tree) &&
          identical(element.to.tree, tree) &&
          activeNodes.contains(element.from) &&
          activeNodes.contains(element.to)) {
        list.add(element);
      }
    }
    return list;
  }

  PaintResult drawVisibleNodes(Canvas2 canvas, Boundary viewPort, {bool onlyDrawLeaf = false, bool drawLabel = true}) {
    final data = renderData;
    if (data == null) {
      return PaintResult.none;
    }
    final candidates = _candidatesFor(viewPort);
    if (candidates.isEmpty) {
      return PaintResult.none;
    }
    final tree = data.data;
    final activeNodes = activeRenderNodes(data);
    final depthLimit = onlyDrawLeaf ? maxVisibleDepth : null;
    final root = depthLimit != null ? (effectiveStartRenderNode(data) ?? tree.root) : null;
    final rootDepth = root?.depth ?? 0;
    final expansion = mark.expansionController;
    final checkExpand = onlyDrawLeaf && mark.transformLayout.supportExpandCollapse && !expansion.isAllExpanded;

    PrimitiveBatchPainter? batch;
    for (final element in candidates) {
      if (element is! LeafElement) {
        continue;
      }
      final node = element.datum.origin;
      if (node is! TreeNode<RD> || !identical(node.tree, tree) || !activeNodes.contains(node)) {
        continue;
      }
      if (onlyDrawLeaf &&
          !node.isLeaf &&
          !(checkExpand && !expansion.isExpanded(node)) &&
          !(depthLimit != null && root != null && node.depth - rootDepth >= depthLimit)) {
        continue;
      }
      batch ??= PrimitiveBatchPainter(canvas, viewPort);
      batch.draw(element, labels: drawLabel);
    }
    if (batch == null) {
      return PaintResult.none;
    }
    batch.flush();
    return PaintResult.painted;
  }

  PaintResult drawVisibleEdges(Canvas2 canvas, Boundary viewPort) {
    final data = renderData;
    if (data == null) {
      return PaintResult.none;
    }
    final candidates = _candidatesFor(viewPort);
    if (candidates.isEmpty) {
      return PaintResult.none;
    }
    final tree = data.data;
    final activeNodes = activeRenderNodes(data);
    PrimitiveBatchPainter? batch;
    for (final element in candidates) {
      if (element is TreeEdge<RD, LayoutAttr> &&
          identical(element.from.tree, tree) &&
          identical(element.to.tree, tree) &&
          activeNodes.contains(element.from) &&
          activeNodes.contains(element.to)) {
        batch ??= PrimitiveBatchPainter(canvas, viewPort);
        batch.draw(element);
      }
    }
    if (batch == null) {
      return PaintResult.none;
    }
    batch.flush();
    return PaintResult.painted;
  }

  @override
  PaintResult onDrawNodes(Canvas2 canvas, Boundary viewPort) => drawVisibleNodes(canvas, viewPort, onlyDrawLeaf: onlyDrawLeaves, drawLabel: drawsNodeLabels);

  @override
  PaintResult onDrawEdges(Canvas2 canvas, Boundary viewPort) {
    if (!mark.drawEdge) {
      return PaintResult.none;
    }
    return drawVisibleEdges(canvas, viewPort);
  }

  @override
  Element? hitTestElement(Offset offset) => hitTestElements(offset).firstOrNull;

  @override
  List<Element> hitTestElements(Offset localPosition) {
    final candidates = super.hitTestElements(localPosition);
    if (candidates.isEmpty) return const [];
    return _filterRenderElements(candidates);
  }

  @override
  List<Element> searchElementsInViewport() {
    final candidates = super.searchElementsInViewport();
    if (candidates.isEmpty) return const [];
    return _filterRenderElements(candidates);
  }

  @override
  Iterable<MarkElement> getAllElements() {
    final data = renderData;
    if (data == null) return const [];
    final tree = data.data;
    final activeNodes = activeRenderNodes(data);
    final onlyLeaf = onlyDrawLeaves;
    final depthLimit = onlyLeaf ? maxVisibleDepth : null;
    final root = depthLimit != null ? (effectiveStartRenderNode(data) ?? tree.root) : null;
    final rootDepth = root?.depth ?? 0;
    final expansion = mark.expansionController;
    final checkExpand = onlyLeaf && mark.transformLayout.supportExpandCollapse && !expansion.isAllExpanded;
    final result = <MarkElement>[];
    for (final element in super.getAllElements()) {
      if (element is LeafElement) {
        final node = element.datum.origin;
        if (node is! TreeNode<RD> || !identical(node.tree, tree) || !activeNodes.contains(node)) continue;
        if (onlyLeaf &&
            !node.isLeaf &&
            !(checkExpand && !expansion.isExpanded(node)) &&
            !(depthLimit != null && root != null && node.depth - rootDepth >= depthLimit)) {
          continue;
        }
        result.add(element);
      } else if (element is TreeEdge<RD, LayoutAttr>) {
        if (identical(element.from.tree, tree) &&
            identical(element.to.tree, tree) &&
            activeNodes.contains(element.from) &&
            activeNodes.contains(element.to)) {
          result.add(element);
        }
      }
    }
    return result;
  }

  List<Element> _filterRenderElements(List<Element> candidates) {
    final data = renderData;
    if (data == null) return const [];
    final tree = data.data;
    final activeNodes = activeRenderNodes(data);
    final onlyLeaf = onlyDrawLeaves;
    final depthLimit = onlyLeaf ? maxVisibleDepth : null;
    final root = depthLimit != null ? (effectiveStartRenderNode(data) ?? tree.root) : null;
    final rootDepth = root?.depth ?? 0;
    final expansion = mark.expansionController;
    final checkExpand = onlyLeaf && mark.transformLayout.supportExpandCollapse && !expansion.isAllExpanded;
    final result = <Element>[];
    for (final element in candidates) {
      if (element is LeafElement) {
        final node = element.datum.origin;
        if (node is! TreeNode<RD> || !identical(node.tree, tree) || !activeNodes.contains(node)) continue;
        if (onlyLeaf &&
            !node.isLeaf &&
            !(checkExpand && !expansion.isExpanded(node)) &&
            !(depthLimit != null && root != null && node.depth - rootDepth >= depthLimit)) {
          continue;
        }
        result.add(element);
      } else if (element is TreeEdge<RD, LayoutAttr>) {
        if (identical(element.from.tree, tree) &&
            identical(element.to.tree, tree) &&
            activeNodes.contains(element.from) &&
            activeNodes.contains(element.to)) {
          result.add(element);
        }
      }
    }
    return result;
  }
}

/// 树下钻状态控制器
class TreeDrillController<RD> extends ChangeNotifier {
  TreeNode<RD>? _initialRoot;
  final List<TreeNode<RD>?> _stack = <TreeNode<RD>?>[];

  TreeDrillController({TreeNode<RD>? initialRoot}) {
    _initialRoot = initialRoot;
    _stack.add(initialRoot);
  }

  TreeNode<RD>? get initialRoot => _initialRoot;

  TreeNode<RD>? get currentRoot => _stack.isEmpty ? _initialRoot : _stack.last;

  /// 真实祖先路径与下钻访问历史分别维护
  List<TreeNode<RD>> get breadcrumb {
    final root = currentRoot ?? _initialRoot;
    return root == null ? const [] : List.unmodifiable([...root.ancestors.reversed, root]);
  }

  List<TreeNode<RD>?> get drillStack => List<TreeNode<RD>?>.unmodifiable(_stack);

  bool get canDrillUp => _stack.length > 1;

  bool get hasDrilled => _stack.length > 1;

  /// 绑定初始根节点，通常由视图或外部状态初始化时调用
  void bindInitialRoot(TreeNode<RD>? root, {bool resetStack = false}) {
    if (!resetStack && _stack.isNotEmpty) {
      _initialRoot ??= root;
      return;
    }
    if (_initialRoot == root && _stack.length == 1 && _stack.first == root) {
      return;
    }
    _initialRoot = root;
    _stack
      ..clear()
      ..add(root);
    notifyListeners();
  }

  bool setRoot(TreeNode<RD>? root) {
    if (_initialRoot == root && _stack.length == 1 && _stack.first == root) {
      return false;
    }
    _initialRoot = root;
    _stack
      ..clear()
      ..add(root);
    notifyListeners();
    return true;
  }

  bool drillTo(TreeNode<RD> node) {
    final current = currentRoot;
    if (identical(current, node) || current == node) {
      return false;
    }
    _ensureInitialized();
    _stack.add(node);
    notifyListeners();
    return true;
  }

  TreeNode<RD>? drillUp() {
    if (_stack.length <= 1) {
      return currentRoot;
    }
    _stack.removeLast();
    notifyListeners();
    return currentRoot;
  }

  bool drillToAncestor(TreeNode<RD> node) {
    final current = currentRoot;
    if (current == null || !current.ancestors.contains(node)) return false;
    if (identical(node, _initialRoot)) {
      reset();
      return true;
    }
    while (_stack.length > 1 && _stack.last != null && _stack.last!.depth >= node.depth) {
      _stack.removeLast();
    }
    _stack.add(node);
    notifyListeners();
    return true;
  }

  /// 数据更新后重新解析下钻节点，已删除的分支退回到仍然存在的历史节点
  bool synchronize(Tree<RD> tree, String Function(TreeNode<RD>) idGetter, {bool notify = true}) {
    final treeRoot = tree.root;
    var hasNonNullInStack = false;
    for (final old in _stack) {
      if (old != null) {
        hasNonNullInStack = true;
        break;
      }
    }
    if (_initialRoot == null && !hasNonNullInStack) {
      if (identical(treeRoot, _initialRoot) && _stack.isNotEmpty) {
        return false;
      }
      _initialRoot = treeRoot;
      if (_stack.isEmpty) _stack.add(treeRoot);
      if (notify) notifyListeners();
      return true;
    }

    var allInSameTree = _initialRoot != null && identical(_initialRoot!.tree, tree);
    if (allInSameTree) {
      for (final old in _stack) {
        if (old != null && !identical(old.tree, tree)) {
          allInSameTree = false;
          break;
        }
      }
    }
    if (allInSameTree) {
      if (_stack.isEmpty) {
        _stack.add(_initialRoot);
        if (notify) notifyListeners();
        return true;
      }
      return false;
    }

    final neededIds = <String>{};
    final initialId = _initialRoot == null ? null : idGetter(_initialRoot!);
    if (initialId != null) neededIds.add(initialId);
    final stackIds = List<String?>.filled(_stack.length, null);
    for (var i = 0; i < _stack.length; i++) {
      final old = _stack[i];
      if (old != null) {
        final id = idGetter(old);
        stackIds[i] = id;
        neededIds.add(id);
      }
    }

    final found = <String, TreeNode<RD>>{};
    if (neededIds.isNotEmpty) {
      tree.visitBefore((node) {
        final id = idGetter(node);
        if (neededIds.contains(id)) {
          found[id] = node;
          if (found.length == neededIds.length) {
            return VisitResult.stop;
          }
        }
        return VisitResult.continueVisit;
      });
    }

    final initial = initialId == null ? treeRoot : found[initialId] ?? treeRoot;
    final stack = <TreeNode<RD>?>[];
    for (var i = 0; i < _stack.length; i++) {
      final id = stackIds[i];
      if (id == null) {
        stack.add(null);
      } else {
        final node = found[id];
        if (node == null) break;
        stack.add(node);
      }
    }
    if (stack.isEmpty) stack.add(initial);
    var same = identical(initial, _initialRoot) && stack.length == _stack.length;
    if (same) {
      for (var i = 0; i < stack.length; i++) {
        if (!identical(stack[i], _stack[i])) {
          same = false;
          break;
        }
      }
    }
    if (same) {
      return false;
    }
    _initialRoot = initial;
    _stack
      ..clear()
      ..addAll(stack);
    if (notify) notifyListeners();
    return true;
  }

  void reset() {
    if (_stack.length == 1 && _stack.first == _initialRoot) {
      return;
    }
    _stack
      ..clear()
      ..add(_initialRoot);
    notifyListeners();
  }

  void _ensureInitialized() {
    if (_stack.isEmpty) {
      _stack.add(_initialRoot);
    }
  }
}
