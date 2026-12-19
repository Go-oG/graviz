import 'dart:math' as m;

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

@internal
final class SankeyRefinement<V, E> implements SankeyNodeRefinement<V> {
  SankeyRefinement(
    this._layout,
    this._runtime,
    List<List<Vertex<V>>> order, {
    int maxOverlapPairBudget = _SankeyPlacedScore.defaultMaxOverlapPairBudget,
  }) : _maxOverlapPairBudget = maxOverlapPairBudget,
       columns = List.unmodifiable([
         for (final column in order) List<Vertex<V>>.unmodifiable(column),
       ]);

  final SankeyLayout<V, E> _layout;
  final SankeyRuntime<V, E> _runtime;
  final int _maxOverlapPairBudget;

  @override
  final List<List<Vertex<V>>> columns;

  late final _baseline = _SankeyPlacement(_runtime);
  late final _scorer = _SankeyPlacedScore(
    _runtime,
    maxOverlapPairBudget: _maxOverlapPairBudget,
  );
  late final double _baselineScore = _scorer.baselineScore;

  late final List<List<SankeyVAttr<V, E>>> _columnAttrs = [
    for (final col in columns) [for (final v in col) _runtime[v]],
  ];
  late final Map<Vertex<V>, SankeyVAttr<V, E>> _vertexAttrMap = {
    for (final state in _baseline.nodes) state.node.vertex: state.node,
  };
  late final Int32List _vertexLayer = _buildVertexLayer();
  late final Int32List _seenStamp = Int32List(_baseline.nodes.length);
  late final Int32List _touchedNodeStamp = Int32List(_baseline.nodes.length);
  late final Int32List _movedEdgeStamp = Int32List(_baseline.linkCount);
  int _stamp = 0;
  int _nodeStamp = 0;
  int _edgeStamp = 0;

  bool active = true;

  _SankeyPlacement<V, E>? _best;
  double? _bestScore;

  Int32List _buildVertexLayer() {
    final map = Int32List(_baseline.nodes.length)
      ..fillRange(0, _baseline.nodes.length, -1);
    for (var layer = 0; layer < _columnAttrs.length; layer++) {
      for (final node in _columnAttrs[layer]) {
        map[node.index] = layer;
      }
    }
    return map;
  }

  @override
  double get baselineScore {
    _checkActive();
    return _baselineScore;
  }

