import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import 'package:collection/collection.dart'
    show IdentityEquality, IterableEquality;
import 'package:graviz/graviz.dart';
import 'package:quiver/collection.dart';

import 'basic_tree.dart';
import 'dp/data_provider.dart';
import 'interaction/expansion.dart';
import 'layout/tree/edge_shape.dart';
import 'layout/tree/link_style.dart';

class TreeLayoutRuntime<RD, VL extends LayoutAttr, EL extends LayoutAttr>
    extends LayoutRuntime<Tree<RD>, TreeNode<RD>, TreeEdge<RD, EL>, VL, EL> {
  final AttrBuilder<TreeNode<RD>, VL> vertexBuilder;
  final Fun3<TreeNode<RD>, TreeNode<RD>, EL> edgeBuilder;
  final Fun2<TreeNode<RD>, String> nodeIdGetter;
  final TreeExpansionController<RD>? expansionController;
  final Map<TreeNode<RD>, LeafElement> _vertexMap;
  late final BiMap<TreeNode<RD>, LeafElement> vertexNodeMap =
      _LazyIdentityBiMap<TreeNode<RD>, LeafElement>(
        _vertexMap,
        _invalidateVertices,
      );
  // Preserve parent traversal order so adjacent edge groups stay spatially local.
  final Map<TreeNode<RD>, Map<TreeNode<RD>, TreeEdge<RD, EL>>> edgeMap =
      LinkedHashMap.identity();
  final List<TreeEdge<RD, EL>> _crossEdgeList = [];
  int _edgeCount = 0;

  TreeLayoutRuntime({
    required Map<TreeNode<RD>, LeafElement> vertexNodeMap,
    required this.vertexBuilder,
    required this.edgeBuilder,
    required this.nodeIdGetter,
    this.expansionController,
    required super.data,
    required super.context,
    required super.mark,
  }) : _vertexMap = LinkedHashMap<TreeNode<RD>, LeafElement>.identity()
         ..addAll(vertexNodeMap) {
    _sourceVersion = _currentVersion;
  }

  /// 内部构造，直接接管调用方刚构建好的 identity map，避免重复拷贝
  TreeLayoutRuntime.fromOwnedMap({
    TreeLayoutRuntime<RD, VL, EL>? previous,
    required Map<TreeNode<RD>, LeafElement> vertexNodeMap,
    required this.vertexBuilder,
    required this.edgeBuilder,
    required this.nodeIdGetter,
    this.expansionController,
    required super.data,
    required super.context,
    required super.mark,
  }) : _vertexMap = vertexNodeMap {
    _sourceVersion = _currentVersion;
    // CoreMarkView creates a new runtime even on resize. Share only read-only
    // lookups for an unchanged row set, never the old elements or edges.
    if (previous != null &&
        (previous._nodesById != null || previous._isExpanded != null) &&
        identical(previous.mark, mark) &&
        identical(previous.data, data) &&
        previous._sourceVersion == _sourceVersion &&
        previous.nodeIdGetter == nodeIdGetter &&
        const IterableEquality(
          IdentityEquality(),
        ).equals(previous._vertexMap.keys, _vertexMap.keys)) {
      _nodesById = previous._nodesById;
      if (identical(previous.expansionController, expansionController)) {
        _resolvedVersion = previous._resolvedVersion;
        _isExpanded = previous._isExpanded;
      }
    }
  }

  late (int, int?) _sourceVersion;
  (int, int?) get _currentVersion {
    final provider = _treeMark?.dataProvider;
    return (
      data.childrenCount,
      provider is TreeDataProvider<RD> ? provider.revision : null,
    );
  }

  int _resolvedVersion = -1;
  bool Function(TreeNode<RD>)? _isExpanded;

  late final _treeMark = mark is BaseTreeMark<RD>
      ? mark as BaseTreeMark<RD>
      : null;

  /// The same subtree must drive node placement, links and visibility.
  TreeNode<RD>? get layoutRoot {
    if (data.root == null) return null;
    final requested = _treeMark?.drillController.currentRoot;
    if (requested != null &&
        identical(requested.tree, data) &&
        _vertexMap.containsKey(requested)) {
      return requested;
    }
    return data.root;
  }

  bool isExpanded(TreeNode<RD> node) {
    final controller = expansionController;
    if (controller == null) return true;
    if (_resolvedVersion != controller.version) {
      Map<String, TreeNode<RD>>? alternate;
      _isExpanded = controller.isAllExpanded
          ? null
          : controller.resolveFor(data, (id) {
              if (controller.nodeIdGetter == nodeIdGetter) return nodeOfId(id);
              alternate ??= {
                for (final n in _vertexMap.keys) controller.nodeIdGetter(n): n,
              };
              return alternate![id];
            });
      _resolvedVersion = controller.version;
    }
    return _isExpanded?.call(node) ?? true;
  }

  bool isLayoutNode(TreeNode<RD> node) {
    if (!identical(node.tree, data)) return false;
    final root = layoutRoot;
    if (root == null) return false;
    final limit = layoutDepthLimit;
    if (limit != null && node.depth - root.depth > limit) return false;
    if (identical(root, data.root) &&
        (expansionController?.isAllExpanded ?? true)) {
      return true;
    }
    var current = node;
    while (!identical(current, root)) {
      final parent = current.parent;
      if (parent == null || !isExpanded(parent)) return false;
      current = parent;
    }
    return true;
  }

  late final int? layoutDepthLimit =
      _treeMark?.transformLayout.supportExpandCollapse == true
      ? _treeMark?.maxVisibleDepth
      : null;

  bool atLayoutDepthLimit(TreeNode<RD> node) {
    final limit = layoutDepthLimit;
    return limit != null && node.depth - (layoutRoot?.depth ?? 0) >= limit;
  }

  List<TreeNode<RD>> childrenOf(TreeNode<RD> node) {
    if (atLayoutDepthLimit(node)) return const [];
    final children = node.children;
    if (children.isEmpty) return const [];
    return isExpanded(node) ? children : const [];
  }

  List<TreeNode<RD>> get visibleNodes => topology.toList();

  Map<String, TreeNode<RD>>? _nodesById;

  TreeNode<RD>? nodeOfId(String id) {
    if (data.root == null) return null;
    final node = (_nodesById ??= {
      for (final n in _vertexMap.keys) nodeIdGetter(n): n,
    })[id];
    return identical(node?.tree, data) ? node : null;
  }

  void _invalidateVertices() {
    _nodesById = null;
    _nodeView = null;
    _renderNodes = null;
    _resolvedVersion = -1;
    _isExpanded = null;
  }

  /// Drop retired edges before reusing a runtime. Cross links are layout-specific.
  void prepareEdges() {
    final version = _currentVersion;
    if (version != _sourceVersion) {
      _sourceVersion = version;
      _invalidateVertices();
    }
    if (_edgeCount == 0) return;
    final before = _edgeCount;
    _crossEdgeList.clear();
    // A move may change visibility without changing the number of nodes.
    final cached = _topology;
    var changedParents = false;
    void prune(Set<TreeNode<RD>> visible) {
      edgeMap.removeWhere((parent, children) {
        children.removeWhere((child, edge) {
          if (!identical(child.parent, parent)) {
            changedParents = true;
          } else if (visible.contains(parent) && visible.contains(child)) {
            return false;
          }
          edge.dispose();
          _edgeCount--;
          return true;
        });
        return children.isEmpty;
      });
    }

    final visible = topology;
    prune(visible);
    if (changedParents && identical(cached, visible)) {
      _invalidateVertices();
      if (_edgeCount > 0) prune(topology);
    }
    if (before != _edgeCount) {
      _linkView = null;
      _filteredEdges = null;
    }
  }

  /// 优先从 element.datum.origin O(1) 获取对应树节点，避免构建/查询反向映射
  TreeNode<RD>? nodeOfElement(LeafElement element) {
    final origin = element.datum.origin;
    if (origin is TreeNode<RD> && identical(_vertexMap[origin], element)) {
      return origin;
    }
    return vertexNodeMap.inverse[element];
  }

  UnmodifiableListView<TreeNode<RD>>? _nodeView;

  UnmodifiableListView<TreeNode<RD>> get unmodifiedVertices {
    return _nodeView ??= UnmodifiableListView(
      _vertexMap.keys.toList(growable: false),
    );
  }

  UnmodifiableListView<TreeEdge<RD, EL>>? _linkView;

  UnmodifiableListView<TreeEdge<RD, EL>> get unmodifiedEdges {
    if (_linkView == null) {
      final List<TreeEdge<RD, EL>> edgeList = [];
      for (final childMap in edgeMap.values) {
        edgeList.addAll(childMap.values);
      }
      _linkView = UnmodifiableListView(edgeList);
    }
    return _linkView!;
  }

  EL edgeAttrOf(TreeNode<RD> from, TreeNode<RD> to) => edgeOf(from, to);

  /// 直接查找选中节点的父子边，额外检查自定义布局创建的跨分支连线
  Iterable<TreeEdge<RD, EL>> edgesWithin(Set<TreeNode<RD>> nodes) {
    if (_edgeCount == 0 || nodes.isEmpty) return const [];
    final result = <TreeEdge<RD, EL>>[];
    for (final node in nodes) {
      final parent = node.parent;
      if (parent == null || !nodes.contains(parent)) continue;
      final edge = edgeMap[parent]?[node];
      if (edge != null) result.add(edge);
    }
    if (_crossEdgeList.isNotEmpty) {
      for (final edge in _crossEdgeList) {
        if (nodes.contains(edge.from) && nodes.contains(edge.to)) {
          result.add(edge);
        }
      }
    }
    return result;
  }

  @override
  VL operator [](TreeNode<RD> v) {
    final element = _vertexMap[v];
    if (element == null) {
      return vertexBuilder(v);
    }
    final rawAttr = element.attr;
    if (rawAttr is VL) {
      return rawAttr;
    }
    final attr = vertexBuilder(v);
    element.attr = attr;
    return attr;
  }

  @override
  void operator []=(TreeNode<RD> key, VL v) {
    _vertexMap[key]?.attr = v;
  }

  @override
  EL edgeAttr(TreeEdge<RD, EL> e) => e.attr as EL;

  EL edgeOf(TreeNode<RD> from, TreeNode<RD> to) =>
      _ensureEdge(from, to, ensureEdgeMapFor(from));

  /// 内部批量边获取：同一父节点复用子边表与父节点 ID，减少哈希查找和 ID 计算
  EL edgeOfWithParent(
    TreeNode<RD> from,
    TreeNode<RD> to,
    Map<TreeNode<RD>, TreeEdge<RD, EL>> childMap,
    String fromId,
  ) => _ensureEdge(from, to, childMap, fromId);

  EL _ensureEdge(
    TreeNode<RD> from,
    TreeNode<RD> to,
    Map<TreeNode<RD>, TreeEdge<RD, EL>> childMap, [
    String? fromId,
  ]) {
    final existing = childMap[to];
    if (existing != null) {
      return existing.attr as EL;
    }
    final attr = edgeBuilder(from, to);
    final String id =
        "edge:${fromId ?? nodeIdGetter(from)}_${nodeIdGetter(to)}";
    final edge = TreeEdge<RD, EL>(
      context,
      mark: mark,
      attr,
      id,
      from: from,
      to: to,
    );
    childMap[to] = edge;
    _edgeCount++;
    if (!identical(from, to.parent)) {
      _crossEdgeList.add(edge);
    }
    _linkView = null;
    _filteredEdges = null;
    return attr;
  }

  /// 保持同一父节点的连线按插入顺序绘制，避免重叠处的混色随哈希顺序变化。
  Map<TreeNode<RD>, TreeEdge<RD, EL>> ensureEdgeMapFor(TreeNode<RD> from) {
    return edgeMap[from] ??=
        LinkedHashMap<TreeNode<RD>, TreeEdge<RD, EL>>.identity();
  }

  @override
  LeafElement? element(TreeNode<RD> value) => _vertexMap[value];

  Set<TreeNode<RD>>? _renderNodes;
  List<LeafElement>? _vertexElements;
  bool _allTreeNodesRendered = false;
  int _expansionVersion = -1;
  TreeNode<RD>? _renderRoot;

  List<TreeEdge<RD, EL>>? _filteredEdges;
  Set<TreeNode<RD>>? _topology;
  int? _depthLimit;
  int _treeSize = -1;

  /// Topology includes grouping parents even when their shapes are hidden.
  Set<TreeNode<RD>> get topology {
    renderNodes;
    return _topology!;
  }

  /// Postorder without copying the visible set. Scratch space is bounded by depth.
  void visitVisibleAfter(void Function(TreeNode<RD>) visit) {
    final nodes = topology;
    if (nodes.isEmpty) return;
    final stack = <TreeNode<RD>>[nodes.first];
    final indices = <int>[0];
    while (stack.isNotEmpty) {
      final node = stack.last;
      final i = indices.last;
      final children = childrenOf(node);
      if (i >= children.length ||
          (_depthLimit != null && node.depth >= _depthLimit!)) {
        stack.removeLast();
        indices.removeLast();
        visit(node);
      } else {
        indices[indices.length - 1]++;
        stack.add(children[i]);
        indices.add(0);
      }
    }
  }

  bool isDisplayLeaf(TreeNode<RD> node) {
    renderNodes;
    return node.isLeaf ||
        (_depthLimit != null && node.depth >= _depthLimit!) ||
        !isExpanded(node);
  }

  Set<TreeNode<RD>> get renderNodes {
    final treeMark = _treeMark;
    final root = layoutRoot;
    final version = expansionController?.version ?? 0;
    if (_renderNodes != null &&
        _expansionVersion == version &&
        identical(root, _renderRoot) &&
        _treeSize == data.childrenCount) {
      return _renderNodes!;
    }
    final visible = LinkedHashSet<TreeNode<RD>>.identity();
    final onlyLeaf = treeMark?.onlyDrawLeaf == true;
    final drawable = onlyLeaf
        ? LinkedHashSet<TreeNode<RD>>.identity()
        : visible;
    final elements = <LeafElement>[];
    final stack = <TreeNode<RD>>[?root];
    final depth = treeMark?.maxVisibleDepth;
    final limit = depth == null || root == null ? null : root.depth + depth;
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      visible.add(node);
      final children = childrenOf(node);
      final terminal =
          children.isEmpty || (limit != null && node.depth >= limit);
      if (!onlyLeaf || terminal) {
        if (onlyLeaf) drawable.add(node);
        final element = _vertexMap[node];
        if (element != null) elements.add(element);
      }
      if (!terminal) {
        for (var i = children.length - 1; i >= 0; i--) {
          stack.add(children[i]);
        }
      }
    }
    _treeSize = data.childrenCount;
    _expansionVersion = version;
    _renderRoot = root;
    _depthLimit = limit;
    _topology = visible;
    _filteredEdges = null;
    _allTreeNodesRendered = visible.length == _treeSize;
    _vertexElements = elements;
    return _renderNodes = drawable;
  }

  @override
  Iterable<MarkElement> get edgeElementList {
    if (_edgeCount == 0 ||
        (mark is BaseTreeMark && !(mark as BaseTreeMark).drawEdge)) {
      return const [];
    }
    final visible = topology;
    if (_allTreeNodesRendered) return unmodifiedEdges;
    return _filteredEdges ??= List.unmodifiable(edgesWithin(visible));
  }

  @override
  Iterable<MarkElement> get ownedElementList => unmodifiedEdges;

  @override
  Iterable<LeafElement> get vertexElementList {
    renderNodes;
    return _vertexElements ?? const [];
  }
}

