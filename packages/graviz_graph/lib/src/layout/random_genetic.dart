import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_op/graviz_op.dart' as optimization;

import '../core/dynamic_layout.dart';
import '../core/runtime.dart';

/// 从随机位置出发，逐代减少顶点重叠和直线边交叉
/// 孤立顶点仍参与布局，只有两端都参与布局的边才计入交叉
/// 创造初始种群后，每次布局迭代推进一代，直到没有冲突或达到迭代上限
class GRandomGeneLayout<V, E>
    extends RectDynamicGraphLayout<GRandomGeneData, V, E> {
  /// 为 false 时只使用画布中央宽、高各一半的区域
  final bool useFullCanvas;

  /// 每代的候选布局数量，至少为 2
  final int populationSize;

  /// 设置后可在相同输入及迭代次数下复现结果
  final Random _seed;

  GRandomGeneLayout({
    this.useFullCanvas = true,
    this.populationSize = 16,
    int? seed,
    super.maxIterations = 100,
    super.maxLayoutDuration,
    super.maxFrameBudget,
    super.fpsRatio,
    super.nodeSizeFun,
    super.nodeSpaceFun,
    super.sort,
  }) : _seed = Random(seed) {
    if (populationSize < 2) {
      throw ArgumentError.value(
        populationSize,
        'populationSize',
        'must be at least two',
      );
    }
  }

  @override
  bool onInterceptTick(
    CoreMarkView view,
    GRectRuntime<V, E> dr,
    LayoutCallback refresher,
  ) => dr.vertexNodeMap.isEmpty;

  @override
  GRandomGeneData onBuildTickData(
    CoreMarkView view,
    GRectRuntime<V, E> layout,
  ) {
    final area = Rect.fromCenter(
      center: Offset(view.width / 2, view.height / 2),
      width: useFullCanvas ? view.width : view.width / 2,
      height: useFullCanvas ? view.height : view.height / 2,
    );
    final nodes = layout.vertexNodeMap.keys.toList();
    sortIfNeed(nodes);
    final indices = <String, int>{};
    final attrs = <Rect2LayoutAttr>[];
    final regions = <Rect>[];
    final spaces = <double>[];
    final positions = <Offset>[];

    for (final node in nodes) {
      indices[node.id] = attrs.length;
      final attr = layout[node];
      final pin = layout.pinnedPositions[node.id];
      final fixed = pin == null
          ? null
          : pin - (attr.layoutOffset ?? Offset.zero);
      final region = fixed == null
          ? Rect.fromCenter(
              center: area.center,
              width: max(0.0, area.width - attr.width),
              height: max(0.0, area.height - attr.height),
            )
          : Rect.fromPoints(fixed, fixed);
      final current = attr.hasPosition ? attr.center : null;
      attrs.add(attr);
      regions.add(region);
      spaces.add(max(0.0, getNodeSpace(node)));
      positions.add(
        current != null && current.isFinite
            ? _clamp(current, region)
            : _sample(region, _seed),
      );
    }

    final edges = <(int, int)>{};
    for (final edge in layout.edgeMap.keys) {
      final first = indices[edge.from];
      final second = indices[edge.to];
      if (first == null || second == null || first == second) continue;
      edges.add(first < second ? (first, second) : (second, first));
    }

    return GRandomGeneData._(
      attrs,
      regions,
      spaces,
      edges,
      _seed,
      populationSize,
      positions,
    ).._apply(positions);
  }

  @override
  HandleResult onTickLayout(
    CoreMarkView view,
    GRectRuntime<V, E> layout,
    int tickIndex,
    double deltaTime,
    GRandomGeneData tickData,
  ) {
    if (!identical(view.renderData, layout) || tickData._movable.isEmpty) {
      return HandleResult.stopped;
    }
    return tickData._advance()
        ? HandleResult.stopped
        : HandleResult.continuance;
  }
}

/// 单次随机布局在迭代之间保留的种群及适应度
class GRandomGeneData {
  GRandomGeneData._(
    this._attrs,
    this._regions,
    this._spaces,
    this._edges,
    this._random,
    this._populationSize,
    this._initial,
  ) {
    final n = _attrs.length;
    _halfW = Float64List(n);
    _halfH = Float64List(n);
    _spacesArr = Float64List(n);
    _nodeLeft = Float64List(n);
    _nodeRight = Float64List(n);
    _nodeX = Float64List(n);
    _nodeY = Float64List(n);
    _nodeOrder = Int32List(n);
    for (var i = 0; i < n; i++) {
      _halfW[i] = _attrs[i].width * 0.5;
      _halfH[i] = _attrs[i].height * 0.5;
      _spacesArr[i] = _spaces[i];
      _nodeOrder[i] = i;
    }

    final e = _edges.length;
    _edgeFrom = Int32List(e);
    _edgeTo = Int32List(e);
    var idx = 0;
    for (final (from, to) in _edges) {
      _edgeFrom[idx] = from;
      _edgeTo[idx] = to;
      idx++;
    }
    _segLeft = Float64List(e);
    _segRight = Float64List(e);
    _segTop = Float64List(e);
    _segBottom = Float64List(e);
    _segAx = Float64List(e);
    _segAy = Float64List(e);
    _segBx = Float64List(e);
    _segBy = Float64List(e);
    _segOrder = Int32List(e);
  }

