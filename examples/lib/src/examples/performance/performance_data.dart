import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 面向合批快路径的离散不透明色板（8 色）
const List<Color> perfSolidPalette = [
  Color(0xFF1D4ED8),
  Color(0xFF0EA5E9),
  Color(0xFF10B981),
  Color(0xFF84CC16),
  Color(0xFFF59E0B),
  Color(0xFFEF4444),
  Color(0xFFEC4899),
  Color(0xFF8B5CF6),
];

/// 热力矩阵专用 10 阶不透明色带
const List<Color> perfHeatPalette = [
  Color(0xFF0F172A),
  Color(0xFF1E3A8A),
  Color(0xFF1D4ED8),
  Color(0xFF0284C7),
  Color(0xFF0D9488),
  Color(0xFF16A34A),
  Color(0xFF84CC16),
  Color(0xFFEAB308),
  Color(0xFFF97316),
  Color(0xFFDC2626),
];

final class SpatialDatum {
  final int id;
  final double x;
  final double y;
  final int colorIdx;
  final double value;

  const SpatialDatum({required this.id, required this.x, required this.y, required this.colorIdx, required this.value});

  String get idKey => 'p$id';
}

final class GridCellDatum {
  final int id;
  final int col;
  final int row;
  final int colorIdx;
  final double value;

  const GridCellDatum({
    required this.id,
    required this.col,
    required this.row,
    required this.colorIdx,
    required this.value,
  });

  String get idKey => 'c$id';
}

final class PerfTreeItem {
  final String id;
  final String name;
  final int depth;
  final int colorIdx;
  final double value;

  const PerfTreeItem({
    required this.id,
    required this.name,
    required this.depth,
    required this.colorIdx,
    required this.value,
  });
}

final class PerfGraphNode {
  final String id;
  final int group;
  final String label;

  const PerfGraphNode({required this.id, required this.group, required this.label});
}

final class SeriesPointDatum {
  final int x;
  final double y;

  const SeriesPointDatum(this.x, this.y);
}

/// 生成多簇星云分布散点。
/// [sortByColor] 为 true 时按色板索引连续排列，最大化 PrimitiveBatchPainter 的 2048/批合批长度。
List<SpatialDatum> generateSpatialPoints(
  int count, {
  required bool sortByColor,
  int colorCount = 8,
  bool uniform = false,
}) {
  final rng = math.Random(20261209);
  final clusterCount = perfSolidPalette.length;
  final centers = <(double, double)>[(18, 22), (38, 74), (52, 46), (74, 24), (82, 72), (28, 52), (64, 62), (46, 18)];

  final list = List<SpatialDatum>.generate(count, (i) {
    final color = i % colorCount;
    if (uniform) {
      return SpatialDatum(
        id: i,
        x: rng.nextDouble() * 99 + 0.5,
        y: rng.nextDouble() * 99 + 0.5,
        colorIdx: color,
        value: rng.nextDouble() * 100,
      );
    }
    final (cx, cy) = centers[i % clusterCount];
    // Box-Muller 近似高斯分布，形成自然密集星云
    final u1 = math.max(1e-6, rng.nextDouble());
    final u2 = rng.nextDouble();
    final radius = math.sqrt(-2.0 * math.log(u1)) * 7.8;
    final theta = 2.0 * math.pi * u2;
    final swirl = 0.28 * radius;
    final x = (cx + radius * math.cos(theta + swirl)).clamp(0.5, 99.5);
    final y = (cy + radius * math.sin(theta + swirl)).clamp(0.5, 99.5);
    final val = (100.0 - radius * 3.0).clamp(1.0, 100.0);
    return SpatialDatum(id: i, x: x, y: y, colorIdx: color, value: val);
  }, growable: false);

  if (sortByColor) {
    list.sort((a, b) => a.colorIdx != b.colorIdx ? a.colorIdx.compareTo(b.colorIdx) : a.id.compareTo(b.id));
  }
  return list;
}

/// 生成二维波形热力矩阵。
/// [sortByColor] 为 true 时按色带索引排序（适合静态矩阵合批）；
/// 实时流场景保持行列顺序以保证 rangePatch 局部索引稳定。
List<GridCellDatum> generateGridCells(int cols, int rows, {required bool sortByColor, int colorCount = 10}) {
  final total = cols * rows;
  final invCols = 1.0 / math.max(1, cols);
  final invRows = 1.0 / math.max(1, rows);

  final list = List<GridCellDatum>.generate(total, (i) {
    final row = i ~/ cols;
    final col = i % cols;
    final nx = col * invCols;
    final ny = row * invRows;
    final wave =
        0.5 +
        0.26 * math.sin(nx * math.pi * 6.0) * math.cos(ny * math.pi * 5.0) +
        0.16 * math.sin((nx + ny) * math.pi * 8.0) +
        0.08 * math.cos((nx - ny) * math.pi * 12.0);
    final value = (wave * 100.0).clamp(0.0, 99.99);
    final colorIdx = (value * colorCount / 100).floor();
    return GridCellDatum(id: i, col: col, row: row, colorIdx: colorIdx, value: value);
  }, growable: false);

  if (sortByColor) {
    list.sort((a, b) => a.colorIdx != b.colorIdx ? a.colorIdx.compareTo(b.colorIdx) : a.id.compareTo(b.id));
  }
  return list;
}

