// Adapted from https://github.com/antvis/layout/tree/v5/src/algorithm/combo-combined
//
// MIT License
//
// Copyright (c) 2018 Alipay.inc
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

/// 按分组 ID 创建组内布局。同一组在重复布局时复用实例。
typedef ComboLayoutBuilder<V, E> =
    GraphLayout<V, E, LayoutAttr, LayoutAttr>? Function(String comboId);

/// 从内向外排列嵌套分组，再以 [center] 为中心统一提交全图坐标。
///
/// [groupId] 可以直接将普通节点分组。显式分组顶点默认读取 Map 数据中的 isCombo、parentId。
/// [outerLayout] 指定最外层布局，[layout] 按分组 ID 指定组内布局。
/// 两者都支持静态和动态布局。子布局通过 [GraphLayout.nodeDragPosition]
/// 提供坐标，动态布局每次提交一帧时同步更新全图
/// 在同一视图中，直接成员和投影边不变时复用子图和运行时。
/// 成员权重、占用尺寸和画布尺寸也不变时，直接复用组内相对坐标和包围盒。
class ComboCombinedLayout<V, E> extends RectStaticGraphLayout<V, E> {
  ComboCombinedLayout({
    GraphLayout<V, E, LayoutAttr, LayoutAttr>? outerLayout,
    this.layout,
    this.groupId,
    this.isCombo,
    this.parentId,
    this.center = const [Num.half, Num.half],
    this.comboPadding = 10,
    this.comboPaddingFun,
    this.comboSpacing = 0,
    this.comboSpaceFun,
    this.nodeSpacing = 0,
    super.nodeSizeFun,
    super.nodeSpaceFun,
  }) : assert(center.length == 2),
       _layouts = {null: _GroupLayout(outerLayout)};

  /// 排列顶层分组和未分组节点，默认使用带矩形碰撞检测的力布局。
  /// 传入的实例由组合布局持有，在被替换或组合布局销毁后按需释放。
  GraphLayout<V, E, LayoutAttr, LayoutAttr>? get outerLayout =>
      _layouts[null]?.configuredLayout;

  /// 只在各非空分组首次参与布局时调用。省略或返回 null 时使用同心圆布局。
  /// 组消失或组合布局销毁时释放不再使用的实例。
  final ComboLayoutBuilder<V, E>? layout;

  /// 每次布局对每个普通节点调用一次，返回 null 时该节点位于最外层。
  /// 同名显式组优先，否则创建仅参与布局的分组。显式组仍由 [parentId] 指定父组。
  final String? Function(Vertex<V> node)? groupId;

  final bool Function(Vertex<V> node)? isCombo;
  final String? Function(Vertex<V> node)? parentId;
  final List<Num> center;

  /// 非空分组的单侧内边距，计入分组的最终尺寸。
  final double comboPadding;
  final double Function(Vertex<V> combo)? comboPaddingFun;

  /// 按 AntV v5 规则，分组参与上层布局时宽高各增加该值的一半。
  final double comboSpacing;
  final double Function(Vertex<V> combo)? comboSpaceFun;

  /// 普通节点参与布局时宽高各增加该值，可通过 [nodeSpaceFun] 覆盖。
  final double nodeSpacing;

  int _version = 0;
  void Function()? _cancelChild;
  final Map<String?, _GroupLayout<V, E>> _layouts;
  _Subgraphs<V, E>? _subgraphs;
  ({GRectRuntime<V, E> runtime, List<_Item<V, E>> order})? _prepared;
  bool? _hasDynamicLayout;

  @override
  bool get isDynamicLayout =>
      _hasDynamicLayout ??
      (outerLayout == null ||
          layout != null ||
          _layouts.values.any(
            (entry) => entry.layout?.isDynamicLayout == true,
          ));

  // 视图会在调用 doLayout 前选择静态过渡或逐帧绘制，提前解析分组并留给本轮复用
  @override
  GRectRuntime<V, E> invert(
    Context context,
    Mark mark,
    Graph<V, E> data,
    List<LeafElement> nodeList,
    GRectRuntime<V, E>? oldDR,
  ) {
    final runtime = super.invert(context, mark, data, nodeList, oldDR);
    _prepared = (runtime: runtime, order: _hierarchy(runtime));
    return runtime;
  }

