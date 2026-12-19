import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

///链接力(软约束)
///链接力根据所需的链接距离将链接的节点推到一起或分开。
///力的强度与节点之间的距离差异成正比，类似于弹簧力。
class LinkForce<V, E> extends GForce<V, E> {
  LCG _random = DefaultLCG();

  ///迭代次数，次数越多则节点越稳定
  int _iterations = 1;

  ///距离函数,用于返回两个节点之间的距离
  LinkFun _distanceFun = (link, i, links) => 30;

  ///强度函数
  late LinkFun _strengthFun;

  //==============================
  List<Edge<E>> _links = const [];
  List<GForceVertexAttr> _sources = const [];
  List<GForceVertexAttr> _targets = const [];
  Float64List _strengths = Float64List(0);
  Float64List _distances = Float64List(0);
  Float64List _biases = Float64List(0);

  ///存储每个节点的边个数
  ///node-int
  Map<String, int> _countMap = {};

  LinkForce({LinkFun? strengthFun, int? iterations, LinkFun? distanceFun}) {
    _strengthFun =
        strengthFun ??
        (link, i, list) {
          return 1 / min(_countMap[link.from] ?? 0, _countMap[link.to] ?? 0);
        };
    if (iterations != null) {
      _iterations = iterations;
    }
    if (distanceFun != null) {
      _distanceFun = distanceFun;
    }
  }

  @override
  void initialize(
    Context context,
    ForceGraph<V, E> graph,
    LCG lcg,
    Size viewSize,
  ) {
    super.initialize(context, graph, lcg, viewSize);
    _links = graph.edges;
    _random = lcg;
    _initialize();
  }

  void _initialize() {
    final m = _links.length;
    _countMap = {};
    if (m == 0) {
      _sources = const [];
      _targets = const [];
      _biases = Float64List(0);
      _strengths = Float64List(0);
      _distances = Float64List(0);
      return;
    }

    final sources = List<GForceVertexAttr>.filled(
      m,
      layoutResult.vertexAttrOf(_links[0].from),
    );
    final targets = List<GForceVertexAttr>.filled(
      m,
      layoutResult.vertexAttrOf(_links[0].to),
    );
    for (var i = 0; i < m; ++i) {
      final link = _links[i];
      layoutResult.edgeAttr(link).index = i;
      sources[i] = layoutResult.vertexAttrOf(link.from);
      targets[i] = layoutResult.vertexAttrOf(link.to);
      _countMap[link.from] = (_countMap[link.from] ?? 0) + 1;
      _countMap[link.to] = (_countMap[link.to] ?? 0) + 1;
    }
    _sources = sources;
    _targets = targets;

    final biases = Float64List(m);
    for (var i = 0; i < m; ++i) {
      final link = _links[i];
      final fromCount = _countMap[link.from]!;
      biases[i] = fromCount / (fromCount + _countMap[link.to]!);
    }
    _biases = biases;
    _initializeStrength();
    _initializeDistance();
  }

  void _initializeStrength() {
    final m = _links.length;
    final strengths = Float64List(m);
    for (var i = 0; i < m; ++i) {
      strengths[i] = _strengthFun(_links[i], i, _links);
    }
    _strengths = strengths;
  }

  void _initializeDistance() {
    final m = _links.length;
    final distances = Float64List(m);
    for (var i = 0; i < m; ++i) {
      distances[i] = _distanceFun(_links[i], i, _links);
    }
    _distances = distances;
  }

  @override
  void force([double alpha = 1]) {
    final m = _sources.length;
    if (m == 0) {
      return;
    }
    final sources = _sources;
    final targets = _targets;
    final distances = _distances;
    final strengths = _strengths;
    final biases = _biases;
    final random = _random;

    for (int k = 0; k < _iterations; ++k) {
      for (int i = 0; i < m; ++i) {
        final slr = sources[i];
        final tlr = targets[i];

        double x = tlr.x + tlr.vx - slr.x - slr.vx;
        if (x == 0 || x.isNaN) x = jiggle(random.lcg());
        double y = tlr.y + tlr.vy - slr.y - slr.vy;
        if (y == 0 || y.isNaN) y = jiggle(random.lcg());

        double l = sqrt(x * x + y * y);
        l = (l - distances[i]) / l * alpha * strengths[i];
        x *= l;
        y *= l;
        final b = biases[i];
        tlr.vx -= x * b;
        tlr.vy -= y * b;
        final inv = 1.0 - b;
        slr.vx += x * inv;
        slr.vy += y * inv;
      }
    }
  }

  LinkForce setLinks(List<Edge<E>> links) {
    _links = links;
    _initialize();
    return this;
  }

  LinkForce setIterations(int count) {
    _iterations = count;
    return this;
  }

  LinkForce setStrength(LinkFun fun) {
    _strengthFun = fun;
    _initializeStrength();
    return this;
  }

  LinkForce setDistance(LinkFun fun) {
    _distanceFun = fun;
    _initializeDistance();
    return this;
  }
}

typedef LinkFun = double Function(Edge link, int i, List<Edge> links);
