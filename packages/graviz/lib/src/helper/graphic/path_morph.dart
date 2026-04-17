import 'dart:collection';
import 'dart:ui';

import 'package:collection/collection.dart' show HeapPriorityQueue;
import 'package:dart_graph/dart_graph.dart';

final class PathMorph {
  static const int _minCurveCount = 8;
  static const int _heapSplitThreshold = 64;
  static const double _epsilon = 1e-6;

  final List<Curve> startCurves;
  final List<Curve> endCurves;
  late final List<_SubPath> _startList;
  late final List<_SubPath> _endList;

  /// 同一形变器每帧只产生一条可绘制路径，复用实例避免持续分配
  final Path _reusablePath = Path();

  Path lerp(double t, [bool close = false, Path? out]) {
    if (_startList.length != _endList.length) {
      throw StateError('PathMorph sub path count must be the same.');
    }
    final progress = t.isFinite ? t.clamp(0.0, 1.0).toDouble() : 0.0;
    final resultPath = out ?? _reusablePath;
    resultPath.reset();
    final count = _startList.length;
    for (var i = 0; i < count; i++) {
      final startSubPath = _startList[i];
      final endSubPath = _endList[i];
      _addLerpSubPath(resultPath, startSubPath, endSubPath, progress, close);
    }
    return resultPath;
  }

  PathMorph(Iterable<Curve> startCurves, Iterable<Curve> endCurves)
    : startCurves = List.unmodifiable(startCurves),
      endCurves = List.unmodifiable(endCurves) {
    _initFromSegments(this.startCurves, this.endCurves);
  }

  PathMorph.fromSegments(
    Iterable<Curve?> startSegments,
    Iterable<Curve?> endSegments,
  ) : startCurves = List.unmodifiable(startSegments.whereType<Curve>()),
      endCurves = List.unmodifiable(endSegments.whereType<Curve>()) {
    _initFromSegments(startSegments, endSegments);
  }

  void _initFromSegments(
    Iterable<Curve?> startSegments,
    Iterable<Curve?> endSegments,
  ) {
    final startList = _buildSubPaths(startSegments);
    final endList = _buildSubPaths(endSegments);

    _adjustSubPathCount(startList, endList);
    for (var i = 0; i < startList.length; i++) {
      _adjustSinglePathBorder(startList[i], endList[i]);
      _alignSubPaths(startList[i], endList[i]);
    }
    _startList = startList;
    _endList = endList;
  }

  List<_SubPath> _buildSubPaths(Iterable<Curve?> segments) {
    final result = <_SubPath>[];
    var current = <Curve>[];

    void flush() {
      if (current.isEmpty) {
        return;
      }
      result.add(_SubPath(_splitToCount(current, _minCurveCount)));
      current = <Curve>[];
    }

    for (final curve in segments) {
      if (curve == null) {
        flush();
        continue;
      }
      if (!_isFiniteCurve(curve)) {
        continue;
      }
      if (current.isNotEmpty && !_near(current.last.end, curve.start)) {
        flush();
      }
      current.add(curve);
    }
    flush();
    return result;
  }

  void _adjustSubPathCount(List<_SubPath> startList, List<_SubPath> endList) {
    if (startList.isEmpty && endList.isEmpty) {
      return;
    }
    if (startList.isEmpty) {
      startList.addAll(
        endList.map((e) => _SubPath.collapsed(_subPathCenter(e), e.length)),
      );
      return;
    }
    if (endList.isEmpty) {
      endList.addAll(
        startList.map((e) => _SubPath.collapsed(_subPathCenter(e), e.length)),
      );
      return;
    }

    while (startList.length < endList.length) {
      final target = endList[startList.length];
      startList.add(_SubPath.collapsed(_subPathCenter(target), target.length));
    }
    while (endList.length < startList.length) {
      final target = startList[endList.length];
      endList.add(_SubPath.collapsed(_subPathCenter(target), target.length));
    }
  }

  void _adjustSinglePathBorder(_SubPath startPath, _SubPath endPath) {
    if (startPath.length == endPath.length) {
      return;
    }
    final (shorter, longer) = startPath.length < endPath.length ? (startPath, endPath) : (endPath, startPath);
    shorter.borderList = _splitToCount(shorter.borderList, longer.length);
  }

