import 'dart:math' as m;
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

/// 同心圆布局算法
class GConcentricLayout<V, E> extends RectStaticGraphLayout<V, E> {
  final List<Num> center;

  /// 最小节点间距 (弦长间距)
  final double minNodeSpacing;

  /// 最小层间距
  final double minRadiusGap;

  /// 是否尝试保持层间距相等
  /// true: 优先使用 minRadiusGap 堆叠
  /// 但如果某层节点过多，会自动扩大半径以防重叠
  final bool equidistant;
  final Angle startAngle;
  final Angle sweepAngle;

  /// 分层依据：最大权重差值
  /// 如果为 null，使用最大间隙法自动分层。
  final double? maxLevelDiff;

  final Fun3<Graph<V, E>, Vertex<V>, double> weightFun;

  GConcentricLayout({
    this.center = const [Num.percent(0.5), Num.percent(0.5)],
    this.minNodeSpacing = 10,
    this.minRadiusGap = 20,
    this.equidistant = true,
    this.startAngle = Angle.zero,
    this.sweepAngle = Angle.full,
    this.maxLevelDiff,
    Fun3<Graph<V, E>, Vertex<V>, double>? weightFun,
    super.nodeSpaceFun,
    super.sort,
    super.nodeSizeFun,
  }) : weightFun = weightFun ?? graphDefaultEdgeWeightFun;

  @override
  void onLayout(CoreMarkView view, layout, _) {
    final viewSize = view.size;
    final centerOffset = Offset(
      center[0].resolve(viewSize.width),
      center[1].resolve(viewSize.height),
    );
    final graph = layout.data;
    if (graph.isNotVertex) return;

    final levels = _computeLevels(graph);
    if (sweepAngle.radians.abs() < 1e-9 &&
        levels.any((level) => level.length > 1)) {
      throw ArgumentError.value(
        sweepAngle,
        'sweepAngle',
        'must not be zero when a level has multiple nodes',
      );
    }
    if (sort != null) {
      for (final level in levels) {
        sortIfNeed(level);
      }
    }

    double currentRadius = 0;

    final spaceFun = nodeSpaceFun ?? (v) => 0.0;
    final equalNodeR = equidistant ? _maxNodeRadius(levels, layout) : 0.0;

    for (int i = 0; i < levels.length; i++) {
      final levelNodes = levels[i];
      if (levelNodes.isEmpty) continue;

      double maxNodeR = 0;
      for (var node in levelNodes) {
        maxNodeR = m.max(maxNodeR, layout[node].minSide / 2);
      }

      double stackRadius = 0;
      if (i == 0) {
        stackRadius = levelNodes.length == 1 ? 0 : maxNodeR + minRadiusGap;
      } else if (equidistant) {
        stackRadius = currentRadius + minRadiusGap + equalNodeR;
      } else {
        stackRadius = currentRadius + minRadiusGap + maxNodeR;
      }
      double radiusByFit = 0;
      Float64List? chords;
      List<Rect2LayoutAttr>? levelAttrs;
      if (levelNodes.length > 1) {
        final isFullCircle = sweepAngle.radians.abs() >= 2 * m.pi - 0.01;
        final count = levelNodes.length;
        levelAttrs = List<Rect2LayoutAttr>.generate(
          count,
          (k) => layout[levelNodes[k]],
          growable: false,
        );
        final chordCount = isFullCircle ? count : count - 1;
        chords = Float64List(chordCount);
        for (var k = 0; k < chordCount; k++) {
          final nextIdx = (k + 1) % count;
          chords[k] =
              levelAttrs[k].r +
              levelAttrs[nextIdx].r +
              m.max(minNodeSpacing, spaceFun(levelNodes[k]));
        }
        radiusByFit = _solveMinRadius(chords);
      }

      double layoutRadius = m.max(stackRadius, radiusByFit);

      if (levelNodes.length == 1) {
        final attr = layout[levelNodes.first];
        if (layoutRadius == 0) {
          attr.x = centerOffset.dx;
          attr.y = centerOffset.dy;
        } else {
          attr.x = centerOffset.dx + layoutRadius * m.cos(startAngle.radians);
          attr.y = centerOffset.dy + layoutRadius * m.sin(startAngle.radians);
        }
      } else {
        _placeNodesOnRing(levelAttrs!, chords!, layoutRadius, centerOffset);
      }
      currentRadius = layoutRadius + (equidistant ? equalNodeR : maxNodeR);
    }
  }

  double _maxNodeRadius(
    List<List<Vertex<V>>> levels,
    GRectRuntime<V, E> runtime,
  ) {
    double maxNodeR = 0;
    for (final level in levels) {
      for (final node in level) {
        maxNodeR = m.max(maxNodeR, runtime[node].minSide / 2);
      }
    }
    return maxNodeR;
  }

