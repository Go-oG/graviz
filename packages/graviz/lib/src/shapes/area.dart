import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart' show Float64List, listEquals;
import 'package:graviz/graviz.dart';

///必须要求顶部和底部的点数量相同点
///必须要求顶部和底部的点数量相同 支持断点
final class AreaShape extends Shape with CombineShapeMixin, ShapeMixin {
  /// 子区域数超过该阈值时才按需构建 RTree，小数量直接线性遍历以避免索引与每帧检索分配
  static const int _rtreeMinChildren = 16;

  @override
  bool get supportsInlineAlpha => fillStyleFilter == null && strokeStyleFilter == null;

  final Rect? paintShaderRect;
  final List<List<Offset>> upVertexs;
  final List<List<Offset>> downVertexs;
  final List<_AreaSub> _childList = [];
  final LineStyle lineStyle;
  final bool closed;

  int stackIndex = 0;

  bool _lengthsReady = false;
  double _totalLength = 0;
  bool _segTreeBuilt = false;

  /// 所有子区域顶部曲线累计长度（按需懒计算，静态面积图跳过曲线弧长积分）
  double get totalLength {
    _ensureLengths();
    return _totalLength;
  }

  set totalLength(double value) {
    // 子区域仍按实际弧长定位，外部赋值只改变进度到总长度的换算。
    _ensureLengths();
    _totalLength = value;
  }

  AreaShape({
    required this.upVertexs,
    required this.downVertexs,
    this.paintShaderRect,
    this.lineStyle = const NormalLineStyle(),
    this.closed = false,
    super.dash,
  }) {
    if (downVertexs.length != upVertexs.length) {
      throw ArgumentError("upVertexs.length(${upVertexs.length}) != downVertexs.length(${downVertexs.length})");
    }
    if (upVertexs.isEmpty) {
      return;
    }
    _buildSubAreaInto(_childList);
  }

  Pair<bool, PathsShape?>? _sidePair;

  /// 直接复用已拟合的顶部曲线构建描边图形，避免重复执行 lineStyle.apply
  PathsShape? getSideShape() {
    if (_sidePair != null) {
      return _sidePair?.second;
    }
    if (_childList.isEmpty) {
      _sidePair = const Pair(false, null);
      return null;
    }
    final curveGroups = List<List<Curve>>.generate(
      _childList.length,
      (i) => _childList[i].upCurves,
      growable: false,
    );
    final shape = PathsShape(
      curveGroups,
      dash: dash,
      paintShaderRect: paintShaderRect,
    );
    _sidePair = Pair(true, shape);
    return shape;
  }

  void _ensureLengths() {
    if (_lengthsReady) {
      return;
    }
    double offset = 0;
    for (var i = 0; i < _childList.length; i++) {
      offset = _childList[i].bindLengthOffset(offset);
    }
    _totalLength = offset;
    _lengthsReady = true;
  }

  void _ensureSegTree() {
    if (_segTreeBuilt) {
      return;
    }
    addSegments(_childList);
    _segTreeBuilt = true;
  }

  @override
  void dispose() {
    if (_segTreeBuilt) {
      clear();
      _segTreeBuilt = false;
    }
    clearSegment();
    for (var i = 0; i < _childList.length; i++) {
      _childList[i].dispose();
    }
    _childList.clear();
    _sidePair?.second?.dispose();
    _sidePair = null;
    super.dispose();
  }

  void _buildSubAreaInto(List<_AreaSub> target) {
    final N = upVertexs.length;
    for (int i = 0; i < N; i++) {
      final upList = upVertexs[i];
      final downList = downVertexs[i];
      if (upList.length != downList.length) {
        throw ArgumentError("up/down segment length not match at $i: ${upList.length} != ${downList.length}");
      }
      if (upList.length < 2) {
        continue;
      }

      final upCurves = lineStyle.apply(_closeVertexSegment(upList));
      if (upCurves.isEmpty) {
        continue;
      }
      final downCurves = lineStyle.apply(_closeVertexSegment(downList));
      if (downCurves.isEmpty) {
        continue;
      }
      final sub = _AreaSub(upCurves, downCurves);
      sub.alpha = alpha;
      sub.shaderRect = paintShaderRect;
      target.add(sub);
    }
  }

