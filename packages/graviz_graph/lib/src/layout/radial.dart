import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';

import '../core/dynamic_layout.dart';
import '../core/runtime.dart';
import 'graph_distances.dart';
import 'mds.dart';

/// 径向布局，参照 https://github.com/antvis/layout/tree/v5/src/algorithm/radial
///
/// 把可见子图看作无向、无权图。先用 MDS 初始化，再逐步从最短路距离约束
/// 过渡到半径约束。与焦点不连通的分量从主分量外一圈开始分层。
/// 超过 1000 个可见节点时跳过稠密矩阵计算，按相同的层次在各环上均匀排布。
class GRadialLayout<V, E> extends RectDynamicGraphLayout<GRadialData<V>, V, E> {
  final List<Num> center;

  /// 可传顶点或顶点 ID。未指定、找不到或已过滤时选择第一个可见节点。
  final Vertex<V>? focusNode;

  /// 计算节点对理想距离的基础边长。
  final double linkDistance;

  /// 相邻圆环的半径差，不指定时根据中心到画布边界的距离自动计算。
  final double? radiusGap;
  double? get unitRadius => radiusGap;

  /// 默认开启同圈防重叠。严格径向模式下空间不足时会缩小未指定尺寸的节点，
  /// 显式设置的节点尺寸始终保留。
  final bool preventOverlap;
  final int maxPreventOverlapIteration;

  /// 为 true 时，同层节点只能沿圆环移动。空间不足时优先保持半径。
  final bool strictRadial;

  /// 同层排序依据。支持 'data'、Map 数据字段名或返回数字或字符串的顶点回调。
  /// 也可使用 [sort] 提供每个顶点的排序值。
  final Object? sortBy;
  final double sortStrength;

  /// 兼容原有参数，分别调整防重叠斥力与迭代过程中的径向约束。
  final double repulsionStrength;
  final double gravityStrength;

  /// 节点间额外间隔。未指定时使用 [nodeSpaceFun]。
  final double Function(Vertex<V> node)? nodeGap;

  // 避免大图在 UI 线程构造和反复遍历 n × n 矩阵。
  static const _maxDenseNodes = 1000;

  GRadialLayout({
    super.nodeSpaceFun,
    super.sort,
    this.center = const [Num.half, Num.half],
    this.linkDistance = 50,
    Object? focusNode,
    double? radiusGap,
    double? unitRadius,
    this.preventOverlap = true,
    this.maxPreventOverlapIteration = 200,
    this.strictRadial = true,
    this.sortBy,
    this.sortStrength = 10,
    this.repulsionStrength = 2000,
    this.gravityStrength = 0.1,
    this.nodeGap,
    super.maxIterations = 1000,
    super.fpsRatio,
    super.maxFrameBudget,
    super.maxLayoutDuration,
    super.nodeSizeFun,
  }) : assert(center.length == 2),
       radiusGap = unitRadius ?? radiusGap,
       focusNode = switch (focusNode) {
         Vertex<V> v => v,
         String id => Vertex<V>(id: id),
         null => null,
         _ => throw ArgumentError.value(focusNode, 'focusNode'),
       };

  @override
  Rect2LayoutAttr buildVertexAttr(LeafElement ele, Vertex<V> vertex) {
    if (nodeSizeFun == null &&
        ele.datum.size == null &&
        ele.datum.width == null &&
        ele.datum.height == null) {
      return _AutoRadialAttr();
    }
    return super.buildVertexAttr(ele, vertex);
  }

