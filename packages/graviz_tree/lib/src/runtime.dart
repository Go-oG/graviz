import 'dart:collection';

import 'package:graviz/graviz.dart';
import 'package:quiver/collection.dart';

import 'basic_tree.dart';
import 'interaction/expansion.dart';

class TreeLayoutRuntime<RD, VL extends LayoutAttr, EL extends LayoutAttr>
    extends LayoutRuntime<Tree<RD>, TreeNode<RD>, TreeEdge<RD, EL>, VL, EL> {
  final AttrBuilder<TreeNode<RD>, VL> vertexBuilder;
  final Fun3<TreeNode<RD>, TreeNode<RD>, EL> edgeBuilder;
  final Fun2<TreeNode<RD>, String> nodeIdGetter;
  final TreeExpansionController<RD>? expansionController;
  final Map<TreeNode<RD>, LeafElement> _vertexMap;
  late final BiMap<TreeNode<RD>, LeafElement> vertexNodeMap;
  final Map<TreeNode<RD>, Map<TreeNode<RD>, TreeEdge<RD, EL>>> edgeMap = HashMap.identity();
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
  }) : _vertexMap = LinkedHashMap<TreeNode<RD>, LeafElement>.identity()..addAll(vertexNodeMap) {
    this.vertexNodeMap = _LazyIdentityBiMap<TreeNode<RD>, LeafElement>(_vertexMap);
  }

  /// 内部构造，直接接管调用方刚构建好的 identity map，避免重复拷贝
  TreeLayoutRuntime.fromOwnedMap({
    required Map<TreeNode<RD>, LeafElement> vertexNodeMap,
    required this.vertexBuilder,
    required this.edgeBuilder,
    required this.nodeIdGetter,
    this.expansionController,
    required super.data,
    required super.context,
    required super.mark,
  }) : _vertexMap = vertexNodeMap {
    this.vertexNodeMap = _LazyIdentityBiMap<TreeNode<RD>, LeafElement>(_vertexMap);
  }

  bool isLayoutNode(TreeNode<RD> node) {
    if (!identical(node.tree, data)) return false;
    final exp = expansionController;
    if (exp == null || exp.isAllExpanded) return true;
    var parent = node.parent;
    while (parent != null) {
      if (!exp.isExpanded(parent)) return false;
      parent = parent.parent;
    }
    return true;
  }

  List<TreeNode<RD>> childrenOf(TreeNode<RD> node) {
    final children = node.children;
    if (children.isEmpty) return const [];
    final exp = expansionController;
    if (exp == null || exp.isAllExpanded) return children;
    return exp.isExpanded(node) ? children : const [];
  }

  List<TreeNode<RD>> get visibleNodes {
    final root = data.root;
    if (root == null) return const [];
    final result = <TreeNode<RD>>[];
    final stack = <TreeNode<RD>>[root];
    final exp = expansionController;
    final checkExpand = exp != null && !exp.isAllExpanded;
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      result.add(node);
      final children = node.children;
      if (children.isEmpty) continue;
      if (checkExpand && !exp.isExpanded(node)) continue;
      for (var i = children.length - 1; i >= 0; i--) {
        stack.add(children[i]);
      }
    }
    return result;
  }

  late final Map<String, TreeNode<RD>> _nodesById = {for (final node in _vertexMap.keys) nodeIdGetter(node): node};

  TreeNode<RD>? nodeOfId(String id) => _nodesById[id];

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
    return _nodeView ??= UnmodifiableListView(_vertexMap.keys.toList(growable: false));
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
        if (nodes.contains(edge.from) && nodes.contains(edge.to)) result.add(edge);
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

  EL edgeOf(TreeNode<RD> from, TreeNode<RD> to) {
    var childMap = edgeMap[from];
    if (childMap != null) {
      final existing = childMap[to];
      if (existing != null) {
        return existing.attr as EL;
      }
    } else {
      childMap = HashMap<TreeNode<RD>, TreeEdge<RD, EL>>.identity();
      edgeMap[from] = childMap;
    }
    final attr = edgeBuilder(from, to);
    final String id = "edge:${nodeIdGetter(from)}_${nodeIdGetter(to)}";
    final edge = TreeEdge<RD, EL>(context, mark: mark, attr, id, from: from, to: to);
    childMap[to] = edge;
    _edgeCount++;
    if (!identical(from, to.parent)) {
      _crossEdgeList.add(edge);
    }
    _linkView = null;
    return attr;
  }

  /// 内部批量边获取：同一父节点复用子边表与父节点 ID，减少哈希查找和 ID 计算
  EL edgeOfWithParent(
    TreeNode<RD> from,
    TreeNode<RD> to,
    Map<TreeNode<RD>, TreeEdge<RD, EL>> childMap,
    String fromId,
  ) {
    final existing = childMap[to];
    if (existing != null) {
      return existing.attr as EL;
    }
    final attr = edgeBuilder(from, to);
    final String id = "edge:${fromId}_${nodeIdGetter(to)}";
    final edge = TreeEdge<RD, EL>(context, mark: mark, attr, id, from: from, to: to);
    childMap[to] = edge;
    _edgeCount++;
    if (!identical(from, to.parent)) {
      _crossEdgeList.add(edge);
    }
    _linkView = null;
    return attr;
  }

  /// 获取或创建父节点对应的子边映射
  Map<TreeNode<RD>, TreeEdge<RD, EL>> ensureEdgeMapFor(TreeNode<RD> from) {
    return edgeMap[from] ??= HashMap<TreeNode<RD>, TreeEdge<RD, EL>>.identity();
  }

  @override
  LeafElement? element(TreeNode<RD> value) => _vertexMap[value];

  Set<TreeNode<RD>>? _renderNodes;
  List<LeafElement>? _vertexElements;
  bool _allTreeNodesRendered = false;
  int _expansionVersion = -1;
  TreeNode<RD>? _renderRoot;

  /// 可渲染集合按展开版本及下钻根共享，深度之外只保留逻辑数据
  Set<TreeNode<RD>> get renderNodes {
    final treeMark = mark is BaseTreeMark<RD> ? mark as BaseTreeMark<RD> : null;
    final requestedRoot = treeMark?.drillController.currentRoot;
    final root = requestedRoot != null && _vertexMap.containsKey(requestedRoot) ? requestedRoot : data.root;
    final version = expansionController?.version ?? 0;
    if (_renderNodes != null && _expansionVersion == version && identical(root, _renderRoot)) return _renderNodes!;
    final nodes = LinkedHashSet<TreeNode<RD>>.identity();
    final elements = <LeafElement>[];
    final stack = <TreeNode<RD>>[?root];
    final depth = treeMark?.maxVisibleDepth;
    final onlyLeaf = treeMark?.onlyDrawLeaf == true;
    final exp = expansionController;
    final checkExpand = exp != null && !exp.isAllExpanded;
    var allRendered = identical(root, data.root) && !onlyLeaf;
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final rawChildren = node.children;
      final List<TreeNode<RD>> children;
      if (rawChildren.isEmpty) {
        children = const [];
      } else if (checkExpand && !exp.isExpanded(node)) {
        children = const [];
        allRendered = false;
      } else {
        children = rawChildren;
      }
      final atLimit = depth != null && node.depth - root!.depth >= depth;
      if (atLimit && children.isNotEmpty) allRendered = false;
      if (!onlyLeaf || children.isEmpty || atLimit) {
        nodes.add(node);
        final el = _vertexMap[node];
        if (el != null) elements.add(el);
      }
      if (!atLimit && children.isNotEmpty) {
        for (var i = children.length - 1; i >= 0; i--) {
          stack.add(children[i]);
        }
      }
    }
    _expansionVersion = version;
    _renderRoot = root;
    _allTreeNodesRendered = allRendered;
    _vertexElements = elements;
    return _renderNodes = nodes;
  }

  @override
  Iterable<MarkElement> get edgeElementList {
    if (_edgeCount == 0) return const [];
    final visible = renderNodes;
    if (visible.isEmpty) return const [];
    if (_allTreeNodesRendered) return unmodifiedEdges;
    return edgesWithin(visible);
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
final class _LazyIdentityBiMap<K, V> extends MapBase<K, V> implements BiMap<K, V> {
  final Map<K, V> _forward;
  Map<V, K>? _backward;
  _LazyIdentityBiMap<V, K>? _inverseView;

  _LazyIdentityBiMap(this._forward, [this._backward, this._inverseView]);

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
  BiMap<V, K> get inverse => _inverseView ??= _LazyIdentityBiMap<V, K>(_ensureBackward(), _forward, this);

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
  }

  @override
  void clear() {
    _forward.clear();
    _backward?.clear();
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
  bool containsValue(Object? value) => _backward != null ? _backward!.containsKey(value) : _forward.containsValue(value);

  @override
  V? remove(Object? key) {
    final removed = _forward.remove(key);
    if (removed != null) {
      _backward?.remove(removed);
    }
    return removed;
  }

  @override
  void forEach(void Function(K key, V value) action) => _forward.forEach(action);
}

class TreeEdge<D, EL extends LayoutAttr> extends MarkElement {
  @override
  final String id;

  @override
  final Mark mark;

  final TreeNode<D> from;

  final TreeNode<D> to;

  TreeEdge(super.context, EL attr, this.id, {required this.from, required this.to, required this.mark}) {
    this.attr = attr;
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