  /// 为指定组替换算法，传入 null 组 ID 表示最外层。算法为 null 时使用默认布局。
  /// 替换只清除该组的子图和结果。调用方随后可通过 ChartOption.requestLayout 触发布局。
  /// 组消失后移除替换配置，再次出现时仍由 [layout] 选择算法。
  void replaceLayout(
    String? groupId,
    GraphLayout<V, E, LayoutAttr, LayoutAttr>? next,
  ) {
    if (identical(next, this)) {
      throw ArgumentError('A combo cannot use itself as a child layout');
    }
    final old = _layouts[groupId];
    if (old != null && identical(old.configuredLayout, next)) return;
    stopLayout();
    _hasDynamicLayout = null;
    _prepared = null;
    _subgraphs?.remove(groupId);
    // 虚拟组在父图中仍是同一个顶点。组框尺寸不变时父级可直接复用结果。
    _layouts[groupId] = _GroupLayout(next)..proxy = old?.proxy;
    final previous = old?.layout;
    if (previous != null &&
        !_layouts.values.any((entry) => identical(entry.layout, previous))) {
      previous.dispose();
    }
  }

  /// 自定义子布局依赖的外部状态或业务数据原地改变时，可让该组在下次布局时重新计算。
  /// 传入 null 表示最外层。保留子图、运行时和布局实例。
  void invalidateLayoutResult(String? groupId) {
    _subgraphs?.byId[groupId]?.dirty = true;
  }

  @override
  void dispose() {
    super.dispose();
    _prepared = null;
    _subgraphs?.dispose();
    _subgraphs = null;
    _retainLayouts(const {});
  }

  void _retainLayouts(Set<String?> ids) {
    final removed = Set<GraphLayout<V, E, LayoutAttr, LayoutAttr>>.identity();
    _layouts.removeWhere((id, entry) {
      if (ids.contains(id)) return false;
      _subgraphs?.remove(id);
      final child = entry.layout;
      if (child != null) removed.add(child);
      return true;
    });
    if (removed.isEmpty) return;
    // 多个 ID 允许共用同一实例，仅在最后一个引用移除时释放。
    for (final entry in _layouts.values) {
      removed.remove(entry.layout);
    }
    for (final layout in removed) {
      layout.dispose();
    }
  }

  @override
  void stopLayout() {
    _version++;
    _cancelChild?.call();
    _cancelChild = null;
    super.stopLayout();
  }

  @override
  Future<void> onLayout(
    CoreMarkView view,
    GRectRuntime<V, E> runtime,
    LayoutCallback callback,
  ) async {
    if (!callback.active) return;
    // 直接调用 onLayout 时也要结束上一轮，避免同一动态布局同时驱动两个子图。
    if (_cancelChild != null) stopLayout();
    final version = ++_version;
    final prepared = _prepared;
    _prepared = null;
    if (runtime.vertexNodeMap.isEmpty) {
      // 清空子图时保留最外层算法，数据恢复后仍使用传入的实例。
      _subgraphs?.remove(null);
      _retainLayouts(const {null});
      return;
    }
    // 子视图持有父图的 Context，父视图销毁时即释放，普通 stopLayout 保留已完成的缓存。
    if (!identical(_subgraphs?.owner, view)) {
      _subgraphs?.dispose();
      final cache = _subgraphs = _Subgraphs<V, E>(view);
      view.addDispose(cache);
    }
    final viewport = view.size;
    final order = prepared != null && identical(prepared.runtime, runtime)
        ? prepared.order
        : _hierarchy(runtime);
    order.first.absolute = Offset(
      center[0].resolve(viewport.width),
      center[1].resolve(viewport.height),
    );
    final groups = order.reversed.where((item) => item.isCombo).toList();
    var built = false;
    bool active() => version == _version && callback.active;

    Future<void> publish(int index) async {
      // 首帧补齐其余分组，之后只需更新尺寸受影响的祖先
      for (var i = index + 1; i < groups.length; i++) {
        final group = groups[i];
        if (!group.needsLayout || group.children.isEmpty) continue;
        if (group.isDynamic) {
          _setGroupSize(group, _subgraphs!.preview(group, runtime));
        } else {
          final pending = _layoutGroup(group, runtime, viewport, callback);
          if (pending != null) await pending;
        }
        if (!active()) return;
      }
      _applyPositions(order, runtime, firstFrame: !built);
      if (!built || callback.onUpdateNodesShapePosition == null) {
        await callback.rebuildShapes();
        built = true;
      } else {
        await callback.updateShapesPosition();
      }
    }

    for (var i = 0; i < groups.length; i++) {
      final group = groups[i];
      if (group.children.isEmpty) {
        _subgraphs!.remove(group.groupId);
        continue;
      }
      if (!group.needsLayout && !group.isDynamic) continue;
      final pending = _layoutGroup(
        group,
        runtime,
        viewport,
        callback,
        onFrame: group.isDynamic ? () => publish(i) : null,
      );
      if (pending != null) await pending;
      if (!active()) return;
    }
    _retainLayouts({for (final group in groups) group.groupId});
    _applyPositions(order, runtime, firstFrame: !built);
  }

