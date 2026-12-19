import 'dart:math' as m;

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import 'sankey_refinement.dart';

typedef SankeyRuntime<V, E> =
    GraphLayoutRuntime<V, E, SankeyVAttr<V, E>, SankeyEAttr<V, E>>;

///桑基图布局参考：https://github.com/d3/d3-sankey/blob/master/src/sankey.js
class SankeyLayout<V, E>
    extends StaticGraphLayout<V, E, SankeyVAttr<V, E>, SankeyEAttr<V, E>> {
  final int iteratorCount;
  final Num nodeWidth;
  final SankeySorter<V, E>? nodeSort;
  final Fun2<Edge<E>, double> edgeWeightFun;
  final LinkSortFun? linkSort;
  final double nodeGap;
  SankeyAlign align;

  /// 整个视图区域坐标坐标
  double _left = 0, _top = 0, _right = 1, _bottom = 1;
  double _nodeGap = 0;

  SankeyLayout({
    this.nodeGap = 8,
    this.nodeWidth = const Num.fixed(20),
    this.iteratorCount = 32,
    this.nodeSort,
    this.linkSort,
    this.align = const SankeyJustifyAlign(),
    Fun2<Edge<E>, double>? edgeWeightFun,
  }) : edgeWeightFun = edgeWeightFun ?? ((e) => e.weight);

  double _resolvedNodeWidth() => nodeWidth.resolve(_right - _left);

  @override
  bool get isDynamicLayout => false;

  @override
  void onLayout(CoreMarkView view, SankeyRuntime<V, E> dr, _) {
    if (dr.vertexList.isEmpty) {
      return;
    }
    final viewSize = view.size;
    _left = _top = 0;
    _right = viewSize.width;
    _bottom = viewSize.height;
    for (var e in dr.edgeList) {
      final er = dr.edgeAttr(e);
      er.source = dr.attrOf(e.from);
      er.target = dr.attrOf(e.to);
      final w = edgeWeightFun(e);
      er.value = (w.isFinite && w > 0) ? w : 0.0;
    }
    final nodeAttrs = _computeNodeLinks(dr);
    _computeNodeValues(nodeAttrs);
    _computeNodeDepthsAndHeights(nodeAttrs);
    final columns = _computeNodeBreadths(dr, nodeAttrs);
    computeLinkBreadths(dr);
    final sorter = nodeSort;
    if (sorter != null) {
      final refinement = SankeyRefinement(this, dr, columns);
      try {
        sorter.refine(dr, refinement);
        refinement.commit();
      } finally {
        refinement.active = false;
      }
    }
    _syncPublicLinks(nodeAttrs);
  }

  List<SankeyVAttr<V, E>> _computeNodeLinks(SankeyRuntime<V, E> dr) {
    final vertices = dr.vertexList;
    final nodeAttrs = List<SankeyVAttr<V, E>>.generate(vertices.length, (i) {
      final na = dr[vertices[i]];
      na.sourceLinks.clear();
      na.targetLinks.clear();
      na.sourceLinkAttrs.clear();
      na.targetLinkAttrs.clear();
      na.index = i;
      return na;
    }, growable: false);

    final edges = dr.edgeList;
    for (var i = 0; i < edges.length; i++) {
      final e = edges[i];
      final ea = dr.edgeAttr(e);
      ea.index = i;
      ea.source.sourceLinks.add(e);
      ea.source.sourceLinkAttrs.add(ea);
      ea.target.targetLinks.add(e);
      ea.target.targetLinkAttrs.add(ea);
    }

    if (linkSort != null) {
      for (var i = 0; i < nodeAttrs.length; i++) {
        final na = nodeAttrs[i];
        na.sourceLinks.sort(linkSort);
        na.targetLinks.sort(linkSort);
        na.sourceLinkAttrs
          ..clear()
          ..addAll(na.sourceLinks.map(dr.edgeAttr));
        na.targetLinkAttrs
          ..clear()
          ..addAll(na.targetLinks.map(dr.edgeAttr));
      }
    }
    return nodeAttrs;
  }

  void _syncPublicLinks(List<SankeyVAttr<V, E>> nodeAttrs) {
    for (var i = 0; i < nodeAttrs.length; i++) {
      final na = nodeAttrs[i];
      final sAttrs = na.sourceLinkAttrs;
      final sLinks = na.sourceLinks;
      for (var j = 0; j < sAttrs.length; j++) {
        sLinks[j] = sAttrs[j].link;
      }
      final tAttrs = na.targetLinkAttrs;
      final tLinks = na.targetLinks;
      for (var j = 0; j < tAttrs.length; j++) {
        tLinks[j] = tAttrs[j].link;
      }
    }
  }

  ///计算节点数值(统计流入和流出取最大值)
  void _computeNodeValues(List<SankeyVAttr<V, E>> nodeAttrs) {
    for (var i = 0; i < nodeAttrs.length; i++) {
      final lr = nodeAttrs[i];
      final fixValue = lr.fixValue;
      if (fixValue != null) {
        lr.value = fixValue;
        continue;
      }

      double inSum = 0;
      final targets = lr.targetLinkAttrs;
      for (var j = 0; j < targets.length; j++) {
        inSum += targets[j].value;
      }
      double outSum = 0;
      final sources = lr.sourceLinkAttrs;
      for (var j = 0; j < sources.length; j++) {
        outSum += sources[j].value;
      }
      lr.value = m.max(inSum, outSum);
    }
  }

  ///单次 Kahn 拓扑排序同时计算节点深度与高度并检测环路
  void _computeNodeDepthsAndHeights(List<SankeyVAttr<V, E>> nodeAttrs) {
    final n = nodeAttrs.length;
    final inDeg = Int32List(n);
    for (var i = 0; i < n; i++) {
      final na = nodeAttrs[i];
      na.depth = 0;
      na.treeHeight = 0;
      final sLinks = na.sourceLinkAttrs;
      for (var j = 0; j < sLinks.length; j++) {
        inDeg[sLinks[j].target.index]++;
      }
    }

    final q = <SankeyVAttr<V, E>>[];
    for (var i = 0; i < n; i++) {
      if (inDeg[i] == 0) q.add(nodeAttrs[i]);
    }

    final topo = List<SankeyVAttr<V, E>>.filled(n, nodeAttrs[0]);
    var visited = 0;
    while (q.isNotEmpty) {
      final v = q.removeLast();
      topo[visited++] = v;
      final nd = v.depth + 1;
      final sLinks = v.sourceLinkAttrs;
      for (var j = 0; j < sLinks.length; j++) {
        final t = sLinks[j].target;
        if (t.depth < nd) t.depth = nd;
        final d = --inDeg[t.index];
        if (d == 0) q.add(t);
      }
    }

    if (visited != n) {
      throw ChartError("circular link");
    }

    for (var i = n - 1; i >= 0; i--) {
      final v = topo[i];
      var h = 0;
      final sLinks = v.sourceLinkAttrs;
      for (var j = 0; j < sLinks.length; j++) {
        final th = sLinks[j].target.treeHeight + 1;
        if (th > h) h = th;
      }
      v.treeHeight = h;
    }
  }

  ///计算节点层次结构用于确定横向坐标
  List<List<Vertex<V>>> _computeNodeLayers(
    SankeyRuntime<V, E> dr,
    List<Vertex<V>> nodes,
  ) {
    final nodeWidth = _resolvedNodeWidth();
    final maxNode = nodes.maxBy((a, b) => dr[a].depth.compareTo(dr[b].depth))!;
    final int x = dr[maxNode].depth + 1;
    final span = (_right - _left - nodeWidth);
    final kx = (x <= 1) ? 0 : (span / (x - 1));

    List<List<Vertex<V>>> columns = List.generate(x, (index) => []);

    for (var node in nodes) {
      final lr = dr[node];
      int i = m.max(0, m.min(x - 1, align.align(dr, node, x, lr).floor()));
      lr.layer = i;
      lr.x0 = _left + i * kx;
      lr.x1 = lr.x0 + nodeWidth;
      columns[i].add(node);
    }

    return columns;
  }

  ///初始化给定列数的每个节点的高度
  void _initializeNodeBreadths(List<List<SankeyVAttr<V, E>>> attrColumns) {
    double ky = _computeKyAttrs(attrColumns);
    if (ky <= 0 || ky.isNaN || ky.isInfinite) {
      ky = 0;
    }
    for (var c = 0; c < attrColumns.length; c++) {
      final nodes = attrColumns[c];
      double y = _top;
      for (var i = 0; i < nodes.length; i++) {
        final lr = nodes[i];
        lr.y0 = y;
        lr.y1 = y + lr.value * ky;
        y = lr.y1 + _nodeGap;
        final sLinks = lr.sourceLinkAttrs;
        for (var j = 0; j < sLinks.length; j++) {
          final elr = sLinks[j];
          elr.width = elr.value * ky;
        }
      }

      y = (_bottom - y + _nodeGap) / (nodes.length + 1);
      for (var i = 0; i < nodes.length; i++) {
        final lr = nodes[i];
        final shift = y * (i + 1);
        lr.y0 += shift;
        lr.y1 += shift;
      }
      if (linkSort == null) {
        for (var i = 0; i < nodes.length; i++) {
          reorderAttrLinks(nodes[i]);
        }
      }
    }
    for (var c = 0; c < attrColumns.length; c++) {
      final nodes = attrColumns[c];
      for (var i = 0; i < nodes.length; i++) {
        _updateNodeLinkOffsets(nodes[i]);
      }
    }
  }

  double _computeKyAttrs(List<List<SankeyVAttr<V, E>>> columns) {
    var best = double.infinity;
    for (var c = 0; c < columns.length; c++) {
      final col = columns[c];
      if (col.isEmpty) continue;
      final available = _bottom - _top - (col.length - 1) * _nodeGap;
      double sum = 0;
      for (var i = 0; i < col.length; i++) {
        sum += col[i].value;
      }
      if (sum > 0 && available > 0) {
        final cand = available / sum;
        if (cand < best) best = cand;
      }
    }
    return best.isFinite ? best : 0;
  }

  ///计算节点高度(多次迭代)
  List<List<Vertex<V>>> _computeNodeBreadths(
    SankeyRuntime<V, E> dr,
    List<SankeyVAttr<V, E>> nodeAttrs,
  ) {
    final columns = _computeNodeLayers(dr, dr.vertexList);
    final keepOrder = nodeSort?.sort(dr, columns) ?? false;
    var maxLen = 0;
    for (final col in columns) {
      if (col.length > maxLen) maxLen = col.length;
    }
    if (maxLen <= 1) {
      _nodeGap = 0.0;
    } else {
      final autoGap = (_bottom - _top) / (maxLen - 1);
      final g = m.min(nodeGap, autoGap);
      _nodeGap = (g.isFinite && g > 0) ? g : 0.0;
    }

    final attrColumns = [
      for (final col in columns) [for (final v in col) dr[v]],
    ];

    _initializeNodeBreadths(attrColumns);
    final iterations = iteratorCount;
    double alpha = 1.0;
    for (int i = 0; i < iterations; ++i) {
      final beta = m.max(1.0 - alpha, (i + 1) / iterations);
      _relaxRightToLeft(attrColumns, alpha, beta, keepOrder);
      _relaxLeftToRight(attrColumns, alpha, beta, keepOrder);
      alpha *= 0.99;
    }

    // 同步松弛后的列内顶点顺序
    for (var c = 0; c < columns.length; c++) {
      final col = columns[c];
      final aCol = attrColumns[c];
      for (var i = 0; i < col.length; i++) {
        col[i] = aCol[i].vertex;
      }
    }
    return columns;
  }

  void _updateNodeLinkOffsets(SankeyVAttr<V, E> na) {
    final sLinks = na.sourceLinkAttrs;
    double acc = 0;
    SankeyVAttr<V, E>? prevTarget;
    double prevOff = 0;
    for (var i = 0; i < sLinks.length; i++) {
      final ea = sLinks[i];
      if (identical(ea.target, prevTarget)) {
        ea.sourceOffset = prevOff;
      } else {
        ea.sourceOffset = acc;
        prevTarget = ea.target;
        prevOff = acc;
      }
      acc += ea.width;
    }

    final tLinks = na.targetLinkAttrs;
    acc = 0;
    SankeyVAttr<V, E>? prevSource;
    prevOff = 0;
    for (var i = 0; i < tLinks.length; i++) {
      final ea = tLinks[i];
      if (identical(ea.source, prevSource)) {
        ea.targetOffset = prevOff;
      } else {
        ea.targetOffset = acc;
        prevSource = ea.source;
        prevOff = acc;
      }
      acc += ea.width;
    }
  }

  /// 根据传入目标链接重新定位每个节点
  void _relaxLeftToRight(
    List<List<SankeyVAttr<V, E>>> columns,
    double alpha,
    double beta,
    bool keepOrder,
  ) {
    for (var c = 0; c < columns.length; c++) {
      final column = columns[c];
      for (var i = 0; i < column.length; i++) {
        final lr = column[i];
        final tLinks = lr.targetLinkAttrs;
        double y = 0;
        double w = 0;
        for (var j = 0; j < tLinks.length; j++) {
          final link = tLinks[j];
          final span = lr.layer - link.source.layer;
          final v = link.value * (span > 1 ? span : 1);
          y += (link.source.y0 + link.sourceOffset - link.targetOffset) * v;
          w += v;
        }

        if (w <= 0) continue;
        final dy = (y / w - lr.y0) * alpha;
        lr.y0 += dy;
        lr.y1 += dy;
      }
      if (!keepOrder) {
        column.sort(_ascAttrBreadth);
      }
      _resolveCollisionsAttrs(column, beta);
      if (linkSort == null) {
        for (var i = 0; i < column.length; i++) {
          final lr = column[i];
          reorderAttrLinks(lr);
          _updateNodeLinkOffsets(lr);
        }
      }
    }
  }

  ///根据传入目标链接重新定位每个节点
  void _relaxRightToLeft(
    List<List<SankeyVAttr<V, E>>> columns,
    double alpha,
    double beta,
    bool keepOrder,
  ) {
    for (int i = columns.length - 2; i >= 0; --i) {
      final column = columns[i];
      for (var k = 0; k < column.length; k++) {
        final source = column[k];
        final sLinks = source.sourceLinkAttrs;
        double y = 0;
        double w = 0;
        for (var j = 0; j < sLinks.length; j++) {
          final link = sLinks[j];
          final span = link.target.layer - source.layer;
          final v = link.value * (span > 1 ? span : 1);
          y += (link.target.y0 + link.targetOffset - link.sourceOffset) * v;
          w += v;
        }
        if (w <= 0) continue;
        final dy = (y / w - source.y0) * alpha;
        source.y0 += dy;
        source.y1 += dy;
      }
      if (!keepOrder) {
        column.sort(_ascAttrBreadth);
      }
      _resolveCollisionsAttrs(column, beta);
      if (linkSort == null) {
        for (var k = 0; k < column.length; k++) {
          final source = column[k];
          reorderAttrLinks(source);
          _updateNodeLinkOffsets(source);
        }
      }
    }
  }

  void _resolveCollisionsAttrs(List<SankeyVAttr<V, E>> nodes, double alpha) {
    if (nodes.isEmpty) return;
    final i = nodes.length >> 1;
    final subject = nodes[i];
    _resolveCollisionsBottomToTopAttrs(
      nodes,
      subject.y0 - _nodeGap,
      i - 1,
      alpha,
    );
    _resolveCollisionsTopToBottomAttrs(
      nodes,
      subject.y1 + _nodeGap,
      i + 1,
      alpha,
    );
    _resolveCollisionsBottomToTopAttrs(nodes, _bottom, nodes.length - 1, alpha);
    _resolveCollisionsTopToBottomAttrs(nodes, _top, 0, alpha);
    _clampColumnToBoundsAttrs(nodes);
  }

  ///向下推任何重叠的节点
  void _resolveCollisionsTopToBottomAttrs(
    List<SankeyVAttr<V, E>> nodes,
    double y,
    int arrayIndex,
    double alpha,
  ) {
    for (; arrayIndex < nodes.length; ++arrayIndex) {
      final lr = nodes[arrayIndex];
      final dy = (y - lr.y0) * alpha;
      if (dy > 1e-6) {
        lr.y0 += dy;
        lr.y1 += dy;
      }
      y = lr.y1 + _nodeGap;
    }
  }

  ///向上推任何重叠的节点。
  void _resolveCollisionsBottomToTopAttrs(
    List<SankeyVAttr<V, E>> nodes,
    double y,
    int arrayIndex,
    double alpha,
  ) {
    for (; arrayIndex >= 0; --arrayIndex) {
      final lr = nodes[arrayIndex];
      final dy = (lr.y1 - y) * alpha;
      if (dy > 1e-6) {
        lr.y0 -= dy;
        lr.y1 -= dy;
      }
      y = lr.y0 - _nodeGap;
    }
  }

  void _clampColumnToBoundsAttrs(List<SankeyVAttr<V, E>> nodes) {
    if (nodes.isEmpty) return;
    final first = nodes.first;
    final last = nodes.last;

    double dy = 0;
    if (first.y0 < _top) {
      dy = _top - first.y0;
    } else if (last.y1 > _bottom) {
      dy = _bottom - last.y1;
    }
    if (dy.abs() > 1e-6) {
      for (var i = 0; i < nodes.length; i++) {
        final a = nodes[i];
        a.y0 += dy;
        a.y1 += dy;
      }
    }
  }

  @internal
  void reorderAttrLinks(SankeyVAttr<V, E> na) {
    if (linkSort != null) return;
    if (na.sourceLinkAttrs.length > 1) {
      na.sourceLinkAttrs.sort(_ascTargetAttrBreadth);
    }
    if (na.targetLinkAttrs.length > 1) {
      na.targetLinkAttrs.sort(_ascSourceAttrBreadth);
    }
  }

  @internal
  void reorderNodeLinks(SankeyRuntime<V, E> dr, Vertex<V> vertex) {
    if (linkSort != null) return;
    final na = dr[vertex];
    reorderAttrLinks(na);
    final sAttrs = na.sourceLinkAttrs;
    for (var i = 0; i < sAttrs.length; i++) {
      na.sourceLinks[i] = sAttrs[i].link;
    }
    final tAttrs = na.targetLinkAttrs;
    for (var i = 0; i < tAttrs.length; i++) {
      na.targetLinks[i] = tAttrs[i].link;
    }
  }

  @internal
  void reorderLinks(SankeyRuntime<V, E> dr, List<Vertex<V>> nodes) {
    if (linkSort != null) return;
    for (var i = 0; i < nodes.length; i++) {
      reorderNodeLinks(dr, nodes[i]);
    }
  }

  @override
  SankeyEAttr<V, E> buildEdgeAttr(Edge<E> edge) => SankeyEAttr(edge, value: 0);

  @override
  SankeyVAttr<V, E> buildVertexAttr(ele, Vertex<V> vertex) =>
      SankeyVAttr(vertex);
}

