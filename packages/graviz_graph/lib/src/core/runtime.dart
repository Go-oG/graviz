import 'dart:collection';
import 'dart:ui';

import 'package:graviz/graviz.dart';

import 'edge_element.dart';

typedef GRectRuntime<V, E> =
    GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr>;

typedef GRuntime<V, E> = GraphLayoutRuntime<V, E, LayoutAttr, LayoutAttr>;

class GraphLayoutRuntime<RV, RE, VL extends LayoutAttr, EL extends LayoutAttr>
    extends LayoutRuntime<Graph<RV, RE>, Vertex<RV>, Edge<RE>, VL, EL> {
  final NodeAttrBuilder<Vertex<RV>, VL> vertexBuilder;
  final AttrBuilder<Edge<RE>, EL> edgeBuilder;
  final Map<Vertex<RV>, LeafElement> vertexNodeMap;
  final Map<Edge<RE>, MarkElement> edgeMap;

  /// 交互固定的节点位置，使用视图内容坐标
  final Map<String, Offset> pinnedPositions = {};

  /// 记录交互显式解除的布局预设固定节点
  final Set<String> releasedPins = {};

  GraphLayoutRuntime({
    required super.context,
    required super.mark,
    required this.vertexBuilder,
    required this.edgeBuilder,
    required super.data,
    required this.edgeMap,
    required this.vertexNodeMap,
  });

  @override
  VL operator [](Vertex<RV> v) {
    final ele = vertexNodeMap[v];
    if (ele == null) {
      throw StateError(
        'Can not find runtime mark element for vertex(${v.id}).',
      );
    }
    final rawAttr = ele.attr;
    if (rawAttr is VL) {
      return rawAttr;
    }
    final attr = vertexBuilder(ele, v);
    ele.attr = attr;
    return attr;
  }

  @override
  void operator []=(Vertex<RV> key, VL v) {
    vertexNodeMap[key]?.attr = v;
  }

  @override
  EL edgeAttr(Edge<RE> e) {
    final rawAttr = edgeMap[e];
    final attr = rawAttr?.attr;
    if (attr is EL) {
      return attr;
    }
    final nextAttr = edgeBuilder(e);
    if (rawAttr == null) {
      final element = GraphEdgeElement<RE, EL>(
        context,
        nextAttr,
        e,
        mark: mark,
      );
      edgeMap[e] = element;
      _edgeByElement?[element] = e;
      _incidentEdgesCache = null;
    } else {
      rawAttr.attr = nextAttr;
    }
    return nextAttr;
  }

  void setEdgeAttr(Edge<RE> e, EL el) {
    final rawAttr = edgeMap[e];
    if (rawAttr != null) {
      rawAttr.attr = el;
      return;
    }
    final element = GraphEdgeElement<RE, EL>(context, el, e, mark: mark);
    edgeMap[e] = element;
    _edgeByElement?[element] = e;
    _incidentEdgesCache = null;
  }

  @override
  LeafElement? element(Vertex<RV> value) => vertexNodeMap[value];

  bool hasAttr(Vertex<RV> v) {
    final rawAttr = vertexNodeMap[v]?.attr;
    return rawAttr != null && rawAttr is VL;
  }

  bool hasEdgeAttr(Edge<RE> e) {
    final rawAttr = edgeMap[e]?.attr;
    return rawAttr != null && rawAttr is EL;
  }

  Map<String, List<MarkElement>>? _incidentEdgesCache;

  Map<String, List<MarkElement>> get _incidentEdges =>
      _incidentEdgesCache ??= _buildIncidentEdges();

  Map<String, List<MarkElement>> _buildIncidentEdges() {
    final result = <String, List<MarkElement>>{};
    for (final entry in edgeMap.entries) {
      (result[entry.key.from] ??= []).add(entry.value);
      if (entry.key.to != entry.key.from) {
        (result[entry.key.to] ??= []).add(entry.value);
      }
    }
    return result;
  }

  Map<MarkElement, Edge<RE>>? _edgeByElement;

  /// 按元素实例 O(1) 反查对应边，避免命中测试回退线性扫描
  Edge<RE>? edgeOfElement(MarkElement element) {
    var map = _edgeByElement;
    if (map == null) {
      map = HashMap<MarkElement, Edge<RE>>.identity();
      for (final entry in edgeMap.entries) {
        map[entry.value] = entry.key;
      }
      _edgeByElement = map;
    }
    return map[element];
  }

  List<MarkElement> incidentEdges(Vertex<RV> node) =>
      _incidentEdges[node.id] ?? const [];

  List<Vertex<RV>>? _vertexList;

  List<Vertex<RV>> get vertexList {
    return _vertexList ??= data.vertexIterator.toList();
  }

  List<Edge<RE>>? _edgeList;

  List<Edge<RE>> get edgeList {
    return _edgeList ??= data.edgeIterator.toList();
  }

  UnmodifiableListView<Vertex<RV>>? _nodeView;

  /// Historical typo compatibility: keep the old getter.
  UnmodifiableListView<Vertex<RV>> get unmodifiedVertices {
    return _nodeView ??= UnmodifiableListView(vertexList);
  }

  UnmodifiableListView<Vertex<RV>> get unmodifiableVertices =>
      unmodifiedVertices;

  UnmodifiableListView<Edge<RE>>? _edgeView;

  /// Historical typo compatibility: keep the old getter.
  UnmodifiableListView<Edge<RE>> get unmodifiedEdges {
    return _edgeView ??= UnmodifiableListView(edgeList);
  }

  UnmodifiableListView<Edge<RE>> get unmodifiableEdges => unmodifiedEdges;

  VL attrOf(String vid) {
    final node = data.vertexOf(vid);
    return this[node];
  }

  @override
  Iterable<LeafElement> get vertexElementList => vertexNodeMap.values;

  @override
  Iterable<MarkElement> get edgeElementList => edgeMap.values;
}
