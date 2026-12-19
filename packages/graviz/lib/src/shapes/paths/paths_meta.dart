import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

/// 延迟采样的路径点数据集（支持紧缩 SoA 存储以大幅降低堆对象与内存占用）
final class PathsSampleData {
  final List<PathPoint>? _points;
  final Float64List? _posX;
  final Float64List? _posY;
  final Float64List? _tanX;
  final Float64List? _tanY;
  final Float64List? _localLen;
  final Int32List? _subPathIndex;
  final Int32List? _curveIndex;

  final Float64List lengthIndex;
  final List<PathSampleRange> subPathRanges;
  final List<PathSampleRange?> segmentSampleRanges;

  const PathsSampleData({
    required List<PathPoint> points,
    required this.lengthIndex,
    required this.subPathRanges,
    this.segmentSampleRanges = const [],
  }) : _points = points,
       _posX = null,
       _posY = null,
       _tanX = null,
       _tanY = null,
       _localLen = null,
       _subPathIndex = null,
       _curveIndex = null;

  @internal
  const PathsSampleData.packed({
    required Float64List posX,
    required Float64List posY,
    required Float64List tanX,
    required Float64List tanY,
    required this.lengthIndex,
    required Float64List localLen,
    required Int32List subPathIndex,
    required Int32List curveIndex,
    required this.subPathRanges,
    this.segmentSampleRanges = const [],
  }) : _points = null,
       _posX = posX,
       _posY = posY,
       _tanX = tanX,
       _tanY = tanY,
       _localLen = localLen,
       _subPathIndex = subPathIndex,
       _curveIndex = curveIndex;

  int get pointCount => _points != null ? _points.length : lengthIndex.length;

  double xAt(int i) => _posX != null ? _posX[i] : _points![i].position.dx;

  double yAt(int i) => _posY != null ? _posY[i] : _points![i].position.dy;

  double tanXAt(int i) => _tanX != null ? _tanX[i] : _points![i].tangent.dx;

  double tanYAt(int i) => _tanY != null ? _tanY[i] : _points![i].tangent.dy;

  double globalLenAt(int i) => lengthIndex[i];

  double localLenAt(int i) => _localLen != null ? _localLen[i] : _points![i].localLen;

  int subPathIndexAt(int i) => _subPathIndex != null ? _subPathIndex[i] : _points![i].subPathIndex;

  int curveIndexAt(int i) => _curveIndex != null ? _curveIndex[i] : _points![i].curveIndex;

  PathPoint pointAt(int i) {
    final raw = _points;
    if (raw != null) {
      return raw[i];
    }
    final tx = _tanX![i];
    final ty = _tanY![i];
    return PathPoint(
      position: Offset(_posX![i], _posY![i]),
      tangent: Offset(tx, ty),
      normal: Offset(-ty, tx),
      globalLen: lengthIndex[i],
      localLen: _localLen![i],
      subPathIndex: _subPathIndex![i],
      curveIndex: _curveIndex![i],
    );
  }

  List<PathPoint> get points => _points ?? _PackedPathPointList(this);
}

final class _PackedPathPointList extends ListBase<PathPoint> {
  final PathsSampleData _data;

  _PackedPathPointList(this._data);

  @override
  int get length => _data.pointCount;

  @override
  set length(int newLength) => throw UnsupportedError('Cannot change the length of an unmodifiable list');

  @override
  PathPoint operator [](int index) {
    RangeError.checkValidIndex(index, this);
    return _data.pointAt(index);
  }

  @override
  void operator []=(int index, PathPoint value) => throw UnsupportedError('Cannot modify an unmodifiable list');
}

/// 子路径长度区间元信息（不依赖密集点采样）
final class PathsSubPathSpan {
  final int groupIndex;
  final double startLen;
  final double endLen;
  final bool isClosed;

  const PathsSubPathSpan({
    required this.groupIndex,
    required this.startLen,
    required this.endLen,
    required this.isClosed,
  });
}

/// 路径形状的预计算元数据和范围缓存
final class PathsMeta {
  /// 关联的路径形状实例
  final PathsShape owner;

  /// 按子路径分组的曲线片段列表
  final List<List<PathsSegment>> segGroups;

  /// 展平后的全部曲线片段列表
  final List<PathsSegment> segList;

  /// 整条路径的总长度
  final double totalLength;

  /// 是否所有片段都是直线
  final bool allIsLine;

  /// 整条路径的包围盒
  final Rect bounds;

  /// 由原始曲线构成的完整路径
  final Path fullPath;

  final List<PathsSubPathSpan> _subPathSpans;
  final PathsSampleData Function()? _sampleBuilder;
  PathsSampleData? _sampleData;

  /// 是否已经触发过曲线点采样（用于延迟采样诊断与测试）
  bool get hasSampledPoints => _sampleData != null;

  PathsSampleData _ensureSampled() {
    final existing = _sampleData;
    if (existing != null) {
      return existing;
    }
    return _sampleData = _sampleBuilder!();
  }

  /// 整条路径的采样点列表（按需懒加载）
  List<PathPoint> get points => _ensureSampled().points;

  /// 按采样点索引存储的全局长度索引（按需懒加载）
  ///
  /// 只读数据，调用方请勿修改。
  Float64List get lengthIndex => _ensureSampled().lengthIndex;

  /// 每条子路径对应的采样点范围列表（按需懒加载）
  List<PathSampleRange> get subPathRanges => _ensureSampled().subPathRanges;

  @internal
  PathSampleRange? segmentSampleRangeAt(int globalIndex) {
    final ranges = _ensureSampled().segmentSampleRanges;
    if (globalIndex < 0 || globalIndex >= ranges.length) {
      return null;
    }
    return ranges[globalIndex];
  }

  /// 用于按包围盒快速查询曲线片段的空间索引
  ///
  /// 仅在命中测试时构建，避免没有交互需求的路径也创建索引。
  late final RTree<PathsSegment> rtree = _buildRTree();