/// 延迟构建反向索引的 identity BiMap，避免在初始化阶段双倍建表与拷贝
final class _LazyIdentityBiMap<K, V> extends MapBase<K, V>
    implements BiMap<K, V> {
  final Map<K, V> _forward;
  final void Function() _onChange;
  Map<V, K>? _backward;
  _LazyIdentityBiMap<V, K>? _inverseView;

  _LazyIdentityBiMap(
    this._forward,
    this._onChange, [
    this._backward,
    this._inverseView,
  ]);

  Map<V, K> _ensureBackward() {
    var back = _backward;
    if (back != null) return back;
    back = LinkedHashMap<V, K>.identity();
    for (final entry in _forward.entries) {
      back[entry.value] = entry.key;
    }
    return _backward = back;
  }

  @override
  BiMap<V, K> get inverse => _inverseView ??= _LazyIdentityBiMap<V, K>(
    _ensureBackward(),
    _onChange,
    _forward,
    this,
  );

  @override
  V? operator [](Object? key) => _forward[key];

  @override
  void operator []=(K key, V value) {
    final back = _backward;
    if (back != null) {
      final oldValue = _forward[key];
      if (oldValue != null && !identical(oldValue, value)) {
        back.remove(oldValue);
      }
      if (back.containsKey(value) && !identical(back[value], key)) {
        throw ArgumentError('Mapping for $value already exists');
      }
      back[value] = key;
    }
    _forward[key] = value;
    _onChange();
  }

  @override
  void replace(K key, V value) {
    final back = _ensureBackward();
    final oldValue = _forward[key];
    if (oldValue != null) back.remove(oldValue);
    final oldKey = back[value];
    if (oldKey != null) _forward.remove(oldKey);
    back[value] = key;
    _forward[key] = value;
    _onChange();
  }

  @override
  void clear() {
    _forward.clear();
    _backward?.clear();
    _onChange();
  }

  @override
  Iterable<K> get keys => _forward.keys;

  @override
  Iterable<V> get values => _forward.values;

  @override
  Iterable<MapEntry<K, V>> get entries => _forward.entries;

  @override
  int get length => _forward.length;

  @override
  bool get isEmpty => _forward.isEmpty;

  @override
  bool get isNotEmpty => _forward.isNotEmpty;

  @override
  bool containsKey(Object? key) => _forward.containsKey(key);

  @override
  bool containsValue(Object? value) => _backward != null
      ? _backward!.containsKey(value)
      : _forward.containsValue(value);

  @override
  V? remove(Object? key) {
    final removed = _forward.remove(key);
    if (removed != null) {
      _backward?.remove(removed);
      _onChange();
    }
    return removed;
  }

  @override
  void forEach(void Function(K key, V value) action) =>
      _forward.forEach(action);
}

