import 'package:d_util/d_util.dart';
import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart' show Vertex;

import '../sankey.dart';

abstract class SankeySorter<V, E> {
  const SankeySorter();

  /// 分层后就地调整列内顺序
  /// 返回 true 时，纵向松弛会固定该顺序
  /// 返回 false 时，纵向松弛仍可重新排序
  bool sort(SankeyRuntime<V, E> dr, List<List<Vertex<V>>> columns) => false;

  /// 在节点和连线完成布局后评估候选顺序
  /// 此时可读取已布局的属性
  void refine(SankeyRuntime<V, E> dr, SankeyNodeRefinement<V> refinement) {}
}

class SankeyNormalSorter<V, E> extends SankeySorter<V, E> {
  final Fun3<Vertex<V>, Vertex<V>, int> sorter;

  SankeyNormalSorter({required this.sorter});

  @override
  bool sort(SankeyRuntime<V, E> dr, List<List<Vertex<V>>> columns) {
    for (var column in columns) {
      column.sort(sorter);
    }
    return true;
  }

  @nonVirtual
  @override
  void refine(SankeyRuntime<V, E> dr, SankeyNodeRefinement<V> refinement) {}
}

abstract interface class SankeyNodeRefinement<V> {
  /// 本轮纵向松弛后的列内顺序
  /// 外层列表和各列均为只读
  List<List<Vertex<V>>> get columns;

  /// 原始布局的代价，越低越好
  double get baselineScore;

  /// 试排每列的一个排列，返回实际布局的代价
  /// 调用结束时恢复原始布局
  /// [SankeySorter.refine] 返回后应用优于基线的最佳候选
  double evaluate(List<List<Vertex<V>>> order);
}