  final List<Rect2LayoutAttr> _attrs;
  final List<Rect> _regions;
  final List<double> _spaces;
  final Set<(int, int)> _edges;
  final Random _random;
  final int _populationSize;
  final List<Offset> _initial;

  late final Float64List _halfW;
  late final Float64List _halfH;
  late final Float64List _spacesArr;
  late final Float64List _nodeLeft;
  late final Float64List _nodeRight;
  late final Float64List _nodeX;
  late final Float64List _nodeY;
  late final Int32List _nodeOrder;

  late final Int32List _edgeFrom;
  late final Int32List _edgeTo;
  late final Float64List _segLeft;
  late final Float64List _segRight;
  late final Float64List _segTop;
  late final Float64List _segBottom;
  late final Float64List _segAx;
  late final Float64List _segAy;
  late final Float64List _segBx;
  late final Float64List _segBy;
  late final Int32List _segOrder;
  late final List<int> _movable = [
    for (var i = 0; i < _regions.length; i++)
      if (_regions[i].width > 0 || _regions[i].height > 0) i,
  ];
  Map<List<Offset>, double> _population = {};
  List<Offset>? _best;

  bool _advance() {
    final elite = _best;
    final nextPopulation = <List<Offset>, double>{};
    if (elite != null) nextPopulation[elite] = _population[elite]!;
    final solver = optimization.GASolver<List<Offset>>(
      createCandidate: (random) => [
        for (final region in _regions) _sample(region, random),
      ],
      objective: (candidate) =>
          _population[candidate] ??
          nextPopulation.putIfAbsent(candidate, () => _score(candidate)),
      crossover: (first, second, random) => [
        for (var i = 0; i < first.length; i++)
          random.nextBool() ? first[i] : second[i],
      ],
      mutate: _mutate,
      populationSize: _populationSize,
      generations: elite == null ? 0 : 1,
      eliteCount: 1,
      mutationRate: 0.9,
    );
    final result = solver.solve(
      initialPopulation: elite == null ? [_initial] : _population.keys,
      seed: _random.nextInt(1 << 30),
      targetScore: 0,
    );
    // 保留上一代最优个体和本代新评估的子代，亲本分数可直接复用
    _population = nextPopulation;
    _best = result.bestCandidate;
    _apply(result.bestCandidate);
    return result.bestScore == 0;
  }

  List<Offset> _mutate(List<Offset> candidate, Random random) {
    final child = candidate.toList();
    final count = max(1, _movable.length ~/ 10);
    for (var i = 0; i < count; i++) {
      final index = _movable[random.nextInt(_movable.length)];
      final region = _regions[index];
      if (random.nextDouble() < 0.25) {
        child[index] = _sample(region, random);
      } else {
        final delta = Offset(
          (random.nextDouble() - 0.5) * region.width,
          (random.nextDouble() - 0.5) * region.height,
        );
        child[index] = _clamp(child[index] + delta * 0.3, region);
      }
    }
    return child;
  }

  void _apply(List<Offset> positions) {
    for (var i = 0; i < positions.length; i++) {
      final attr = _attrs[i];
      final position = positions[i];
      attr.x = position.dx;
      attr.y = position.dy;
    }
  }

  double _score(List<Offset> positions) =>
      _overlapScore(positions) + _crossingCount(positions);

  double _overlapScore(List<Offset> positions) {
    final n = positions.length;
    if (n < 2) return 0.0;
    final halfW = _halfW;
    final halfH = _halfH;
    final spaces = _spacesArr;
    final nodeX = _nodeX;
    final nodeY = _nodeY;
    final nodeLeft = _nodeLeft;
    final nodeRight = _nodeRight;
    final order = _nodeOrder;

    for (var i = 0; i < n; i++) {
      final p = positions[i];
      final x = p.dx;
      final hw = halfW[i];
      final sp = spaces[i];
      nodeX[i] = x;
      nodeY[i] = p.dy;
      nodeLeft[i] = x - hw - sp;
      nodeRight[i] = x + hw + sp;
      order[i] = i;
    }
    _sortIndicesByKey(order, nodeLeft, 0, n - 1);

    var score = 0.0;
    for (var i = 0; i < n; i++) {
      final first = order[i];
      final right = nodeRight[first];
      final x1 = nodeX[first];
      final y1 = nodeY[first];
      final hw1 = halfW[first];
      final hh1 = halfH[first];
      final sp1 = spaces[first];
      for (var j = i + 1; j < n; j++) {
        final second = order[j];
        if (nodeLeft[second] >= right) break;
        final sp2 = spaces[second];
        final space = sp1 >= sp2 ? sp1 : sp2;
        final width = hw1 + halfW[second] + space;
        final height = hh1 + halfH[second] + space;
        final dx = (x1 - nodeX[second]).abs();
        if (dx < width) {
          final dy = (y1 - nodeY[second]).abs();
          if (dy < height) {
            score += 1.0 + (1.0 - dx / width) * (1.0 - dy / height);
          }
        }
      }
    }
    return score;
  }