  @override
  double evaluate(List<List<Vertex<V>>> order) {
    _checkActive();
    if (order.length != columns.length) {
      throw ArgumentError(
        'A refinement must preserve the number of Sankey columns.',
      );
    }

    final changedLayers = <int>[];
    final vAttrMap = _vertexAttrMap;
    final vLayer = _vertexLayer;
    final seen = _seenStamp;

    for (var layer = 0; layer < order.length; layer++) {
      final column = order[layer];
      final original = columns[layer];
      if (identical(column, original)) continue;
      if (column.length != original.length) {
        throw ArgumentError(
          'A refinement must preserve the vertices in Sankey column $layer.',
        );
      }
      final curStamp = ++_stamp;
      var differs = false;
      for (var i = 0; i < column.length; i++) {
        final v = column[i];
        final attr = vAttrMap[v];
        if (attr == null ||
            vLayer[attr.index] != layer ||
            seen[attr.index] == curStamp) {
          throw ArgumentError(
            'A refinement must preserve the vertices in Sankey column $layer.',
          );
        }
        seen[attr.index] = curStamp;
        if (!differs && v != original[i]) {
          differs = true;
        }
      }
      if (differs) changedLayers.add(layer);
    }
    if (changedLayers.isEmpty) return baselineScore;

    final bestScore = _bestScore ?? baselineScore;
    final baseline = _baseline;

    // 仅收集受变更列直接影响的节点及邻接节点，避免全图重排与全图还原
    final nStamp = ++_nodeStamp;
    final touchedNodes = <SankeyVAttr<V, E>>[];
    final touchedNodeIndices = <int>[];

    void markNode(SankeyVAttr<V, E> node) {
      final idx = node.index;
      if (_touchedNodeStamp[idx] == nStamp) return;
      _touchedNodeStamp[idx] = nStamp;
      touchedNodes.add(node);
      touchedNodeIndices.add(idx);
    }

    for (var c = 0; c < changedLayers.length; c++) {
      final colAttrs = _columnAttrs[changedLayers[c]];
      for (var i = 0; i < colAttrs.length; i++) {
        final node = colAttrs[i];
        markNode(node);
        final sLinks = node.sourceLinkAttrs;
        for (var j = 0; j < sLinks.length; j++) {
          markNode(sLinks[j].target);
        }
        final tLinks = node.targetLinkAttrs;
        for (var j = 0; j < tLinks.length; j++) {
          markNode(tLinks[j].source);
        }
      }
    }

    final eStamp = ++_edgeStamp;
    final movedEdgeIndices = <int>[];
    final movedScoredIndices = <int>[];
    final edgeToScored = _scorer.edgeToScoredIndex;

    void markEdge(SankeyEAttr<V, E> ea) {
      final idx = ea.index;
      if (_movedEdgeStamp[idx] == eStamp) return;
      _movedEdgeStamp[idx] = eStamp;
      movedEdgeIndices.add(idx);
      final sIdx = edgeToScored[idx];
      if (sIdx >= 0) movedScoredIndices.add(sIdx);
    }

    for (var i = 0; i < touchedNodes.length; i++) {
      final node = touchedNodes[i];
      final sLinks = node.sourceLinkAttrs;
      for (var j = 0; j < sLinks.length; j++) {
        markEdge(sLinks[j]);
      }
      final tLinks = node.targetLinkAttrs;
      for (var j = 0; j < tLinks.length; j++) {
        markEdge(tLinks[j]);
      }
    }

    try {
      for (var c = 0; c < changedLayers.length; c++) {
        final layer = changedLayers[c];
        final col = order[layer];
        final origAttrs = _columnAttrs[layer];
        var shift = 0.0;
        for (var i = 0; i < col.length; i++) {
          final node = vAttrMap[col[i]]!;
          final slot = baseline.nodes[origAttrs[i].index];
          final original = baseline.nodes[node.index];
          // 用实际节点高度重新填充该列，保持列范围和相邻节点的间距。
          node.y0 = slot.top + shift;
          shift += (original.bottom - original.top) - (slot.bottom - slot.top);
          node.y1 = slot.bottom + shift;
        }
      }
      if (_layout.linkSort == null) {
        for (var i = 0; i < touchedNodes.length; i++) {
          _layout.reorderAttrLinks(touchedNodes[i]);
        }
      }
      for (var i = 0; i < touchedNodes.length; i++) {
        computeNodeLinkBreadths(touchedNodes[i]);
      }
      final score = _scorer.scoreDelta(movedScoredIndices);
      if (score < bestScore) {
        _best = _SankeyPlacement(_runtime);
        _bestScore = score;
      }
      return score;
    } finally {
      baseline.restorePartial(touchedNodeIndices, movedEdgeIndices);
    }
  }

  void _checkActive() {
    if (!active) {
      throw StateError('Sankey refinement is only available during refine().');
    }
  }

  void commit() => _best?.restore();
}

final class _SankeyPlacement<V, E> {
  _SankeyPlacement(SankeyRuntime<V, E> runtime)
    : nodes = [
        for (final vertex in runtime.vertexList) _captureNode(runtime[vertex]),
      ],
      _links = [
        for (final edge in runtime.edgeList)
          _captureLink(runtime.edgeAttr(edge)),
      ];

  final List<
    ({
      SankeyVAttr<V, E> node,
      double top,
      double bottom,
      List<SankeyEAttr<V, E>> sources,
      List<SankeyEAttr<V, E>> targets,
    })
  >
  nodes;
  final List<({SankeyEAttr<V, E> link, double source, double target})> _links;

