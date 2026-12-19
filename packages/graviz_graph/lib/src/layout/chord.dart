import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

typedef ChordSortFun<D> = int Function(Vertex<D>, Vertex<D>);

class ChordLayout<V, E>
    extends StaticGraphLayout<V, E, ChordVertexAttr<V>, ChordEdgeAttr<V, E>> {
  final bool circle;
  final Num radius;
  final List<Num> center;
  final Num chordWidth;
  final Num gap;

  // 输入为度数
  final double startAngle;
  final ChordSortFun? nodeSort;
  final EdgeSort? edgeSort;

  final double selfLoopTension;

  /// 线性布局时的曲线张力 (0.0 ~ 1.0)
  final double tension;

  /// 两端的独立权重，适用于非对称关系矩阵
  final double Function(Edge<E>)? sourceWeight;
  final double Function(Edge<E>)? targetWeight;

  /// 有向弦图分别分配出边和入边，自环也保留两个端点
  final bool directed;
  final Comparator<double>? subgroupSort;

  /// 弦带边缘的角度间隙与半径缩进，角度单位为弧度
  final double ribbonPadAngle;
  final double ribbonRadiusGap;
  final double arrowRadius;

  /// 弦带控制点向圆心收拢的比例
  final double ribbonTension;

  ChordLayout({
    this.center = const [Num.percent(0.5), Num.percent(0.5)],
    this.radius = const Num.percent(0.95),
    this.startAngle = 0,
    this.gap = const Num.percent(0.01),
    this.chordWidth = const Num.fixed(16),
    this.circle = true,
    this.selfLoopTension = 0.3,
    this.tension = 0.6,
    this.nodeSort,
    this.edgeSort,
    this.sourceWeight,
    this.targetWeight,
    this.directed = false,
    this.subgroupSort,
    this.ribbonPadAngle = 0,
    this.ribbonRadiusGap = 0,
    this.arrowRadius = 10,
    this.ribbonTension = 0.5,
  });

  final _Attr _attr = _Attr();

  void _computeAttr(double width, double height) {
    double minSize = min(width, height);
    _attr.center = Offset(
      center.first.resolve(width),
      center.last.resolve(height),
    );
    _attr.radius = radius.resolve(minSize / 2);
    _attr.chordWidth = chordWidth.resolve(minSize / 2);

    if (circle) {
      _attr.gap = gap.resolve(2 * pi);
      _attr.startAngle = startAngle * pi / 180.0;
    } else {
      _attr.gap = gap.resolve(width);
      _attr.startAngle = 0;
    }

    _attr.chordRadius = _attr.radius - _attr.chordWidth;
  }

  @override
  ChordVertexAttr<V> buildVertexAttr(ele, Vertex<V> vertex) =>
      ChordVertexAttr(circle, vertex);

  @override
  ChordEdgeAttr<V, E> buildEdgeAttr(Edge<E> edge) => ChordEdgeAttr(
    circle,
    edge,
    tension: tension,
    selfLoopTheta: selfLoopTension,
    directed: directed,
    ribbonPadAngle: ribbonPadAngle,
    ribbonRadiusGap: ribbonRadiusGap,
    arrowRadius: arrowRadius,
    ribbonTension: ribbonTension,
  );

  @override
  void onLayout(
    view,
    GraphLayoutRuntime<V, E, ChordVertexAttr<V>, ChordEdgeAttr<V, E>> layout,
    _,
  ) {
    final viewSize = view.size;
    final graph = layout.data;
    _computeAttr(viewSize.width, viewSize.height);

    if (circle &&
        (directed ||
            sourceWeight != null ||
            targetWeight != null ||
            subgroupSort != null)) {
      _layoutEndpoints(layout);
      return;
    }

    final helper = ChordHelper<V, E>(
      graph,
      false,
      sortFun: nodeSort,
      edgeSort: edgeSort,
    );
    final edgeList = layout.edgeList;
    helper.handle(layout, edgeList);
    List<Vertex<V>> sortedNodes = helper.dataList;
    if (sortedNodes.isEmpty) {
      return;
    }

    final double totalSpace = circle ? 2 * pi : viewSize.width;
    double totalWeight = sortedNodes.fold(
      0.0,
      (acc, e) => acc + layout[e].value,
    );
    double available = totalSpace;
    if (circle) {
      available -= _attr.gap * sortedNodes.length;
    } else if (sortedNodes.length > 1) {
      available -= _attr.gap * (sortedNodes.length - 1);
    }
    if (available < 0) {
      available = 0;
    }

    double k = totalWeight == 0 ? 0 : available / totalWeight;

    final Map<Vertex<V>, double> edgeCursor = {};
    double currentPos = _attr.startAngle;

    for (int i = 0; i < sortedNodes.length; i++) {
      final vertex = sortedNodes[i];
      double nodeVal = layout[vertex].value;
      double span = k * nodeVal;
      final lr = layout[vertex];

      if (circle) {
        lr.center = _attr.center;
        lr.startAngle = currentPos;
        lr.sweepAngle = span;
        lr.inRadius = _attr.radius - _attr.chordWidth;
        lr.outRadius = _attr.radius;
        lr.pad = _attr.gap;
        edgeCursor[vertex] = currentPos;

        currentPos += span + _attr.gap;
      } else {
        lr.x = currentPos + span / 2;
        lr.y = viewSize.height - _attr.chordWidth / 2;
        lr.width = span;
        lr.height = _attr.chordWidth;

        edgeCursor[vertex] = currentPos;

        currentPos += span;
        if (i < sortedNodes.length - 1) {
          currentPos += _attr.gap;
        }
      }
    }

    for (var vertex in sortedNodes) {
      List<Edge<E>> sortedEdges = helper.outMap[vertex] ?? [];

      for (var edge in sortedEdges) {
        final edgeAttr = layout.edgeAttr(edge);
        edgeAttr.center = _attr.center;
        double width = k * _safeChordWeight(edge);
        double cursor = edgeCursor[vertex]!;
        if (edge.from == edge.to) {
          edgeAttr.source = layout[vertex];
          edgeAttr.target = layout[vertex];
          edgeAttr.sourceStart = cursor;
          edgeAttr.sourceEnd = cursor + width;
          edgeAttr.targetStart = cursor;
          edgeAttr.targetEnd = cursor + width;
          edgeAttr.isSelfLoop = true;
          edgeCursor[vertex] = cursor + width;
          continue;
        }

        if (edge.from == vertex.id) {
          edgeAttr.source = layout[vertex];
          edgeAttr.sourceStart = cursor;
          edgeAttr.sourceEnd = cursor + width;
        } else {
          edgeAttr.target = layout[vertex];
          edgeAttr.targetStart = cursor;
          edgeAttr.targetEnd = cursor + width;
        }
        edgeCursor[vertex] = cursor + width;
      }
    }
  }

  void _layoutEndpoints(
    GraphLayoutRuntime<V, E, ChordVertexAttr<V>, ChordEdgeAttr<V, E>> layout,
  ) {
    final nodes = layout.vertexList.toList();
    if (nodeSort != null) nodes.sort(nodeSort!);
    if (nodes.isEmpty) return;
    final indices = {for (var i = 0; i < nodes.length; i++) nodes[i].id: i};
    final ends = {
      for (final node in nodes)
        node.id: <({Edge<E> edge, bool source, double weight, int other})>[],
    };
    double safe(double value) => value.isFinite && value > 0 ? value : 0;
    final edges = layout.edgeList.toList();
    edgeSort?.sort(edges);
    for (final edge in edges) {
      final sw = safe(sourceWeight?.call(edge) ?? edge.weight);
      final tw = safe(targetWeight?.call(edge) ?? edge.weight);
      ends[edge.from]!.add((
        edge: edge,
        source: true,
        weight: sw,
        other: indices[edge.to]!,
      ));
      if (directed || edge.from != edge.to) {
        ends[edge.to]!.add((
          edge: edge,
          source: false,
          weight: tw,
          other: indices[edge.from]!,
        ));
      }
    }
    var total = 0.0;
    for (final node in nodes) {
      final list = ends[node.id]!;
      layout[node].value = list.fold(0.0, (sum, end) => sum + end.weight);
      total += layout[node].value;
      if (subgroupSort != null) {
        list.sort((a, b) {
          final result = subgroupSort!(
            directed && !a.source ? -a.weight : a.weight,
            directed && !b.source ? -b.weight : b.weight,
          );
          if (result != 0) return result;
          // 相同权重按对端顺序排序，有向入边反向排列以匹配矩阵顺序
          return directed && !a.source && !b.source
              ? b.other.compareTo(a.other)
              : a.other.compareTo(b.other);
        });
      }
    }
    final k = total == 0
        ? 0.0
        : max(0.0, 2 * pi - _attr.gap * nodes.length) / total;
    var angle = _attr.startAngle;
    for (final node in nodes) {
      final attr = layout[node]
        ..center = _attr.center
        ..startAngle = angle
        ..sweepAngle = k * layout[node].value
        ..inRadius = _attr.chordRadius
        ..outRadius = _attr.radius
        ..pad = _attr.gap;
      for (final end in ends[node.id]!) {
        final edgeAttr = layout.edgeAttr(end.edge)..center = _attr.center;
        final stop = angle + end.weight * k;
        if (end.source) {
          edgeAttr
            ..source = attr
            ..sourceStart = angle
            ..sourceEnd = stop;
          if (!directed && end.edge.from == end.edge.to) {
            edgeAttr
              ..target = attr
              ..targetStart = angle
              ..targetEnd = stop;
          }
        } else {
          edgeAttr
            ..target = attr
            ..targetStart = angle
            ..targetEnd = stop;
        }
        edgeAttr.isSelfLoop = end.edge.from == end.edge.to;
        angle = stop;
      }
      angle += k == 0 ? 2 * pi / nodes.length : _attr.gap;
    }
  }

  @override
  bool get isDynamicLayout => false;
}