  @override
  GRadialData<V> onBuildTickData(CoreMarkView view, GRectRuntime<V, E> dr) {
    final nodes = dr.vertexNodeMap.keys.toList(growable: false);
    final n = nodes.length;
    final attrs = List.generate(n, (i) => dr[nodes[i]], growable: false);
    final focus = n == 0
        ? -1
        : max(0, nodes.indexWhere((v) => v.id == focusNode?.id));
    final width = view.width.isFinite ? max(0.0, view.width) : 0.0;
    final height = view.height.isFinite ? max(0.0, view.height) : 0.0;
    final pin = focus < 0 ? null : dr.pinnedPositions[nodes[focus].id];
    final origin = pin == null
        ? Offset(center.first.resolve(width), center.last.resolve(height))
        : pin - (attrs[focus].layoutOffset ?? Offset.zero);

    final adjacency = buildUndirectedAdjacency(dr.data, nodes);
    final levels = _levels(adjacency, focus);
    final maxHop = levels.fold(0, max);
    final edge = min(
      _semiExtent(width, origin.dx),
      _semiExtent(height, origin.dy),
    );
    final padding = preventOverlap
        ? attrs.fold(
            0.0,
            (r, attr) =>
                max(r, attr is _AutoRadialAttr ? 12.0 : attr.maxSide / 2),
          )
        : 0.0;
    final link = linkDistance.isFinite && linkDistance > 0
        ? linkDistance
        : 50.0;
    final gap = radiusGap != null && radiusGap!.isFinite && radiusGap! > 0
        ? radiusGap!
        : edge > 0 && maxHop > 0
        ? (edge - min(padding, edge / 2)) / maxHop
        : link;
    final keys = _sortValues(nodes);
    // 只缩小未指定尺寸的默认节点。按最拥挤一圈等分后的弦长预留间隙。
    var diameter = 24.0;
    if (preventOverlap && strictRadial && maxHop > 0) {
      final counts = Int32List(maxHop + 1);
      for (final level in levels) {
        counts[level]++;
      }
      for (var level = 1; level <= maxHop; level++) {
        final count = counts[level];
        if (count > 1) {
          final chord = 2 * level * gap * sin(pi / count);
          diameter = min(diameter, chord * 0.85);
        }
      }
      diameter = min(diameter, gap);
    }
    final positions = List.generate(n, (i) {
      final attr = attrs[i];
      if (attr is _AutoRadialAttr) attr.width = attr.height = diameter;
      final space =
          nodeGap?.call(nodes[i]) ??
          getNodeSpace(nodes[i], min(4.0, attr.maxSide * 0.15));
      return GRadialPoint(0, 0).._extent = (attr.maxSide + max(0.0, space)) / 2;
    }, growable: false);
    final data = GRadialData<V>(
      center: origin,
      nodes: nodes,
      positions: positions,
      hopDistances: {for (var i = 0; i < n; i++) nodes[i]: levels[i]},
      calculatedRadiusGap: gap,
      rootIndex: focus,
      temperature: link,
      minTemp: 0,
      coolingFactor: 1,
    ).._attrs = attrs;

    if (n > 1 && n <= _maxDenseNodes) {
      final ideal = allPairsHops(adjacency);
      _idealDistances(ideal, levels, keys, gap, link);
      _initializeMds(data, ideal);
    } else if (n > 1) {
      // 大图仍保留完整跳数与分量层次，按排序值或输入顺序沿环排列。
      for (final ring in data._rings.values) {
        if (keys != null) {
          ring.sort((a, b) => keys[a.index].compareTo(keys[b.index]));
        }
        for (var i = 0; i < ring.length; i++) {
          ring[i]._setAngle(i * 2 * pi / ring.length);
        }
      }
    }
    _syncPins(dr, data);
    _publish(data, project: strictRadial);
    return data;
  }

  static double _semiExtent(double length, double c) {
    final d = min(c, length - c);
    return d > 0 ? d : length / 2;
  }

  // 先遍历焦点所在分量，其他分量各自以首个可见节点为起点。
  static Int32List _levels(List<Int32List> adjacency, int focus) {
    final n = adjacency.length;
    final levels = Int32List(n)..fillRange(0, n, -1);
    if (n == 0) return levels;
    final queue = Int32List(n);
    void visit(int start, int firstLevel) {
      levels[start] = firstLevel;
      queue[0] = start;
      var tail = 1;
      for (var head = 0; head < tail; head++) {
        final i = queue[head];
        for (final j in adjacency[i]) {
          if (levels[j] >= 0) continue;
          levels[j] = levels[i] + 1;
          queue[tail++] = j;
        }
      }
    }

    visit(focus, 0);
    final outer = levels.reduce(max) + 1;
    for (var i = 0; i < n; i++) {
      if (levels[i] < 0) visit(i, outer);
    }
    return levels;
  }