  // 绝对位置与组内偏移分开保存，避免每帧重复累加父组的位移
  void _applyPositions(
    List<_Item<V, E>> order,
    GRectRuntime<V, E> runtime, {
    required bool firstFrame,
  }) {
    var drawOrder = 0;
    for (var i = 1; i < order.length; i++) {
      final item = order[i];
      item.absolute = item.parent!.absolute + item.position;
      if (item.isVirtual) continue;
      final vertex = item.vertex!;
      item.absolute = runtime.pinnedPositions[vertex.id] ?? item.absolute;
      if (firstFrame) runtime.element(vertex)!.drawOrder = drawOrder++;
      runtime[vertex]
        ..width = item.size.width
        ..height = item.size.height
        ..x = item.absolute.dx
        ..y = item.absolute.dy;
    }
  }

  // 组的尺寸取决于子布局。普通节点也在每次布局时重新读取尺寸，避免复用旧边界。
  @override
  Rect2LayoutAttr buildVertexAttr(LeafElement ele, Vertex<V> vertex) =>
      Rect2LayoutAttr(width: 0, height: 0);

  List<_Item<V, E>> _hierarchy(GRectRuntime<V, E> runtime) {
    final root = _Item<V, E>(null);
    final items = <String, _Item<V, E>>{};
    for (final entry in runtime.vertexNodeMap.entries) {
      final vertex = entry.key;
      final data = vertex.data;
      final combo =
          isCombo?.call(vertex) ?? (data is Map && data['isCombo'] == true);
      final item = items[vertex.id] = _Item<V, E>(
        vertex,
        groupId: combo ? vertex.id : null,
      );
      if (combo) {
        item.spacing = _comboSpacing(vertex);
      } else {
        item.spacing = _check(getNodeSpace(vertex, nodeSpacing), 'nodeSpacing');
        item.size = getNodeSize(entry.value, vertex, const Size.square(20));
        _check(item.size.width, 'width');
        _check(item.size.height, 'height');
      }
    }
    final virtual = <String, _Item<V, E>>{};
    final proxyIds = <String>{};
    _Item<V, E> createGroup(String id) {
      // 分组 ID 可与原图节点 ID 相同，临时图中的代理顶点需要唯一 ID。
      var proxy = id;
      while (items.containsKey(proxy) || !proxyIds.add(proxy)) {
        proxy = '#$proxy';
      }
      final old = _layouts[id]?.proxy;
      final node = old != null && old.id == proxy ? old : Vertex<V>(id: proxy);
      final group = _Item<V, E>(node, groupId: id, isVirtual: true)
        ..spacing = _comboSpacing(node)
        ..parent = root;
      root.children.add(group);
      return group;
    }

    for (final item in items.values) {
      final vertex = item.vertex!;
      final resolveGroup = item.isCombo ? null : groupId;
      final id = resolveGroup == null
          ? _parentId(vertex)
          : resolveGroup(vertex);
      final parent = items[id];
      if (parent != null && parent.isCombo) {
        item.parent = parent;
      } else if (resolveGroup != null && id != null) {
        item.parent = virtual[id] ??= createGroup(id);
      } else {
        // 旧的 parentId 模式下，父组不存在或被过滤时保留可见子节点。
        item.parent = root;
      }
      item.parent!.children.add(item);
    }

    final order = [root];
    for (var i = 0; i < order.length; i++) {
      final item = order[i];
      if (!item.isCombo) continue;
      for (final child in item.children) {
        child.depth = item.depth + 1;
        order.add(child);
      }
    }
    if (order.length != items.length + virtual.length + 1) {
      final cycle = items.values.firstWhere((item) => item.depth == 0);
      throw ArgumentError('Cyclic combo hierarchy at ${cycle.vertex!.id}');
    }

    var hasDynamicLayout = false;
    for (final group in order.reversed) {
      if (!group.isCombo || group.children.isEmpty) continue;
      final id = group.groupId;
      final cached = _layoutFor(id);
      cached.proxy = group.isVirtual ? group.vertex : null;
      // 单个子节点居中后必定位于原点，默认布局无需启动模拟
      if (cached.isDefault && group.children.length == 1) continue;
      group.algorithm = cached.layout ??= _defaultLayout(id, cached.sizes);
      hasDynamicLayout |= group.isDynamic;
    }
    _hasDynamicLayout = hasDynamicLayout;
    _projectEdges(runtime.data.edgeIterator, items);
    return order;
  }