  int get linkCount => _links.length;

  static ({
    SankeyVAttr<V, E> node,
    double top,
    double bottom,
    List<SankeyEAttr<V, E>> sources,
    List<SankeyEAttr<V, E>> targets,
  })
  _captureNode<V, E>(SankeyVAttr<V, E> node) => (
    node: node,
    top: node.y0,
    bottom: node.y1,
    sources: node.sourceLinkAttrs.toList(growable: false),
    targets: node.targetLinkAttrs.toList(growable: false),
  );

  static ({SankeyEAttr<V, E> link, double source, double target})
  _captureLink<V, E>(SankeyEAttr<V, E> link) =>
      (link: link, source: link.sourceY, target: link.targetY);

  void restorePartial(List<int> nodeIndices, List<int> edgeIndices) {
    for (var i = 0; i < nodeIndices.length; i++) {
      final state = nodes[nodeIndices[i]];
      state.node.y0 = state.top;
      state.node.y1 = state.bottom;
      state.node.sourceLinkAttrs.setAll(0, state.sources);
      state.node.targetLinkAttrs.setAll(0, state.targets);
    }
    for (var i = 0; i < edgeIndices.length; i++) {
      final state = _links[edgeIndices[i]];
      state.link.sourceY = state.source;
      state.link.targetY = state.target;
    }
  }

  void restore() {
    for (final state in nodes) {
      state.node.y0 = state.top;
      state.node.y1 = state.bottom;
      state.node.sourceLinkAttrs.setAll(0, state.sources);
      state.node.targetLinkAttrs.setAll(0, state.targets);
    }
    for (final state in _links) {
      state.link.sourceY = state.source;
      state.link.targetY = state.target;
    }
  }
}

final class _SankeyPlacedScore<V, E> {
  /// 增量交叉缓存的无向边对上限（200,000 对 ≈ 2 MiB），超出时自动回退到 O(E) 内存的全量评分
  static const int defaultMaxOverlapPairBudget = 200000;

