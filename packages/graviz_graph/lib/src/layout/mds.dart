import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import 'graph_distances.dart';

/// 多维缩放 (MDS)，参照 https://github.com/antvis/layout/tree/v5/src/algorithm/mds
///
/// 默认忽略边的权重和方向，按最短路径的边数计算距离。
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

  /// 每一跳对应的理想长度，单位为逻辑像素。
  final double linkDistance;

  /// 按节点最长边的一半加上 [nodeSpaceFun] 指定的留白（默认 2）分散重叠节点。
  /// 这可能改变局部边长，关闭后保留原始 MDS 坐标。
  final bool preventOverlap;

  GraphMDSLayout({
    this.center = const [Num.percent(0.5), Num.percent(0.5)],
    this.distanceFun,
    this.linkDistance = 50,
    this.preventOverlap = true,
    super.nodeSpaceFun,
    super.nodeSizeFun,
  });

  @override
  Future<void> onLayout(
    CoreMarkView view,
    GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> layout,
    _,
  ) async {
    // 等待前一轮结束，每个请求保留自己的视图、运行时和完成时机
    final version = _layoutVersion;
    final previous = _pendingLayout;
    final completion = Completer<void>();
    _pendingLayout = completion.future;
    try {
      // 同一轮同步触发多次布局时，在读取节点属性前给旧任务一次取消机会。
      await previous;
      if (version != _layoutVersion || view.isDisposed) return;
      final graph = layout.data;
      final nodes = layout.vertexNodeMap.keys.toList(growable: false);

      if (nodes.isEmpty) return;

      final layoutCenter = Offset(
        center[0].resolve(view.width),
        center[1].resolve(view.height),
      );

      if (nodes.length == 1) {
        final lr = layout[nodes.first];
        lr.x = layoutCenter.dx;
        lr.y = layoutCenter.dy;
        return;
      }

      if (nodes.length > _maxNodesForMds) {
        _layoutOnCircle(
          nodes,
          layout,
          layoutCenter,
          min(view.width, view.height) * 0.4,
        );
        return;
      }

      final n = nodes.length;
      final distance = distanceFun;
      Float64List? distances;
      if (distance != null) {
        distances = Float64List(n * n);
        for (var i = 0; i < n; i++) {
          for (var j = 0; j < n; j++) {
            distances[i * n + j] = distance(nodes[i], nodes[j]);
          }
        }
      }
      final radii = preventOverlap ? Float64List(n) : null;
      if (radii != null) {
        for (var i = 0; i < n; i++) {
          final node = nodes[i];
          radii[i] = max(0.0, layout[node].maxSide / 2 + getNodeSpace(node, 2));
        }
      }

      // 只传递数值数据，最短路、降维和防重叠均在同一个 isolate 中完成。
      final request = (
        n: n,
        adjacency: distances == null
            ? buildUndirectedAdjacency(graph, nodes)
            : null,
        distances: distances,
        scale: linkDistance.isFinite && linkDistance > 0 ? linkDistance : 50.0,
        radii: radii,
        bounds: Rect.fromLTWH(
          -layoutCenter.dx,
          -layoutCenter.dy,
          view.width,
          view.height,
        ),
      );
      final computedPositions = kIsWeb
          ? _computeMDS(request)
          : await compute(_computeMDS, request);
      if (version != _layoutVersion || view.isDisposed) return;

      for (var i = 0; i < nodes.length; i++) {
        final p = computedPositions[i];
        layout[nodes[i]]
          ..x = p.dx + layoutCenter.dx
          ..y = p.dy + layoutCenter.dy;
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

  /// 直接投影距离矩阵，返回以原点为中心的坐标，不修改输入矩阵。
  /// [dimension] 为 1 时只保留第一主轴，二维坐标最多返回两条主轴。
  List<Offset2> runMDS(
    List<List<double>> distanceList, [
    int dimension = 2,
    double distanceScale = 1,
  ]) {
    final n = distanceList.length;
    if (n == 0) return [];
    if (dimension < 1) throw RangeError.range(dimension, 1, null, 'dimension');
    if (distanceList.any((row) => row.length != n)) {
      throw ArgumentError('MDS distance matrix must be square');
    }
    final flat = Float64List(n * n);
    for (var i = 0; i < n; i++) {
      flat.setRange(i * n, (i + 1) * n, distanceList[i]);
    }
    return _runMDSFlat(flat, n, dimension, distanceScale);
  }
}

// 等价顶点可能投影到同一点。沿两点连线对称移动，保持投影的重心不变。
void _separateNodes(List<Offset2> points, Float64List radii, Rect bounds) {
  final n = points.length;
  final order = List<int>.generate(n, (i) => i);
  final maxRadius = radii.reduce(max);
  // 空间不足或指定中心靠近边缘时优先保证间距，允许布局超出视图。
  final constrain =
      bounds.isFinite &&
      bounds.deflate(maxRadius).contains(Offset.zero) &&
      4 * _dot(radii, radii) <= bounds.width * bounds.height;
  for (var pass = 0; pass < 40; pass++) {
    order.sort((i, j) => points[i].dx.compareTo(points[j].dx));
    var moved = false;
    for (var k = 0; k < n; k++) {
      final i = order[k];
      final a = points[i];
      for (var h = k + 1; h < n; h++) {
        final j = order[h];
        final b = points[j];
        final dx = b.dx - a.dx;
        if (dx > radii[i] + maxRadius) break;
        final minDistance = radii[i] + radii[j];
        final dy = b.dy - a.dy;
        final d2 = dx * dx + dy * dy;
        if (d2 >= minDistance * minDistance) continue;
        final d = sqrt(d2);
        final shift = (minDistance - d) * 0.55;
        if (shift < 1e-5) continue;
        final double sx, sy;
        if (d < 1e-6) {
          final angle = (i * n + j) * pi * (3 - sqrt(5));
          sx = cos(angle) * shift;
          sy = sin(angle) * shift;
        } else {
          sx = dx / d * shift;
          sy = dy / d * shift;
        }
        a.dx -= sx;
        a.dy -= sy;
        b.dx += sx;
        b.dy += sy;
        moved = true;
      }
    }
    if (!moved) break;
    if (constrain) {
      // 在分散过程中限制靠近画布边缘的节点，并消除由此造成的整体偏移。
      double sumX = 0;
      double sumY = 0;
      for (var i = 0; i < n; i++) {
        final p = points[i];
        final r = radii[i];
        p.dx = p.dx.clamp(bounds.left + r, bounds.right - r);
        p.dy = p.dy.clamp(bounds.top + r, bounds.bottom - r);
        sumX += p.dx;
        sumY += p.dy;
      }
      for (final p in points) {
        p.dx -= sumX / n;
        p.dy -= sumY / n;
      }
    }
  }
}

List<Offset2> _runMDSFlat(
  Float64List b,
  int n,
  int dimension,
  double distanceScale,
) {
  if (n < 2) return List.generate(n, (_) => Offset2(0, 0));

  // 不可达距离使用图中最大的有限距离。没有任何路径时以一跳为单位。
  // 先归一化再平方，避免很大或很小的距离改变分解的数值精度。
  double unit = 0;
  for (final d in b) {
    if (d.isFinite && d.abs() > unit) unit = d.abs();
  }
  if (unit == 0) unit = 1;
  final rowMeans = Float64List(n);
  final colMeans = Float64List(n);
  double total = 0;
  for (var i = 0; i < n; i++) {
    double sum = 0;
    for (var j = 0; j < n; j++) {
      final k = i * n + j;
      final d = b[k].isFinite ? b[k] / unit : 1.0;
      final value = -0.5 * d * d;
      b[k] = value;
      sum += value;
      colMeans[j] += value;
    }
    rowMeans[i] = sum / n;
    total += sum;
  }

  // B = -1/2 J D² J，直接复用距离矩阵的空间。
  final mean = total / (n * n);
  for (var j = 0; j < n; j++) {
    colMeans[j] /= n;
  }
  for (var i = 0; i < n; i++) {
    for (var j = 0; j < n; j++) {
      b[i * n + j] += mean - (rowMeans[i] + colMeans[j]);
    }
  }

  return _projectSvd(b, n, dimension, unit * distanceScale);
}

// 只求 B 的前两个左奇异向量。图距离不一定是欧氏距离，B 可能有负特征值，
// 直接截掉负特征值会丢失重要的投影方向。块迭代还可保留重奇异值的两个正交方向。
List<Offset2> _projectSvd(Float64List b, int n, int dimension, double scale) {
  final random = Random(42);
  var x = Float64List(n);
  var y = Float64List(n);
  for (var i = 0; i < n; i++) {
    x[i] = random.nextDouble() - 0.5;
    y[i] = random.nextDouble() - 0.5;
  }

  final u = Float64List(n);
  final v = Float64List(n);
  var nextX = Float64List(n);
  var nextY = Float64List(n);
  // 交替乘以 Bᵀ 和 B。每次乘法后都正交化，避免较小的奇异值平方后被舍入。
  for (var iter = 0; iter < 64; iter++) {
    _transposeMultiply(b, x, y, u, v);
    _orthonormalize(u, v);
    for (var i = 0; i < n; i++) {
      double a = 0;
      double c = 0;
      final offset = i * n;
      for (var j = 0; j < n; j++) {
        final value = b[offset + j];
        a += value * u[j];
        c += value * v[j];
      }
      nextX[i] = a;
      nextY[i] = c;
    }

    final rank = _orthonormalize(nextX, nextY);
    if (rank == 0) return List.generate(n, (_) => Offset2(0, 0));

    // 两个方向接近等长时，子空间比单独的向量更早稳定。
    final xx = _dot(x, nextX);
    final xy = _dot(x, nextY);
    final yx = _dot(y, nextX);
    final yy = _dot(y, nextY);
    final change = rank - (xx * xx + xy * xy + yx * yx + yy * yy);
    (x, nextX) = (nextX, x);
    (y, nextY) = (nextY, y);
    if (iter > 0 && change < 1e-13) break;
  }

  // 在这个二维子空间中对角化 QᵀBBᵀQ，得到 U 和奇异值的平方。
  _transposeMultiply(b, x, y, u, v);
  final a = _dot(u, u);
  final c = _dot(v, v);
  final cross = _dot(u, v);
  final angle = 0.5 * atan2(2 * cross, a - c);
  final co = cos(angle);
  final si = sin(angle);
  // 直接求旋转后两列的范数，避免用两个相近的大数相减得到第二个奇异值。
  double normX = 0;
  double normY = 0;
  for (var i = 0; i < n; i++) {
    final rx = co * u[i] + si * v[i];
    final ry = co * v[i] - si * u[i];
    normX += rx * rx;
    normY += ry * ry;
  }
  final sx = sqrt(sqrt(normX)) * scale;
  final sy = dimension == 1 ? 0.0 : sqrt(sqrt(normY)) * scale;
  return List.generate(
    n,
    (i) => Offset2((co * x[i] + si * y[i]) * sx, (co * y[i] - si * x[i]) * sy),
    growable: false,
  );
}

// 原地正交归一化两列，返回有效维度。秩为 1 时第二列保持为零。
int _orthonormalize(Float64List x, Float64List y) {
  final normX = sqrt(_dot(x, x));
  if (normX == 0) return 0;
  for (var i = 0; i < x.length; i++) {
    x[i] /= normX;
  }
  final projection = _dot(x, y);
  for (var i = 0; i < x.length; i++) {
    y[i] -= projection * x[i];
  }
  final normY = sqrt(_dot(y, y));
  if (normY <= normX * 1e-13) {
    y.fillRange(0, y.length, 0);
    return 1;
  }
  for (var i = 0; i < x.length; i++) {
    y[i] /= normY;
  }
  return 2;
}

double _dot(Float64List a, Float64List b) {
  double sum = 0;
  for (var i = 0; i < a.length; i++) {
    sum += a[i] * b[i];
  }
  return sum;
}

void _transposeMultiply(
  Float64List b,
  Float64List x,
  Float64List y,
  Float64List u,
  Float64List v,
) {
  final n = x.length;
  u.fillRange(0, n, 0);
  v.fillRange(0, n, 0);
  for (var i = 0; i < n; i++) {
    final offset = i * n;
    final xi = x[i];
    final yi = y[i];
    for (var j = 0; j < n; j++) {
      final value = b[offset + j];
      u[j] += value * xi;
      v[j] += value * yi;
    }
  }
}

typedef _MDSRequest = ({
  int n,
  List<Int32List>? adjacency,
  Float64List? distances,
  double scale,
  Float64List? radii,
  Rect bounds,
});

List<Offset2> _computeMDS(_MDSRequest request) {
  final distances = request.distances ?? allPairsHops(request.adjacency!);
  final points = _runMDSFlat(distances, request.n, 2, request.scale);
  final radii = request.radii;
  if (radii != null) _separateNodes(points, radii, request.bounds);
  return points;
}
