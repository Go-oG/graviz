import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

import '../graviz_tree.dart';

abstract class BaseTreeMark<RD>
    extends
        TransformMark<
          Tree<RD>,
          TreeNode<RD>,
          TreeEdge<RD, LayoutAttr>,
          TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr>
        > {
  final int? maxVisibleDepth;
  final bool onlyDrawLeaf;
  final Fun2<MarkElement, PaintStyle>? style;
  final TreeDrillController<RD> drillController;
  final TreeExpansionController<RD> expansionController;

  TreeDataProvider<RD> get _treeDataProvider =>
      dataProvider as TreeDataProvider<RD>;

  BaseTreeMark({
    required HierarchicalLayout<RD, LayoutAttr, LayoutAttr> layout,
    required TreeDataProvider<RD> dataProvider,
    TreeDrillController<RD>? drillController,
    TreeExpansionController<RD>? expansionController,
    int? maxVisibleDepth,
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
    LineStyle? lineStyle,
    super.dash,
    super.defaultShape = ShapeSpec.circle,
    super.tileCache,
  }) : drillController = drillController ?? TreeDrillController<RD>(),
       maxVisibleDepth =
           maxVisibleDepth ??
           (dataProvider is VisibleTreeDataProvider<RD>
               ? dataProvider.maxVisibleDepth
               : null),
       expansionController =
           expansionController ??
           (dataProvider is VisibleTreeDataProvider<RD>
               ? dataProvider.expansionController
               : TreeExpansionController<RD>(
                   nodeIdGetter: dataProvider.nodeIdGetter,
                 )),
       super(
         dataProvider: dataProvider,
         transformLayout: layout,
         lineStyle:
             lineStyle ??
             (layout is TreeLayout
                 ? (layout as TreeLayout).lineStyle
                 : const NormalLineStyle()),
       ) {
    if (dataProvider is VisibleTreeDataProvider<RD> &&
        (!layout.supportExpandCollapse ||
            !identical(
              this.expansionController,
              dataProvider.expansionController,
            ) ||
            this.maxVisibleDepth != dataProvider.maxVisibleDepth)) {
      throw ArgumentError(
        'VisibleTreeDataProvider requires an expandable layout with matching controller and depth.',
      );
    }
  }

  @override
  HierarchicalLayout<RD, LayoutAttr, LayoutAttr> get transformLayout =>
      super.transformLayout as HierarchicalLayout<RD, LayoutAttr, LayoutAttr>;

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

abstract class BaseTreeView<RD, G extends BaseTreeMark<RD>>
    extends
        CoreMarkView<
          Tree<RD>,
          TreeNode<RD>,
          TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr>,
          G
        > {
  late final VoidCallback _controllerListener = _onControllerChanged;
  final _layoutChanges = ValueNotifier<int>(0);
  TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr>? _notifiedRuntime;

  final Map<Object, List<MarkElement>> _highlightLayers = Map.identity();

  final Map<Object, void Function(Canvas2, Boundary)> _pathLayers =
      Map.identity();

  void requestPathRepaint() {
    if (!isDisposed) repaintParent(null);
  }

  void setPathLayer(Object owner, void Function(Canvas2, Boundary)? painter) {
    if (isDisposed) return;
    if (painter == null) {
      if (_pathLayers.remove(owner) == null) return;
    } else {
      _pathLayers[owner] = painter;
    }
    repaintParent(null);
  }

  /// Draw transient highlights outside both the tile cache and the world pictures.
  void setHighlightLayer(Object owner, Set<TreeNode<RD>> nodes) {
    final runtime = renderData;
    if (isDisposed) return;
    if (runtime == null || nodes.isEmpty) {
      if (_highlightLayers.remove(owner) == null) return;
    } else {
      _highlightLayers[owner] = [
        if (mark.drawEdge) ...runtime.edgesWithin(nodes),
        for (final node in nodes) ?runtime.element(node),
      ];
    }
    repaintParent(null);
  }

  @override
  void onDraw(Canvas2 canvas) {
    if ((_highlightLayers.isEmpty && _pathLayers.isEmpty) || !isKeyframeReady) {
      super.onDraw(canvas);
      return;
    }
    final dim = _highlightLayers.isNotEmpty;
    if (dim) {
      canvas.saveLayer(selfScrollBox, Paint()..color = const Color(0x55ffffff));
    }
    try {
      super.onDraw(canvas);
    } finally {
      if (dim) canvas.restore();
    }
    coord.paintContent(canvas, () {
      final viewport = RectBoundary.fromRect(visibleContentBox);
      for (final painter in _pathLayers.values) {
        painter(canvas, viewport);
      }
      for (final layer in _highlightLayers.values) {
        for (final element in layer) {
          if (element.removed || !isRenderElement(element)) continue;
          // Resolve the active appearance only during this overlay draw.
          final added = element.addState(NodeState.active);
          try {
            element.draw(canvas, viewport);
          } finally {
            if (added) element.removeState(NodeState.active);
          }
        }
      }
    });
  }

  int _layoutGeneration = 0;
  bool _storeReady = false;

  @protected
  Set<TreeNode<RD>> get visibleRenderNodes => renderData?.topology ?? const {};

  /// 当前绘制/命中生效的可见节点集合，子类可覆盖以提供 LOD 集合
  Set<TreeNode<RD>> activeRenderNodes(
    TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr> data,
  ) => visibleRenderNodes;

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
  LineStyle get edgeLineStyle => mark.lineStyle;

  @override
  void onCreated() {
    super.onCreated();
    final provider = mark.dataProvider;
    if (provider is VisibleTreeDataProvider<RD>) {
      provider.attachDrillController(mark.drillController);
    }
    mark.drillController.addListener(_controllerListener);
    mark.expansionController.addListener(_controllerListener);
  }

  void _resetTreeResources() {
    _layoutGeneration++;
    _notifiedRuntime = null;
    _storeReady = false;
    _highlightLayers.clear();
    _pathLayers.clear();
    _batchPainter = null;
  }

  @override
  void releaseKeyframeResources() {
    _resetTreeResources();
    super.releaseKeyframeResources();
  }

  @override
  void dispose() {
    if (isDisposed) return;
    _resetTreeResources();
    mark.drillController.removeListener(_controllerListener);
    mark.expansionController.removeListener(_controllerListener);
    final provider = mark.dataProvider;
    if (provider is VisibleTreeDataProvider<RD>) {
      provider.detachDrillController(mark.drillController);
    }
    super.dispose();
    _layoutChanges.value++;
    _layoutChanges.dispose();
  }

  void _onControllerChanged() {
    _layoutGeneration++;
    _storeReady = false;
    incrementInteractionVersion();
    // The provider's row update is the sole layout request for a visible tree.
    if (mark.dataProvider is! VisibleTreeDataProvider<RD>) {
      requestLayout(LayoutReason.childMounted);
    }
  }

  @override
  void notifyKeyframeChanged() {
    super.notifyKeyframeChanged();
    final runtime = renderData;
    if (!isDisposed &&
        isKeyframeReady &&
        runtime != null &&
        !identical(runtime, _notifiedRuntime)) {
      _notifiedRuntime = runtime;
      _storeReady = true;
      final rendered = runtime.renderNodes;
      if (rendered.length < runtime.vertexNodeMap.length) {
        for (final entry in runtime.vertexNodeMap.entries) {
          if (!rendered.contains(entry.key)) {
            if (entry.value.shape is! EmptyShape) {
              entry.value.shape = EmptyShape();
            }
            if (entry.value.labels.isNotEmpty) entry.value.disposeLabel();
          }
        }
      }
      _layoutChanges.value++;
    }
  }

  @override
  void onLayoutData(
    TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr> data,
    LayoutReason reason,
  ) {
    _layoutGeneration++;
    _storeReady = false;
    _notifiedRuntime = null;
    final generation = _layoutGeneration;
    if (mark.drillController.synchronize(
      data.data,
      data.nodeIdGetter,
      notify: false,
    )) {
      incrementInteractionVersion();
    }
    final node = effectiveStartRenderNode(data);
    if (node == null || !mark.transformLayout.supportChildLayout) {
      if (data.vertexNodeMap.length >= 512 &&
          mark.transformLayout is TreeLayout &&
          !mark.transformLayout.isDynamicLayout &&
          mark.animationConfig(context, reason, AnimationType.layout) == null &&
          mark.label == null &&
          !mark.transforms.any((transform) => transform.postLayoutEnabled)) {
        _layoutStaticTree(data, reason, generation);
        return;
      }
      super.onLayoutData(data, reason);
      return;
    }

    mark.transformLayout.stopLayout();
    final callback = createLayoutCallback(reason);
    unawaited(() async {
      try {
        mark.transformLayout.onLayoutChildren(
          this,
          data,
          callback,
          node,
          false,
        );
        await callback.rebuildShapes();
        if (isDisposed ||
            generation != _layoutGeneration ||
            !identical(renderData, data) ||
            !callback.active) {
          return;
        }
        callback.layoutEnd();
      } catch (e, s) {
        if (generation == _layoutGeneration && !isDisposed && callback.active) {
          callback.layoutError(e, s);
        }
      }
    }());
  }

  /// Without transitions the core diff snapshots and temporary animation sets
  /// serve no purpose. Keep the core completion callback as the sole commit of
  /// the spatial index, pending disposals and keyframe notification.
  void _layoutStaticTree(
    TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr> data,
    LayoutReason reason,
    int generation,
  ) {
    final callback = createLayoutCallback(reason);
    bool active() =>
        !isDisposed &&
        generation == _layoutGeneration &&
        callback.active &&
        identical(renderData, data);
    final layout =
        mark.transformLayout
            as StaticHierarchicalLayout<RD, LayoutAttr, LayoutAttr>;
    // Keep synchronous layouts in the current paint frame. Only yield for real
    // futures so the next draw never presents a partially updated tree.
    unawaited(() async {
      try {
        layout.stopLayout();
        final result = layout.onLayout(this, data, callback);
        if (result is Future<void>) await result;
        if (!active()) return;
        final nodes = List<MarkElement>.of(data.vertexElementList);
        final reuseGeometry =
            reason == LayoutReason.childMounted &&
            mark.shapeBuilder == null &&
            context.option.shapeBuilders.isEmpty;
        for (final node in nodes) {
          final shape = reuseGeometry
              ? updateNodePosition(node)
              : updateNodeShape(node);
          if (shape is Future<void>) {
            await shape;
            if (!active()) return;
          }
          final style = node.syncStyle();
          if (style is Future<void>) await style;
          if (!active()) return;
        }
        mark.transformLayout.sortElements(this, nodes);
        for (var i = 0; i < nodes.length; i++) {
          nodes[i].drawOrder = i;
        }
        var index = 0;
        for (final edge in data.edgeElementList) {
          final shape = edge.syncShape(this);
          if (shape is Future<void>) {
            await shape;
            if (!active()) return;
          }
          final style = edge.syncStyle();
          if (style is Future<void>) await style;
          if (!active()) return;
          edge.drawOrder = index++;
        }
        if (active()) callback.layoutEnd();
      } catch (error, stack) {
        if (active()) callback.layoutError(error, stack);
      }
    }());
  }

  TreeNode<RD>? effectiveStartRenderNode([
    TreeLayoutRuntime<RD, LayoutAttr, LayoutAttr>? data,
  ]) {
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

  bool isRenderNode(TreeNode<RD> node) =>
      identical(node.tree, renderData?.data) &&
      visibleRenderNodes.contains(node);

  bool isDisplayLeaf(TreeNode<RD> node) =>
      renderData?.isDisplayLeaf(node) ?? false;

  bool isDrawableNode(TreeNode<RD> node, {Set<TreeNode<RD>>? activeNodes}) =>
      (activeNodes?.contains(node) ?? isRenderNode(node)) &&
      (!onlyDrawLeaves || isDisplayLeaf(node));

  bool isRenderElement(Element element, {Set<TreeNode<RD>>? activeNodes}) {
    if (element is LeafElement) {
      final node = element.datum.origin;
      return node is TreeNode<RD> &&
          isDrawableNode(node, activeNodes: activeNodes);
    }
    if (!mark.drawEdge || element is! TreeEdge<RD, LayoutAttr>) return false;
    return activeNodes == null
        ? isRenderNode(element.from) && isRenderNode(element.to)
        : activeNodes.contains(element.from) &&
              activeNodes.contains(element.to);
  }

  ({
    Boundary viewport,
    List<LeafElement> nodes,
    List<TreeEdge<RD, LayoutAttr>> edges,
  })?
  _drawQuery;
  PrimitiveBatchPainter? _batchPainter;

  @protected
  bool get isDrawingTreeElements => _drawQuery != null;

  @override
  PaintResult onDrawElements(Canvas2 canvas, Boundary viewport) {
    final previous = _drawQuery;
    final nodes = <LeafElement>[];
    final edges = <TreeEdge<RD, LayoutAttr>>[];
    // A committed store already contains only the current topology and drawable leaves.
    final filtered = _storeReady && isKeyframeReady && !inAnimation;
    for (final element in queryDrawElements(viewport)) {
      if (!filtered && !isRenderElement(element)) continue;
      if (element is LeafElement) {
        nodes.add(element);
      } else if (element is TreeEdge<RD, LayoutAttr>) {
        edges.add(element);
      }
    }
    _drawQuery = (viewport: viewport, nodes: nodes, edges: edges);
    try {
      return super.onDrawElements(canvas, viewport);
    } finally {
      _drawQuery = previous;
    }
  }

  List<LeafElement> visibleNodeElements(
    Boundary viewPort, {
    bool onlyDrawLeaf = false,
  }) {
    final query = _drawQuery;
    if (query != null &&
        identical(query.viewport, viewPort) &&
        onlyDrawLeaf == onlyDrawLeaves) {
      return query.nodes;
    }
    final data = renderData;
    if (data == null) return const [];
    final visible = activeRenderNodes(data);
    final result = <LeafElement>[];
    for (final element in queryDrawElements(viewPort)) {
      if (element is! LeafElement) continue;
      final node = element.datum.origin;
      if (node is TreeNode<RD> &&
          visible.contains(node) &&
          (!onlyDrawLeaf || data.isDisplayLeaf(node))) {
        result.add(element);
      }
    }
    return result;
  }

  List<TreeEdge<RD, LayoutAttr>> visibleEdgeElements(Boundary viewPort) {
    final query = _drawQuery;
    if (query != null && identical(query.viewport, viewPort)) {
      return query.edges;
    }
    if (!mark.drawEdge || renderData == null) return const [];
    return [
      for (final element in queryDrawElements(viewPort))
        if (element is TreeEdge<RD, LayoutAttr> && isRenderElement(element))
          element,
    ];
  }

  PaintResult _drawBatch(
    Canvas2 canvas,
    Boundary viewport,
    List<MarkElement> elements,
    bool labels,
  ) {
    if (elements.isEmpty) return PaintResult.none;
    final batch = _batchPainter ?? PrimitiveBatchPainter(canvas, viewport);
    _batchPainter = null;
    try {
      batch.reset(canvas, viewport);
      for (final element in elements) {
        batch.draw(element, labels: labels);
      }
      batch.flush();
      return batch.hasPainted ? PaintResult.painted : PaintResult.none;
    } finally {
      batch.releaseCanvas();
      _batchPainter ??= batch;
    }
  }

  PaintResult drawVisibleNodes(
    Canvas2 canvas,
    Boundary viewPort, {
    bool onlyDrawLeaf = false,
    bool drawLabel = true,
  }) => _drawBatch(
    canvas,
    viewPort,
    visibleNodeElements(viewPort, onlyDrawLeaf: onlyDrawLeaf),
    drawLabel,
  );

  PaintResult drawVisibleEdges(Canvas2 canvas, Boundary viewPort) => _drawBatch(
    canvas,
    viewPort,
    visibleEdgeElements(viewPort),
    drawsEdgeLabels,
  );

  @override
  PaintResult onDrawNodes(Canvas2 canvas, Boundary viewPort) =>
      drawVisibleNodes(
        canvas,
        viewPort,
        onlyDrawLeaf: onlyDrawLeaves,
        drawLabel: drawsNodeLabels,
      );

  @override
  PaintResult onDrawEdges(Canvas2 canvas, Boundary viewPort) =>
      mark.drawEdge ? drawVisibleEdges(canvas, viewPort) : PaintResult.none;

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
  Iterable<MarkElement> getAllElements() =>
      _filterRenderElements(super.getAllElements());

  List<T> _filterRenderElements<T extends Element>(Iterable<T> candidates) {
    final data = renderData;
    if (data == null) return [];
    final active = activeRenderNodes(data);
    return [
      for (final e in candidates)
        if (isRenderElement(e, activeNodes: active)) e,
    ];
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
    return root == null
        ? const []
        : List.unmodifiable([...root.ancestors.reversed, root]);
  }

  List<TreeNode<RD>?> get drillStack =>
      List<TreeNode<RD>?>.unmodifiable(_stack);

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
    while (_stack.length > 1 &&
        _stack.last != null &&
        _stack.last!.depth >= node.depth) {
      _stack.removeLast();
    }
    _stack.add(node);
    notifyListeners();
    return true;
  }

  /// 数据更新后重新解析下钻节点，已删除的分支退回到仍然存在的历史节点
  bool synchronize(
    Tree<RD> tree,
    String Function(TreeNode<RD>) idGetter, {
    bool notify = true,
  }) {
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

    var allInSameTree =
        _initialRoot != null && identical(_initialRoot!.tree, tree);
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
    var same =
        identical(initial, _initialRoot) && stack.length == _stack.length;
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