int _ascSourceAttrBreadth<V, E>(SankeyEAttr<V, E> a, SankeyEAttr<V, E> b) {
  final ab = _ascAttrBreadth(a.source, b.source);
  return ab != 0 ? ab : a.index - b.index;
}

int _ascTargetAttrBreadth<V, E>(SankeyEAttr<V, E> a, SankeyEAttr<V, E> b) {
  final ab = _ascAttrBreadth(a.target, b.target);
  return ab != 0 ? ab : a.index - b.index;
}

int _ascAttrBreadth<V, E>(SankeyVAttr<V, E> la, SankeyVAttr<V, E> lb) {
  final c = la.y0.compareTo(lb.y0);
  return c != 0 ? c : la.index.compareTo(lb.index);
}

@internal
void computeNodeLinkBreadths<V, E>(SankeyVAttr<V, E> na) {
  double y0 = na.y0;
  final sLinks = na.sourceLinkAttrs;
  for (var i = 0; i < sLinks.length; i++) {
    final ea = sLinks[i];
    ea.sourceY = y0 + ea.width * 0.5;
    y0 += ea.width;
  }

  double y1 = na.y0;
  final tLinks = na.targetLinkAttrs;
  for (var i = 0; i < tLinks.length; i++) {
    final ea = tLinks[i];
    ea.targetY = y1 + ea.width * 0.5;
    y1 += ea.width;
  }
}

@internal
void computeLinkBreadths<V, E>(SankeyRuntime<V, E> dr) {
  final vertices = dr.vertexList;
  for (var i = 0; i < vertices.length; i++) {
    computeNodeLinkBreadths(dr[vertices[i]]);
  }
}