  /// 当前虚线范围缓存对应的虚线配置
  List<double>? _dashRangeDash;

  /// 当前虚线配置对应的可绘制长度范围缓存
  List<DoubleRange> _dashRanges = const [];

  /// 按长度范围缓存的路径对象（LRU）
  final Map<_RangeCacheKey, Path> _pathRangeCache = {};

  /// 按长度范围缓存的直线点数据（LRU）
  final Map<_RangeCacheKey, Float32List> _lineRangeCache = {};

  /// 边界、阴影、命中和绘制共用的变宽轮廓缓存（LRU）
  final Map<_RangeCacheKey, Path> _ribbonRangeCache = {};
  PathWidthByPercent? _ribbonWidth;

  /// 无虚线单调增长动画的增量前缀状态
  Path? _animPrefixCompletedPath;
  int _animPrefixSpanIdx = 0;
  int _animPrefixSegIdx = 0;
  double _animPrefixCompletedLen = 0;
  double? _animPrefixPenX;
  double? _animPrefixPenY;
  bool _animPrefixSpanStarted = false;
  double? _animPrefixLastLen;
  Path? _animPrefixLastPath;

  /// 虚线单调增长动画的增量前缀状态（仅追加新增完整 dash，不污染稳态缓存）
  List<double>? _animDashPattern;
  Path? _animDashCompletedPath;
  bool _animDashHasCompleted = false;
  int _animDashCount = 0;
  int _animDashSpanIdx = 0;
  int _animDashSegIdx = 0;
  double _animDashCompletedLen = 0;
  double? _animDashLastLen;
  Path? _animDashLastPartialPath;

  /// 瞬态动画帧单槽缓存（折线虚线 / 变宽轮廓）
  double? _animLineLastLen;
  List<double>? _animLinePattern;
  Float32List? _animLineLastPoints;

  static const _maxRangeCacheEntries = 64;

  /// 坐标距离平方比较使用的精度阈值
  static const double _distancePrecisionSquared = kAccuracy * kAccuracy;

  /// 由 [PathsShape] 构建，外部请勿直接实例化
  PathsMeta({
    required this.owner,
    required this.segGroups,
    required this.segList,
    required this.totalLength,
    required this.allIsLine,
    required this.bounds,
    required List<PathPoint> points,
    required Float64List lengthIndex,
    required List<PathSampleRange> subPathRanges,
    required this.fullPath,
  }) : _sampleBuilder = null,
       _sampleData = PathsSampleData(
         points: points,
         lengthIndex: lengthIndex,
         subPathRanges: subPathRanges,
       ),
       _subPathSpans = _spansFromSampleRanges(segGroups, points, subPathRanges);

  /// 延迟采样构造，仅在真正需要点采样时计算 [points]、[lengthIndex] 和 [subPathRanges]
  @internal
  PathsMeta.lazy({
    required this.owner,
    required this.segGroups,
    required this.segList,
    required this.totalLength,
    required this.allIsLine,
    required this.bounds,
    required this.fullPath,
    required List<PathsSubPathSpan> subPathSpans,
    required PathsSampleData Function() sampleBuilder,
  }) : _subPathSpans = subPathSpans,
       _sampleBuilder = sampleBuilder;

  static List<PathsSubPathSpan> _spansFromSampleRanges(
    List<List<PathsSegment>> segGroups,
    List<PathPoint> points,
    List<PathSampleRange> ranges,
  ) {
    final result = <PathsSubPathSpan>[];
    for (final range in ranges) {
      if (range.startIndex >= 0 && range.startIndex < points.length) {
        result.add(
          PathsSubPathSpan(
            groupIndex: points[range.startIndex].subPathIndex,
            startLen: range.startLen,
            endLen: range.endLen,
            isClosed: range.isClosed,
          ),
        );
      }
    }
    return result;
  }

  RTree<PathsSegment> _buildRTree() {
    final tree = RTree<PathsSegment>((e) => e.curve.boundary);
    tree.addAll(segList);
    return tree;
  }

  /// 当前虚线配置对应的可见长度范围
  List<DoubleRange> get dashRanges {
    final dash = owner.dash;
    if (identical(_dashRangeDash, dash)) {
      return _dashRanges;
    }
    _dashRangeDash = dash;
    return _dashRanges = List.unmodifiable(
      PathHelper.dashRanges(totalLength, dash),
    );
  }

  /// 根据长度范围生成可绘制路径（LRU 缓存 + 有序范围双指针扫描）
  Path? pathForRanges(List<DoubleRange> ranges) {
    if (ranges.isEmpty || segList.isEmpty || totalLength <= kAccuracy) {
      return null;
    }
    final lookupKey = _RangeCacheKey.lookup(ranges);
    final cached = _getLru(_pathRangeCache, lookupKey);
    if (cached != null) {
      return cached;
    }

    final path = Path();
    if (!appendRangesToPath(path, ranges)) {
      return null;
    }
    _putLru(_pathRangeCache, lookupKey.snapshot(), path);
    return path;
  }