class ChordHelper<V, E> {
  final bool direction;
  late Map<Vertex<V>, List<Edge<E>>> outMap = {};
  late List<Vertex<V>> dataList = [];
  ChordSortFun? sortFun;
  EdgeSort? edgeSort;

  ChordHelper(Graph graph, this.direction, {this.sortFun, this.edgeSort});

  void handle(
    GraphLayoutRuntime<V, E, ChordVertexAttr<V>, ChordEdgeAttr<V, E>>
    layoutResult,
    List<Edge<E>> edgeList,
  ) {
    Map<Vertex<V>, List<Edge<E>>> tempOutMap = {};
    final graph = layoutResult.data;

    for (var v in graph.vertexIterator) {
      layoutResult[v].value = 0;
    }

    for (var link in edgeList) {
      final source = graph.vertexOf(link.from);
      final target = graph.vertexOf(link.to);

      final weight = _safeChordWeight(link);
      layoutResult[source].value += weight;
      if (link.from != link.to) {
        layoutResult[target].value += weight;
      }

      (tempOutMap[source] ??= []).add(link);
      if (source != target) {
        (tempOutMap[target] ??= []).add(link);
      }
    }

    if (edgeSort != null) {
      tempOutMap.forEach((key, list) {
        edgeSort!.sort(list);
      });
    }

    final sortedList = graph.vertexIterator.toList();
    if (sortFun != null) {
      sortedList.sort(sortFun);
    }
    outMap = tempOutMap;
    dataList = sortedList;
  }
}