/// 生成确定性多分支大规模树，用于 TreeMark 世界瓦片 + LOD 与 TreeMap 压测
Tree<PerfTreeItem> generateHierarchyTree(int targetCount, {int branchFactor = 0}) {
  final rng = math.Random(42079);
  final tree = Tree<PerfTreeItem>();
  final root = PerfTreeItem(id: 'n0', name: 'Root', depth: 0, colorIdx: 0, value: 0);
  tree.add(null, root);

  final queue = <PerfTreeItem>[root];
  var qHead = 0;
  var created = 1;
  final paletteLen = perfSolidPalette.length;

  while (created < targetCount && qHead < queue.length) {
    final parent = queue[qHead++];
    final nextDepth = parent.depth + 1;
    final childCount = branchFactor > 0
        ? branchFactor
        : switch (parent.depth) {
            0 => 6,
            1 => 5,
            2 => 4,
            _ => 3 + rng.nextInt(3),
          };
    for (var i = 0; i < childCount && created < targetCount; i++) {
      final id = 'n$created';
      final colorIdx = parent.depth == 0 ? (i % paletteLen) : parent.colorIdx;
      final weight = 10.0 + rng.nextDouble() * 90.0;
      final item = PerfTreeItem(
        id: id,
        name: 'D$nextDepth-$created',
        depth: nextDepth,
        colorIdx: colorIdx,
        value: weight,
      );
      tree.add(parent, item);
      queue.add(item);
      created++;
    }
  }
  return tree;
}

/// 生成社区簇状图网络（小世界拓扑），兼顾静态网格与动态力导向视觉表现
Graph<PerfGraphNode, double> generatePerfGraph(int nodeCount, int avgDegree) {
  final rng = math.Random(90013);
  final graph = Graph<PerfGraphNode, double>(directed: false, allowMultiEdge: false, allowSelfLoop: false);
  final groupCount = perfSolidPalette.length;

  final nodes = List<PerfGraphNode>.generate(nodeCount, (i) {
    final group = i * groupCount ~/ nodeCount;
    return PerfGraphNode(id: 'v$i', group: group, label: 'N$i');
  }, growable: false);

  for (final node in nodes) {
    graph.addVertex(node.id, value: node);
  }

  final groupSize = math.max(2, nodeCount ~/ groupCount);
  final targetEdges = (nodeCount * math.min(avgDegree, nodeCount - 1)) ~/ 2;
  final seenEdges = <int>{};
  var edgeId = 0;

  void tryAddEdge(int a, int b) {
    if (a == b) return;
    final u = a < b ? a : b;
    final v = a < b ? b : a;
    final key = u * nodeCount + v;
    if (!seenEdges.add(key)) return;
    graph.addEdge(id: 'e${edgeId++}', fromVid: 'v$u', toVid: 'v$v', weight: 1.0);
  }

  // 优先建立局部骨干链。
  for (var i = 1; i < nodeCount && edgeId < targetEdges; i++) {
    final parent = i - 1 - (rng.nextInt(math.min(3, i)));
    tryAddEdge(parent, i);
  }

  // 再补充簇内稠密边 + 少量跨簇桥边
  var attempts = 0;
  final maxAttempts = targetEdges * 4;
  while (edgeId < targetEdges && attempts < maxAttempts) {
    attempts++;
    final a = rng.nextInt(nodeCount);
    final int b;
    if (rng.nextDouble() < 0.86) {
      final base = (a ~/ groupSize) * groupSize;
      final end = math.min(nodeCount, base + groupSize);
      b = base + rng.nextInt(math.max(1, end - base));
    } else {
      b = rng.nextInt(nodeCount);
    }
    tryAddEdge(a, b);
  }

  return graph;
}

/// 顶层函数，可交给 Flutter compute 在原生平台后台生成数据。
List<SeriesPointDatum> generateSeriesPoints(int count) {
  final rng = math.Random(20260601);
  final result = List<SeriesPointDatum>.filled(count, const SeriesPointDatum(0, 0), growable: false);
  var level = 100.0;
  final inv = 1.0 / math.max(1, count);
  for (var i = 0; i < count; i++) {
    final t = i * inv;
    level += (rng.nextDouble() - 0.5) * 0.45;
    level = level.clamp(40.0, 160.0);
    // 叠加周期波与偶发尖峰，直观检验 LTTB 保留极值特征的效果
    final seasonal = 18.0 * math.sin(t * math.pi * 24.0) + 7.5 * math.cos(t * math.pi * 110.0);
    final spike = (i % 7919 == 0) ? (rng.nextBool() ? 38.0 : -34.0) : 0.0;
    result[i] = SeriesPointDatum(i, level + seasonal + spike);
  }
  return result;
}