  Float64List? _sortValues(List<Vertex<V>> nodes) {
    final by = sortBy;
    if (by == null && sort == null) return null;
    final values = by == null ? sort!(nodes) : null;
    final keys = Float64List(nodes.length);
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      final data = node.data;
      final Object? key = switch (by) {
        null => values?[node],
        'data' => i,
        String field => data is Map ? data[field] : null,
        Object? Function(Vertex<V>) fn => fn(node),
        _ => throw ArgumentError.value(by, 'sortBy'),
      };
      if (key is num && key.isFinite) keys[i] = key.toDouble();
      if (key is String && key.isNotEmpty) {
        keys[i] = key.codeUnitAt(0).toDouble();
      }
    }
    return keys;
  }

  void _idealDistances(
    Float64List matrix,
    Int32List levels,
    Float64List? keys,
    double gap,
    double link,
  ) {
    final n = levels.length;
    final base = (link + gap) / 2;
    for (var i = 0; i < n; i++) {
      for (var j = i + 1; j < n; j++) {
        var hops = matrix[i * n + j];
        if (!hops.isFinite) {
          // 不连通节点到焦点的距离已由分量层次确定，同层跨分量距离至少一跳。
          hops = max(1, (levels[i] - levels[j]).abs()).toDouble();
        }
        var unit = base;
        if (levels[i] == levels[j]) {
          final sameRing = keys == null
              ? link
              : (keys[i] - keys[j]).abs() * sortStrength;
          unit = sameRing / levels[i];
        }
        matrix[i * n + j] = matrix[j * n + i] = hops * unit;
      }
    }
  }

  void _initializeMds(GRadialData<V> data, Float64List ideal) {
    final points = data.positions;
    final n = points.length;
    final rows = List.generate(
      n,
      (i) => Float64List.sublistView(ideal, i * n, (i + 1) * n),
      growable: false,
    );
    final projected = GraphMDSLayout<V, E>().runMDS(rows);
    final origin = projected[data.rootIndex];
    for (var i = 0; i < n; i++) {
      final p = points[i];
      p.x = projected[i].dx - origin.dx;
      p.y = projected[i].dy - origin.dy;
      // 复用矩阵存 1/d。迭代中分别需要 w = 1/d² 和 w*d = 1/d。
      double sum = 0;
      for (var j = i * n; j < (i + 1) * n; j++) {
        final inv = ideal[j] == 0 ? 0.0 : 1 / ideal[j];
        ideal[j] = inv;
        sum += inv * inv;
      }
      p._weight = sum;
    }
    data._inverseDistances = ideal;
  }

  @override
  HandleResult onTickLayout(
    CoreMarkView view,
    GRectRuntime<V, E> dr,
    int tickIndex,
    double deltaTime,
    GRadialData<V> data,
  ) {
    if (!identical(view.renderData, dr) || data.nodes.length < 2) {
      return HandleResult.stopped;
    }
    _syncPins(dr, data);
    final steps = max(1, maxIterations);
    final finalStep = tickIndex + 1 >= steps || data._inverseDistances == null;
    if (data._inverseDistances != null) _relax(data, tickIndex / steps);

    if (finalStep) {
      // v5 最后一轮的径向权重为 1，等价于直接投影到目标圆环。
      for (final p in data.positions) {
        if (!p._fixed) p._project();
      }
      if (preventOverlap &&
          maxPreventOverlapIteration > 0 &&
          repulsionStrength > 0) {
        _resolveOverlaps(data, view.width);
      }
    }
    _publish(data, project: strictRadial && !finalStep);
    return finalStep ? HandleResult.stopped : HandleResult.continuance;
  }

  void _syncPins(GRectRuntime<V, E> dr, GRadialData<V> data) {
    if (data._attrs.isEmpty) {
      data._attrs = [for (final node in data.nodes) dr[node]];
    }
    final pins = dr.pinnedPositions;
    if (pins.isEmpty && !data._hadPins) return;
    data._hadPins = pins.isNotEmpty;
    for (final p in data.positions) {
      final i = p.index;
      final pin = pins[data.nodes[i].id];
      p._fixed = i == data.rootIndex || pin != null;
      if (pin != null) {
        final attr = data._attrs[i];
        final local = pin - (attr.layoutOffset ?? Offset.zero) - data.center;
        p.x = local.dx;
        p.y = local.dy;
      }
    }
  }

  // 原地更新，已更新节点的新位置会参与同一轮后续节点的计算。
  void _relax(GRadialData<V> data, double t) {
    final points = data.positions;
    final n = points.length;
    final inv = data._inverseDistances!;
    final radial = t * (gravityStrength / 0.1);
    for (var i = 0; i < n; i++) {
      final p = points[i];
      if (p._fixed) continue;
      final x = p.x;
      final y = p.y;
      double sx = 0;
      double sy = 0;
      final offset = i * n;
      for (var j = 0; j < n; j++) {
        final k = inv[offset + j];
        if (k == 0) continue;
        final q = points[j];
        final dx = x - q.x;
        final dy = y - q.y;
        final d2 = dx * dx + dy * dy;
        final factor = d2 > 0 ? k / sqrt(d2) : 0.0;
        sx += k * k * q.x + dx * factor;
        sy += k * k * q.y + dy * factor;
      }
      final r = p._radius;
      final norm = sqrt(x * x + y * y);
      final radialWeight = radial / (r * r);
      final denom = (1 - t) * p._weight + radialWeight;
      if (denom == 0) continue;
      final pull = norm > 0 ? radialWeight * r / norm : 0.0;
      p.x = ((1 - t) * sx + pull * x) / denom;
      p.y = ((1 - t) * sy + pull * y) / denom;
    }
  }

  // 中间帧只投影显示坐标，保留迭代需要的未投影位置。这样即使设置了
  // maxLayoutDuration 提前停止，严格模式下节点也仍然在各自的圆环上。
  void _publish(GRadialData<V> data, {required bool project}) {
    for (final p in data.positions) {
      final attr = data._attrs[p.index];
      final (x, y) = project && !p._fixed ? p._projection() : (p.x, p.y);
      attr.x = data.center.dx + x;
      attr.y = data.center.dy + y;
    }
  }

  void _resolveOverlaps(GRadialData<V> data, double width) {
    final k = data.nodes.length / 4.5;
    final strength = k * k * repulsionStrength / 2000;
    final maxStep = width.isFinite && width > 0 ? width / 80 : linkDistance / 8;
    for (final ring in data._rings.values) {
      if (ring.length < 2) continue;
      final canPack = strictRadial && !ring.any((p) => p._fixed);
      // 周长不足时切向斥力无法消除全部重叠，直接按所需间距等比例分配。
      if (data._inverseDistances == null ||
          (canPack &&
              ring.fold(0.0, (sum, p) => sum + p._extent) >=
                  pi * ring.first._radius)) {
        if (canPack) _packRing(ring);
        continue;
      }
      for (
        var iteration = 0;
        iteration < maxPreventOverlapIteration;
        iteration++
      ) {
        for (final p in ring) {
          p.resetVelocity();
        }
        for (var i = 0; i < ring.length; i++) {
          final p = ring[i];
          for (var j = i + 1; j < ring.length; j++) {
            final q = ring[j];
            final gap = p._extent + q._extent;
            var dx = p.x - q.x;
            var dy = p.y - q.y;
            var d2 = dx * dx + dy * dy;
            if (d2 >= gap * gap) continue;
            if (d2 < 1e-12) {
              // 重合点使用切向分离，避免径向投影把位移完全抵消。
              dx = -p.y / p._radius;
              dy = p.x / p._radius;
              d2 = 1;
            }
            // 对临近接触的节点限制推力，避免越过邻居后在两侧来回振荡。
            final d = sqrt(d2);
            final f = min(strength / d2, (gap - d) / (2 * d));
            p.applyForce(dx * f, dy * f);
            q.applyForce(-dx * f, -dy * f);
          }
        }
        double moved = 0;
        int count = 0;
        for (final p in ring) {
          if (p._fixed) continue;
          if (strictRadial) {
            final dot = (p.vx * p.x + p.vy * p.y) / (p._radius * p._radius);
            p.vx -= dot * p.x;
            p.vy -= dot * p.y;
          }
          final len = sqrt(p.vx * p.vx + p.vy * p.vy);
          if (len <= 1e-12) continue;
          final step = min(len, maxStep);
          p.x += p.vx * step / len;
          p.y += p.vy * step / len;
          if (strictRadial) p._project();
          moved += step;
          count++;
        }
        if (count == 0 || moved / count < k * 0.002) break;
      }
      if (canPack) _packRing(ring);
    }
  }

  // 密集同心环的切向斥力可能相互抵消。按弦长计算角间距，再分别沿两个方向
  // 扫描一整圈（含首尾），取两组可行角度的平均，保留环上顺序。
  static void _packRing(List<GRadialPoint> ring) {
    final n = ring.length;
    final radius = ring.first._radius;
    final sorted = ring.toList()
      ..sort((a, b) {
        final cmp = atan2(a.y, a.x).compareTo(atan2(b.y, b.x));
        return cmp == 0 ? a.index.compareTo(b.index) : cmp;
      });
    final gaps = Float64List(n);
    final angles = Float64List(n);
    double total = 0;
    for (var i = 0; i < n; i++) {
      final p = sorted[i];
      final required = p._extent + sorted[(i + 1) % n]._extent;
      angles[i] = atan2(p.y, p.x);
      gaps[i] = 2 * asin(min(1.0, required / (2 * radius)));
      total += gaps[i];
    }
    final scale = total > 2 * pi ? 2 * pi / total : 1.0;
    final forward = Float64List.fromList(angles);
    final backward = Float64List.fromList(angles);
    for (var pass = 0; pass < 2; pass++) {
      var previous = forward.last - 2 * pi;
      for (var i = 0; i < n; i++) {
        forward[i] = max(
          forward[i],
          previous + gaps[i == 0 ? n - 1 : i - 1] * scale,
        );
        previous = forward[i];
      }
      var next = backward.first + 2 * pi;
      for (var i = n - 1; i >= 0; i--) {
        backward[i] = min(backward[i], next - gaps[i] * scale);
        next = backward[i];
      }
    }
    for (var i = 0; i < n; i++) {
      sorted[i]._setAngle((forward[i] + backward[i]) / 2);
    }
  }
}