  List<Offset> _closeVertexSegment(List<Offset> segment) {
    if (!closed || segment.length < 3) {
      return segment;
    }
    final first = segment.first;
    final last = segment.last;
    final dx = last.dx - first.dx;
    final dy = last.dy - first.dy;
    if (dx * dx + dy * dy <= kAccuracy) {
      return segment;
    }
    return [...segment, first];
  }

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (_childList.isEmpty) {
      return false;
    }
    if (!boundary.contains(point, accuracy: accuracy)) {
      return false;
    }
    if (_childList.length <= _rtreeMinChildren) {
      for (var i = 0; i < _childList.length; i++) {
        if (_childList[i].contains(point, accuracy: accuracy)) {
          return true;
        }
      }
      return false;
    }
    _ensureSegTree();
    final list = segTree.search(Rect.fromCircle(center: point, radius: 1 + accuracy));
    if (list.isEmpty) {
      return false;
    }
    for (var i = 0; i < list.length; i++) {
      if (list[i].contains(point, accuracy: accuracy)) {
        return true;
      }
    }
    return false;
  }

  @override
  Path? getPath() {
    if (_childList.isEmpty) {
      return null;
    }
    if (_childList.length == 1) {
      return _childList.first.mPath;
    }
    if (!pathVar.hasValue) {
      final combined = Path();
      for (var i = 0; i < _childList.length; i++) {
        combined.addPath(_childList[i].mPath, Offset.zero);
      }
      pathVar.value = combined;
    }
    return pathVar.value;
  }

  @override
  List<Curve?> onBuildSegments() {
    final childCount = _childList.length;
    if (childCount == 0) {
      return const [];
    }
    var total = childCount - 1;
    for (var i = 0; i < childCount; i++) {
      total += _childList[i].segments.length;
    }
    final result = List<Curve?>.filled(total, null);
    var offset = 0;
    for (var i = 0; i < childCount; i++) {
      if (i > 0) {
        offset++;
      }
      final segs = _childList[i].segments;
      for (var j = 0; j < segs.length; j++) {
        result[offset++] = segs[j];
      }
    }
    return result;
  }

  @override
  bool hasSameMorphGeometry(Shape end) {
    if (identical(this, end)) {
      return true;
    }
    if (end is! AreaShape ||
        closed != end.closed ||
        lineStyle != end.lineStyle ||
        upVertexs.length != end.upVertexs.length ||
        !listEquals(dash, end.dash)) {
      return false;
    }
    for (var g = 0; g < upVertexs.length; g++) {
      final aUp = upVertexs[g];
      final bUp = end.upVertexs[g];
      if (aUp.length != bUp.length) {
        return false;
      }
      final aDown = downVertexs[g];
      final bDown = end.downVertexs[g];
      for (var i = 0; i < aUp.length; i++) {
        if (aUp[i] != bUp[i] || aDown[i] != bDown[i]) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  Path? Function(double) prepareLerp(covariant AreaShape end) {
    final morph = preparePathMorph(end);
    return (t) => morph?.lerp(t, true);
  }

  @override
  Rect? morphBoundsTo(Shape end) {
    if (end is! AreaShape) return null;
    return boundary.asRect.expandToInclude(end.boundary.asRect);
  }

  Rect? _pathBounds() {
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    var hasFinite = false;
    for (var i = 0; i < _childList.length; i++) {
      final rect = _childList[i]._bounds;
      if (!rect.isFinite) {
        continue;
      }
      if (!hasFinite) {
        minX = rect.left;
        minY = rect.top;
        maxX = rect.right;
        maxY = rect.bottom;
        hasFinite = true;
      } else {
        if (rect.left < minX) minX = rect.left;
        if (rect.top < minY) minY = rect.top;
        if (rect.right > maxX) maxX = rect.right;
        if (rect.bottom > maxY) maxY = rect.bottom;
      }
    }
    return hasFinite ? Rect.fromLTRB(minX, minY, maxX, maxY) : null;
  }

  @override
  Path? lerp(covariant AreaShape end, double t) {
    return PathMorph.fromSegments(segments, end.segments).lerp(t, true);
  }

  @override
  void draw(Canvas2 canvas, Boundary? viewport, PaintStyle style) => drawWithOpacity(canvas, viewport, style, 1);

  @override
  void drawWithOpacity(Canvas2 canvas, Boundary? viewport, PaintStyle style, double opacity) {
    if (morphState != null) {
      super.drawWithOpacity(canvas, viewport, style, opacity);
      return;
    }
    if (style.notCanDraw || alpha * opacity <= 0) {
      return;
    }
    if (style.canDrawArea || style.shadow.isNotEmpty) {
      super.drawWithOpacity(canvas, viewport, style, opacity);
    }
    _prepareSideShape(style)?.drawWithOpacity(canvas, viewport, style, opacity);
  }

  @override
  void drawGeometry(Canvas2 canvas, PaintStyle style, double opacity) {
    if (style.notCanDraw || opacity <= 0) {
      return;
    }
    if (style.canDrawArea || style.shadow.isNotEmpty) {
      super.drawGeometry(canvas, style, opacity);
    }
    _prepareSideShape(style)?.drawGeometry(canvas, style, opacity);
  }

  PathsShape? _prepareSideShape(PaintStyle style) {
    if (!style.canDrawStroke) {
      return null;
    }
    final sideShape = getSideShape();
    if (sideShape == null) {
      return null;
    }
    sideShape.alpha = alpha;
    sideShape.animationT = animationT;
    sideShape.clipBox = clipBox;
    sideShape.rotation = rotation;
    sideShape.transformOrigin = transformOrigin;
    sideShape.translateX = translateX;
    sideShape.translateY = translateY;
    sideShape.setScale(scaleX, scaleY);
    sideShape.setStyleFilter(fillStyleFilter, strokeStyleFilter);
    sideShape.pathWidth = pathWidth;
    return sideShape;
  }

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    if (_childList.isEmpty || !style.canDrawArea) {
      return;
    }
    final paint = getFillPaint(style);
    final viewPort = viewport?.asRect;
    final cullByView = viewPort != null && !viewPort.isInfinite;

    if (animateT >= 1) {
      _drawFullSubs(canvas, paint, viewPort, cullByView);
    } else {
      _ensureLengths();
      if (_totalLength <= 0) {
        _drawFullSubs(canvas, paint, viewPort, cullByView);
      } else {
        final drawLen = _totalLength * animateT.clamp(0.0, 1.0);
        if (!cullByView || _childList.length <= _rtreeMinChildren) {
          // 顺序遍历可在超出可见长度时提前终止，且小数量不分配检索列表
          for (var i = 0; i < _childList.length; i++) {
            final sub = _childList[i];
            if (sub.startLen >= drawLen) {
              break;
            }
            if (cullByView && _childList.length > 1 && !sub._bounds.overlaps(viewPort)) {
              continue;
            }
            _drawAnimatedSub(canvas, paint, sub, drawLen);
          }
        } else {
          _ensureSegTree();
          final hits = segTree.search(viewPort);
          for (var i = 0; i < hits.length; i++) {
            final hit = hits[i];
            if (hit is _AreaSub && drawLen > hit.startLen) {
              _drawAnimatedSub(canvas, paint, hit, drawLen);
            }
          }
        }
      }
    }
    paint.shader = null;
  }

  void _drawFullSubs(Canvas2 canvas, Paint paint, Rect? viewPort, bool cullByView) {
    if (!cullByView || _childList.length <= _rtreeMinChildren) {
      final checkEach = cullByView && _childList.length > 1;
      for (var i = 0; i < _childList.length; i++) {
        final sub = _childList[i];
        if (checkEach && !sub._bounds.overlaps(viewPort!)) {
          continue;
        }
        sub.drawWithPaint(canvas, paint);
      }
      return;
    }
    _ensureSegTree();
    final hits = segTree.search(viewPort!);
    for (var i = 0; i < hits.length; i++) {
      final hit = hits[i];
      if (hit is _AreaSub) {
        hit.drawWithPaint(canvas, paint);
      }
    }
  }

  static void _drawAnimatedSub(Canvas2 canvas, Paint paint, _AreaSub sub, double drawLen) {
    if (drawLen >= sub.endLen) {
      sub.drawWithPaint(canvas, paint);
    } else if (drawLen > sub.startLen) {
      final subLen = sub.endLen - sub.startLen;
      if (subLen > 0) {
        sub.drawWithPaint(canvas, paint, animationT: (drawLen - sub.startLen) / subLen);
      }
    }
  }

  @override
  Boundary onBoundary() {
    final pathBounds = _pathBounds();
    if (pathBounds != null) {
      return RectBoundary.fromRect(pathBounds);
    }

    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    var hasPoint = false;
    for (var g = 0; g < upVertexs.length; g++) {
      final up = upVertexs[g];
      for (var i = 0; i < up.length; i++) {
        final p = up[i];
        if (!hasPoint) {
          minX = maxX = p.dx;
          minY = maxY = p.dy;
          hasPoint = true;
        } else {
          if (p.dx < minX) minX = p.dx;
          if (p.dx > maxX) maxX = p.dx;
          if (p.dy < minY) minY = p.dy;
          if (p.dy > maxY) maxY = p.dy;
        }
      }
      final down = downVertexs[g];
      for (var i = 0; i < down.length; i++) {
        final p = down[i];
        if (!hasPoint) {
          minX = maxX = p.dx;
          minY = maxY = p.dy;
          hasPoint = true;
        } else {
          if (p.dx < minX) minX = p.dx;
          if (p.dx > maxX) maxX = p.dx;
          if (p.dy < minY) minY = p.dy;
          if (p.dy > maxY) maxY = p.dy;
        }
      }
    }
    return RectBoundary.fromRect(hasPoint ? Rect.fromLTRB(minX, minY, maxX, maxY) : Rect.zero);
  }

  @override
  Rect get shaderRect => paintShaderRect ?? boundary.asRect;

  static List<AreaShape?> buildShapes(
    List<List<Offset?>?> allList,
    List<double> dash,
    LineStyle builder,
    double bottom,
  ) {
    final List<AreaShape?> resultList = [];
    if (allList.isEmpty) {
      return resultList;
    }
    final N = allList.length;
    int stackIndex = 0;
    for (int i = 0; i < N; i++) {
      final curList = allList[i];
      if (curList == null || curList.isEmpty) {
        resultList.add(null);
        continue;
      }

      List<Offset?>? downList;
      if (i > 0) {
        int k = i - 1;
        while (k >= 0) {
          final candidate = allList[k];
          if (candidate != null && candidate.isNotEmpty) {
            downList = candidate;
            break;
          }
          k--;
        }
      }

      if (downList != null && downList.length != curList.length) {
        throw StateError("长度必须相等");
      }
      final C = curList.length;
      final List<List<Offset>> upVertexList = [];
      final List<List<Offset>> downVertexList = [];

      int segmentStart = -1;
      for (int index = 0; index <= C; index++) {
        final isBreak = index == C || curList[index] == null;
        if (!isBreak) {
          if (segmentStart < 0) {
            segmentStart = index;
          }
          continue;
        }
        if (segmentStart < 0) {
          continue;
        }
        final segmentEnd = index;
        final segmentLen = segmentEnd - segmentStart;
        if (segmentLen >= 2) {
          final start = segmentStart;
          final upSeg = List<Offset>.generate(segmentLen, (k) => curList[start + k]!, growable: false);
          final downSeg = downList == null
              ? List<Offset>.generate(segmentLen, (k) => Offset(upSeg[k].dx, bottom), growable: false)
              : List<Offset>.generate(
                  segmentLen,
                  (k) => downList![start + k] ?? Offset(upSeg[k].dx, bottom),
                  growable: false,
                );
          upVertexList.add(upSeg);
          downVertexList.add(downSeg);
        }
        segmentStart = -1;
      }

      if (upVertexList.isEmpty) {
        resultList.add(null);
        continue;
      }
      resultList.add(
        AreaShape(upVertexs: upVertexList, downVertexs: downVertexList, dash: dash, lineStyle: builder)
          ..stackIndex = stackIndex,
      );
      stackIndex += 1;
    }

    return resultList;
  }

  @override
  void rebuild() {
    for (var i = 0; i < _childList.length; i++) {
      _childList[i].dispose();
    }
    if (_segTreeBuilt) {
      clear();
      _segTreeBuilt = false;
    }
    _childList.clear();
    _totalLength = 0;
    _lengthsReady = false;
    _buildSubAreaInto(_childList);
    _sidePair?.second?.dispose();
    _sidePair = null;
    super.rebuild();
  }

  @override
  void onDashChanged() {
    _sidePair?.second?.dash = dash;
    super.rebuild();
  }
}

final class _AreaSub extends Shape with ShapeMixin {
  @override
  bool get supportsInlineAlpha => fillStyleFilter == null && strokeStyleFilter == null;

  final List<Curve> upCurves;
  final List<Curve> downCurves;

  double startLen = 0;
  double endLen = 0;
  double _topLength = 0;
  Float64List? _upPrefixLen;

  /// 延迟构建完整填充路径与包围盒，避免视口外或静态构造阶段急切开销
  late final Path mPath = _buildPath(upCurves, downCurves);
  late final Rect _bounds = _computeBounds(upCurves, downCurves);

  /// 生长动画单槽缓存与单调递增顶部前缀缓存
  double? _lastPartialT;
  Path? _lastPartialPath;
  Path? _animUpPrefixPath;
  int _animUpPrefixCount = 0;

  _AreaSub(this.upCurves, this.downCurves);

  double bindLengthOffset(double offset) {
    _ensureUpPrefixLen();
    startLen = offset;
    endLen = offset + _topLength;
    return endLen;
  }

  Float64List _ensureUpPrefixLen() {
    final existing = _upPrefixLen;
    if (existing != null) {
      return existing;
    }
    final count = math.min(upCurves.length, downCurves.length);
    final prefix = Float64List(count + 1);
    double sum = 0;
    for (var i = 0; i < count; i++) {
      sum += _curveLength(upCurves[i]);
      prefix[i + 1] = sum;
    }
    // 保留尾部多余 upCurves 的长度以兼容不对称长度输入
    for (var i = count; i < upCurves.length; i++) {
      sum += _curveLength(upCurves[i]);
    }
    _topLength = sum;
    return _upPrefixLen = prefix;
  }

  static double _curveLength(Curve curve) {
    if (curve.isLine) {
      final dx = curve.end.dx - curve.start.dx;
      final dy = curve.end.dy - curve.start.dy;
      return math.sqrt(dx * dx + dy * dy);
    }
    return curve.length;
  }

  @override
  void dispose() {
    _lastPartialT = null;
    _lastPartialPath = null;
    _animUpPrefixPath = null;
    _animUpPrefixCount = 0;
    super.dispose();
  }

  @override
  Path? getPath() => mPath;

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (!_bounds.contains(point)) {
      return false;
    }
    return mPath.contains(point);
  }

  void drawWithPaint(Canvas2 canvas, Paint paint, {double? animationT}) {
    final t = animationT;
    if (t == null || t >= 1) {
      canvas.drawPath(mPath, paint);
      return;
    }
    final partial = _partialPath(t);
    if (partial != null) {
      canvas.drawPath(partial, paint);
    }
  }

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double t) {
    if (style.notCanDraw) {
      return;
    }
    final drawPath = t >= 1 ? mPath : _partialPath(t);
    if (drawPath == null) {
      return;
    }
    if (style.canDrawArea) {
      canvas.drawPath(drawPath, getFillPaint(style));
    }
    if (style.canDrawStroke) {
      canvas.drawPath(drawPath, getStrokePaint(style));
    }
  }

  @override
  Boundary onBoundary() => RectBoundary.fromRect(_bounds);

  @override
  List<Curve> onBuildSegments() {
    if (upCurves.isEmpty || downCurves.isEmpty) {
      return const [];
    }
    return _buildContourCurves(upCurves, downCurves);
  }

  @override
  Path? lerp(covariant _AreaSub end, double t) {
    return PathMorph.fromSegments(segments, end.segments).lerp(t, true);
  }

  @override
  Path? Function(double) prepareLerp(covariant _AreaSub end) {
    final morph = preparePathMorph(end);
    return (t) => morph?.lerp(t, true);
  }

  static Rect _computeBounds(List<Curve> upCurves, List<Curve> downCurves) {
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    var hasBounds = false;
    void include(List<Curve> curves) {
      for (var i = 0; i < curves.length; i++) {
        final curve = curves[i];
        final b = curve.isLine ? Rect.fromPoints(curve.start, curve.end) : curve.boundary;
        if (!hasBounds) {
          minX = b.left;
          minY = b.top;
          maxX = b.right;
          maxY = b.bottom;
          hasBounds = true;
        } else {
          if (b.left < minX) minX = b.left;
          if (b.top < minY) minY = b.top;
          if (b.right > maxX) maxX = b.right;
          if (b.bottom > maxY) maxY = b.bottom;
        }
      }
    }

    include(upCurves);
    include(downCurves);
    return hasBounds ? Rect.fromLTRB(minX, minY, maxX, maxY) : Rect.zero;
  }

  /// 直接正序写上边界、逆序写下边界，避免构造临时轮廓列表与反向 Curve 对象
  static Path _buildPath(List<Curve> upCurves, List<Curve> downCurves) {
    final path = Path()..moveTo(upCurves.first.start.dx, upCurves.first.start.dy);
    for (var i = 0; i < upCurves.length; i++) {
      _appendCurve(path, upCurves[i]);
    }
    path.lineTo(downCurves.last.end.dx, downCurves.last.end.dy);
    for (var i = downCurves.length - 1; i >= 0; i--) {
      _appendReversedCurve(path, downCurves[i]);
    }
    path.close();
    return path;
  }

  static List<Curve> _buildContourCurves(List<Curve> upCurves, List<Curve> downCurves) {
    return [
      ...upCurves,
      CurveUtil.ofLine(upCurves.last.end, downCurves.last.end),
      ...downCurves.reversed.map((e) => e.reversed),
      CurveUtil.ofLine(downCurves.first.start, upCurves.first.start),
    ];
  }

  Path? _partialPath(double t) {
    if (t <= 0 || upCurves.isEmpty || downCurves.isEmpty) {
      return null;
    }
    if (t >= 1) {
      return mPath;
    }
    final prefix = _ensureUpPrefixLen();
    if (_topLength <= 0) {
      return null;
    }
    final lastT = _lastPartialT;
    if (lastT != null && (t - lastT).abs() <= kAccuracy && _lastPartialPath != null) {
      return _lastPartialPath;
    }

    final count = math.min(upCurves.length, downCurves.length);
    final maxLen = _topLength * t;

    // 二分查找完整落入 maxLen 内的片段数量 fullCount（prefix[fullCount] <= maxLen）
    var low = 0;
    var high = count;
    while (low < high) {
      final mid = (low + high + 1) >> 1;
      if (prefix[mid] <= maxLen) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    final fullCount = low;

    // 增量缓存顶部已完整绘制的前缀路径，单调动画时每段上曲线仅追加一次
    final Path path;
    if (fullCount == 0) {
      path = Path()..moveTo(upCurves.first.start.dx, upCurves.first.start.dy);
    } else {
      if (_animUpPrefixPath == null || fullCount < _animUpPrefixCount) {
        _animUpPrefixPath = Path()..moveTo(upCurves.first.start.dx, upCurves.first.start.dy);
        _animUpPrefixCount = 0;
      }
      final upPrefix = _animUpPrefixPath!;
      while (_animUpPrefixCount < fullCount) {
        _appendCurve(upPrefix, upCurves[_animUpPrefixCount++]);
      }
      path = Path.from(upPrefix);
    }

    var hasPartial = false;
    if (fullCount < count) {
      final remain = maxLen - prefix[fullCount];
      final segLen = prefix[fullCount + 1] - prefix[fullCount];
      if (remain > 0 && segLen > 0) {
        final segT = (remain / segLen).clamp(0.0, 1.0);
        _appendLeftSubcurveForward(path, upCurves[fullCount], segT);
        _appendLeftSubcurveClosedReversed(path, downCurves[fullCount], segT);
        hasPartial = true;
      }
    }

    if (!hasPartial) {
      if (fullCount == 0) {
        return null;
      }
      final lastDownEnd = downCurves[fullCount - 1].end;
      path.lineTo(lastDownEnd.dx, lastDownEnd.dy);
    }

    for (var i = fullCount - 1; i >= 0; i--) {
      _appendReversedCurve(path, downCurves[i]);
    }
    path.close();

    _lastPartialT = t;
    _lastPartialPath = path;
    return path;
  }

  /// 将曲线 [0, segT] 按弧长比例直接正序追加到 [path]（直线零 LUT，曲线用 evenTValueAt + 标量 de Casteljau）
  static void _appendLeftSubcurveForward(Path path, Curve curve, double segT) {
    if (segT >= 1.0 - 1e-8) {
      _appendCurve(path, curve);
      return;
    }
    final p0 = curve.start;
    final p3 = curve.end;
    if (curve.isLine) {
      path.lineTo(p0.dx + (p3.dx - p0.dx) * segT, p0.dy + (p3.dy - p0.dy) * segT);
      return;
    }
    final u = curve.evenSpacer.evenTValueAt(segT);
    if (u >= 1.0 - 1e-8) {
      _appendCurve(path, curve);
      return;
    }
    final p1 = curve.c1;
    final p2 = curve.c2;
    final q1x = p0.dx + (p1.dx - p0.dx) * u;
    final q1y = p0.dy + (p1.dy - p0.dy) * u;
    final mx = p1.dx + (p2.dx - p1.dx) * u;
    final my = p1.dy + (p2.dy - p1.dy) * u;
    final nx = p2.dx + (p3.dx - p2.dx) * u;
    final ny = p2.dy + (p3.dy - p2.dy) * u;
    final q2x = q1x + (mx - q1x) * u;
    final q2y = q1y + (my - q1y) * u;
    final rx = mx + (nx - mx) * u;
    final ry = my + (ny - my) * u;
    final q3x = q2x + (rx - q2x) * u;
    final q3y = q2y + (ry - q2y) * u;
    path.cubicTo(q1x, q1y, q2x, q2y, q3x, q3y);
  }

  /// 从当前上边界末端连至下边界 [segT] 处并逆序画回下边界起点（零 Curve / Offset 分配）
  static void _appendLeftSubcurveClosedReversed(Path path, Curve curve, double segT) {
    if (segT >= 1.0 - 1e-8) {
      path.lineTo(curve.end.dx, curve.end.dy);
      _appendReversedCurve(path, curve);
      return;
    }
    final p0 = curve.start;
    final p3 = curve.end;
    if (curve.isLine) {
      path.lineTo(p0.dx + (p3.dx - p0.dx) * segT, p0.dy + (p3.dy - p0.dy) * segT);
      path.lineTo(p0.dx, p0.dy);
      return;
    }
    final u = curve.evenSpacer.evenTValueAt(segT);
    if (u >= 1.0 - 1e-8) {
      path.lineTo(p3.dx, p3.dy);
      _appendReversedCurve(path, curve);
      return;
    }
    final p1 = curve.c1;
    final p2 = curve.c2;
    final q1x = p0.dx + (p1.dx - p0.dx) * u;
    final q1y = p0.dy + (p1.dy - p0.dy) * u;
    final mx = p1.dx + (p2.dx - p1.dx) * u;
    final my = p1.dy + (p2.dy - p1.dy) * u;
    final nx = p2.dx + (p3.dx - p2.dx) * u;
    final ny = p2.dy + (p3.dy - p2.dy) * u;
    final q2x = q1x + (mx - q1x) * u;
    final q2y = q1y + (my - q1y) * u;
    final rx = mx + (nx - mx) * u;
    final ry = my + (ny - my) * u;
    final q3x = q2x + (rx - q2x) * u;
    final q3y = q2y + (ry - q2y) * u;
    path.lineTo(q3x, q3y);
    path.cubicTo(q2x, q2y, q1x, q1y, p0.dx, p0.dy);
  }

  static void _appendCurve(Path path, Curve curve) {
    if (curve.isLine) {
      path.lineTo(curve.end.dx, curve.end.dy);
    } else {
      path.cubicTo(curve.c1.dx, curve.c1.dy, curve.c2.dx, curve.c2.dy, curve.end.dx, curve.end.dy);
    }
  }

  static void _appendReversedCurve(Path path, Curve curve) {
    if (curve.isLine) {
      path.lineTo(curve.start.dx, curve.start.dy);
    } else {
      path.cubicTo(curve.c2.dx, curve.c2.dy, curve.c1.dx, curve.c1.dy, curve.start.dx, curve.start.dy);
    }
  }
}
