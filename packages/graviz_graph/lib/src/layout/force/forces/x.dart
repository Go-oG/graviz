import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

class XForce<V, E> extends GForce<V, E> {
  late final GForceFun strengthFun;
  late GForceFun xFun;
  List<Vertex<V>> _nodes = const [];
  List<GForceVertexAttr> _attrs = const [];
  Float64List _strengths = Float64List(0);
  Float64List _xz = Float64List(0);

  XForce({GForceFun? xFun, GForceFun? strengthFun}) {
    this.xFun =
        xFun ??
        ((a, b, viewSize) {
          return viewSize.width / 2;
        });
    this.strengthFun =
        strengthFun ??
        ((a, b, viewSize) {
          return 0.1;
        });
  }

  @override
  void initialize(Context context, ForceGraph<V, E> graph, lcg, Size viewSize) {
    super.initialize(context, graph, lcg, viewSize);
    _nodes = graph.vertices;
    _attrs = graph.vertexAttrs;
    _initialize();
  }

  void _initialize() {
    final n = _nodes.length;
    final strengths = Float64List(n);
    final xz = Float64List(n);
    for (var i = 0; i < n; ++i) {
      final v = xFun(_nodes[i], i, viewSize);
      xz[i] = v;
      strengths[i] = v.isNaN ? 0 : strengthFun(_nodes[i], i, viewSize);
    }
    _strengths = strengths;
    _xz = xz;
  }

  @override
  void force([double alpha = 1]) {
    final attrs = _attrs;
    final n = attrs.length;
    final xz = _xz;
    final strengths = _strengths;
    for (var i = 0; i < n; ++i) {
      final lr = attrs[i];
      lr.vx += (xz[i] - lr.x) * strengths[i] * alpha;
    }
  }

  XForce setStrength(GForceFun fun) {
    strengthFun = fun;
    _initialize();
    return this;
  }
}
