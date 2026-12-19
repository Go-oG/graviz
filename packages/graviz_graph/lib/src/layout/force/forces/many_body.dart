import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

///多体力在所有节点之间相互作用(可模拟全局斥力或者重力)
///如果强度是正的，它可以用来模拟重力（吸引力），
///如果强度是负的，它可以用来模拟静电荷（排斥力）。
///此实现使用四叉树和 Barnes–Hut 近似来大大提高性能；可以使用 theta 参数自定义精度。
///与只影响两个链接节点的[LinkForce]不同；
///多体力是全局的。每个节点都会影响其他每个节点，即使它们位于断开连接的子图中。
class ManyBodyForce<V, E> extends GForce<V, E> {
  late final GForceFun _strengthFun;

  ///设置最小距离 默认为 1。
  ///最小距离为两个相邻节点之间的力强度建立上限，避免不稳定的状态。
  ///例如当两个节点完全重合时，它会避免无穷大的力
  ///在这种情况下，力的方向是随机的。
  final double minDistance;

  ///设置此力的节点之间的最大距离。默认为无穷大。
  ///指定有限的最大距离可以提高性能并生成更好的布局。
  final double maxDistance;

  ///为了加速计算，多体力使用了Barnes–Hut来实现(O(n log n))，
  ///四叉树存储每个节点的当前位置；
  ///对于每个节点，先计算给定节点上所有其他节点的合力。
  ///对于距离很远的节点集群，可以通过将集群视为单个更大的节点来近似计算电荷力。
  ///theta 参数决定了近似精度。
  ///如果四叉树单元格的宽度 w 与节点到单元格质心的距离l的比值:(w/l) 小于 theta，则给定单元格中的所有节点将被作为一个大节点处理。
  final double theta;

  late final double _minDistance2 = minDistance * minDistance;
  late final double _maxDistance2 = maxDistance * maxDistance;

  ///========运行中变量========
  Float64List _strengths = Float64List(0);
  List<Vertex<V>> _nodes = const [];
  List<GForceVertexAttr> _attrs = const [];
  LCG _random = DefaultLCG();

  // 遍历复用字段，消除每节点闭包与 HashMap 查找
  late GForceVertexAttr _curAttr;
  double _curX = 0;
  double _curY = 0;
  double _curVx = 0;
  double _curVy = 0;
  double _curAlpha = 1;

  ManyBodyForce({
    GForceFun? strengthFun,
    this.minDistance = 1,
    this.maxDistance = double.infinity,
    this.theta = 0.81,
  }) {
    _strengthFun =
        strengthFun ??
        ((a, b, size) {
          return -30;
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
    _random = lcg;
    _initialize();
  }

  void _initialize() {
    final n = _nodes.length;
    if (n == 0) {
      _strengths = Float64List(0);
      return;
    }
    final strengths = Float64List(n);
    for (var i = 0; i < n; ++i) {
      strengths[i] = _strengthFun(_nodes[i], i, viewSize);
    }
    _strengths = strengths;
  }

  static double _getX(GForceVertexAttr attr) => attr.x;

  static double _getY(GForceVertexAttr attr) => attr.y;

  @override
  void force([double alpha = 1]) {
    final attrs = _attrs;
    final n = attrs.length;
    if (n == 0) return;

    final tree = QuadTree.fromList<GForceVertexAttr>(_getX, _getY, attrs)
      ..visitAfter(_accumulate);
    _curAlpha = alpha;
    for (int i = 0; i < n; ++i) {
      final attr = attrs[i];
      _curAttr = attr;
      _curX = attr.x;
      _curY = attr.y;
      _curVx = 0;
      _curVy = 0;
      tree.visit(_apply);
      attr.vx += _curVx;
      attr.vy += _curVy;
    }
  }

  VisitResult _accumulate(
    QuadNode<GForceVertexAttr> quad,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    double strength = 0;
    double weight = 0;
    if (quad.isInternal) {
      double x = 0;
      double y = 0;
      for (int i = 0; i < 4; ++i) {
        final q = quad[i];
        if (q != null) {
          final v = q.value;
          final c = v.abs();
          if (c != 0) {
            strength += v;
            weight += c;
            x += c * q.x;
            y += c * q.y;
          }
        }
      }
      if (weight > 0) {
        quad.x = x / weight;
        quad.y = y / weight;
      } else {
        quad.x = (x0 + x1) * 0.5;
        quad.y = (y0 + y1) * 0.5;
      }
    } else {
      QuadNode<GForceVertexAttr>? q = quad;
      final qlr = q.data!;
      q.x = qlr.x;
      q.y = qlr.y;
      final strengths = _strengths;
      do {
        strength += strengths[q!.data!.index];
      } while ((q = q.next) != null);
    }
    quad.value = strength;
    return VisitResult.continueVisit;
  }

  VisitResult _apply(
    QuadNode<GForceVertexAttr> quad,
    double x1,
    double y1,
    double x2,
    double y2,
  ) {
    final qVal = quad.value;
    if (qVal == 0) return VisitResult.skipChildren;

    double x = quad.x - _curX;
    double y = quad.y - _curY;
    final w = x2 - x1;
    double l = x * x + y * y;

    if (w * w < theta * l) {
      if (l < _maxDistance2) {
        if (x == 0) {
          x = jiggle(_random.lcg());
          l += x * x;
        }
        if (y == 0) {
          y = jiggle(_random.lcg());
          l += y * y;
        }
        if (l < _minDistance2) {
          l = sqrt(_minDistance2 * l);
        }
        final factor = qVal * _curAlpha / l;
        _curVx += x * factor;
        _curVy += y * factor;
      }
      return VisitResult.skipChildren;
    }
    if (quad.isInternal) {
      return VisitResult.continueVisit;
    }
    if (l >= _maxDistance2) {
      return VisitResult.skipChildren;
    }

    final target = _curAttr;
    if (!identical(target, quad.data) || quad.next != null) {
      if (x == 0) {
        x = jiggle(_random.lcg());
        l += x * x;
      }
      if (y == 0) {
        y = jiggle(_random.lcg());
        l += y * y;
      }
      if (l < _minDistance2) {
        l = sqrt(_minDistance2 * l);
      }
    }
    final strengths = _strengths;
    final alphaOverL = _curAlpha / l;
    QuadNode<GForceVertexAttr>? tmp = quad;
    do {
      final data = tmp!.data!;
      if (!identical(target, data)) {
        final k = strengths[data.index] * alphaOverL;
        _curVx += x * k;
        _curVy += y * k;
      }
    } while ((tmp = tmp.next) != null);

    return VisitResult.skipChildren;
  }
}
