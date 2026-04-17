import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'package:graviz/graviz.dart' hide AxisDim;
import 'package:graviz_graph/graviz_graph.dart';

/// 多维缩放 (MDS) 布局算法
class GraphMDSLayout<V, E> extends RectStaticGraphLayout<V, E> {
  /// MDS 需要 n×n 距离矩阵，节点过多时内存与 isolate 传输成本不可接受
  static const int _maxNodesForMds = 2000;

  int _layoutVersion = 0;
  Future<void>? _pendingLayout;

  @override
  void stopLayout() {
    _layoutVersion++;
  }

  final List<Num> center;

  /// 自定义节点间距离函数，如果不传则默认使用无权图的最短路径
  final Fun3<Vertex<V>, Vertex<V>, double>? distanceFun;

  /// 理想的边长距离缩放系数
  final double linkDistance;

  GraphMDSLayout({
    this.center = const [Num.percent(0.5), Num.percent(0.5)],
    this.distanceFun,
    this.linkDistance = 10.0,
    super.nodeSizeFun,
  });

  @override
  Future<void> onLayout(CoreMarkView view, GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> layout, _) async {
    // 等待前一轮结束，每个请求保留自己的视图、运行时和完成时机
    final version = _layoutVersion;
    final previous = _pendingLayout;
    final completion = Completer<void>();
    _pendingLayout = completion.future;
    try {
      if (previous != null) await previous;
      if (version != _layoutVersion || view.isDisposed) return;
      final graph = layout.data;
      final nodes = layout.vertexList;

      if (nodes.isEmpty) return;

      final layoutCenter = Offset(center[0].resolve(view.width), center[1].resolve(view.height));

      if (nodes.length == 1) {
        final lr = layout[nodes.first];
        lr.x = layoutCenter.dx;
        lr.y = layoutCenter.dy;
        return;
      }

      if (nodes.length > _maxNodesForMds) {
        _layoutOnCircle(nodes, layout, layoutCenter, min(view.width, view.height) * 0.4);
        return;
      }

      final scale = linkDistance <= 0 ? 50.0 : linkDistance;
      final List<Offset2> computedPositions;
      if (distanceFun != null) {
        final n = nodes.length;
        final flat = Float64List(n * n);
        for (var i = 0; i < n; i++) {
          final rowOff = i * n;
          final c = nodes[i];
          for (var j = 0; j < n; j++) {
            flat[rowOff + j] = distanceFun!.call(c, nodes[j]);
          }
        }
        _handleInfinityFlat(flat);
        final request = (distances: flat, n: n, scale: scale);
        computedPositions = kIsWeb ? _computeMDSFlat(request) : await compute(_computeMDSFlat, request);
      } else {
        // 主线程仅构建 O(N + E) 紧凑邻接表，全源 BFS 与矩阵分解全部移入 Isolate
        final adjacency = _buildAdjacency(graph, nodes);
        final request = (nodeCount: nodes.length, adjacency: adjacency, scale: scale);
        computedPositions = kIsWeb
            ? _computeMDSFromAdjacency(request)
            : await compute(_computeMDSFromAdjacency, request);
      }
      if (version != _layoutVersion || view.isDisposed) return;

      for (int i = 0; i < nodes.length; i++) {
        var node = nodes[i];
        var lr = layout[node];

        if (i < computedPositions.length) {
          var p = computedPositions[i];
          lr.x = p.dx + layoutCenter.dx;
          lr.y = p.dy + layoutCenter.dy;
        } else {
          lr.x = layoutCenter.dx;
          lr.y = layoutCenter.dy;
        }
      }
    } finally {
      if (identical(_pendingLayout, completion.future)) {
        _pendingLayout = null;
      }
      completion.complete();
    }
  }

