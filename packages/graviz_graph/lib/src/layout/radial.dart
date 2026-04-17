import 'dart:math' as m;
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

class GRadialLayout<V, E> extends RectDynamicGraphLayout<GRadialData<V>, V, E> {
  final List<Num> center;
  final Vertex<V>? focusNode;

  /// 理想边长 (用于弹簧力)
  final double linkDistance;

  /// 半径间隔
  final double? radiusGap;

  /// 是否防重叠
  final bool preventOverlap;

  /// 严格径向模式 (true: 强力拉回圆环; false: 允许弹性偏离)
  final bool strictRadial;

  /// 斥力强度
  final double repulsionStrength;

  /// 引力强度
  final double gravityStrength;

  /// 节点间距 (防重叠用)
  final double Function(Vertex<V> node)? nodeGap;

  // Barnes-Hut 斥力遍历复用字段，消除每节点闭包与临时 Rect/List 分配
  late GRadialPoint _repTarget;
  double _repX = 0;
  double _repY = 0;
  double _repVx = 0;
  double _repVy = 0;
  double _repK = 0;
  late Random _repRandom;

  GRadialLayout({
    super.nodeSpaceFun,
    super.sort,
    this.center = const [Num.percent(0.5), Num.percent(0.5)],
    this.linkDistance = 50,
    this.focusNode,
    this.radiusGap,
    this.preventOverlap = true,
    this.strictRadial = false,
    this.repulsionStrength = 2000, // 斥力系数
    this.gravityStrength = 0.1, // 径向回归系数
    this.nodeGap,
    super.maxIterations = 200,
    super.fpsRatio,
    super.maxFrameBudget,
    super.maxLayoutDuration,
    super.nodeSizeFun,
  });

  @override
  bool onInterceptTick(view, GRectRuntime<V, E> dr, LayoutCallback refresher) {
    final graph = dr.data;
    if (graph.vertexCount == 0) return true;
    final nodes = dr.vertexList;

    if (nodes.length == 1) {
      final lr = dr[nodes.first];
      lr.x = center.first.resolve(view.width);
      lr.y = center.last.resolve(view.height);
      return true;
    }
    return false;
  }

  @override
  GRadialData<V> onBuildTickData(CoreMarkView view, GRectRuntime<V, E> dr) {
    final width = view.width;
    final height = view.height;
    final center = Offset(this.center.first.resolve(width), this.center.last.resolve(height));
    final graph = dr.data;
    final nodes = dr.vertexList;
    final rootNode = (focusNode != null && nodes.contains(focusNode)) ? focusNode! : _findMaxDegreeNode(graph, nodes);

    int rootIndex = nodes.indexOf(rootNode);

    Map<Vertex<V>, int> hopDistances = _bfs(graph, rootNode);
    int maxHop = hopDistances.values.fold(0, max);
    double calculatedRadiusGap = radiusGap ?? 0;
    if (radiusGap == null || radiusGap! <= 0) {
      double minDimension = min(width, height) / 2;
      calculatedRadiusGap = maxHop == 0 ? minDimension : minDimension / (maxHop + 1);
    }

    final n = nodes.length;
    final attrs = List<Rect2LayoutAttr>.generate(n, (i) => dr[nodes[i]], growable: false);
    final idxMap = <String, int>{for (var i = 0; i < n; i++) nodes[i].id: i};
    final edgePairs = <int>[];
    for (final edge in graph.edgeIterator) {
      final i = idxMap[edge.from];
      final j = idxMap[edge.to];
      if (i != null && j != null && i != j) {
        edgePairs.add(i);
        edgePairs.add(j);
      }
    }

    final hopArray = Int32List(n);
    final radii = Float64List(n);
    final gaps = Float64List(n);
    var maxSize = 20.0;
    final defaultHop = maxHop + 1;
    final rando = Random();
    final positions = List<GRadialPoint>.generate(n, (i) {
      final node = nodes[i];
      final attr = attrs[i];
      final size = max(attr.width, attr.height);
      if (size > maxSize) maxSize = size;
      radii[i] = size * 0.5;
      gaps[i] = nodeGap?.call(node) ?? 5.0;
      final hop = hopDistances[node] ?? defaultHop;
      hopArray[i] = hop;
      if (i == rootIndex) return GRadialPoint(0, 0);
      final r = hop * calculatedRadiusGap;
      final angle = rando.nextDouble() * 2 * m.pi;
      return GRadialPoint(r * cos(angle), r * sin(angle));
    }, growable: false);

    final tickData = GRadialData<V>._internal(
      center: center,
      positions: positions,
      nodes: nodes,
      hopDistances: hopDistances,
      calculatedRadiusGap: calculatedRadiusGap,
      rootIndex: rootIndex,
      temperature: linkDistance,
      minTemp: 1.0,
      coolingFactor: 0.95,
      attrs: attrs,
      flatEdges: Int32List.fromList(edgePairs),
      hopArray: hopArray,
      radii: radii,
      gaps: gaps,
      maxSize: maxSize,
      random: rando,
    );
    _syncPositions(dr, tickData);
    return tickData;
  }