  String? _parentId(Vertex<V> vertex) {
    if (parentId != null) return parentId!(vertex);
    final data = vertex.data;
    return data is Map ? data['parentId']?.toString() : null;
  }

  double _comboSpacing(Vertex<V> vertex) =>
      _check(comboSpaceFun?.call(vertex) ?? comboSpacing, 'comboSpacing') / 2;

  // 每条边只在两端首次分属不同子树的那一层生效，避免逐组扫描整张图。
  void _projectEdges(Iterable<Edge<E>> edges, Map<String, _Item<V, E>> items) {
    for (final edge in edges) {
      final source = items[edge.from];
      final target = items[edge.to];
      if (source == null || target == null) continue;
      var from = source;
      var to = target;
      while (from.depth > to.depth) {
        from = from.parent!;
      }
      while (to.depth > from.depth) {
        to = to.parent!;
      }
      while (from.parent != to.parent) {
        from = from.parent!;
        to = to.parent!;
      }
      if (from == to) continue;
      final group = from.parent!;
      final sourceId = from.vertex!.id;
      final targetId = to.vertex!.id;
      final old = _subgraphs?.byId[group.groupId]?.graph.edgeOfNull(edge.id);
      if (old != null &&
          old.from == sourceId &&
          old.to == targetId &&
          old.directed == edge.directed &&
          old.weight == edge.weight &&
          identical(old.data, edge.data)) {
        group.edges.add(old);
      } else {
        group.edges.add(
          Edge<E>(
            id: edge.id,
            from: sourceId,
            to: targetId,
            directed: edge.directed,
            weight: edge.weight,
            data: edge.data,
          ),
        );
      }
    }
  }