  ///节点过多时的确定性回退布局，避免构造超大距离矩阵
  void _layoutOnCircle(
    List<Vertex<V>> nodes,
    GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> layout,
    Offset center,
    double radius,
  ) {
    final step = 2 * pi / nodes.length;
    for (var i = 0; i < nodes.length; i++) {
      final angle = i * step;
      final lr = layout[nodes[i]];
      lr.x = center.dx + cos(angle) * radius;
      lr.y = center.dy + sin(angle) * radius;
    }
  }

  List<Offset2> runMDS(List<List<double>> distanceList, [int dimension = 2, double distanceScale = 1]) {
    final n = distanceList.length;
    if (n == 0) return [];
    final flat = Float64List(n * n);
    for (var i = 0; i < n; i++) {
      final row = distanceList[i];
      final rowOff = i * n;
      for (var j = 0; j < n; j++) {
        flat[rowOff + j] = row[j];
      }
    }
    return _runMDSFlat(flat, n, dimension, distanceScale);
  }
}

List<Offset2> _runMDSFlat(Float64List b, int n, int dimension, double distanceScale) {
  try {
    if (n == 0) return [];
    final rowMeans = Float64List(n);
    final colMeans = Float64List(n);
    double totalMean = 0;

    // 1. 原地平方缩放并同步累加行列均值（避免额外分配 d2 与 bData 矩阵）
    for (var i = 0; i < n; i++) {
      final rowOff = i * n;
      double rSum = 0;
      for (var j = 0; j < n; j++) {
        final d = b[rowOff + j] * distanceScale;
        final d2 = d * d;
        b[rowOff + j] = d2;
        rSum += d2;
        colMeans[j] += d2;
      }
      rowMeans[i] = rSum;
      totalMean += rSum;
    }

    final invN = 1.0 / n;
    for (var i = 0; i < n; i++) {
      rowMeans[i] *= invN;
      colMeans[i] *= invN;
    }
    totalMean *= invN * invN;

    // 2. 原地双中心化构造 Gram 矩阵 B
    for (var i = 0; i < n; i++) {
      final rowOff = i * n;
      final rm = rowMeans[i] - totalMean;
      for (var j = 0; j < n; j++) {
        b[rowOff + j] = -0.5 * (b[rowOff + j] - rm - colMeans[j]);
      }
    }

    // 3. 扁平 Float64List 幂迭代提取前 dimension 个主特征对
    final eigenValues = Float64List(dimension);
    final eigenVectors = List<Float64List>.generate(dimension, (_) => Float64List(n), growable: false);
    final rand = Random(42);
    var v = Float64List(n);
    var nextV = Float64List(n);

    for (var comp = 0; comp < dimension; comp++) {
      double initNormSq = 0;
      for (var j = 0; j < n; j++) {
        final r = rand.nextDouble() * 2.0 - 1.0;
        v[j] = r;
        initNormSq += r * r;
      }
      final initInv = initNormSq > 0 ? 1.0 / sqrt(initNormSq) : 1.0;
      for (var j = 0; j < n; j++) {
        v[j] *= initInv;
      }

      double eigenvalue = 0;
      for (var iter = 0; iter < 100; iter++) {
        double normSq = 0;
        double rayleigh = 0;
        for (var i = 0; i < n; i++) {
          final rowOff = i * n;
          double sum = 0;
          for (var j = 0; j < n; j++) {
            sum += b[rowOff + j] * v[j];
          }
          nextV[i] = sum;
          normSq += sum * sum;
          rayleigh += sum * v[i];
        }
        final norm = sqrt(normSq);
        if (norm < 1e-9) {
          eigenvalue = 0;
          break;
        }
        final invNorm = 1.0 / norm;
        double diffMinusSq = 0;
        double diffPlusSq = 0;
        for (var j = 0; j < n; j++) {
          final nv = nextV[j] * invNorm;
          nextV[j] = nv;
          final ov = v[j];
          final dm = nv - ov;
          final dp = nv + ov;
          diffMinusSq += dm * dm;
          diffPlusSq += dp * dp;
        }
        final tmp = v;
        v = nextV;
        nextV = tmp;
        eigenvalue = rayleigh;
        if (diffMinusSq < 1e-12 || diffPlusSq < 1e-12) {
          break;
        }
      }

      eigenValues[comp] = eigenvalue;
      eigenVectors[comp].setAll(0, v);

      // 仅对非最后一个特征向量执行矩阵消元
      if (comp + 1 < dimension && eigenvalue != 0) {
        for (var row = 0; row < n; row++) {
          final factor = eigenvalue * v[row];
          if (factor == 0) continue;
          final rowOff = row * n;
          for (var col = 0; col < n; col++) {
            b[rowOff + col] -= factor * v[col];
          }
        }
      }
    }

    final lambda1 = eigenValues[0];
    final v1 = eigenVectors[0];
    final scale1 = lambda1 > 0 ? sqrt(lambda1) : 0.0;

    final lambda2 = dimension > 1 ? eigenValues[1] : 0.0;
    final v2 = dimension > 1 ? eigenVectors[1] : null;
    final scale2 = lambda2 > 0 ? sqrt(lambda2) : 0.0;

    return List<Offset2>.generate(
      n,
      (i) => Offset2(v1[i] * scale1, v2 != null ? v2[i] * scale2 : 0.0),
      growable: false,
    );
  } catch (e) {
    final random = Random();
    final range = distanceScale > 0 ? distanceScale : 100.0;
    return List<Offset2>.generate(
      n,
      (_) => Offset2((random.nextDouble() - 0.5) * range, (random.nextDouble() - 0.5) * range),
      growable: false,
    );
  }
}