  /// 将有序长度范围追加到目标 [path]（双指针推进，避免逐段二分）
  @internal
  bool appendRangesToPath(Path path, List<DoubleRange> ranges) {
    if (ranges.isEmpty || segList.isEmpty || totalLength <= kAccuracy) {
      return false;
    }
    bool hasPath = false;
    int spanCursor = 0;
    int segCursor = 0;
    double prevStart = -1;

    for (var r = 0; r < ranges.length; r++) {
      final range = ranges[r];
      final start = range.start <= 0.0 ? 0.0 : (range.start >= totalLength ? totalLength : range.start);
      final end = range.end <= 0.0 ? 0.0 : (range.end >= totalLength ? totalLength : range.end);
      if (end - start <= kAccuracy) {
        continue;
      }
      if (start < prevStart - kAccuracy) {
        spanCursor = _firstSpanIndex(start);
        segCursor = 0;
      } else {
        while (spanCursor < _subPathSpans.length && _subPathSpans[spanCursor].endLen <= start + kAccuracy) {
          spanCursor++;
          segCursor = 0;
        }
      }
      prevStart = start;

      var spanIndex = spanCursor;
      var localSegStart = segCursor;
      while (spanIndex < _subPathSpans.length) {
        final sub = _subPathSpans[spanIndex];
        if (sub.startLen >= end - kAccuracy) {
          break;
        }
        if (sub.endLen > start + kAccuracy) {
          final partStart = math.max(start, sub.startLen);
          final partEnd = math.min(end, sub.endLen);
          final nextSeg = _appendSpanRange(path, partStart, partEnd, sub, spanIndex, startSegIndex: localSegStart);
          if (nextSeg >= 0) {
            hasPath = true;
          }
          if (spanIndex == spanCursor && partEnd < sub.endLen - kAccuracy) {
            segCursor = nextSeg >= 0 ? nextSeg : localSegStart;
          }
        }
        spanIndex++;
        localSegStart = 0;
      }
    }
    return hasPath;
  }

  /// 无虚线动画前缀路径（单调推进仅追加新增完整段，不污染 64 槽稳态缓存）
  @internal
  Path? prefixPath(double drawLen) {
    if (drawLen <= kAccuracy || segList.isEmpty || totalLength <= kAccuracy) {
      return null;
    }
    if (drawLen >= totalLength - kAccuracy) {
      return fullPath;
    }
    final lastLen = _animPrefixLastLen;
    if (lastLen != null && (drawLen - lastLen).abs() <= kAccuracy && _animPrefixLastPath != null) {
      return _animPrefixLastPath;
    }

    if (_animPrefixCompletedPath == null || drawLen < _animPrefixCompletedLen - kAccuracy) {
      _animPrefixCompletedPath = Path();
      _animPrefixSpanIdx = 0;
      _animPrefixSegIdx = 0;
      _animPrefixCompletedLen = 0;
      _animPrefixPenX = null;
      _animPrefixPenY = null;
      _animPrefixSpanStarted = false;
    }

    final completed = _animPrefixCompletedPath!;
    while (_animPrefixSpanIdx < _subPathSpans.length) {
      final sub = _subPathSpans[_animPrefixSpanIdx];
      final group = segGroups[sub.groupIndex];
      var brokeMidSpan = false;
      while (_animPrefixSegIdx < group.length) {
        final seg = group[_animPrefixSegIdx];
        if (seg.endLen > drawLen + kAccuracy) {
          brokeMidSpan = true;
          break;
        }
        final appended = PathHelper.appendLengthCurveToPath(
          completed,
          seg.curve,
          0.0,
          seg.length,
          moveToStart: !_animPrefixSpanStarted,
          curveLength: seg.length,
          penX: _animPrefixPenX,
          penY: _animPrefixPenY,
        );
        if (appended != null) {
          _animPrefixSpanStarted = true;
          _animPrefixPenX = appended.endX;
          _animPrefixPenY = appended.endY;
        }
        _animPrefixCompletedLen = seg.endLen;
        _animPrefixSegIdx++;
      }
      if (brokeMidSpan) {
        break;
      }
      if (_animPrefixSpanStarted && sub.isClosed) {
        completed.close();
      }
      _animPrefixSpanIdx++;
      _animPrefixSegIdx = 0;
      _animPrefixSpanStarted = false;
      _animPrefixPenX = null;
      _animPrefixPenY = null;
    }

    Path? framePath;
    if (_animPrefixSpanIdx < _subPathSpans.length) {
      final sub = _subPathSpans[_animPrefixSpanIdx];
      final group = segGroups[sub.groupIndex];
      if (_animPrefixSegIdx < group.length) {
        final seg = group[_animPrefixSegIdx];
        final partialEnd = drawLen - seg.startLen;
        if (partialEnd > kAccuracy) {
          framePath = Path.from(completed);
          PathHelper.appendLengthCurveToPath(
            framePath,
            seg.curve,
            0.0,
            partialEnd,
            moveToStart: !_animPrefixSpanStarted,
            curveLength: seg.length,
            penX: _animPrefixPenX,
            penY: _animPrefixPenY,
          );
        }
      }
    }
    framePath ??= _animPrefixCompletedLen > kAccuracy ? Path.from(completed) : null;
    _animPrefixLastLen = drawLen;
    _animPrefixLastPath = framePath;
    return framePath;
  }