  static double _check(double value, String name) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(value, name, 'must be finite and non-negative');
    }
    return value;
  }

  GraphLayout<V, E, LayoutAttr, LayoutAttr> _defaultLayout(
    String? id,
    Map<String, Size> sizes,
  ) {
    if (id != null) {
      // 同心圆按短边计算半径，给长方形子组预留足够空间。
      return GConcentricLayout<V, E>(
        nodeSizeFun: (v) => Size.square(sizes[v.id]!.longestSide),
      );
    }
    return GraphForceLayout<V, E>([
      LinkForce<V, E>(
        distanceFun: (edge, _, _) =>
            (sizes[edge.from]!.longestSide + sizes[edge.to]!.longestSide) / 2 +
            10,
      ),
      ManyBodyForce<V, E>(),
      RectCollideForce<V, E>(sizeFun: (v) => sizes[v.id]!, iterations: 2),
    ]);
  }

  _GroupLayout<V, E> _layoutFor(String? id) {
    if (id == null) return _layouts[null]!;
    return _layouts.putIfAbsent(id, () {
      final selected = layout?.call(id);
      if (identical(selected, this)) {
        throw ArgumentError('A combo cannot use itself as a child layout');
      }
      return _GroupLayout(selected);
    });
  }

  Future<void>? _layoutGroup(
    _Item<V, E> group,
    GRectRuntime<V, E> runtime,
    Size viewport,
    LayoutCallback callback, {
    Future<void> Function()? onFrame,
  }) {
    final id = group.groupId;
    final cached = _layouts[id]!;
    final subgraphs = _subgraphs!;
    final childLayout = group.algorithm;
    if (childLayout == null) {
      subgraphs.remove(id);
      _setGroupSize(group, group.children.single.layoutSize);
      return null;
    }
    final subgraph = subgraphs.getOrCreate(group, runtime, childLayout);
    final content = subgraph.updateInputs(group, viewport, cached);
    if (content != null) {
      _setGroupSize(group, content);
      return null;
    }
    return _runGroup(group, subgraph, cached, viewport, callback, onFrame);
  }

  Future<void> _runGroup(
    _Item<V, E> group,
    _Subgraph<V, E> subgraph,
    _GroupLayout<V, E> cached,
    Size viewport,
    LayoutCallback callback,
    Future<void> Function()? onFrame,
  ) async {
    final id = group.groupId;
    final subgraphs = _subgraphs!;
    final childLayout = subgraph.view.graphLayout;
    final done = Completer<void>();
    // 动态子布局等待静态父组时，取消操作需要同时结束两者
    final previousCancel = _cancelChild;
    void cancel() {
      if (!done.isCompleted) done.complete();
      // 尚未结束的异步布局可能继续写入局部坐标，不能将这份运行时交给下一轮。
      subgraphs.remove(id);
      if (cached.isDefault) cached.sizes.clear();
      previousCancel?.call();
    }

    _cancelChild = cancel;
    var completed = false;
    try {
      final local = subgraph.prepare(group, viewport, cached);
      bool active() {
        if (!callback.active && !done.isCompleted) done.complete();
        return !done.isCompleted;
      }

      Future<void>? frame() {
        if (onFrame == null || !active()) return null;
        _setGroupSize(group, subgraph.readPositions(group, local));
        return onFrame();
      }

      childLayout.doLayout(
        subgraph.view,
        local,
        LayoutCallback(
          isActive: active,
          onRebuildNodesShape: frame,
          onUpdateNodesShapePosition: frame,
          onRepaint: () {
            if (onFrame != null && active()) callback.repaint();
          },
          onLayoutEnd: () {
            if (!done.isCompleted) done.complete();
          },
          onLayoutError: (error, stack) {
            if (!done.isCompleted) done.completeError(error, stack);
          },
        ),
      );
      await done.future;
      if (subgraph.view.isDisposed || !callback.active) return;

      _setGroupSize(group, subgraph.saveResult(group, local));
      completed = true;
    } finally {
      if (_cancelChild == cancel) {
        _cancelChild = previousCancel;
        if (!completed) subgraphs.remove(id);
        if (cached.isDefault) cached.sizes.clear();
      }
    }
  }

  void _setGroupSize(_Item<V, E> group, Size content) {
    group.needsLayout = false;
    final combo = group.vertex;
    if (combo == null) return;
    final padding = _check(
      comboPaddingFun?.call(combo) ?? comboPadding,
      'comboPadding',
    );
    final size = Size(
      content.width + 2 * padding,
      content.height + 2 * padding,
    );
    if (group.size != size) {
      group.size = size;
      group.parent!.needsLayout = true;
    }
  }
}

class _GroupLayout<V, E> {
  _GroupLayout(this.layout) : isDefault = layout == null;

  GraphLayout<V, E, LayoutAttr, LayoutAttr>? layout;
  GraphLayout<V, E, LayoutAttr, LayoutAttr>? get configuredLayout =>
      isDefault ? null : layout;
  Vertex<V>? proxy;
  // 默认布局的尺寸回调引用同一张表，成员或尺寸变化时只更新表的内容。
  late final sizes = <String, Size>{};
  final bool isDefault;
}

/// 与父视图同生命周期，布局算法本身由 ComboCombinedLayout 管理。
class _Subgraphs<V, E> implements Disposable {
  _Subgraphs(this.owner);

  CoreMarkView? owner;
  final byId = <String?, _Subgraph<V, E>>{};