  List<List<Vertex<V>>> _computeLevels(Graph<V, E> graph) {
    final nodes = graph.vertexIterator.toList();
    if (nodes.isEmpty) return [];

    final Map<Vertex<V>, double> weights = {};
    for (var node in nodes) {
      weights[node] = weightFun(graph, node);
    }

    nodes.sort((a, b) => weights[b]!.compareTo(weights[a]!));

    if (maxLevelDiff != null && maxLevelDiff! > 0) {
      return _splitByThreshold(nodes, weights, maxLevelDiff!);
    }

    List<double> diffs = [];
    for (int i = 0; i < nodes.length - 1; i++) {
      double diff = (weights[nodes[i]]! - weights[nodes[i + 1]]!).abs();
      diffs.add(diff);
    }

    if (diffs.every((d) => d.equal(0, 1e-9))) return [nodes];

    double avgDiff = diffs.reduce((a, b) => a + b) / diffs.length;
    double threshold = avgDiff * 1.5;
    if (threshold == 0) threshold = 0.001;

    return _splitByThreshold(nodes, weights, threshold);
  }

  List<List<Vertex<V>>> _splitByThreshold(
    List<Vertex<V>> sortedNodes,
    Map<Vertex<V>, double> weights,
    double threshold,
  ) {
    List<List<Vertex<V>>> levels = [];
    List<Vertex<V>> currentLevel = [sortedNodes.first];
    levels.add(currentLevel);

    double currentMax = weights[sortedNodes.first]!;

    for (int i = 1; i < sortedNodes.length; i++) {
      final node = sortedNodes[i];
      final w = weights[node]!;
      if ((currentMax - w).abs() > threshold) {
        currentLevel = [node];
        levels.add(currentLevel);
        currentMax = w;
      } else {
        currentLevel.add(node);
      }
    }
    return levels;
  }

  /// 二分查找求解最小半径 R（复用预计算弦长数组，消除 20+ 轮重复查表与回调）
  /// 约束条件: sum(2 * asin((r_i + r_j + s) / 2R)) <= abs(sweepAngle)
  double _solveMinRadius(Float64List chords) {
    double maxChord = 0;
    for (int i = 0; i < chords.length; i++) {
      if (chords[i] > maxChord) maxChord = chords[i];
    }

    double low = maxChord / 2 + 0.1;
    double high = low * 1000;
    double targetAngle = sweepAngle.radians.abs();

    while (_calculateTotalAngle(chords, high) > targetAngle) {
      low = high;
      high *= 2;
      if (high > 1000000) break;
    }

    for (int i = 0; i < 20; i++) {
      double mid = (low + high) * 0.5;
      double angle = _calculateTotalAngle(chords, mid);
      if (angle > targetAngle) {
        low = mid;
      } else {
        high = mid;
      }
    }

    return high;
  }

  /// 给定半径 R，计算所有节点需要的总角度
  double _calculateTotalAngle(Float64List chords, double r) {
    double totalAngle = 0;
    final inv2R = 0.5 / r;
    for (int i = 0; i < chords.length; i++) {
      double ratio = chords[i] * inv2R;
      if (ratio > 1.0) {
        ratio = 1.0;
      } else if (ratio < -1.0) {
        ratio = -1.0;
      }
      totalAngle += 2 * m.asin(ratio);
    }
    return totalAngle;
  }

  void _placeNodesOnRing(
    List<Rect2LayoutAttr> attrs,
    Float64List chords,
    double r,
    Offset center,
  ) {
    final requiredAngle = _calculateTotalAngle(chords, r);
    final availableAngle = sweepAngle.radians.abs();

    double ratio = 1.0;
    if (requiredAngle > 0 && availableAngle > requiredAngle) {
      ratio = availableAngle / requiredAngle;
    }

    final direction = sweepAngle.radians >= 0 ? 1.0 : -1.0;
    final angleScale = 2.0 * ratio * direction;
    final inv2R = 0.5 / r;
    double currentAngle = startAngle.radians;
    final count = attrs.length;
    final chordCount = chords.length;
    final cx = center.dx;
    final cy = center.dy;

    for (int i = 0; i < count; i++) {
      final attr = attrs[i];
      attr.x = cx + r * m.cos(currentAngle);
      attr.y = cy + r * m.sin(currentAngle);

      if (i >= chordCount) break;

      double ratioVal = chords[i] * inv2R;
      if (ratioVal > 1.0) {
        ratioVal = 1.0;
      } else if (ratioVal < -1.0) {
        ratioVal = -1.0;
      }
      currentAngle += m.asin(ratioVal) * angleScale;
    }
  }
}
