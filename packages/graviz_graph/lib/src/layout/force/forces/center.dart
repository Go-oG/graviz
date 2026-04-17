import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

///中心力均匀地平移节点到给定位置 ⟨x,y⟩。
///该Force改变了节点的位置,但没有改变速度(因为这样做通常会导致节点超调并围绕所需中心振荡)
///此力有助于将节点保持在视图的中心，
///并且与[XForce]、[YForce]不同，它不会改变节点的相对位置。
class CenterForce<V, E> extends GForce<V, E> {
  List<Num> center;

  ///居中力的强度。例如强度为0.05时会软化节点移动(当新节点进入或者退出时)
  ///默认为 1
  double _strength = 1;

  CenterForce([this.center = const [Num.zero, Num.zero]]);

  //==========布局相关参数=============
  late double _x, _y;
  List<GForceVertexAttr> _attrs = const [];

  @override
  void initialize(
    Context context,
    ForceGraph<V, E> graph,
    LCG lcg,
    Size viewSize,
  ) {
    super.initialize(context, graph, lcg, viewSize);
    _x = center[0].resolve(width);
    _y = center[1].resolve(height);
    _attrs = graph.vertexAttrs;
  }

  @override
  void force([double alpha = 1]) {
    final attrs = _attrs;
    final nodeCount = attrs.length;
    if (nodeCount == 0) {
      return;
    }
    double sx = 0;
    double sy = 0;
    for (var i = 0; i < nodeCount; ++i) {
      final lr = attrs[i];
      sx += lr.x;
      sy += lr.y;
    }
    sx = (sx / nodeCount - _x) * _strength;
    sy = (sy / nodeCount - _y) * _strength;
    for (var i = 0; i < nodeCount; ++i) {
      final lr = attrs[i];
      lr.x -= sx;
      lr.y -= sy;
    }
  }

  CenterForce setX(Num x) {
    center[0] = x;
    _x = x.resolve(width);
    return this;
  }

  CenterForce setY(Num y) {
    center[1] = y;
    _y = y.resolve(height);
    return this;
  }

  CenterForce setStrength(double v) {
    _strength = v;
    return this;
  }
}