class TreeEdge<D, EL extends LayoutAttr> extends MarkElement {
  @override
  final String id;

  @override
  final Mark mark;

  final TreeNode<D> from;

  final TreeNode<D> to;

  TreeEdge(
    super.context,
    EL attr,
    this.id, {
    required this.from,
    required this.to,
    required this.mark,
  }) {
    this.attr = attr;
  }

  /// Label anchor at a fraction of the length of the rendered edge.
  Offset pointAt(double t) {
    final geometry = shape;
    if (geometry is TreeEdgeShape) return geometry.pointAt(t);
    if (geometry is LineShape) {
      return geometry.start +
          (geometry.end - geometry.start) * t.clamp(0.0, 1.0);
    }
    return geometry.boundary.boxCenter;
  }

  /// Unit tangent in source-to-target order, or zero for a degenerate edge.
  Offset tangentAt(double t) {
    final geometry = shape;
    if (geometry is TreeEdgeShape) return geometry.tangentAt(t);
    if (geometry is LineShape) {
      final delta = geometry.end - geometry.start;
      if (delta.distanceSquared > 0) return delta / delta.distance;
    }
    return Offset.zero;
  }

  @override
  FutureOr<Shape> onSyncShape(
    MarkView view, {
    List<double>? dash,
    ShapeSpec? type,
    LineStyle? lineStyle,
  }) => super.onSyncShape(
    view,
    dash: dash == null || dash.isEmpty ? mark.dash : dash,
    type: type,
    lineStyle: lineStyle ?? mark.lineStyle,
  );

