import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

/// Mark 的核心渲染视图，统一管理布局、渲染元素、标签和动画生命周期
///
/// [RD] 表示布局输入数据类型，[V] 表示顶点数据类型
/// [DR] 表示布局运行时类型，[G] 表示当前视图绑定的 Mark 类型
/// 静态布局通过差异比较生成过渡动画，动态布局通过回调持续更新元素位置
class CoreMarkView<RD, V, DR extends LayoutRuntime<RD, V, Object?, LayoutAttr, LayoutAttr>, G extends Mark<V>>
    extends MarkView<G>
    with TileMixin {
  CoreMarkView(super.context, super.mark);

  /// 当前布局任务，替换或清空后旧回调自动失效
  _LayoutRun<DR>? _layoutRun;

  /// 复用基本图元合批绘制器，避免每帧或每瓦片重复分配 Float32List/Path/Paint
  PrimitiveBatchPainter? _batchPainter;

  /// 启用标签显示限制时上一轮选中的元素，按对象标识记录以清理过期标签
  final Set<MarkElement> _labelledElements = Set.identity();

  /// 标签是否设置了最大显示数量或最小可见缩放比例
  bool get _limitLabels =>
      mark.label != null && (mark.label!.maxVisibleCount != null || mark.label!.minVisibleScale > 0);

  /// 数量限制、全局选择器和标签变换需要共同处理完整候选集合
  bool get _requiresGlobalLabels =>
      _limitLabels || mark.label?.transform != null || (mark.label?.selector.requiresFullSet ?? false);

  /// 是否允许同步和绘制节点标签，与边标签开关相互独立
  bool get drawsNodeLabels => mark.label != null;

  /// 是否允许同步和绘制边标签，与节点标签开关相互独立
  bool get drawsEdgeLabels => true;

  /// 布局同步边时的默认线型。需要沿用 Mark 线型的视图可覆盖此属性。
  @protected
  LineStyle get edgeLineStyle => const NormalLineStyle();

  /// 标签同步使用的边集合，同时覆盖过渡中的旧边和尚未提交绘制的新边
  Set<MarkElement> get _labelEdgeElements {
    if (drawsNodeLabels == drawsEdgeLabels) return const {};
    return Set<MarkElement>.identity()
      ..addAll(edgeElementSet)
      ..addAll(renderData?.edgeElementList ?? const <MarkElement>[]);
  }

  /// 按布局中的元素角色选择标签开关，组合节点同样使用节点标签开关
  bool _drawsElementLabel(MarkElement element, Set<MarkElement> edges) {
    return edges.contains(element) ? drawsEdgeLabels : drawsNodeLabels;
  }

  /// 更新单个元素标签，存在全局规则时重新选择完整布局中的标签
  @override
  void syncElementLabel(MarkElement node) {
    if (_requiresGlobalLabels) {
      final runtime = renderData;
      syncElementLabels(inAnimation || runtime == null ? getAllElements() : _iterRuntimeElements(runtime));
    } else {
      syncElementLabels([node]);
    }
  }

  /// 根据标签开关、视口和显示限制同步元素标签
  ///
  /// 节点和边分别应用各自的标签开关，禁用的元素清除标签且不参与显示数量分配
  /// 候选筛选、数量限制与标签变换统一由 LabelHelper 执行
  /// 设置限制时先按缩放比例和可见范围筛选，再按绘制顺序执行选择器和数量截断
  /// 同时清理本轮未选中的旧标签，并在更新后通知关键帧缓存失效
  @override
  void syncElementLabels(Iterable<MarkElement>? nodeList) {
    if (nodeList == null) return;
    final edges = _labelEdgeElements;
    final nodes = <MarkElement>[];
    for (final node in nodeList) {
      if (_drawsElementLabel(node, edges)) {
        nodes.add(node);
      } else {
        node.disposeLabel();
      }
    }
    if (!_limitLabels) {
      for (final node in _labelledElements) {
        if (!_drawsElementLabel(node, edges)) node.disposeLabel();
      }
    }
    final selected = LabelHelper.updateLabels(this, nodes, previous: _limitLabels ? _labelledElements : const []);
    _labelledElements
      ..clear()
      ..addAll(_limitLabels ? selected : const <MarkElement>[]);
    notifyKeyframeChanged();
  }

  /// 在无需重新布局且关键帧就绪时，重新筛选视口内受显示限制的标签
  /// 更新受影响元素的空间索引，并合并标签变化前后的绘制范围请求重绘
  void _updateViewportLabels(CoordViewportEvent event) {
    if (!_limitLabels || !isKeyframeReady || coord.viewportChangeNeedsLayout(event)) return;
    final previous = Set<MarkElement>.identity()..addAll(_labelledElements);
    final candidates = elementStore.search(visibleContentBox).whereType<MarkElement>().toList();
    final dirty = previous.map((e) => e.paintBounds).toList();
    syncElementLabels(candidates);
    for (final node in previous..addAll(_labelledElements)) {
      elementStore.update(node);
      dirty.add(node.paintBounds);
    }
    if (dirty.isNotEmpty) repaint(dirty: dirty);
  }

  /// 当前布局运行时，保存布局输入、属性以及顶点和边元素
  /// 尚未布局或释放关键帧资源后为空
  DR? renderData;

  /// 当前布局是否已完成并可供关键帧捕获
  bool _keyframeLayoutReady = false;

  /// 布局已完成、视图已有尺寸且不在动画中时，才允许使用当前关键帧
  @override
  bool get isKeyframeReady => _keyframeLayoutReady && super.isKeyframeReady;

  /// 释放隐藏关键帧的派生元素、形状、标签和瓦片缓存
  ///
  /// 数据源节点仍由数据管理器持有，仅清空其渲染资源并使待完成的同步操作失效
  /// 清理后将视图标记为待布局，重新显示时需要重新准备关键帧
  void releaseKeyframeResources() {
    _labelledElements.clear();
    _keyframeLayoutReady = false;
    cancelLayoutRun(finalize: false);
    transformLayout.stopLayout();
    disposeElements([
      ...pendingDisposals.where((element) => !sourceElementSet.contains(element)),
      ...?renderData?.ownedElementList,
    ], protectedElements: sourceElementSet);

    for (final element in sourceElementSet) {
      element.invalidatePendingSync();
      element.shape = EmptyShape();
      element.clearAttr();
      element.disposeLabel();
    }

    pendingDisposals = const [];
    renderData = null;
    sourceElementSet = Set.identity();
    vertexElementSet = Set.identity();
    edgeElementSet = Set.identity();

    releaseTileCache();

    clearNodeSet();

    markSelfDirtyLayout(LayoutReason.other);
    notifyKeyframeChanged();
  }

  /// 当前静态布局创建的动画节点，用于统一停止和移除动画
  List<AnimNode> _layoutAnimations = const [];

  /// 获取 Mark 绑定的布局策略，未配置时抛出 [StateError]
  MarkLayout<RD, V, Object?, DR> get transformLayout {
    final transform = mark.layoutTransform;
    if (transform == null) {
      throw StateError('${mark.runtimeType} does not provide a layoutTransform');
    }
    return transform as MarkLayout<RD, V, Object?, DR>;
  }

  /// 停止布局和动画，释放待清理元素及当前运行时持有的派生元素
  @override
  void dispose() {
    cancelLayoutRun(finalize: false);
    transformLayout.stopLayout();
    disposeElements([
      ...pendingDisposals,
      ...?renderData?.ownedElementList,
    ]);
    pendingDisposals = const [];
    renderData = null;
    _labelledElements.clear();
    super.dispose();
  }

  /// 查询指定内容视口内的元素，范围与本次绘制一致时复用已排序的结果
  List<Element> queryDrawElements(Boundary viewport) => _sortedSearch(viewport.asRect);

  /// 查询元素并按绘制顺序排序，供顶点和边绘制共享
  /// 静态布局动画期间查询全部元素，避免空间索引尚未反映动画位置而漏绘
  List<Element> _sortedSearch(Rect rect) {
    return inAnimation && !transformLayout.isDynamicLayout
        ? elementStore.sortedValues()
        : elementStore.searchSorted(rect);
  }

  /// 从共用查询结果中筛选当前顶点集合，并批量绘制顶点及允许显示的标签
  @override
  PaintResult onDrawNodes(Canvas2 canvas, Boundary viewPort) {
    return drawElements(canvas, viewPort, vertexElementSet, labels: drawsNodeLabels);
  }

  /// 从共用查询结果中筛选当前边集合，并批量绘制边及允许显示的边标签
  @override
  PaintResult onDrawEdges(Canvas2 canvas, Boundary viewPort) {
    return drawElements(canvas, viewPort, edgeElementSet, labels: drawsEdgeLabels);
  }

  @protected
  PaintResult drawElements(Canvas2 canvas, Boundary viewport, Set<MarkElement> elements, {required bool labels}) {
    if (elements.isEmpty) {
      return PaintResult.none;
    }
    final batch = _batchPainter ?? PrimitiveBatchPainter(canvas, viewport);
    _batchPainter = null;
    batch.reset(canvas, viewport);
    try {
      for (final element in queryDrawElements(viewport)) {
        if (element is! MarkElement || !elements.contains(element)) continue;
        batch.draw(element, labels: labels);
      }
      batch.flush();
      return batch.hasPainted ? PaintResult.painted : PaintResult.none;
    } finally {
      batch.releaseCanvas();
      _batchPainter ??= batch;
    }
  }

  /// 结束上一轮布局活动，准备新运行时并通过 [onLayoutData] 启动布局
  ///
  /// 从数据管理器取得源节点，并根据 Mark 类型解析布局输入
  /// 切换运行时后记录待释放元素和布局任务，防止旧异步结果覆盖新布局
  @nonVirtual
  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    _keyframeLayoutReady = false;
    cancelLayoutRun();
    transformLayout.stopLayout();
    notifyKeyframeChanged();
    final oldRuntime = renderData;
    final oldSources = sourceElementSet;
    final nodeList = List<LeafElement>.from(context.dataManager.markNodes(mark));
    final values = List<V>.from(mark.dataProvider.value);
    final RD layoutData;
    if (mark is TransformMark) {
      layoutData = (mark as TransformMark).layoutData(values) as RD;
    } else {
      layoutData = transformLayout.resolveData(mark, values);
    }
    final nextRuntime = transformLayout.invert(context, mark, layoutData, nodeList, oldRuntime);
    renderData = nextRuntime;

    sourceElementSet = Set<LeafElement>.identity()..addAll(nodeList);
    pendingDisposals = _obsoleteElements(oldRuntime, oldSources, nextRuntime, sourceElementSet);

    _layoutRun = _LayoutRun(nextRuntime, oldRuntime);
    onLayoutData(nextRuntime, reason);
  }

  /// 布局运行时准备完成后的兼容扩展点，根据布局策略启动静态或动态流程
  @protected
  void onLayoutData(DR data, LayoutReason reason) {
    final run = _layoutRun!;
    if (transformLayout.isDynamicLayout) {
      inAnimation = true;
      _executeLayout(reason, run);
    } else {
      run.diffing = true;
      _startStaticLayout(reason, run);
    }
  }

  /// 比较新旧元素并驱动静态布局的进入、更新和退出动画
  ///
  /// 坐标缩放或关键帧已接管过渡时跳过布局动画
  /// 动画完成后提交最终元素集合、释放旧元素并将关键帧标记为就绪
  void _startStaticLayout(LayoutReason reason, _LayoutRun<DR> run) {
    final oldRuntime = run.oldRuntime;
    final nextRuntime = run.runtime;
    final oldList = oldRuntime == null ? <MarkElement>[] : _iterRuntimeElements(oldRuntime).toList();
    final newList = _iterRuntimeElements(nextRuntime).toList();
    late final DiffLayout<MarkElement> diffLayout;
    diffLayout = DiffLayout<MarkElement>(
      view: this,
      oldNodeList: oldList,
      newNodeList: newList,
      optionFun: (diff) {
        if (reason == LayoutReason.coordZoom || _hasKeyframeTransition) {
          return null;
        }
        return mark.animationConfig(
          context,
          reason,
          AnimationType.layout,
          objCount: _layoutAnimObjectCount(diff.newSet),
        );
      },
      animateCountFun: (_, nodes) => _layoutAnimObjectCount(nodes),
      isActive: () => _isCurrentLayout(run),
      onLayout: (_) async {
        _executeLayout(reason, run);
        await run.completion.future;
      },
      onAnimateStart: (diff) {
        if (!_isCurrentLayout(run)) {
          return;
        }
        inAnimation = true;
        _setDiffElements(diffLayout.activeNodes, oldRuntime, nextRuntime);
      },
      onAnimateEnd: (diff) {
        _completeLayout(nextRuntime, run);
      },
      onAnimateFrameUpdate: (t, type, inAnimList, allList) {
        if (!_isCurrentLayout(run)) {
          return;
        }
        if (_requiresGlobalLabels) {
          _scheduleAnimGlobalLabelSync(run, allList);
        } else {
          syncElementLabels(inAnimList);
          repaint();
        }
      },
      removeDataCall: (_) {},
    );
    run.diffLayout = diffLayout;
    unawaited(() async {
      try {
        final nodes = await diffLayout.layout();
        if (!_isCurrentLayout(run)) {
          diffLayout.cancel();
          for (final node in nodes) {
            node.dispose();
          }
          return;
        }
        _layoutAnimations = nodes;
        if (nodes.isNotEmpty) {
          addAnimations(nodes);
        }
      } catch (error, stack) {
        _failLayout(run, error, stack);
      }
    }());
  }

  /// 同帧多个动画分组共享全局标签筛选时，合批到微任务统一同步一次标签与重绘
  void _scheduleAnimGlobalLabelSync(_LayoutRun<DR> run, List<MarkElement> allList) {
    run.pendingLabelSyncNodes = allList;
    if (run.globalLabelSyncQueued) {
      return;
    }
    run.globalLabelSyncQueued = true;
    scheduleMicrotask(() {
      run.globalLabelSyncQueued = false;
      final nodes = run.pendingLabelSyncNodes;
      run.pendingLabelSyncNodes = null;
      if (nodes == null || !inAnimation || !_isCurrentLayout(run)) {
        return;
      }
      syncElementLabels(nodes);
      repaint();
    });
  }

  /// 祖先关键帧视图是否正在执行过渡，用于跳过目标帧内部重复的布局动画
  bool get _hasKeyframeTransition {
    ViewParent? node = parent;
    while (node is ViewNode) {
      final view = node as ViewNode;
      if (view is TimingKeyframeView && view.isTransitioning) return true;
      node = view.parent;
    }
    return false;
  }

  /// 静态和动态布局共用任务回调，仅在提交时区分是否还需差异动画
  @protected
  LayoutCallback createLayoutCallback(LayoutReason reason) {
    final run = _layoutRun!;
    return LayoutCallback(
      isActive: () => _isCurrentLayout(run),
      onRebuildNodesShape: () async {
        if (_isCurrentLayout(run)) await onBuildShapeAndStyle(reason);
      },
      onUpdateNodesShapePosition: () async {
        if (_isCurrentLayout(run)) await onUpdateShapePosition();
      },
      onRepaint: () {
        if (_isCurrentLayout(run)) repaint();
      },
      onLayoutEnd: () {
        if (!_isCurrentLayout(run) || run.completion.isCompleted) return;
        run.complete();
        if (!run.diffing) _completeLayout(run.runtime, run);
      },
      onLayoutError: (error, stack) => _failLayout(run, error, stack),
    );
  }

  /// 将布局策略同步抛出的异常接入统一失败处理
  void _executeLayout(LayoutReason reason, _LayoutRun<DR> run) {
    if (!_isCurrentLayout(run)) return;
    try {
      transformLayout.doLayout(this, run.runtime, createLayoutCallback(reason));
    } catch (error, stack) {
      _failLayout(run, error, stack);
    }
  }

  /// 失败结果不参与动画或关键帧捕获，保留已构建的元素供后续布局接替
  void _failLayout(_LayoutRun<DR> run, Object error, StackTrace stack) {
    if (!_isCurrentLayout(run)) return;
    cancelLayoutRun(finalize: false);
    _keyframeLayoutReady = false;
    _setRuntimeElements(run.runtime);
    finishPendingDisposals();
    logE(error, stack);
    notifyKeyframeChanged();
    repaint();
  }

  /// 先执行布局后变换，再同步顶点和边的形状、样式及标签
  ///
  /// [syncStyle] 为 false 时仅更新几何位置并保留原有样式和绘制顺序
  /// [positionNodes] 和 [positionEdges] 可限定更新集合，未提供时使用运行时的全部元素
  /// 局部更新遇到全局标签筛选或标签变换时仍同步完整标签集合
  /// 每次异步操作后校验布局任务，防止过期任务继续修改当前元素
  Future<void> _syncElementVisuals(
    LayoutReason reason,
    DR runtime,
    _LayoutRun<DR>? run, {
    bool syncStyle = true,
    List<MarkElement>? positionNodes,
    List<MarkElement>? positionEdges,
  }) async {
    final nodes = positionNodes ?? runtime.vertexElementList.toList();
    final edges = positionEdges ?? runtime.edgeElementList.toList();
    await _applyPostLayoutTransforms(reason, nodes, run);
    if (!_isCurrentLayout(run)) {
      return;
    }
    await _syncElements(
      nodes,
      run,
      syncStyle: syncStyle,
      shape: syncStyle ? updateNodeShape : updateNodePosition,
    );
    if (!_isCurrentLayout(run)) return;
    if (syncStyle) {
      transformLayout.sortElements(this, nodes);
      nodes.each((element, index) => element.drawOrder = index);
    }
    final lineStyle = edgeLineStyle;
    await _syncElements(
      edges,
      run,
      syncStyle: syncStyle,
      shape: (edge) =>
          syncStyle ? edge.syncShape(this, lineStyle: lineStyle) : edge.syncShapePosition(this, lineStyle: lineStyle),
    );
    if (!_isCurrentLayout(run)) return;
    if (syncStyle) edges.each((element, index) => element.drawOrder = index);
    final globalLabels = !syncStyle && positionNodes != null && _requiresGlobalLabels;
    syncElementLabels([
      ...(globalLabels ? runtime.vertexElementList : nodes),
      ...(globalLabels ? runtime.edgeElementList : edges),
    ]);
  }

  /// 同步一组元素的形状和样式，在异步边界后检查任务是否仍然有效
  Future<void> _syncElements(
    List<MarkElement> elements,
    _LayoutRun<DR>? run, {
    required bool syncStyle,
    required FutureOr<void> Function(MarkElement) shape,
  }) async {
    for (final element in elements) {
      final shapeResult = shape(element);
      if (shapeResult is Future<void>) await shapeResult;
      if (!_isCurrentLayout(run)) return;
      if (syncStyle) {
        final styleResult = element.syncStyle();
        if (styleResult is Future<void>) await styleResult;
        if (!_isCurrentLayout(run)) return;
      }
    }
  }

  /// 重新构建当前布局的形状、样式和标签，并提交元素集合及清理旧元素
  @protected
  FutureOr<void> onBuildShapeAndStyle(LayoutReason reason) async {
    final runtime = renderData;
    final run = _layoutRun;
    if (runtime == null || !_isCurrentLayout(run)) {
      return;
    }
    await _syncElementVisuals(reason, runtime, run);
    if (_isCurrentLayout(run) && run?.diffing != true) {
      _setRuntimeElements(runtime);
      finishPendingDisposals();
    }
  }

  /// 同步元素位置和空间索引，保留已有元素绑定与瓦片缓存规划
  ///
  /// 同时提供 [nodes] 和 [edges] 且没有布局后变换时，仅更新指定元素
  /// 局部更新通常逐个更新索引并重绘新旧范围，全量更新或全局标签处理时重建索引
  @protected
  Future<void> onUpdateShapePosition({List<MarkElement>? nodes, List<MarkElement>? edges}) async {
    final runtime = renderData;
    final run = _layoutRun;
    if (runtime == null || !_isCurrentLayout(run)) return;
    // 布局后变换可能影响其它节点，此时保留全量几何更新
    final partial = nodes != null && edges != null && !mark.transforms.any((t) => t.postLayoutEnabled);
    final changed = partial ? <MarkElement>[...nodes, ...edges] : null;
    final dirty = changed?.map((e) => elementStore.getBounds(e) ?? e.boundary.asRect).toList();
    await _syncElementVisuals(
      LayoutReason.other,
      runtime,
      run,
      syncStyle: false,
      positionNodes: partial ? nodes : null,
      positionEdges: partial ? edges : null,
    );
    if (!_isCurrentLayout(run) || run?.diffing == true) return;
    if (changed == null || _requiresGlobalLabels) {
      // 全量移动时批量装载索引，保留元素集合及回调绑定
      elementStore.clear();
      elementStore.addAll(vertexElementSet.followedBy(edgeElementSet));
    } else {
      for (final element in changed) {
        elementStore.update(element);
        dirty!.add(element.paintBounds);
      }
      repaint(dirty: dirty);
    }
    notifyKeyframeChanged();
  }

  /// 优先直接更新已有形状的位置，形状不支持位置更新时重新同步整个形状
  @protected
  FutureOr<void> updateNodePosition(MarkElement node) {
    if (node.updateShapePosition(this)) return null;
    return updateNodeShape(node);
  }

  /// 供布局扩展在结果变化时请求重绘，仅响应当前有效布局
  @protected
  void onTransformLayoutUpdate() {
    if (_layoutRun != null && _isCurrentLayout(_layoutRun)) {
      repaint();
    }
  }

  /// 供布局扩展提交结束状态，更新元素集合、清理旧元素并通知关键帧就绪
  @protected
  void onTransformLayoutEnd() {
    final runtime = renderData;
    if (runtime != null && _layoutRun != null) _completeLayout(runtime, _layoutRun);
  }

  /// 统一提交最终元素、标签与就绪状态，监听器仅在提交结束后收到通知
  void _completeLayout(DR runtime, _LayoutRun<DR>? run) {
    if (!_isCurrentLayout(run)) return;
    batchKeyframeChanges(() {
      _keyframeLayoutReady = false;
      _layoutAnimations = const [];
      inAnimation = false;
      syncElementLabels(_iterRuntimeElements(runtime));
      _setRuntimeElements(runtime);
      finishPendingDisposals();
      run?.oldRuntime = null;
      run?.diffLayout = null;
      run?.pendingLabelSyncNodes = null;
      run?.diffing = false;
      _keyframeLayoutReady = true;
      notifyKeyframeChanged();
    });
    repaint();
  }

  /// 依次执行已启用的布局后变换，将计算出的偏移写回仍由原元素持有的布局属性
  /// 变换前清除旧偏移，并跳过缺少布局属性或无法生成边界的元素
  Future<void> _applyPostLayoutTransforms(LayoutReason reason, List<MarkElement> elements, _LayoutRun<DR>? run) async {
    final transforms = mark.transforms.where((transform) => transform.postLayoutEnabled);
    if (transforms.isEmpty) {
      return;
    }
    final entries = <LayoutEntry>[];
    for (final element in elements) {
      final attr = element.attr;
      if (attr == null) {
        continue;
      }
      attr.layoutOffset = null;
      final boundary = attr.createBoundary(this);
      if (boundary == null) {
        continue;
      }
      entries.add(
        LayoutEntry(
          element: element,
          layoutAttr: attr,
          item: MarkLayoutItem(originBoundary: boundary),
        ),
      );
    }
    final items = List<MarkLayoutItem>.unmodifiable([for (final entry in entries) entry.item]);
    for (final transform in transforms) {
      await transform.onPostLayout(this, reason, items);
      if (!_isCurrentLayout(run)) {
        return;
      }
    }
    for (final entry in entries) {
      if (identical(entry.element.attr, entry.layoutAttr)) {
        final offset = entry.item.layoutOffset;
        entry.layoutAttr.layoutOffset = offset == Offset.zero ? null : offset;
      }
    }
  }

  /// 串联运行时中的顶点和边，仅在差异比较需要快照时创建列表
  Iterable<MarkElement> _iterRuntimeElements(DR runtime) sync* {
    yield* runtime.vertexElementList;
    yield* runtime.edgeElementList;
  }

  /// 按对象标识查找新数据源不再使用的旧节点及新运行时不再持有的派生元素
  List<MarkElement> _obsoleteElements(
    DR? oldRuntime,
    Set<LeafElement> oldSources,
    DR nextRuntime,
    Set<LeafElement> nextSources,
  ) {
    final nextOwned = Set<MarkElement>.identity()..addAll(nextRuntime.ownedElementList);
    final result = Set<MarkElement>.identity();
    for (final source in oldSources) {
      if (!nextSources.contains(source)) {
        result.add(source);
      }
    }
    if (oldRuntime != null) {
      for (final element in oldRuntime.ownedElementList) {
        if (!nextOwned.contains(element)) {
          result.add(element);
        }
      }
    }
    return result.toList();
  }

  /// 根据新旧运行时的顶点和边分类，将参与过渡动画的元素提交为当前绘制集合
  void _setDiffElements(Iterable<MarkElement> elements, DR? oldRuntime, DR nextRuntime) {
    final vertices = Set<MarkElement>.identity()
      ..addAll(nextRuntime.vertexElementList)
      ..addAll(oldRuntime?.vertexElementList ?? const <MarkElement>[]);
    final edges = Set<MarkElement>.identity()
      ..addAll(nextRuntime.edgeElementList)
      ..addAll(oldRuntime?.edgeElementList ?? const <MarkElement>[]);
    setElementSets(
      vertices: elements.where(vertices.contains),
      edges: elements.where(edges.contains),
    );
  }

  /// 使用指定运行时的最终顶点和边替换当前绘制集合
  void _setRuntimeElements(DR runtime) {
    setElementSets(
      vertices: runtime.vertexElementList,
      edges: runtime.edgeElementList,
    );
  }

  /// 统计动画配置使用的对象数量，组合元素按其包含的数据节点数量计数
  int _layoutAnimObjectCount(Iterable<MarkElement> elements) {
    var count = 0;
    for (final element in elements) {
      count += element is ElementGroup ? element.elementList.length : 1;
    }
    return count;
  }

  /// 检查视图尚未销毁且任务仍对应当前布局
  bool _isCurrentLayout(_LayoutRun<DR>? run) => !isDisposed && identical(run, _layoutRun);

  /// 移除当前布局动画并退出动画状态
  /// [finalize] 为 true 时提交运行时的最终元素集合，并释放待清理的旧元素
  void cancelLayoutRun({bool finalize = true}) {
    final run = _layoutRun;
    _layoutRun = null;
    run?.diffLayout?.cancel();
    run?.diffLayout = null;
    run?.pendingLabelSyncNodes = null;
    run?.complete();
    run?.oldRuntime = null;
    if (run != null) {
      for (final element in _iterRuntimeElements(run.runtime)) {
        element.invalidatePendingSync();
      }
    }
    final animations = _layoutAnimations;
    _layoutAnimations = const [];
    if (animations.isNotEmpty) {
      removeAnimations(animations);
    }
    inAnimation = false;
    if (!finalize) {
      return;
    }
    final runtime = renderData;
    if (runtime != null && (animations.isNotEmpty || pendingDisposals.isNotEmpty)) {
      _setRuntimeElements(runtime);
    }
    finishPendingDisposals();
  }

  /// 响应视口变化，按需刷新受限制的标签或停止当前布局并请求重新布局
  @override
  void onViewportChanged(CoordViewportEvent e) {
    super.onViewportChanged(e);
    _updateViewportLabels(e);
    if (!coord.viewportChangeNeedsLayout(e)) {
      return;
    }
    cancelLayoutRun();
    transformLayout.stopLayout();
    requestLayout(LayoutReason.coordZoom);
  }

  /// 返回当前参与绘制的全部边和顶点，边元素先于顶点元素返回
  @override
  Iterable<MarkElement> getAllElements() sync* {
    yield* edgeElementSet;
    yield* vertexElementSet;
  }

  /// 动态布局使用便于频繁更新的哈希网格索引
  /// 静态布局使用 R 树索引
  @override
  ElementStore createElementStore() {
    if (transformLayout.isDynamicLayout) {
      return HashGridStore();
    }
    return RTreeStore();
  }

  /// 变换型 Mark 使用空的横轴编码器，其余 Mark 沿用已配置的横轴编码器
  @override
  Encoder? get xEncoder => mark is TransformMark ? const NoneEncoder(dim: Dim.x) : super.xEncoder;

  /// 变换型 Mark 使用空的纵轴编码器，其余 Mark 沿用已配置的纵轴编码器
  @override
  Encoder? get yEncoder => mark is TransformMark ? const NoneEncoder(dim: Dim.y) : super.yEncoder;
}

/// 布局后变换使用的元素、原始布局属性及边界偏移信息
final class LayoutEntry {
  /// 参与布局后变换的渲染元素
  final MarkElement element;

  /// 创建条目时元素持有的布局属性，用于写回前确认属性未被替换
  final LayoutAttr layoutAttr;

  /// 传递给布局后变换的边界和偏移信息
  final MarkLayoutItem item;

  const LayoutEntry({required this.element, required this.layoutAttr, required this.item});
}

/// 保存一次布局的运行时与完成信号，回调通过对象标识判断是否过期
final class _LayoutRun<DR> {
  final DR runtime;
  DR? oldRuntime;
  DiffLayout<MarkElement>? diffLayout;
  List<MarkElement>? pendingLabelSyncNodes;
  bool globalLabelSyncQueued = false;
  final completion = Completer<void>();
  bool diffing = false;

  _LayoutRun(this.runtime, this.oldRuntime);

  void complete() {
    if (!completion.isCompleted) completion.complete();
  }
}
