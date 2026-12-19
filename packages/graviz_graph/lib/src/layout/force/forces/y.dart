import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

class YForce<V, E> extends GForce<V, E> {
  late GForceFun strengthFun;

  late GForceFun yFun;

  List<Vertex<V>> _nodes = const [];
  List<GForceVertexAttr> _attrs = const [];
  Float64List _strengths = Float64List(0);
  Float64List _yz = Float64List(0);

  YForce({GForceFun? yFun, GForceFun? strengthFun}) {
    this.yFun =
        yFun ??
        ((a, b, viewSize) {
          return viewSize.height / 2;
        });
    this.strengthFun =
        strengthFun ??
        ((a, b, viewSize) {
          return 0.1;
        });
  }

  @override
  void initialize(
    Context context,
    ForceGraph<V, E> graph,
    LCG lcg,
    Size viewSize,
  ) {
    super.initialize(context, graph, lcg, viewSize);
    _nodes = graph.vertices;
    _attrs = graph.vertexAttrs;
    _initialize();
  }

  void _initialize() {
    final n = _nodes.length;
    final strengths = Float64List(n);
    final yz = Float64List(n);
    for (var i = 0; i < n; ++i) {
      final v = yFun(_nodes[i], i, viewSize);
      yz[i] = v;
      strengths[i] = v.isNaN ? 0 : strengthFun(_nodes[i], i, viewSize);
    }
    _strengths = strengths;
    _yz = yz;
  }

  @override
  void force([double alpha = 1]) {
    final attrs = _attrs;
    final n = attrs.length;
    final yz = _yz;
    final strengths = _strengths;
    for (var i = 0; i < n; ++i) {
      final lr = attrs[i];
      lr.vy += (yz[i] - lr.y) * strengths[i] * alpha;
    }
  }

  YForce setStrength(GForceFun fun) {
    strengthFun = fun;
    _initialize();
    return this;
  }

  YForce setY(GForceFun yFun) {
    this.yFun = yFun;
    _initialize();
    return this;
  }
}