  _SankeyPlacedScore(
    SankeyRuntime<V, E> runtime, {
    int maxOverlapPairBudget = defaultMaxOverlapPairBudget,
  }) {
    final allEdges = runtime.edgeList;
    final edgeMap = Int32List(allEdges.length)
      ..fillRange(0, allEdges.length, -1);
    final links = <SankeyEAttr<V, E>>[];
    double maxW = 0;
    for (var i = 0; i < allEdges.length; i++) {
      final ea = runtime.edgeAttr(allEdges[i]);
      if (ea.width.isFinite && ea.width > 0) {
        edgeMap[ea.index] = links.length;
        links.add(ea);
        if (ea.width > maxW) maxW = ea.width;
      }
    }
    edgeToScoredIndex = edgeMap;
    _links = links;
    _maxWidth = maxW;
    final mCount = links.length;
    if (mCount == 0) {
      _totalWeight = 1.0;
      _baselineCurves = const [];
      _scratchCurves = const [];
      _xOverlaps = const [];
      _baselineCross = const [];
      _baselineDeviations = Float64List(0);
      _movedStamp = Int32List(0);
      _baselineTotalDeviation = 0.0;
      _baselineCrossings = 0;
      _useIncremental = false;
      baselineScore = 0.0;
      return;
    }

    double totalW = 0;
    final curves = List<_SankeyCurve?>.filled(mCount, null);
    final baseDevs = Float64List(mCount);
    double totalDev = 0;
    var finite = true;

    for (var i = 0; i < mCount; i++) {
      final link = links[i];
      final wNorm = link.width / maxW;
      totalW += wNorm;
      final fx = link.source.x1;
      final fy = link.sourceY;
      final tx = link.target.x0;
      final ty = link.targetY;
      if (!fx.isFinite ||
          !fy.isFinite ||
          !tx.isFinite ||
          !ty.isFinite ||
          !link.smooth.isFinite) {
        finite = false;
      }
      final curve = _SankeyCurve(fx, fy, tx, ty, link.smooth);
      curves[i] = curve;
      final vertical = (ty - fy).abs();
      final dev = vertical > 0
          ? wNorm * vertical / (vertical + (tx - fx).abs())
          : 0.0;
      baseDevs[i] = dev;
      totalDev += dev;
    }
    _totalWeight = totalW;
    _baselineCurves = List<_SankeyCurve>.generate(
      mCount,
      (i) => curves[i]!,
      growable: false,
    );
    _baselineDeviations = baseDevs;
    _baselineTotalDeviation = totalDev;
    _baselineFinite = finite;

    if (!finite || mCount <= 1 || maxOverlapPairBudget <= 0) {
      _useIncremental = false;
      _scratchCurves = const [];
      _xOverlaps = const [];
      _baselineCross = const [];
      _movedStamp = Int32List(0);
      _baselineCrossings = 0;
      baselineScore = !finite
          ? double.infinity
          : (mCount <= 1 ? 0.5 * totalDev / totalW : fullScore());
      return;
    }

    // 第一遍扫描线统计 x 重叠边对总数并校验内存预算（仅分配 O(E) 计数数组，避免大图构建期 OOM）
    final baseCurves = _baselineCurves;
    final sorted = List<int>.generate(mCount, (i) => i, growable: false)
      ..sort((a, b) => baseCurves[a].left.compareTo(baseCurves[b].left));
    final overlapCounts = Int32List(mCount);
    var pairCount = 0;
    var withinBudget = true;

    outer:
    for (var i = 0; i < mCount; i++) {
      final aIdx = sorted[i];
      final aRight = baseCurves[aIdx].right;
      for (var j = i + 1; j < mCount; j++) {
        final bIdx = sorted[j];
        if (baseCurves[bIdx].left > aRight) break;
        pairCount++;
        if (pairCount > maxOverlapPairBudget) {
          withinBudget = false;
          break outer;
        }
        overlapCounts[aIdx]++;
        overlapCounts[bIdx]++;
      }
    }

    if (!withinBudget) {
      _useIncremental = false;
      _scratchCurves = const [];
      _xOverlaps = const [];
      _baselineCross = const [];
      _movedStamp = Int32List(0);
      _baselineCrossings = 0;
      baselineScore = fullScore();
      return;
    }

    // 预算内：按精确度直接分配定长 Int32List / Uint8List，消除临时 List<List<int>> 峰值内存
    final xOverlaps = List<Int32List>.generate(
      mCount,
      (i) => Int32List(overlapCounts[i]),
      growable: false,
    );
    final baseCross = List<Uint8List>.generate(
      mCount,
      (i) => Uint8List(overlapCounts[i]),
      growable: false,
    );
    final writePos = Int32List(mCount);
    var totalCrossings = 0;

    for (var i = 0; i < mCount; i++) {
      final aIdx = sorted[i];
      final a = baseCurves[aIdx];
      final aRight = a.right;
      for (var j = i + 1; j < mCount; j++) {
        final bIdx = sorted[j];
        final b = baseCurves[bIdx];
        if (b.left > aRight) break;
        final crosses = (b.top < a.bottom && b.bottom > a.top && a.crosses(b))
            ? 1
            : 0;
        if (crosses != 0) totalCrossings++;
        final posA = writePos[aIdx]++;
        xOverlaps[aIdx][posA] = bIdx;
        baseCross[aIdx][posA] = crosses;
        final posB = writePos[bIdx]++;
        xOverlaps[bIdx][posB] = aIdx;
        baseCross[bIdx][posB] = crosses;
      }
    }

    _useIncremental = true;
    _scratchCurves = List<_SankeyCurve?>.filled(mCount, null);
    _movedStamp = Int32List(mCount);
    _xOverlaps = xOverlaps;
    _baselineCross = baseCross;
    _baselineCrossings = totalCrossings;
    baselineScore = totalCrossings + 0.5 * totalDev / totalW;
  }