double _safeChordWeight(Edge edge) {
  final weight = edge.weight;
  return weight.isFinite && weight > 0 ? weight.toDouble() : 0.0;
}

class _Attr {
  Offset center = Offset.zero;
  double radius = 0;
  double chordWidth = 0;
  double gap = 0;
  double startAngle = 0;
  double chordRadius = 0;
}

class ChordVertexAttr<V> extends LayoutAttr {
  final bool isCircle;
  final Vertex<V> vertex;

  ChordVertexAttr(this.isCircle, this.vertex);

  Offset center = Offset.zero;
  double startAngle = 0; // Radians
  double sweepAngle = 0; // Radians
  double inRadius = 0;
  double outRadius = 0;
  double pad = 0; // Radians

  // Linear layout params
  double x = 0;
  double y = 0;
  double width = 0;
  double height = 0;

  double value = 0;

  @override
  Shape toShape(
    view,
    element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) {
    if (isCircle) {
      return ArcShape(
        innerRadius: inRadius,
        outRadius: outRadius,
        startAngle: Angle.radians(startAngle),
        sweepAngle: Angle.radians(sweepAngle),
        cornerRadius: 0,
        padAngle: Angle.zero,
        padRadius: 0,
        center: center,
      );
    }

    return RectShape(
      left: x - width / 2.0,
      top: y - height / 2.0,
      right: x + width / 2.0,
      bottom: y + height / 2.0,
    );
  }
}

class ChordEdgeAttr<V, E> extends LayoutAttr {
  final bool isCircle;
  final Edge link;
  final double tension;
  final double selfLoopTheta;
  final bool directed;
  final double ribbonPadAngle;
  final double ribbonRadiusGap;
  final double arrowRadius;
  final double ribbonTension;

  late ChordVertexAttr<V> source;
  late ChordVertexAttr<V> target;

  Offset center = Offset.zero;

  // 存储弧度 (Circle) 或 坐标 (Linear)
  double sourceStart = 0;
  double sourceEnd = 0;
  double targetStart = 0;
  double targetEnd = 0;

  bool isSelfLoop = false;