  @override
  HandleResult onTickLayout(
    CoreMarkView view,
    GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> dr,
    int tickIndex,
    double deltaTime,
    GRadialData<V> tickData,
  ) {
    if (tickData.temperature < tickData.minTemp) return HandleResult.stopped;
    final positions = tickData.positions;
    final n = positions.length;
    for (var i = 0; i < n; i++) {
      final p = positions[i];
      p.vx = 0;
      p.vy = 0;
    }

    _applyRepulsion(positions, repulsionStrength, tickData._random);
    _applySpringForce(positions, tickData._flatEdges, linkDistance);
    _applyRadialForce(
      positions,
      tickData._hopArray,
      tickData.calculatedRadiusGap,
      tickData.rootIndex,
    );

    final temp = tickData.temperature;
    final tempSq = temp * temp;
    final rootIndex = tickData.rootIndex;
    for (int i = 0; i < n; i++) {
      if (i == rootIndex) continue;
      final p = positions[i];
      final vSq = p.vx * p.vx + p.vy * p.vy;
      if (vSq > tempSq) {
        final scale = temp / sqrt(vSq);
        p.vx *= scale;
        p.vy *= scale;
      }
      p.x += p.vx;
      p.y += p.vy;
    }
    if (preventOverlap) {
      _resolveOverlaps(tickData);
    }
    _syncPositions(dr, tickData);
    tickData.temperature *= tickData.coolingFactor;
    return HandleResult.continuance;
  }

  @override
  void onTickLoopEnd(
    CoreMarkView view,
    GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> dr,
    LayoutCallback refresher,
    GRadialData<V> tickData,
  ) {
    _syncPositions(dr, tickData);
  }

  void _syncPositions(
    GraphLayoutRuntime<V, E, Rect2LayoutAttr, LineLayoutAttr> dr,
    GRadialData<V> tickData,
  ) {
    final positions = tickData.positions;
    final nodes = tickData.nodes;
    final attrs = tickData._attrs;
    final hasAttrs = attrs.length == nodes.length;
    final cx = tickData.center.dx;
    final cy = tickData.center.dy;
    for (int i = 0; i < nodes.length; i++) {
      final lr = hasAttrs ? attrs[i] : dr[nodes[i]];
      lr.x = positions[i].x + cx;
      lr.y = positions[i].y + cy;
    }
  }

  Vertex<V> _findMaxDegreeNode(Graph<V, E> graph, List<Vertex<V>> nodes) {
    Vertex<V> maxNode = nodes.first;
    int maxDeg = -1;
    for (var node in nodes) {
      int deg = graph.degreeOf(node.id).total;
      if (deg > maxDeg) {
        maxDeg = deg;
        maxNode = node;
      }
    }
    return maxNode;
  }

  Map<Vertex<V>, int> _bfs(Graph<V, E> graph, Vertex<V> start) {
    Map<Vertex<V>, int> distances = {start: 0};
    List<Vertex<V>> queue = [start];

    int head = 0;
    while (head < queue.length) {
      final u = queue[head++];
      List<Vertex<V>> neighbors = graph.neighbours(u.id);
      for (var v in neighbors) {
        if (!distances.containsKey(v)) {
          distances[v] = distances[u]! + 1;
          queue.add(v);
        }
      }
    }
    return distances;
  }

  static double _getX(GRadialPoint e) => e.x;

  static double _getY(GRadialPoint e) => e.y;

  void _applyRepulsion(List<GRadialPoint> positions, double k, Random random) {
    final n = positions.length;
    if (n < 2) return;
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    for (var i = 0; i < n; i++) {
      final p = positions[i];
      p.index = i;
      if (p.x < minX) minX = p.x;
      if (p.x > maxX) maxX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.y > maxY) maxY = p.y;
    }
    final qt = QuadTree<GRadialPoint>(_getX, _getY, minX, minY, maxX + 1, maxY + 1);
    qt.addAll(positions);
    qt.visitAfter(_prepareRepulsion);