  /// 虚线动画增量绘制（完整 dash 仅构建一次，每帧仅处理新增完整 dash 与末尾 1 段）
  @internal
  void drawDashPrefix(Canvas2 canvas, Paint paint, double drawLen) {
    if (drawLen <= kAccuracy || segList.isEmpty || totalLength <= kAccuracy) {
      return;
    }
    final ranges = dashRanges;
    if (ranges.isEmpty) {
      return;
    }
    if (drawLen >= totalLength - kAccuracy) {
      final fullDash = pathForRanges(ranges);
      if (fullDash != null) {
        canvas.drawPath(fullDash, paint);
      }
      return;
    }

    final dash = owner.dash;
    if (!identical(_animDashPattern, dash) ||
        _animDashCompletedPath == null ||
        drawLen < _animDashCompletedLen - kAccuracy) {
      _animDashPattern = dash;
      _animDashCompletedPath = Path();
      _animDashHasCompleted = false;
      _animDashCount = 0;
      _animDashSpanIdx = 0;
      _animDashSegIdx = 0;
      _animDashCompletedLen = 0;
      _animDashLastLen = null;
      _animDashLastPartialPath = null;
    }

    final completed = _animDashCompletedPath!;
    while (_animDashCount < ranges.length) {
      final r = ranges[_animDashCount];
      if (r.end > drawLen + kAccuracy) {
        break;
      }
      if (_appendSingleRangeWithCursors(completed, r.start, r.end, updateDashCursors: true)) {
        _animDashHasCompleted = true;
      }
      _animDashCompletedLen = r.end;
      _animDashCount++;
    }

    Path? partialPath;
    if (_animDashCount < ranges.length) {
      final r = ranges[_animDashCount];
      if (drawLen - r.start > kAccuracy) {
        if (_animDashLastLen != null && (drawLen - _animDashLastLen!).abs() <= kAccuracy) {
          partialPath = _animDashLastPartialPath;
        } else {
          final p = Path();
          if (_appendSingleRangeWithCursors(p, r.start, drawLen, updateDashCursors: false)) {
            partialPath = p;
          }
          _animDashLastLen = drawLen;
          _animDashLastPartialPath = partialPath;
        }
      }
    }

    if (_animDashHasCompleted && partialPath != null) {
      if (paint.color.a < 1.0) {
        final combined = Path.from(completed)..addPath(partialPath, Offset.zero);
        canvas.drawPath(combined, paint);
      } else {
        canvas.drawPath(completed, paint);
        canvas.drawPath(partialPath, paint);
      }
    } else if (_animDashHasCompleted) {
      canvas.drawPath(completed, paint);
    } else if (partialPath != null) {
      canvas.drawPath(partialPath, paint);
    }
  }

  bool _appendSingleRangeWithCursors(
    Path path,
    double rawStart,
    double rawEnd, {
    required bool updateDashCursors,
  }) {
    final start = rawStart <= 0.0 ? 0.0 : (rawStart >= totalLength ? totalLength : rawStart);
    final end = rawEnd <= 0.0 ? 0.0 : (rawEnd >= totalLength ? totalLength : rawEnd);
    if (end - start <= kAccuracy) {
      return false;
    }
    var spanIdx = _animDashSpanIdx;
    var segIdx = _animDashSegIdx;
    while (spanIdx < _subPathSpans.length && _subPathSpans[spanIdx].endLen <= start + kAccuracy) {
      spanIdx++;
      segIdx = 0;
    }
    var curSpan = spanIdx;
    var curSeg = segIdx;
    var hasPath = false;
    while (curSpan < _subPathSpans.length) {
      final sub = _subPathSpans[curSpan];
      if (sub.startLen >= end - kAccuracy) {
        break;
      }
      if (sub.endLen > start + kAccuracy) {
        final partStart = math.max(start, sub.startLen);
        final partEnd = math.min(end, sub.endLen);
        final nextSeg = _appendSpanRange(path, partStart, partEnd, sub, curSpan, startSegIndex: curSeg);
        if (nextSeg >= 0) {
          hasPath = true;
          if (updateDashCursors && partEnd < sub.endLen - kAccuracy) {
            _animDashSpanIdx = curSpan;
            _animDashSegIdx = nextSeg;
            return true;
          }
        }
      }
      curSpan++;
      curSeg = 0;
    }
    if (updateDashCursors) {
      _animDashSpanIdx = curSpan;
      _animDashSegIdx = 0;
    }
    return hasPath;
  }

  /// 虚线折线动画前缀点数据（使用单槽瞬态缓存，不污染 64 槽稳态缓存）
  @internal
  Float32List? linePointsForDashPrefix(double drawLen) {
    if (drawLen <= kAccuracy || segList.isEmpty || totalLength <= kAccuracy) {
      return null;
    }
    final ranges = dashRanges;
    if (ranges.isEmpty) {
      return null;
    }
    if (drawLen >= totalLength - kAccuracy) {
      return linePointsForRanges(ranges);
    }
    final dash = owner.dash;
    if (identical(_animLinePattern, dash) &&
        _animLineLastLen != null &&
        (drawLen - _animLineLastLen!).abs() <= kAccuracy) {
      return _animLineLastPoints;
    }
    final visible = visibleDashRanges(drawLen);
    final built = _buildLinePointsForRanges(visible);
    _animLinePattern = dash;
    _animLineLastLen = drawLen;
    _animLineLastPoints = built;
    return built;
  }

  /// 根据长度范围生成直线绘制点数据
  Float32List? linePointsForRanges(List<DoubleRange> ranges) {
    if (ranges.isEmpty || segList.isEmpty || totalLength <= kAccuracy) {
      return null;
    }
    final lookupKey = _RangeCacheKey.lookup(ranges);
    final cached = _getLru(_lineRangeCache, lookupKey);
    if (cached != null) {
      return cached;
    }

    final raw = _buildLinePointsForRanges(ranges);
    if (raw == null) {
      return null;
    }
    _putLru(_lineRangeCache, lookupKey.snapshot(), raw);
    return raw;
  }