  static List<Curve> _splitToCount(List<Curve> curves, int targetCount) {
    if (targetCount - curves.length >= _heapSplitThreshold) {
      curves = _splitWithHeap(curves, targetCount);
    }
    while (curves.length < targetCount) {
      var longestIndex = -1;
      var maxLength = -1.0;
      for (var i = 0; i < curves.length; i++) {
        final length = curves[i].length;
        if (length > maxLength) {
          longestIndex = i;
          maxLength = length;
        }
      }
      if (longestIndex == -1) break;
      final halves = curves[longestIndex].splitParts(2);
      curves[longestIndex] = halves.first;
      curves.insert(longestIndex + 1, halves.last);
    }
    return curves;
  }

  static List<Curve> _splitWithHeap(List<Curve> curves, int targetCount) {
    // 堆按长度选段，链表按轮廓顺序插入拆分结果
    final ordered = LinkedList<_SplitCurve>();
    final longestFirst = HeapPriorityQueue<_SplitCurve>(_SplitCurve.compare);

    void enqueue(_SplitCurve entry) {
      if (entry.curve.length >= 0) longestFirst.add(entry);
    }

    for (var i = 0; i < curves.length; i++) {
      final entry = _SplitCurve(curves[i], i.toDouble());
      ordered.add(entry);
      enqueue(entry);
    }
    while (ordered.length < targetCount && longestFirst.isNotEmpty) {
      final entry = longestFirst.removeFirst();
      final nextOrder = entry.next?.order ?? curves.length.toDouble();
      final middle = (entry.order + nextOrder) * 0.5;
      // 连续细分耗尽浮点间距时改用顺序扫描以保留等长段的拆分顺序
      if (middle == entry.order || middle == nextOrder) break;

      final halves = entry.curve.splitParts(2);
      final right = _SplitCurve(halves.last, middle);
      entry.curve = halves.first;
      entry.insertAfter(right);
      enqueue(entry);
      enqueue(right);
    }
    return [for (final entry in ordered) entry.curve];
  }

  void _alignSubPaths(_SubPath start, _SubPath end) {
    final startClosed = start.isClosed;
    final endClosed = end.isClosed;

    if (startClosed && !start.isCollapsed) {
      _normalizePathDirection(start, clockwise: false);
    }
    if (endClosed && !end.isCollapsed) {
      _normalizePathDirection(end, clockwise: false);
    }

    // 折叠轮廓的所有控制点重合，任意循环偏移对应相同的几何形状
    if (start.isCollapsed || end.isCollapsed) return;

    if (!startClosed && !endClosed) {
      _normalizeOpenPathDirection(start, end);
      return;
    }

    if (startClosed && !endClosed) {
      start.borderList = _bestRotatedMatch(end.borderList, start.borderList);
      return;
    }
    end.borderList = _bestRotatedMatch(start.borderList, end.borderList);
  }

  void _normalizeOpenPathDirection(_SubPath start, _SubPath end) {
    final forward =
        _distanceSquared(start.first.start, end.first.start) + _distanceSquared(start.last.end, end.last.end);
    final reversed =
        _distanceSquared(start.first.start, end.last.end) + _distanceSquared(start.last.end, end.first.start);
    if (reversed < forward) {
      end.borderList = end.borderList.reversed.map((c) => c.reversed).toList();
    }
  }

  void _normalizePathDirection(_SubPath subPath, {required bool clockwise}) {
    final area = _signedArea(subPath.borderList);
    if (area.abs() <= _epsilon) {
      return;
    }
    if ((area < 0) != clockwise) {
      subPath.borderList = subPath.borderList.reversed.map((c) => c.reversed).toList();
    }
  }

  double _signedArea(List<Curve> borderList) {
    double area = 0.0;
    for (var cubic in borderList) {
      final p1 = cubic.start;
      final p2 = cubic.end;
      area += p1.dx * p2.dy - p2.dx * p1.dy;
    }
    return area / 2;
  }

  List<Curve> _bestRotatedMatch(List<Curve> fixed, List<Curve> moving) {
    if (fixed.isEmpty || moving.isEmpty) {
      return moving;
    }
    final offset = _findBestRotation(fixed, moving);
    if (offset == 0) return moving;
    return List.generate(
      moving.length,
      (i) => moving[(i + offset) % moving.length],
    );
  }

  int _findBestRotation(List<Curve> fixed, List<Curve> moving) {
    final first = fixed.first;
    var seed = 0;
    var nearest = _curveDistance(first, moving.first);
    for (var i = 1; i < moving.length && nearest > 0; i++) {
      final distance = _curveDistance(first, moving[i]);
      if (distance < nearest) {
        nearest = distance;
        seed = i;
      }
    }

    // 先用首段最接近的偏移建立上界，再按原顺序检查其余偏移
    var bestIndex = seed;
    var bestScore = _rotationScore(fixed, moving, seed, double.infinity);
    for (var shift = 0; shift < fixed.length; shift++) {
      if (bestScore == 0 && shift >= bestIndex) break;
      if (shift == seed) continue;
      final score = _rotationScore(fixed, moving, shift, bestScore);
      if (score < bestScore || (score == bestScore && shift < bestIndex)) {
        bestScore = score;
        bestIndex = shift;
      }
    }
    return bestIndex;
  }