class _AutoRadialAttr extends Rect2LayoutAttr {
  _AutoRadialAttr() : super(width: 24, height: 24);
}

class GRadialPoint {
  double x;
  double y;
  double vx = 0;
  double vy = 0;
  int index = -1;

  double _radius = 0;
  double _extent = 0;
  double _weight = 0;
  bool _fixed = false;

  GRadialPoint(this.x, this.y);

  void resetVelocity() {
    vx = 0;
    vy = 0;
  }

  void applyForce(double fx, double fy) {
    vx += fx;
    vy += fy;
  }

  void _setAngle(double angle) {
    x = _radius * cos(angle);
    y = _radius * sin(angle);
  }

  (double, double) _projection() {
    final norm = sqrt(x * x + y * y);
    if (norm < 1e-9) {
      final angle = index * pi * (3 - sqrt(5));
      return (_radius * cos(angle), _radius * sin(angle));
    }
    final scale = _radius / norm;
    return (x * scale, y * scale);
  }

  void _project() {
    final (px, py) = _projection();
    x = px;
    y = py;
  }
}

class GRadialData<V> {
  final Offset center;
  final List<GRadialPoint> positions;
  final List<Vertex<V>> nodes;
  final Map<Vertex<V>, int> hopDistances;
  final double calculatedRadiusGap;
  final int rootIndex;

  // 保留原公开构造参数，迭代进度改由布局的 maxIterations 控制。
  final double coolingFactor;
  final double minTemp;
  double temperature;

  List<Rect2LayoutAttr> _attrs = const [];
  bool _hadPins = false;
  Float64List? _inverseDistances;
  final _rings = <int, List<GRadialPoint>>{};

  GRadialData({
    required this.center,
    required this.temperature,
    required this.coolingFactor,
    required this.minTemp,
    required this.positions,
    required this.nodes,
    required this.hopDistances,
    required this.calculatedRadiusGap,
    required this.rootIndex,
  }) {
    for (var i = 0; i < nodes.length; i++) {
      final level = hopDistances[nodes[i]] ?? 1;
      final p = positions[i];
      p.index = i;
      p._fixed = i == rootIndex;
      p._radius = level * calculatedRadiusGap;
      if (i != rootIndex) (_rings[level] ??= []).add(p);
    }
  }
}