void _handleInfinityFlat(Float64List distances) {
  double maxFiniteDistance = 0;
  bool hasInfinity = false;
  final len = distances.length;
  for (var i = 0; i < len; i++) {
    final value = distances[i];
    if (value.isInfinite) {
      hasInfinity = true;
    } else if (value > maxFiniteDistance) {
      maxFiniteDistance = value;
    }
  }
  if (!hasInfinity) return;
  if (maxFiniteDistance == 0) maxFiniteDistance = 1.0;
  final replaceValue = maxFiniteDistance * 2.5;
  for (var i = 0; i < len; i++) {
    if (distances[i].isInfinite) {
      distances[i] = replaceValue;
    }
  }
}

List<Int32List> _buildAdjacency<V, E>(Graph<V, E> graph, List<Vertex<V>> nodes) {
  final n = nodes.length;
  final indices = {for (var i = 0; i < n; i++) nodes[i].id: i};
  final adj = List<List<int>>.generate(n, (_) => <int>[], growable: false);
  for (final edge in graph.edgeIterator) {
    final from = indices[edge.from];
    final to = indices[edge.to];
    if (from == null || to == null) continue;
    adj[from].add(to);
    if (!graph.directed) adj[to].add(from);
  }
  return List<Int32List>.generate(n, (i) => Int32List.fromList(adj[i]), growable: false);
}

List<Offset2> _computeMDSFlat(({Float64List distances, int n, double scale}) request) =>
    _runMDSFlat(request.distances, request.n, 2, request.scale);

List<Offset2> _computeMDSFromAdjacency(({int nodeCount, List<Int32List> adjacency, double scale}) request) {
  final n = request.nodeCount;
  final adjacency = request.adjacency;
  final flat = Float64List(n * n)..fillRange(0, n * n, double.infinity);
  final queue = Int32List(n);

  for (var source = 0; source < n; source++) {
    final rowOff = source * n;
    flat[rowOff + source] = 0.0;
    queue[0] = source;
    var head = 0;
    var tail = 1;
    while (head < tail) {
      final current = queue[head++];
      final nextDist = flat[rowOff + current] + 1.0;
      final neighbors = adjacency[current];
      for (var k = 0; k < neighbors.length; k++) {
        final next = neighbors[k];
        if (flat[rowOff + next].isFinite) continue;
        flat[rowOff + next] = nextDist;
        queue[tail++] = next;
      }
    }
  }

  _handleInfinityFlat(flat);
  return _runMDSFlat(flat, n, 2, request.scale);
}