    _repK = k;
    _repRandom = random;
    for (var i = 0; i < n; i++) {
      final p = positions[i];
      _repTarget = p;
      _repX = p.x;
      _repY = p.y;
      _repVx = 0;
      _repVy = 0;
      qt.visit(_visitRepulsion);
      p.vx += _repVx;
      p.vy += _repVy;
    }
  }

  static VisitResult _prepareRepulsion(
    QuadNode<GRadialPoint> quad,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    double count = 0;
    double sumX = 0;
    double sumY = 0;
    if (quad.data != null) {
      QuadNode<GRadialPoint>? leaf = quad;
      while (leaf != null) {
        final p = leaf.data!;
        count += 1;
        sumX += p.x;
        sumY += p.y;
        leaf = leaf.next;
      }
    }
    if (quad.isInternal) {
      for (var i = 0; i < 4; i++) {
        final c = quad[i];
        if (c != null && c.value > 0) {
          count += c.value;
          sumX += c.x * c.value;
          sumY += c.y * c.value;
        }
      }
    }
    quad.value = count;
    if (count > 0) {
      quad.x = sumX / count;
      quad.y = sumY / count;
    } else {
      quad.x = (x0 + x1) * 0.5;
      quad.y = (y0 + y1) * 0.5;
    }
    return VisitResult.continueVisit;
  }

  VisitResult _visitRepulsion(
    QuadNode<GRadialPoint> quad,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    final mass = quad.value;
    if (mass == 0) return VisitResult.skipChildren;

    // 保留 200px 截断窗口，快速剔除远端区域
    if (x0 > _repX + 200 || x1 < _repX - 200 || y0 > _repY + 200 || y1 < _repY - 200) {
      return VisitResult.skipChildren;
    }

    if (quad.data != null) {
      QuadNode<GRadialPoint>? leaf = quad;
      final target = _repTarget;
      while (leaf != null) {
        final other = leaf.data;
        if (other != null && !identical(other, target)) {
          double dx = _repX - other.x;
          double dy = _repY - other.y;
          double distSq = dx * dx + dy * dy;
          if (distSq <= 40000) {
            if (distSq < 0.01) {
              dx = _repRandom.nextDouble() - 0.5;
              dy = _repRandom.nextDouble() - 0.5;
              distSq = 0.01;
            }
            final dist = sqrt(distSq);
            final factor = _repK / (distSq * dist);
            _repVx += dx * factor;
            _repVy += dy * factor;
          }
        }
        leaf = leaf.next;
      }
      return VisitResult.skipChildren;
    }

    final dx = _repX - quad.x;
    final dy = _repY - quad.y;
    final distSq = dx * dx + dy * dy;
    final width = x1 - x0;
    if (distSq > 0 && width * width < 0.64 * distSq) {
      if (distSq <= 40000) {
        final dist = sqrt(distSq);
        final factor = _repK * mass / (distSq * dist);
        _repVx += dx * factor;
        _repVy += dy * factor;
      }
      return VisitResult.skipChildren;
    }
    return VisitResult.continueVisit;
  }

  void _applySpringForce(
    List<GRadialPoint> positions,
    Int32List flatEdges,
    double idealLen,
  ) {
    final len = flatEdges.length;
    for (var e = 0; e < len; e += 2) {
      final p1 = positions[flatEdges[e]];
      final p2 = positions[flatEdges[e + 1]];

      final dx = p1.x - p2.x;
      final dy = p1.y - p2.y;
      var dist = sqrt(dx * dx + dy * dy);
      if (dist == 0) dist = 0.001;

      final k = (dist - idealLen) * 0.05 / dist;
      final fx = dx * k;
      final fy = dy * k;

      p1.vx -= fx;
      p1.vy -= fy;
      p2.vx += fx;
      p2.vy += fy;
    }
  }

  void _applyRadialForce(
    List<GRadialPoint> positions,
    Int32List hopArray,
    double gap,
    int rootIdx,
  ) {
    final strength = strictRadial ? 1.0 : gravityStrength;
    final n = positions.length;
    for (int i = 0; i < n; i++) {
      if (i == rootIdx) continue;

      final p = positions[i];
      final targetRadius = hopArray[i] * gap;

      var currentDist = sqrt(p.x * p.x + p.y * p.y);
      if (currentDist == 0) currentDist = 0.001;
      final k = (targetRadius - currentDist) * strength / currentDist;
      p.vx += p.x * k;
      p.vy += p.y * k;
    }
  }

  void _resolveOverlaps(GRadialData<V> tickData) {
    final positions = tickData.positions;
    final n = positions.length;
    if (n < 2) return;

    final grid = tickData._spatialGrid;
    final radii = tickData._radii;
    final gaps = tickData._gaps;
    final invCell = 1.0 / grid.cellSize;

    for (int iter = 0; iter < 5; iter++) {
      grid.clear();
      for (int i = 0; i < n; i++) {
        final p = positions[i];
        grid.insert(i, p.x, p.y);
      }
      bool moved = false;
      for (int i = 0; i < n; i++) {
        final p1 = positions[i];
        final r1 = radii[i];
        final gap = gaps[i];
        final col = (p1.x * invCell).floor();
        final row = (p1.y * invCell).floor();

        for (int dc = -1; dc <= 1; dc++) {
          final c = col + dc;
          for (int dr = -1; dr <= 1; dr++) {
            final cell = grid.cellAt(c, row + dr);
            if (cell == null) continue;
            for (var k = 0; k < cell.length; k++) {
              final j = cell[k];
              if (j <= i) continue;
              final p2 = positions[j];
              final minDist = r1 + radii[j] + gap;
              double dx = p1.x - p2.x;
              double dy = p1.y - p2.y;
              final distSq = dx * dx + dy * dy;

              if (distSq < minDist * minDist) {
                double dist = sqrt(distSq);
                if (dist == 0) {
                  dx = 1;
                  dy = 0;
                  dist = 1;
                }
                final push = (minDist - dist) * 0.5 / dist;
                final fx = dx * push;
                final fy = dy * push;

                p1.x += fx;
                p1.y += fy;
                p2.x -= fx;
                p2.y -= fy;
                moved = true;
              }
            }
          }
        }
      }

      if (!moved) break;
    }
  }
}