  Float32List? _buildLinePointsForRanges(List<DoubleRange> ranges) {
    if (ranges.isEmpty) {
      return null;
    }
    final coords = <double>[];
    if (allIsLine) {
      // 纯直线路径直接读取几何片段，完全不触发密集点采样
      int spanCursor = 0;
      double prevStart = -1;
      for (var r = 0; r < ranges.length; r++) {
        final range = ranges[r];
        final start = range.start <= 0.0 ? 0.0 : (range.start >= totalLength ? totalLength : range.start);
        final end = range.end <= 0.0 ? 0.0 : (range.end >= totalLength ? totalLength : range.end);
        if (end - start <= kAccuracy) {
          continue;
        }
        if (start < prevStart - kAccuracy) {
          spanCursor = _firstSpanIndex(start);
        } else {
          while (spanCursor < _subPathSpans.length && _subPathSpans[spanCursor].endLen <= start + kAccuracy) {
            spanCursor++;
          }
        }
        prevStart = start;
        var idx = spanCursor;
        while (idx < _subPathSpans.length) {
          final sub = _subPathSpans[idx++];
          if (sub.startLen >= end - kAccuracy) {
            break;
          }
          if (sub.endLen > start + kAccuracy) {
            _appendStraightLineCoords(coords, math.max(start, sub.startLen), math.min(end, sub.endLen), sub);
          }
        }
      }
    } else {
      final data = _ensureSampled();
      if (data.pointCount < 2) {
        return null;
      }
      final subRanges = data.subPathRanges;
      int subCursor = 0;
      double prevStart = -1;
      for (var r = 0; r < ranges.length; r++) {
        final range = ranges[r];
        final start = range.start <= 0.0 ? 0.0 : (range.start >= totalLength ? totalLength : range.start);
        final end = range.end <= 0.0 ? 0.0 : (range.end >= totalLength ? totalLength : range.end);
        if (end - start <= kAccuracy) {
          continue;
        }
        if (start < prevStart - kAccuracy) {
          subCursor = _firstSubPathIndex(start);
        } else {
          while (subCursor < subRanges.length && subRanges[subCursor].endLen <= start + kAccuracy) {
            subCursor++;
          }
        }
        prevStart = start;
        var idx = subCursor;
        while (idx < subRanges.length) {
          final sub = subRanges[idx++];
          if (sub.startLen >= end - kAccuracy) {
            break;
          }
          if (sub.endLen > start + kAccuracy) {
            _appendSampledLineCoords(coords, data, math.max(start, sub.startLen), math.min(end, sub.endLen), sub);
          }
        }
      }
    }
    if (coords.isEmpty) {
      return null;
    }
    final raw = Float32List(coords.length);
    for (var i = 0; i < coords.length; i++) {
      raw[i] = coords[i];
    }
    return raw;
  }

  /// 返回指定子路径长度范围内的采样点（包含按长度插值的首尾点）
  List<PathPoint> pointsInRange(double start, double end, PathSampleRange sub) {
    if (end - start <= kAccuracy) {
      return const [];
    }
    final data = _ensureSampled();
    final startPoint = _sampleAtLengthInRange(start, sub);
    final endPoint = _sampleAtLengthInRange(end, sub);
    if (startPoint == null || endPoint == null) {
      return const [];
    }
    final result = <PathPoint>[startPoint];
    for (var i = _firstPointIndexAtOrAfter(start + kAccuracy, sub); i <= sub.endIndex; i++) {
      if (data.globalLenAt(i) >= end - kAccuracy) {
        break;
      }
      result.add(data.pointAt(i));
    }
    if (endPoint.globalLen - result.last.globalLen > kAccuracy) {
      result.add(endPoint);
    }
    return result;
  }

  /// 根据长度范围和线宽函数生成变宽填充轮廓
  ///
  /// [widthByPercent] 返回完整线宽（像素），入参为 0~1 的路径长度百分比。
  Path? ribbonPathForRanges(List<DoubleRange> ranges, PathWidthByPercent widthByPercent) {
    if (ranges.isEmpty) {
      return null;
    }
    final data = _ensureSampled();
    if (data.pointCount < 2) {
      return null;
    }
    if (!identical(_ribbonWidth, widthByPercent)) {
      clearRibbonCache();
      _ribbonWidth = widthByPercent;
    }
    final lookupKey = _RangeCacheKey.lookup(ranges);
    final cached = _getLru(_ribbonRangeCache, lookupKey);
    if (cached != null) {
      return cached;
    }
    final path = Path();
    if (!appendRibbonRangesToPath(path, ranges, widthByPercent)) {
      return null;
    }
    _putLru(_ribbonRangeCache, lookupKey.snapshot(), path);
    return path;
  }

  /// 将有序长度范围的变宽填充轮廓追加到目标 [path]（双指针推进，不写入 64 槽缓存）
  @internal
  bool appendRibbonRangesToPath(Path path, List<DoubleRange> ranges, PathWidthByPercent widthByPercent) {
    if (ranges.isEmpty) {
      return false;
    }
    final data = _ensureSampled();
    if (data.pointCount < 2) {
      return false;
    }
    final subRanges = data.subPathRanges;
    var hasPath = false;
    int subCursor = 0;
    double prevStart = -1;
    for (var r = 0; r < ranges.length; r++) {
      final range = ranges[r];
      final start = range.start <= 0.0 ? 0.0 : (range.start >= totalLength ? totalLength : range.start);
      final end = range.end <= 0.0 ? 0.0 : (range.end >= totalLength ? totalLength : range.end);
      if (end - start <= kAccuracy) {
        continue;
      }
      if (start < prevStart - kAccuracy) {
        subCursor = _firstSubPathIndex(start);
      } else {
        while (subCursor < subRanges.length && subRanges[subCursor].endLen <= start + kAccuracy) {
          subCursor++;
        }
      }
      prevStart = start;
      var idx = subCursor;
      while (idx < subRanges.length) {
        final sub = subRanges[idx++];
        if (sub.startLen >= end - kAccuracy) {
          break;
        }
        if (sub.endLen > start + kAccuracy) {
          if (_appendRibbon(
            path,
            data,
            math.max(start, sub.startLen),
            math.min(end, sub.endLen),
            sub,
            widthByPercent,
          )) {
            hasPath = true;
          }
        }
      }
    }
    return hasPath;
  }

  /// 线宽回调的外部依赖更新后由图形重建流程调用
  void clearRibbonCache() {
    _ribbonWidth = null;
    _ribbonRangeCache.clear();
  }

  /// 清理路径/直线/虚线/动画等全部派生渲染缓存（用于虚线变更或释放）
  @internal
  void clearRenderCaches() {
    _pathRangeCache.clear();
    _lineRangeCache.clear();
    clearRibbonCache();
    _animPrefixCompletedPath = null;
    _animPrefixLastLen = null;
    _animPrefixLastPath = null;
    _animDashPattern = null;
    _animDashCompletedPath = null;
    _animDashHasCompleted = false;
    _animDashCount = 0;
    _animDashLastLen = null;
    _animDashLastPartialPath = null;
    _animLineLastLen = null;
    _animLinePattern = null;
    _animLineLastPoints = null;
  }

