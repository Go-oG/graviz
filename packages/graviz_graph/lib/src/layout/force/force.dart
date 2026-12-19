import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

abstract class GForce<V, E> {
  Size viewSize = Size.zero;

  late ForceGraph<V, E> layoutResult;

  double get width => viewSize.width;

  double get height => viewSize.height;

  @mustCallSuper
  void initialize(
    Context context,
    ForceGraph<V, E> graph,
    LCG lcg,
    Size viewSize,
  ) {
    this.viewSize = viewSize;
    layoutResult = graph;
  }

  void force(double alpha);

  void onFinish() {}
}

typedef GForceFun<D> =
    double Function(Vertex<D> node, int index, Size viewSize);

double jiggle(double v) {
  return (v - 0.5) * 1e-6;
}