  late final Int32List edgeToScoredIndex;
  late final List<SankeyEAttr<V, E>> _links;
  late final double _maxWidth;
  late final double _totalWeight;
  late final List<_SankeyCurve> _baselineCurves;
  late final List<_SankeyCurve?> _scratchCurves;
  late final List<Int32List> _xOverlaps;
  late final List<Uint8List> _baselineCross;
  late final Float64List _baselineDeviations;
  late final Int32List _movedStamp;
  late final double _baselineTotalDeviation;
  late final int _baselineCrossings;
  bool _baselineFinite = true;
  bool _useIncremental = false;
  late final double baselineScore;
  int _stamp = 0;

  double scoreDelta(List<int> movedIndices) {
    if (_links.isEmpty) return 0.0;
    if (!_useIncremental || !_baselineFinite) return fullScore();
    if (movedIndices.isEmpty) return baselineScore;

    final curStamp = ++_stamp;
    final movedStamp = _movedStamp;
    final scratch = _scratchCurves;
    final links = _links;
    final baseDevs = _baselineDeviations;
    final maxW = _maxWidth;

    double devDelta = 0.0;
    final actuallyMoved = <int>[];
    final baseCurves = _baselineCurves;
    for (var i = 0; i < movedIndices.length; i++) {
      final idx = movedIndices[i];
      final link = links[idx];
      final fx = link.source.x1;
      final fy = link.sourceY;
      final tx = link.target.x0;
      final ty = link.targetY;
      if (!fx.isFinite ||
          !fy.isFinite ||
          !tx.isFinite ||
          !ty.isFinite ||
          !link.smooth.isFinite) {
        return double.infinity;
      }
      final base = baseCurves[idx];
      if (fy == base.fromY && ty == base.toY) continue;
      movedStamp[idx] = curStamp;
      actuallyMoved.add(idx);
      scratch[idx] = _SankeyCurve.fromBase(base, fy, ty);
      final vertical = (ty - fy).abs();
      final dev = vertical > 0
          ? (link.width / maxW) * vertical / (vertical + (tx - fx).abs())
          : 0.0;
      devDelta += dev - baseDevs[idx];
    }

    int crossDelta = 0;
    final xOverlaps = _xOverlaps;
    final baseCross = _baselineCross;
    for (var i = 0; i < actuallyMoved.length; i++) {
      final mIdx = actuallyMoved[i];
      final curveM = scratch[mIdx]!;
      final partners = xOverlaps[mIdx];
      final baseFlags = baseCross[mIdx];
      final mTop = curveM.top;
      final mBottom = curveM.bottom;
      for (var p = 0; p < partners.length; p++) {
        final k = partners[p];
        final kMoved = movedStamp[k] == curStamp;
        if (kMoved && k < mIdx) continue;
        final curveK = kMoved ? scratch[k]! : baseCurves[k];
        final nowCross =
            (curveK.top < mBottom &&
                curveK.bottom > mTop &&
                curveM.crosses(curveK))
            ? 1
            : 0;
        crossDelta += nowCross - baseFlags[p];
      }
    }

    return (_baselineCrossings + crossDelta) +
        0.5 * (_baselineTotalDeviation + devDelta) / _totalWeight;
  }