  ChordEdgeAttr(
    this.isCircle,
    this.link, {
    this.tension = 0.6,
    this.selfLoopTheta = 0.3,
    this.directed = false,
    this.ribbonPadAngle = 0,
    this.ribbonRadiusGap = 0,
    this.arrowRadius = 10,
    this.ribbonTension = 0.5,
  });

  @override
  Shape toShape(
    view,
    elements,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) {
    if (isCircle) {
      return isSelfLoop && !directed
          ? _buildSelfLoop(view.context, selfLoopTheta)
          : _buildCircleShape(view.context);
    }
    return _buildLinearShape(view.context);
  }

  (double, double) _angles(double start, double end) {
    final pad = ribbonPadAngle / 2;
    return end - start > 2 * pad
        ? (start + pad, end - pad)
        : ((start + end) / 2, (start + end) / 2);
  }

  Shape _buildCircleShape(Context c) {
    final sr = max(0.0, source.inRadius - ribbonRadiusGap);
    final tr = max(0.0, target.inRadius - ribbonRadiusGap);
    final (s0, s1) = _angles(sourceStart, sourceEnd);
    final (t0, t1) = _angles(targetStart, targetEnd);
    final ss = CoordUtil.circlePoint(sr, Angle.radians(s0), center: center);
    final se = CoordUtil.circlePoint(sr, Angle.radians(s1), center: center);
    final ts = CoordUtil.circlePoint(tr, Angle.radians(t0), center: center);
    final te = CoordUtil.circlePoint(tr, Angle.radians(t1), center: center);
    final path = Path()
      ..moveTo(ss.dx, ss.dy)
      ..arcTo(Rect.fromCircle(center: center, radius: sr), s0, s1 - s0, false);
    if (directed) {
      final headRadius = max(0.0, tr - arrowRadius);
      final a = CoordUtil.circlePoint(
        headRadius,
        Angle.radians(t0),
        center: center,
      );
      final tip = CoordUtil.circlePoint(
        tr,
        Angle.radians((t0 + t1) / 2),
        center: center,
      );
      final b = CoordUtil.circlePoint(
        headRadius,
        Angle.radians(t1),
        center: center,
      );
      final cp = _calculateControlPoint(se, a, center);
      path
        ..quadraticBezierTo(cp.dx, cp.dy, a.dx, a.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(b.dx, b.dy);
      final endCp = _calculateControlPoint(b, ss, center);
      path.quadraticBezierTo(endCp.dx, endCp.dy, ss.dx, ss.dy);
    } else {
      final cp1 = _calculateControlPoint(se, ts, center);
      final cp2 = _calculateControlPoint(te, ss, center);
      path
        ..quadraticBezierTo(cp1.dx, cp1.dy, ts.dx, ts.dy)
        ..arcTo(Rect.fromCircle(center: center, radius: tr), t0, t1 - t0, false)
        ..quadraticBezierTo(cp2.dx, cp2.dy, ss.dx, ss.dy);
    }
    return PathShape(path..close(), true);
  }

  Offset _calculateControlPoint(Offset p1, Offset p2, Offset center) =>
      Offset.lerp((p1 + p2) / 2, center, ribbonTension)!;

  Shape _buildSelfLoop(Context c, double selfTheta) {
    final r = max(0.0, source.inRadius - ribbonRadiusGap);
    final (startAngle, endAngle) = _angles(sourceStart, sourceEnd);
    final start = CoordUtil.circlePoint(
      r,
      Angle.radians(startAngle),
      center: center,
    );
    final cp = CoordUtil.circlePoint(
      r * selfTheta,
      Angle.radians((startAngle + endAngle) / 2),
      center: center,
    );
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: r),
        startAngle,
        endAngle - startAngle,
        false,
      )
      ..quadraticBezierTo(cp.dx, cp.dy, start.dx, start.dy)
      ..close();
    return PathShape(path, true);
  }

  Shape _buildLinearShape(Context c) {
    final double sy = source.y - source.height / 2;
    final double ty = target.y - target.height / 2;
    final double dxMid =
        ((targetStart + targetEnd) / 2) - ((sourceStart + sourceEnd) / 2);
    final double distX = dxMid.abs();
    final double controlH = max(source.height, distX * tension);
    final double cy = min(sy, ty) - controlH;

    final path = Path();
    path.moveTo(sourceStart, sy);
    path.lineTo(sourceEnd, sy);
    path.cubicTo(sourceEnd, cy, targetStart, cy, targetStart, ty);
    path.lineTo(targetEnd, ty);
    path.cubicTo(targetEnd, cy, sourceStart, cy, sourceStart, sy);
    path.close();

    return PathShape(path, true);
  }
}