  @override
  Rect get paintBounds {
    final bounds = super.paintBounds;
    final line = mark.lineStyle;
    // The spatial index probes four pixels around the pointer.
    return line is TreeLinkStyle && line.hitSlop > 4
        ? bounds.inflate(line.hitSlop - 4)
        : bounds;
  }

  @override
  bool contains(Offset offset, {double accuracy = 1e-9}) {
    final line = mark.lineStyle;
    final slop = line is TreeLinkStyle ? line.hitSlop : 3.0;
    final tolerance = math.max(accuracy, slop + style.strokeWidth * 0.5);
    final geometry = shape;
    if (geometry is! LineShape) {
      return geometry.contains(offset, accuracy: tolerance);
    }
    final a = geometry.start;
    final v = geometry.end - a;
    final w = offset - a;
    final t = v.distanceSquared == 0
        ? 0.0
        : ((w.dx * v.dx + w.dy * v.dy) / v.distanceSquared).clamp(0.0, 1.0);
    return (w - v * t).distanceSquared <= tolerance * tolerance;
  }

  @override
  TooltipItem? buildTooltipItem(MarkView view, Tooltip toolTip) => null;

  @override
  PaintStyle onSyncStyle() {
    final mark = this.mark;
    if (mark is TransformMark) {
      final style = mark.getEdgeStyle(this);
      if (style != null) {
        return style;
      }
    }
    return const PaintStyle.stroke();
  }
}