  /// 将指定范围按左右偏移点追加为闭合填充轮廓（直接读取 SoA 缓冲并写入定长列表）
  bool _appendRibbon(
    Path path,
    PathsSampleData data,
    double start,
    double end,
    PathSampleRange sub,
    PathWidthByPercent widthByPercent,
  ) {
    if (end - start <= kAccuracy) {
      return false;
    }
    final startPoint = _sampleAtLengthInRange(start, sub);
    final endPoint = _sampleAtLengthInRange(end, sub);
    if (startPoint == null || endPoint == null) {
      return false;
    }

    final midStart = _firstPointIndexAtOrAfter(start + kAccuracy, sub);
    var midEnd = midStart;
    while (midEnd <= sub.endIndex && data.globalLenAt(midEnd) < end - kAccuracy) {
      midEnd++;
    }
    final midCount = midEnd - midStart;
    final lastLenBeforeEnd = midCount > 0 ? data.globalLenAt(midEnd - 1) : startPoint.globalLen;
    final includeEnd = endPoint.globalLen - lastLenBeforeEnd > kAccuracy;
    final count = 1 + midCount + (includeEnd ? 1 : 0);
    if (count < 2) {
      return false;
    }

    final isFullClosed = sub.isClosed && start <= sub.startLen + kAccuracy && end >= sub.endLen - kAccuracy;
    final invTotalLen = totalLength <= kAccuracy ? 0.0 : 1.0 / totalLength;
    final List<Offset> left;
    final List<Offset> right;
    final int rightBase;
    if (isFullClosed) {
      left = List<Offset>.filled(count, Offset.zero);
      right = List<Offset>.filled(count, Offset.zero);
      rightBase = count - 1;
    } else {
      left = List<Offset>.filled(count * 2, Offset.zero);
      right = left;
      rightBase = count * 2 - 1;
    }

    void writeSample(int k, double px, double py, double nx, double ny, double globalLen) {
      // 闭合接缝沿用起点宽度，保证首尾偏移点重合
      final length = sub.isClosed && globalLen >= sub.endLen - kAccuracy ? sub.startLen : globalLen;
      final rawPercent = length * invTotalLen;
      final percent = rawPercent <= 0.0 ? 0.0 : (rawPercent >= 1.0 ? 1.0 : rawPercent);
      final width = widthByPercent(percent);
      final half = width.isFinite && width > 0 ? width * 0.5 : 0.0;
      final ox = nx * half;
      final oy = ny * half;
      left[k] = Offset(px + ox, py + oy);
      right[rightBase - k] = Offset(px - ox, py - oy);
    }

    writeSample(
      0,
      startPoint.position.dx,
      startPoint.position.dy,
      startPoint.normal.dx,
      startPoint.normal.dy,
      startPoint.globalLen,
    );
    var outIdx = 1;
    for (var i = midStart; i < midEnd; i++) {
      writeSample(
        outIdx++,
        data.xAt(i),
        data.yAt(i),
        -data.tanYAt(i),
        data.tanXAt(i),
        data.globalLenAt(i),
      );
    }
    if (includeEnd) {
      writeSample(
        outIdx,
        endPoint.position.dx,
        endPoint.position.dy,
        endPoint.normal.dx,
        endPoint.normal.dy,
        endPoint.globalLen,
      );
    }

    if (isFullClosed) {
      path.addPolygon(left, true);
      path.addPolygon(right, true);
      return true;
    }
    path.addPolygon(left, true);
    return true;
  }

  /// 根据当前动画终点裁剪虚线可见范围
  List<DoubleRange> visibleDashRanges(double endLength) {
    final ranges = dashRanges;
    if (ranges.isEmpty || endLength <= 0) {
      return const [];
    }
    if (endLength >= totalLength - kAccuracy) {
      return ranges;
    }
    final result = <DoubleRange>[];
    for (final range in ranges) {
      if (range.start >= endLength - kAccuracy) {
        break;
      }
      final end = math.min(range.end, endLength);
      if (end - range.start > kAccuracy) {
        result.add(DoubleRange(range.start, end));
      }
    }
    return result;
  }

  /// 将指定长度范围追加到路径对象（无密集采样依赖，返回最后处理的片段索引，未追加返回 -1）
  int _appendSpanRange(
    Path path,
    double start,
    double end,
    PathsSubPathSpan sub,
    int spanIndex, {
    int startSegIndex = 0,
  }) {
    if (end - start <= kAccuracy) {
      return -1;
    }

    bool hasPath = false;
    double? penX;
    double? penY;
    final group = segGroups[sub.groupIndex];
    var i = startSegIndex;
    if (i < 0 || i >= group.length || group[i].startLen > start + kAccuracy) {
      i = _firstSegmentIndexAtOrAfter(group, start);
    } else {
      while (i < group.length && group[i].endLen <= start + kAccuracy) {
        i++;
      }
    }
    var lastUsedSeg = i;
    for (; i < group.length; i++) {
      final seg = group[i];
      if (seg.startLen >= end - kAccuracy) {
        break;
      }
      lastUsedSeg = i;
      final partStart = math.max(start, seg.startLen) - seg.startLen;
      final partEnd = math.min(end, seg.endLen) - seg.startLen;
      final appended = PathHelper.appendLengthCurveToPath(
        path,
        seg.curve,
        partStart,
        partEnd,
        moveToStart: !hasPath,
        curveLength: seg.length,
        penX: penX,
        penY: penY,
      );
      if (appended != null) {
        hasPath = true;
        penX = appended.endX;
        penY = appended.endY;
      }
    }
    if (hasPath) {
      if (sub.isClosed && start <= sub.startLen + kAccuracy && end >= sub.endLen - kAccuracy) {
        path.close();
      }
      return lastUsedSeg;
    }

    if (hasSampledPoints && spanIndex >= 0 && spanIndex < subPathRanges.length) {
      final sampleSub = subPathRanges[spanIndex];
      final startPoint = _sampleAtLengthInRange(start, sampleSub);
      final endPoint = _sampleAtLengthInRange(end, sampleSub);
      if (startPoint != null && endPoint != null) {
        path.moveTo(startPoint.position.dx, startPoint.position.dy);
        path.lineTo(endPoint.position.dx, endPoint.position.dy);
        return lastUsedSeg;
      }
    }
    return -1;
  }