  // 尚未轮到的动态组沿用已完成的位置，首次显示时暂按成员宽度排开
  Size preview(_Item<V, E> group, GRectRuntime<V, E> runtime) {
    final old = byId[group.groupId];
    if (old != null &&
        old._contentSize != null &&
        old.matches(group, runtime)) {
      for (var i = 0; i < group.children.length; i++) {
        group.children[i].position = old._results[i].position;
      }
    } else {
      var x = 0.0;
      for (final child in group.children) {
        final width = child.layoutSize.width;
        child.position = Offset(x + width / 2, 0);
        x += width;
      }
    }
    return group.centerChildren();
  }

  _Subgraph<V, E> getOrCreate(
    _Item<V, E> group,
    GRectRuntime<V, E> runtime,
    GraphLayout<V, E, LayoutAttr, LayoutAttr> layout,
  ) {
    final id = group.groupId;
    final old = byId[id];
    if (old != null && old.matches(group, runtime)) return old;
    remove(id);
    final graph = Graph<V, E>(
      directed: runtime.data.directed,
      vertices: group.children.map((child) => child.vertex!),
      edges: group.edges,
    );
    final provider = ConstGraphDataProvider(graph)..graph = graph;
    provider.mute(() => provider.addAll(graph.vertexIterator));
    final mark = GraphMark<V, E>(layout: layout, dataProvider: provider);
    return byId[id] = _Subgraph(graph, GraphView<V, E>(runtime.context, mark));
  }

  void remove(String? id) => byId.remove(id)?.dispose();

  @override
  void dispose() {
    owner = null;
    for (final entry in byId.values) {
      entry.dispose();
    }
    byId.clear();
  }
}

class _Subgraph<V, E> {
  _Subgraph(this.graph, this.view);

  final Graph<V, E> graph;
  final GraphView<V, E> view;
  final elements = <LeafElement>[];
  late final _results = List.generate(
    graph.vertexCount,
    (_) => _ChildResult(),
    growable: false,
  );
  Size? _contentSize;
  bool dirty = false;

  bool matches(_Item<V, E> group, GRectRuntime<V, E> runtime) {
    if (!identical(view.contextNull, runtime.context) ||
        graph.directed != runtime.data.directed ||
        elements.length != group.children.length ||
        graph.edgeCount != group.edges.length) {
      return false;
    }
    // Vertex 的 == 只比较 ID，同 ID 替换数据时要让子图拿到新的顶点引用。
    for (var i = 0; i < elements.length; i++) {
      if (!identical(elements[i].datum.origin, group.children[i].vertex)) {
        return false;
      }
    }
    // 投影阶段仅在所有边属性一致时复用原边。迭代顺序也会影响布局结果。
    var index = 0;
    for (final edge in graph.edgeIterator) {
      if (!identical(edge, group.edges[index++])) return false;
    }
    return true;
  }

  // matches 已确认成员及其顺序不变。逐个更新输入，供缓存检查和实际布局共用。
  // 只恢复局部坐标，平移量、固定位置和组内边距仍由本轮布局决定。
  Size? updateInputs(
    _Item<V, E> group,
    Size viewport,
    _GroupLayout<V, E> cached,
  ) {
    if (dirty || !view.hasSize || view.size != viewport) _contentSize = null;
    dirty = false;
    final sizeFun = cached.isDefault ? null : view.graphLayout.nodeSizeFun;
    final spaceFun = view.graphLayout.nodeSpaceFun;
    for (var i = 0; i < _results.length; i++) {
      final child = group.children[i];
      final vertex = child.vertex!;
      final saved = _results[i];
      final customSize = sizeFun?.call(vertex);
      final customSpace = spaceFun?.call(vertex);
      if (_contentSize != null &&
          saved.weight == vertex.weight &&
          saved.size.width == child.size.width + child.spacing &&
          saved.size.height == child.size.height + child.spacing &&
          saved.customSize == customSize &&
          saved.customSpace == customSpace) {
        child.position = saved.position;
        continue;
      }
      _contentSize = null;
      saved
        ..weight = vertex.weight
        ..size = child.layoutSize
        ..customSize = customSize
        ..customSpace = customSpace;
    }
    return _contentSize;
  }

