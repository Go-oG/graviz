import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

///径向力
class RadialForce<V, E> extends GForce<V, E> {
  ///节点强度函数
  ///强度决定节点的 x 和 y 速度增加多少。
  ///例如，值为 0.1 表示节点应从其当前位置移动十分之一的距离到每个应用程序的圆上的最近点。
  ///较高的值会将节点更快地移动到目标位置
  /// 不建议使用范围 `[0,1]` 之外的值
  late final GForceFun strengthFun;

  ///返回节点位于的圆圈半径大小
  ///相同的半径大小将处于同一个圆
  late final GForceFun radiusFun;

  ///存储节点强度
  Float64List _strengths = Float64List(0);

  ///存储节点半径
  Float64List _radii = Float64List(0);

  double _x = 0, _y = 0;

  ///指定圆心位置 默认(0,0)
  List<Num> center;

  RadialForce({
    GForceFun? radiusFun,
    this.center = const [Num.percent(0.5), Num.percent(0.5)],
    GForceFun? strengthFun,
  }) {
    this.radiusFun =
        radiusFun ??
        ((node, i, viewSize) {
          return min(viewSize.width, viewSize.height) * 0.5;
        });

    this.strengthFun =
        strengthFun ??
        ((node, i, viewSize) {
          return 0.1;
        });

    if (center.length != 2) {
      throw FlutterError('center length must ==2');
    }
  }

  List<Vertex<V>> _nodes = const [];
  List<GForceVertexAttr> _attrs = const [];

  @override
  void initialize(Context context, ForceGraph<V, E> graph, lcg, Size viewSize) {
    super.initialize(context, graph, lcg, viewSize);
    _x = center.first.resolve(width);
    _y = center.last.resolve(height);
    _nodes = graph.vertices;
    _attrs = graph.vertexAttrs;
    _initialize();
  }

  void _initialize() {
    final n = _nodes.length;
    final strengths = Float64List(n);
    final radii = Float64List(n);
    for (var i = 0; i < n; ++i) {
      final d = radiusFun(_nodes[i], i, viewSize);
      radii[i] = d;
      strengths[i] = d.isNaN ? 0 : strengthFun(_nodes[i], i, viewSize);
    }
    _radii = radii;
    _strengths = strengths;
  }

  @override
  void force([double alpha = 1]) {
    final attrs = _attrs;
    final n = attrs.length;
    final radii = _radii;
    final strengths = _strengths;
    final cx = _x;
    final cy = _y;
    for (var i = 0; i < n; ++i) {
      final lr = attrs[i];
      var dx = lr.x - cx;
      if (dx == 0) dx = 1e-6;
      var dy = lr.y - cy;
      if (dy == 0) dy = 1e-6;
      final r = sqrt(dx * dx + dy * dy);
      final k = (radii[i] - r) * strengths[i] * alpha / r;
      lr.vx += dx * k;
      lr.vy += dy * k;
    }
  }
}