class GRadialPoint {
  double x;
  double y;
  double vx = 0;
  double vy = 0;

  ///在 positions 列表中的索引，由 repulsion 步骤写入
  int index = -1;

  GRadialPoint(this.x, this.y);

  void resetVelocity() {
    vx = 0;
    vy = 0;
  }

  void applyForce(double fx, double fy) {
    vx += fx;
    vy += fy;
  }
}

class _SpatialGrid {
  final double cellSize;
  final double _invCellSize;
  final Map<int, List<int>> _grid = {};
  final List<List<int>> _pool = [];

  _SpatialGrid(this.cellSize) : _invCellSize = 1.0 / cellSize;

  static int _cellKey(int col, int row) => (col & 0xFFFF) | ((row & 0xFFFF) << 16);

  void clear() {
    for (final list in _grid.values) {
      list.clear();
      _pool.add(list);
    }
    _grid.clear();
  }

  void insert(int index, double x, double y) {
    final col = (x * _invCellSize).floor();
    final row = (y * _invCellSize).floor();
    final key = _cellKey(col, row);
    var bucket = _grid[key];
    if (bucket == null) {
      bucket = _pool.isNotEmpty ? _pool.removeLast() : <int>[];
      _grid[key] = bucket;
    }
    bucket.add(index);
  }

  List<int>? cellAt(int col, int row) => _grid[_cellKey(col, row)];
}

class GRadialData<V> {
  final Offset center;
  final List<GRadialPoint> positions;
  final List<Vertex<V>> nodes;
  final Map<Vertex<V>, int> hopDistances;
  final double calculatedRadiusGap;
  final int rootIndex;
  final double coolingFactor;
  final double minTemp;
  double temperature;

  final List<Rect2LayoutAttr> _attrs;
  final Int32List _flatEdges;
  final Int32List _hopArray;
  final Float64List _radii;
  final Float64List _gaps;
  final Random _random;
  final _SpatialGrid _spatialGrid;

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
  }) : _attrs = const [],
       _flatEdges = Int32List(0),
       _hopArray = _buildHopArray(nodes, hopDistances),
       _radii = Float64List(nodes.length)..fillRange(0, nodes.length, 10.0),
       _gaps = Float64List(nodes.length)..fillRange(0, nodes.length, 5.0),
       _random = Random(),
       _spatialGrid = _SpatialGrid(40.0);

  GRadialData._internal({
    required this.center,
    required this.temperature,
    required this.coolingFactor,
    required this.minTemp,
    required this.positions,
    required this.nodes,
    required this.hopDistances,
    required this.calculatedRadiusGap,
    required this.rootIndex,
    required List<Rect2LayoutAttr> attrs,
    required Int32List flatEdges,
    required Int32List hopArray,
    required Float64List radii,
    required Float64List gaps,
    required double maxSize,
    required Random random,
  }) : _attrs = attrs,
       _flatEdges = flatEdges,
       _hopArray = hopArray,
       _radii = radii,
       _gaps = gaps,
       _random = random,
       _spatialGrid = _SpatialGrid(maxSize * 2);

  static Int32List _buildHopArray<V>(List<Vertex<V>> nodes, Map<Vertex<V>, int> hopDistances) {
    final defaultHop = hopDistances.values.fold(0, max) + 1;
    final arr = Int32List(nodes.length);
    for (var i = 0; i < nodes.length; i++) {
      arr[i] = hopDistances[nodes[i]] ?? defaultHop;
    }
    return arr;
  }
}