  int _crossingCount(List<Offset> positions) {
    final e = _edgeFrom.length;
    if (e < 2) return 0;
    final edgeFrom = _edgeFrom;
    final edgeTo = _edgeTo;
    final segLeft = _segLeft;
    final segRight = _segRight;
    final segTop = _segTop;
    final segBottom = _segBottom;
    final segAx = _segAx;
    final segAy = _segAy;
    final segBx = _segBx;
    final segBy = _segBy;
    final order = _segOrder;

    var count = 0;
    for (var i = 0; i < e; i++) {
      final a = positions[edgeFrom[i]];
      final b = positions[edgeTo[i]];
      final ax = a.dx;
      final ay = a.dy;
      final bx = b.dx;
      final by = b.dy;
      if (ax == bx && ay == by) continue;
      segAx[i] = ax;
      segAy[i] = ay;
      segBx[i] = bx;
      segBy[i] = by;
      if (ax <= bx) {
        segLeft[i] = ax;
        segRight[i] = bx;
      } else {
        segLeft[i] = bx;
        segRight[i] = ax;
      }
      if (ay <= by) {
        segTop[i] = ay;
        segBottom[i] = by;
      } else {
        segTop[i] = by;
        segBottom[i] = ay;
      }
      order[count++] = i;
    }
    if (count < 2) return 0;
    _sortIndicesByKey(order, segLeft, 0, count - 1);

    var crossings = 0;
    for (var i = 0; i < count; i++) {
      final idx1 = order[i];
      final a = edgeFrom[idx1];
      final b = edgeTo[idx1];
      final r1 = segRight[idx1];
      final t1 = segTop[idx1];
      final b1 = segBottom[idx1];
      final ax = segAx[idx1];
      final ay = segAy[idx1];
      final bx = segBx[idx1];
      final by = segBy[idx1];
      final dx1 = bx - ax;
      final dy1 = by - ay;
      for (var j = i + 1; j < count; j++) {
        final idx2 = order[j];
        if (segLeft[idx2] > r1) break;
        final c = edgeFrom[idx2];
        final d = edgeTo[idx2];
        if (a == c ||
            a == d ||
            b == c ||
            b == d ||
            segTop[idx2] > b1 ||
            segBottom[idx2] < t1) {
          continue;
        }
        final cx = segAx[idx2];
        final cy = segAy[idx2];
        final dx = segBx[idx2];
        final dy = segBy[idx2];
        final f1 = dx1 * (cy - ay) - dy1 * (cx - ax);
        final s1 = dx1 * (dy - ay) - dy1 * (dx - ax);
        if ((f1 <= 0 && s1 >= 0) || (f1 >= 0 && s1 <= 0)) {
          final dx2 = dx - cx;
          final dy2 = dy - cy;
          final f2 = dx2 * (ay - cy) - dy2 * (ax - cx);
          final s2 = dx2 * (by - cy) - dy2 * (bx - cx);
          if ((f2 <= 0 && s2 >= 0) || (f2 >= 0 && s2 <= 0)) {
            crossings++;
          }
        }
      }
    }
    return crossings;
  }
}

void _sortIndicesByKey(Int32List order, Float64List keys, int left, int right) {
  // 插入排序 + 快速排序混合，原地排序避免装箱与临时数组分配
  if (right - left <= 16) {
    for (var i = left + 1; i <= right; i++) {
      final idx = order[i];
      final key = keys[idx];
      var j = i - 1;
      while (j >= left && keys[order[j]] > key) {
        order[j + 1] = order[j];
        j--;
      }
      order[j + 1] = idx;
    }
    return;
  }
  final mid = (left + right) >> 1;
  final pivotKey = keys[order[mid]];
  var i = left;
  var j = right;
  while (i <= j) {
    while (keys[order[i]] < pivotKey) {
      i++;
    }
    while (keys[order[j]] > pivotKey) {
      j--;
    }
    if (i <= j) {
      final tmp = order[i];
      order[i] = order[j];
      order[j] = tmp;
      i++;
      j--;
    }
  }
  if (left < j) _sortIndicesByKey(order, keys, left, j);
  if (i < right) _sortIndicesByKey(order, keys, i, right);
}

Offset _sample(Rect region, Random random) => Offset(
  region.left + random.nextDouble() * region.width,
  region.top + random.nextDouble() * region.height,
);

Offset _clamp(Offset point, Rect region) => Offset(
  point.dx.clamp(region.left, region.right),
  point.dy.clamp(region.top, region.bottom),
);