  /// 全量计算当前得分（用于非有限基线回退及回归等价性校验）
  double fullScore() {
    if (_links.isEmpty) return 0;
    final curves = <_SankeyCurve>[];
    var deviation = 0.0;
    for (final link in _links) {
      final fx = link.source.x1;
      final fy = link.sourceY;
      final tx = link.target.x0;
      final ty = link.targetY;
      if (!fx.isFinite ||
          !fy.isFinite ||
          !tx.isFinite ||
          !ty.isFinite ||
          !link.smooth.isFinite) {
        return double.infinity;
      }
      curves.add(_SankeyCurve(fx, fy, tx, ty, link.smooth));
      final vertical = (ty - fy).abs();
      if (vertical > 0) {
        deviation +=
            (link.width / _maxWidth) * vertical / (vertical + (tx - fx).abs());
      }
    }
    curves.sort((a, b) => a.left.compareTo(b.left));
    var crossings = 0;
    for (var i = 0; i < curves.length; i++) {
      final a = curves[i];
      for (var j = i + 1; j < curves.length; j++) {
        final b = curves[j];
        if (b.left > a.right) break;
        if (b.top >= a.bottom || b.bottom <= a.top) continue;
        if (a.crosses(b)) crossings++;
      }
    }
    return crossings + 0.5 * deviation / _totalWeight;
  }
}

/// 使用与 SankeyEAttr.toPath 相同的控制点，按连接带中心线判断交叉。
final class _SankeyCurve {
  static final Float64List _smoothSteps = Float64List.fromList([
    for (var i = 0; i <= 12; i++)
      (i / 12.0) * (i / 12.0) * (3.0 - 2.0 * (i / 12.0)),
  ]);

  _SankeyCurve(this.fromX, this.fromY, this.toX, this.toY, this.smooth)
    : _base = null,
      _dx = toX - fromX,
      _straight = (toX - fromX).abs() < 1e-3,
      _monotonic = (toX - fromX).abs() < 1e-3 || (smooth >= 0 && smooth <= 1),
      top = fromY <= toY ? fromY : toY,
      bottom = fromY >= toY ? fromY : toY {
    _handle = _dx * smooth;
    if (_monotonic) {
      left = fromX <= toX ? fromX : toX;
      right = fromX >= toX ? fromX : toX;
    } else {
      final h1 = fromX + _handle;
      final h2 = toX - _handle;
      left = m.min(m.min(fromX, toX), m.min(h1, h2));
      right = m.max(m.max(fromX, toX), m.max(h1, h2));
    }
  }

  /// 复用基线曲线的 x 几何信息与 x 采样数组，仅更新 y 坐标
  _SankeyCurve.fromBase(_SankeyCurve base, this.fromY, this.toY)
    : _base = base,
      fromX = base.fromX,
      toX = base.toX,
      smooth = base.smooth,
      _dx = base._dx,
      _straight = base._straight,
      _monotonic = base._monotonic,
      _handle = base._handle,
      left = base.left,
      right = base.right,
      top = fromY <= toY ? fromY : toY,
      bottom = fromY >= toY ? fromY : toY,
      _sampleX = base._sampleX;

  final _SankeyCurve? _base;
  final double fromX;
  final double fromY;
  final double toX;
  final double toY;
  final double smooth;
  final double _dx;
  final bool _straight;
  final bool _monotonic;
  late final double _handle;
  late final double left;
  late final double right;
  final double top;
  final double bottom;

  Float64List? _sampleX;
  Float64List? _sampleY;

  void _ensureSamples() {
    if (_sampleY != null && _sampleX != null) return;
    if (_sampleX == null && _base != null) {
      _base._ensureSamples();
      _sampleX = _base._sampleX;
    }
    if (_straight) {
      final reverse = _dx < 0;
      if (_sampleX == null) {
        final sx = Float64List(2);
        sx[0] = reverse ? toX : fromX;
        sx[1] = reverse ? fromX : toX;
        _sampleX = sx;
      }
      final sy = Float64List(2);
      sy[0] = reverse ? toY : fromY;
      sy[1] = reverse ? fromY : toY;
      _sampleY = sy;
      return;
    }
    const count = 13;
    final reverse = _dx < 0;
    if (_sampleX == null) {
      final sx = Float64List(count);
      for (var i = 0; i < count; i++) {
        final dst = reverse ? (count - 1 - i) : i;
        if (i == 0) {
          sx[dst] = fromX;
        } else if (i == count - 1) {
          sx[dst] = toX;
        } else {
          final t = i / 12.0;
          final u = 1.0 - t;
          sx[dst] =
              fromX +
              _dx * t * t * t +
              3.0 * u * t * (_handle * (u - t) + _dx * t);
        }
      }
      _sampleX = sx;
    }
    final sy = Float64List(count);
    final dy = toY - fromY;
    final steps = _smoothSteps;
    for (var i = 0; i < count; i++) {
      final dst = reverse ? (count - 1 - i) : i;
      sy[dst] = fromY + dy * steps[i];
    }
    _sampleY = sy;
  }