  double _rotationScore(List<Curve> fixed, List<Curve> moving, int shift, double upperBound) {
    var score = 0.0;
    var index = shift;
    for (var i = 0; i < fixed.length; i++) {
      score += _curveDistance(fixed[i], moving[index]);
      if (score > upperBound) break;
      index++;
      if (index == moving.length) index = 0;
    }
    return score;
  }

  double _curveDistance(Curve a, Curve b) {
    return _distanceSquared(a.start, b.start) * 2 +
        _distanceSquared(a.c1, b.c1) +
        _distanceSquared(a.c2, b.c2) +
        _distanceSquared(a.end, b.end) * 2;
  }

  static bool _isFiniteCurve(Curve curve) {
    return _isFiniteOffset(curve.start) &&
        _isFiniteOffset(curve.c1) &&
        _isFiniteOffset(curve.c2) &&
        _isFiniteOffset(curve.end);
  }

  static bool _isFiniteOffset(Offset offset) => offset.dx.isFinite && offset.dy.isFinite;

  static bool _near(Offset a, Offset b) => _distanceSquared(a, b) <= _epsilon;

  static double _distanceSquared(Offset a, Offset b) {
    final dx = a.dx - b.dx;
    final dy = a.dy - b.dy;
    return dx * dx + dy * dy;
  }

  Offset _subPathCenter(_SubPath subPath) {
    if (subPath.length == 0) {
      return Offset.zero;
    }
    var x = 0.0;
    var y = 0.0;
    for (final curve in subPath.borderList) {
      x += curve.start.dx + curve.end.dx;
      y += curve.start.dy + curve.end.dy;
    }
    final count = subPath.length * 2;
    return Offset(x / count, y / count);
  }

  void _addLerpSubPath(
    Path path,
    _SubPath start,
    _SubPath end,
    double t,
    bool close,
  ) {
    if (start.length != end.length) {
      throw StateError('PathMorph curve count must be the same.');
    }
    if (start.length == 0) {
      return;
    }

    final firstStart = start.first;
    final firstEnd = end.first;
    path.moveTo(
      _lerpDouble(firstStart.start.dx, firstEnd.start.dx, t),
      _lerpDouble(firstStart.start.dy, firstEnd.start.dy, t),
    );
    for (var i = 0; i < start.length; i++) {
      final a = start[i];
      final b = end[i];
      if (a.isLine && b.isLine) {
        path.lineTo(
          _lerpDouble(a.end.dx, b.end.dx, t),
          _lerpDouble(a.end.dy, b.end.dy, t),
        );
        continue;
      }
      path.cubicTo(
        _lerpDouble(a.c1.dx, b.c1.dx, t),
        _lerpDouble(a.c1.dy, b.c1.dy, t),
        _lerpDouble(a.c2.dx, b.c2.dx, t),
        _lerpDouble(a.c2.dy, b.c2.dy, t),
        _lerpDouble(a.end.dx, b.end.dx, t),
        _lerpDouble(a.end.dy, b.end.dy, t),
      );
    }
    if (close) {
      path.close();
    }
  }

  static double _lerpDouble(double a, double b, double t) => a + (b - a) * t;
}

final class _SplitCurve extends LinkedListEntry<_SplitCurve> {
  Curve curve;
  final double order;

  _SplitCurve(this.curve, this.order);

  static int compare(_SplitCurve a, _SplitCurve b) {
    final byLength = b.curve.length.compareTo(a.curve.length);
    return byLength == 0 ? a.order.compareTo(b.order) : byLength;
  }
}

final class _SubPath {
  List<Curve> borderList;

  final bool isCollapsed;

  _SubPath(this.borderList, {this.isCollapsed = false});

  factory _SubPath.collapsed(Offset anchor, int count) {
    final safeCount = count <= 0 ? PathMorph._minCurveCount : count;
    final point = Curve(start: anchor, c1: anchor, c2: anchor, end: anchor);
    return _SubPath(List.filled(safeCount, point), isCollapsed: true);
  }

  int get length => borderList.length;

  bool get isClosed => length > 1 && PathMorph._near(first.start, last.end);

  Curve operator [](int i) {
    return borderList[i];
  }

  Curve get last => borderList.last;

  Curve get first => borderList.first;
}