  GRuntime<V, E> prepare(
    _Item<V, E> group,
    Size viewport,
    _GroupLayout<V, E> cached,
  ) {
    if (!view.hasSize || view.size != viewport) {
      view.measure(
        LayoutReason.other,
        MeasureSpec.exactly(viewport.width),
        MeasureSpec.exactly(viewport.height),
      );
    }
    final local = view.renderData;
    for (var i = 0; i < group.children.length; i++) {
      final vertex = group.children[i].vertex!;
      final size = _results[i].size;
      final customSize = _results[i].customSize;
      if (cached.isDefault) cached.sizes[vertex.id] = size;
      if (local == null) {
        final datum = Datum(
          vertex.id,
          mark: view.mark,
          markIndex: 0,
          rowData: DataRow.of(rawData: vertex, index: i),
          index: i,
        )..size = size;
        elements.add(LeafElement(view.context, datum: datum));
      } else {
        final element = elements[i];
        final datum = element.datum;
        if (datum.width != size.width || datum.height != size.height) {
          datum.size = size;
          element.clearAttr();
        } else if (customSize != null && element.attr != null) {
          // 自定义子布局的尺寸函数可能依赖外部状态。
          final attr = element.attr;
          if (attr is Rect2LayoutAttr) {
            attr.width = customSize.width;
            attr.height = customSize.height;
          } else {
            element.clearAttr();
          }
        }
        // 某些布局会就地排序，下一轮从原始顺序开始。
        local.vertexList[i] = vertex;
      }
    }
    if (local != null) {
      local.edgeList.setAll(0, group.edges);
      return local;
    }
    return view.renderData = view.graphLayout.invert(
      view.context,
      view.mark,
      graph,
      elements,
      null,
    );
  }

  // 中间帧只更新本轮分组，结束后才允许复用结果
  Size readPositions(_Item<V, E> group, GRuntime<V, E> local) {
    final layout = view.graphLayout;
    for (final child in group.children) {
      final vertex = child.vertex!;
      final point = layout.nodeDragPosition(local, vertex);
      if (point == null || !point.isFinite) {
        throw StateError(
          '${layout.runtimeType} did not provide a finite position for ${vertex.id}',
        );
      }
      child.position = point;
    }
    return group.centerChildren();
  }

  Size saveResult(_Item<V, E> group, GRuntime<V, E> local) {
    final content = readPositions(group, local);
    for (var i = 0; i < _results.length; i++) {
      _results[i].position = group.children[i].position;
    }
    return _contentSize = content;
  }

  void dispose() {
    view.dispose();
    for (final element in elements) {
      element.dispose();
    }
    view.mark.dataProvider.dispose();
    // 解除边指向旧图的度数监听，后续重建可以安全沿用未改变的投影边。
    graph.clear();
  }
}

class _ChildResult {
  late double weight;
  late Size size;
  Size? customSize;
  double? customSpace;
  late Offset position;
}

class _Item<V, E> {
  _Item(this.vertex, {this.groupId, this.isVirtual = false});

  final Vertex<V>? vertex;
  final String? groupId;
  final bool isVirtual;
  bool get isCombo => vertex == null || groupId != null;
  _Item<V, E>? parent;
  late final children = <_Item<V, E>>[];
  late final edges = <Edge<E>>[];
  int depth = 0;
  GraphLayout<V, E, LayoutAttr, LayoutAttr>? algorithm;
  bool get isDynamic => algorithm?.isDynamicLayout ?? false;
  bool needsLayout = true;
  Offset position = Offset.zero;
  late Offset absolute;
  Size size = Size.zero;
  double spacing = 0;

  Size get layoutSize =>
      spacing == 0 ? size : Size(size.width + spacing, size.height + spacing);

  // 按包围盒中心计算相对偏移，保留尺寸不同的节点造成的偏心
  Size centerChildren() {
    Rect? bounds;
    for (final child in children) {
      final size = child.layoutSize;
      final box = Rect.fromCenter(
        center: child.position,
        width: size.width,
        height: size.height,
      );
      bounds = bounds?.expandToInclude(box) ?? box;
    }
    final center = bounds!.center;
    for (final child in children) {
      child.position -= center;
    }
    return bounds.size;
  }
}