  bool crosses(_SankeyCurve other) {
    // 相同跨度和曲率的边可直接比较两端的堆叠顺序。
    if (_monotonic &&
        _dx != 0 &&
        fromX == other.fromX &&
        toX == other.toX &&
        smooth == other.smooth) {
      return _oppositeSides(fromY - other.fromY, toY - other.toY);
    }
    _ensureSamples();
    other._ensureSamples();
    final ax = _sampleX!;
    final ay = _sampleY!;
    final bx = other._sampleX!;
    final by = other._sampleY!;
    if (_monotonic && other._monotonic && _dx != 0 && other._dx != 0) {
      return _monotonicCurvesCross(ax, ay, bx, by);
    }
    for (var i = 1; i < ax.length; i++) {
      final a0x = ax[i - 1], a0y = ay[i - 1], a1x = ax[i], a1y = ay[i];
      for (var j = 1; j < bx.length; j++) {
        final b0x = bx[j - 1], b0y = by[j - 1], b1x = bx[j], b1y = by[j];
        if (_straddlesSegment(a0x, a0y, a1x, a1y, b0x, b0y, b1x, b1y) &&
            _straddlesSegment(b0x, b0y, b1x, b1y, a0x, a0y, a1x, a1y)) {
          return true;
        }
      }
    }
    return false;
  }
}

bool _monotonicCurvesCross(
  Float64List ax,
  Float64List ay,
  Float64List bx,
  Float64List by,
) {
  var x = ax[0] >= bx[0] ? ax[0] : bx[0];
  final aLast = ax.length - 1;
  final bLast = bx.length - 1;
  final end = ax[aLast] <= bx[bLast] ? ax[aLast] : bx[bLast];
  if (x >= end) return false;

  // 在两条折线的采样点上比较上下顺序，穿过采样点的交叉也会被计入。
  var aIndex = 1;
  var bIndex = 1;
  var previous = 0.0;
  while (true) {
    while (aIndex < aLast && ax[aIndex] <= x) {
      aIndex++;
    }
    while (bIndex < bLast && bx[bIndex] <= x) {
      bIndex++;
    }
    final difference =
        _interpolateY(
          ax[aIndex - 1],
          ay[aIndex - 1],
          ax[aIndex],
          ay[aIndex],
          x,
        ) -
        _interpolateY(
          bx[bIndex - 1],
          by[bIndex - 1],
          bx[bIndex],
          by[bIndex],
          x,
        );
    if (_oppositeSides(previous, difference)) return true;
    if (difference != 0) previous = difference;
    if (x == end) return false;
    final nextX = ax[aIndex] <= bx[bIndex] ? ax[aIndex] : bx[bIndex];
    x = end <= nextX ? end : nextX;
  }
}

double _interpolateY(double x0, double y0, double x1, double y1, double x) {
  final span = x1 - x0;
  return span == 0 ? y1 : y0 + (y1 - y0) * ((x - x0) / span);
}

bool _straddlesSegment(
  double ax,
  double ay,
  double bx,
  double by,
  double cx,
  double cy,
  double dx,
  double dy,
) {
  final abx = bx - ax;
  final aby = by - ay;
  return _oppositeSides(
    abx * (cy - ay) - aby * (cx - ax),
    abx * (dy - ay) - aby * (dx - ax),
  );
}

bool _oppositeSides(double first, double second) =>
    (first < 0 && second > 0) || (first > 0 && second < 0);