  int _firstSpanIndex(double length) {
    var low = 0;
    var high = _subPathSpans.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (_subPathSpans[mid].endLen <= length + kAccuracy) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  /// 按全局长度直接计算路径坐标（不触发全路径密集采样，供 labelIsFollow 等单点查询使用）
  Offset? positionAtLength(double length) {
    if (_subPathSpans.isEmpty) {
      return segList.isEmpty ? null : segList.first.curve.start;
    }
    final target = length <= 0.0 ? 0.0 : (length >= totalLength ? totalLength : length);
    var low = 0;
    var high = _subPathSpans.length - 1;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (_subPathSpans[mid].endLen < target) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    final sub = _subPathSpans[low];
    final group = segGroups[sub.groupIndex];
    if (group.isEmpty) {
      return null;
    }
    if (target <= sub.startLen + kAccuracy) {
      return group.first.curve.start;
    }
    if (target >= sub.endLen - kAccuracy) {
      return group.last.curve.end;
    }
    final segIdx = _firstSegmentIndexAtOrAfter(group, target).clamp(0, group.length - 1);
    final seg = group[segIdx];
    final curve = seg.curve;
    final segLen = seg.length;
    if (segLen <= kAccuracy) {
      return curve.start;
    }
    final localLen = (target - seg.startLen).clamp(0.0, segLen);
    if (curve.isLine) {
      final t = localLen / segLen;
      return Offset(
        curve.start.dx + (curve.end.dx - curve.start.dx) * t,
        curve.start.dy + (curve.end.dy - curve.start.dy) * t,
      );
    }
    return curve.pointAtLength(localLen);
  }

  /// 按全局长度定位子路径并采样，共用范围裁剪的取点规则
  PathPoint? sampleAtLength(double length) {
    final data = _ensureSampled();
    if (data.pointCount == 0) {
      return null;
    }
    final subRanges = data.subPathRanges;
    final target = length.clamp(0.0, totalLength);
    var low = 0;
    var high = subRanges.length - 1;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (subRanges[mid].endLen < target) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return _sampleAtLengthInRange(target, subRanges[low]);
  }

  /// 在指定子路径范围内按长度采样路径点
  PathPoint? _sampleAtLengthInRange(double length, PathSampleRange sub) {
    final data = _ensureSampled();
    final count = data.pointCount;
    if (count == 0 || sub.startIndex < 0 || sub.endIndex >= count) {
      return null;
    }
    final target = length.clamp(sub.startLen, sub.endLen);
    if (sub.endIndex <= sub.startIndex || sub.endLen - sub.startLen <= kAccuracy) {
      return data.pointAt(sub.startIndex);
    }
    if (target <= sub.startLen + kAccuracy) {
      return data.pointAt(sub.startIndex);
    }
    if (target >= sub.endLen - kAccuracy) {
      return data.pointAt(sub.endIndex);
    }

    final lenIdx = data.lengthIndex;
    int low = sub.startIndex;
    int high = sub.endIndex;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (lenIdx[mid] < target) {
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    final upperIndex = low.clamp(sub.startIndex + 1, sub.endIndex);
    final lowerIndex = upperIndex - 1;
    final startGlobalLen = lenIdx[lowerIndex];
    final endGlobalLen = lenIdx[upperIndex];
    if ((target - startGlobalLen).abs() <= kAccuracy) {
      return data.pointAt(lowerIndex);
    }
    if ((endGlobalLen - target).abs() <= kAccuracy) {
      return data.pointAt(upperIndex);
    }
    final distance = endGlobalLen - startGlobalLen;
    if (distance <= kAccuracy) {
      return data.pointAt(upperIndex);
    }
    final t = ((target - startGlobalLen) / distance).clamp(0.0, 1.0);
    final sTanX = data.tanXAt(lowerIndex);
    final sTanY = data.tanYAt(lowerIndex);
    final eTanX = data.tanXAt(upperIndex);
    final eTanY = data.tanYAt(upperIndex);
    final lx = sTanX + (eTanX - sTanX) * t;
    final ly = sTanY + (eTanY - sTanY) * t;
    final tanDist = math.sqrt(lx * lx + ly * ly);
    final double tanX;
    final double tanY;
    if (tanDist <= kAccuracy || !tanDist.isFinite) {
      tanX = eTanX;
      tanY = eTanY;
    } else {
      tanX = lx / tanDist;
      tanY = ly / tanDist;
    }
    final subPathIndex = data.subPathIndexAt(lowerIndex);
    final group = segGroups[subPathIndex];
    final segment = group[_firstSegmentIndexAtOrAfter(group, target).clamp(0, group.length - 1)];
    final curve = segment.curve;
    final segLen = segment.length;
    final localLen = (target - segment.startLen).clamp(0.0, segLen);
    final Offset position;
    if (curve.isLine) {
      final lt = segLen <= kAccuracy ? 0.0 : localLen / segLen;
      position = Offset(
        curve.start.dx + (curve.end.dx - curve.start.dx) * lt,
        curve.start.dy + (curve.end.dy - curve.start.dy) * lt,
      );
    } else {
      position = curve.pointAtLength(localLen);
    }
    return PathPoint(
      position: position,
      tangent: Offset(tanX, tanY),
      normal: Offset(-tanY, tanX),
      globalLen: target,
      localLen: localLen,
      subPathIndex: subPathIndex,
      curveIndex: segment.index,
    );
  }

  /// 将曲线采样范围内的折线坐标直接写入扁平浮点缓冲
  void _appendSampledLineCoords(
    List<double> coords,
    PathsSampleData data,
    double start,
    double end,
    PathSampleRange sub,
  ) {
    if (end - start <= kAccuracy) {
      return;
    }
    final startPoint = _sampleAtLengthInRange(start, sub);
    final endPoint = _sampleAtLengthInRange(end, sub);
    if (startPoint == null || endPoint == null) {
      return;
    }

    var prevX = startPoint.position.dx;
    var prevY = startPoint.position.dy;
    for (var i = _firstPointIndexAtOrAfter(start + kAccuracy, sub); i <= sub.endIndex; i++) {
      if (data.globalLenAt(i) >= end - kAccuracy) {
        break;
      }
      final x = data.xAt(i);
      final y = data.yAt(i);
      final dx = x - prevX;
      final dy = y - prevY;
      if (dx * dx + dy * dy > _distancePrecisionSquared) {
        coords
          ..add(prevX)
          ..add(prevY)
          ..add(x)
          ..add(y);
        prevX = x;
        prevY = y;
      }
    }
    final endX = endPoint.position.dx;
    final endY = endPoint.position.dy;
    final dx = endX - prevX;
    final dy = endY - prevY;
    if (dx * dx + dy * dy > _distancePrecisionSquared) {
      coords
        ..add(prevX)
        ..add(prevY)
        ..add(endX)
        ..add(endY);
    }
  }

  /// 纯直线路径直接按片段线性插值写入坐标，跳过采样点集、二分与 PathPoint 构造
  void _appendStraightLineCoords(
    List<double> coords,
    double start,
    double end,
    PathsSubPathSpan sub,
  ) {
    final group = segGroups[sub.groupIndex];
    for (var i = _firstSegmentIndexAtOrAfter(group, start); i < group.length; i++) {
      final segment = group[i];
      if (segment.startLen >= end - kAccuracy) {
        break;
      }
      final segLen = segment.length;
      if (segLen <= kAccuracy) {
        continue;
      }
      final fromLen = math.max(start, segment.startLen) - segment.startLen;
      final toLen = math.min(end, segment.endLen) - segment.startLen;
      if (toLen - fromLen <= kAccuracy) {
        continue;
      }
      final p0 = segment.curve.start;
      final p1 = segment.curve.end;
      final dx = p1.dx - p0.dx;
      final dy = p1.dy - p0.dy;
      final invLen = 1.0 / segLen;
      final t0 = fromLen * invLen;
      final t1 = toLen * invLen;
      final sx = p0.dx + dx * t0;
      final sy = p0.dy + dy * t0;
      final ex = p0.dx + dx * t1;
      final ey = p0.dy + dy * t1;
      final ddx = ex - sx;
      final ddy = ey - sy;
      if (ddx * ddx + ddy * ddy <= _distancePrecisionSquared) {
        continue;
      }
      coords
        ..add(sx)
        ..add(sy)
        ..add(ex)
        ..add(ey);
    }
  }

  int _firstSubPathIndex(double length) {
    final ranges = subPathRanges;
    var low = 0;
    var high = ranges.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (ranges[mid].endLen <= length + kAccuracy) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  int _firstPointIndexAtOrAfter(double length, PathSampleRange sub) {
    final lenIdx = lengthIndex;
    var low = sub.startIndex;
    var high = sub.endIndex;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (lenIdx[mid] < length) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  int _firstSegmentIndexAtOrAfter(List<PathsSegment> group, double length) {
    var low = 0;
    var high = group.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (group[mid].endLen <= length + kAccuracy) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  static V? _getLru<V>(Map<_RangeCacheKey, V> cache, _RangeCacheKey key) {
    final value = cache[key];
    if (value == null) {
      return null;
    }
    if (cache.length >= _maxRangeCacheEntries ~/ 2 && cache.keys.last != key) {
      // 仅在缓存较满且非最近条目时提升至队尾，并使用 snapshot 键防止外部列表变更污染键
      cache.remove(key);
      cache[key.snapshot()] = value;
    }
    return value;
  }

  static void _putLru<V>(Map<_RangeCacheKey, V> cache, _RangeCacheKey key, V value) {
    if (cache.length >= _maxRangeCacheEntries) {
      cache.remove(cache.keys.first);
    }
    cache[key] = value;
  }
}

/// 基于结构值的范围缓存键，避免每帧拼接大字符串
final class _RangeCacheKey {
  final List<DoubleRange> ranges;
  @override
  final int hashCode;

  _RangeCacheKey._(this.ranges, this.hashCode);

  factory _RangeCacheKey.lookup(List<DoubleRange> ranges) {
    return _RangeCacheKey._(ranges, _computeHash(ranges));
  }

  _RangeCacheKey snapshot() {
    return _RangeCacheKey._(List<DoubleRange>.unmodifiable(ranges), hashCode);
  }

  static int _computeHash(List<DoubleRange> ranges) {
    var hash = ranges.length;
    for (var i = 0; i < ranges.length; i++) {
      final r = ranges[i];
      hash = Object.hash(hash, r.start, r.end);
    }
    return hash;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! _RangeCacheKey || other.hashCode != hashCode || other.ranges.length != ranges.length) {
      return false;
    }
    for (var i = 0; i < ranges.length; i++) {
      if (ranges[i].start != other.ranges[i].start || ranges[i].end != other.ranges[i].end) {
        return false;
      }
    }
    return true;
  }
}
