import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

/// 由一组曲线片段组成的路径形状
///
/// 默认按描边绘制；设置 [widthByPercent] 后改为按变宽填充轮廓绘制，
/// 支持曲线与直线、动画裁剪、虚线和局部样式区间。
class PathsShape extends Shape with ShapeMixin, RangeStyleMixin {
  /// 坐标距离平方比较使用的精度阈值
  static const double _distancePrecisionSquared = kAccuracy * kAccuracy;

  /// 存储原始曲线片段组
  late final List<List<Curve>> rawSegList;

  /// 当前路径的缓存元数据
  ///
  /// 几何数据在构造后不再变化，因此只构建一次；[rebuild] 仅重置派生的缓存。
  PathsMeta? _meta;

  PathsMeta get meta => _meta ??= _buildMeta();

  /// 是否按真实路径生成曲线虚线
  final bool curveDashByPath;

  /// 曲线采样时使用的步长精度
  final double curveSampleStep;

  ///生成Shader使用的区域范围
  final Rect? paintShaderRect;

  ///标签是否跟随最后一个点
  final bool labelIsFollow;

  /// 统一的线宽
  double? _strokeWidth;

  double? get strokeWidth => _strokeWidth;

  set strokeWidth(double? value) {
    if (_strokeWidth == value) {
      return;
    }
    _strokeWidth = value;
    rebuild();
  }

  /// 按路径长度百分比计算线宽（像素，完整宽度）
  ///
  /// 设置后路径以填充轮廓绘制而不是描边，[strokeWidth] 不再生效；
  /// 返回的宽度按一半向中心线两侧偏移。百分比为 0~1 的整条路径长度占比。
  /// 闭合子路径的接缝沿用该子路径的起点宽度
  /// 回调依赖的外部状态变化后，需要调用 [rebuild] 刷新边界缓存
  PathWidthByPercent? get widthByPercent => _widthByPercent;

  PathWidthByPercent? _widthByPercent;

  set widthByPercent(PathWidthByPercent? value) {
    if (identical(value, _widthByPercent)) {
      return;
    }
    _widthByPercent = value;
    rebuild();
  }

  Offset? _followPoint;

  /// 预解析后的规范化局部样式区间（style == null 表示使用基础样式）
  List<({double start, double end, PaintStyle? style})>? _resolvedStyles;

  /// 静态（animateT >= 1）局部样式描边合批缓存
  List<({PaintStyle style, Path path})>? _staticStyledBatch;
  PaintStyle? _staticStyledBaseStyle;
  List<double>? _staticStyledDash;

  /// 静态（animateT >= 1）变宽局部样式合批缓存
  List<({PaintStyle style, Path path})>? _staticRibbonBatch;
  PaintStyle? _staticRibbonBaseStyle;
  List<double>? _staticRibbonDash;
  PathWidthByPercent? _staticRibbonWidth;

  /// 变宽路径在虚线/样式/动画下的动态边界单槽缓存
  Boundary? _dynamicBoundary;
  double? _dynamicBoundaryT;
  List<double>? _dynamicBoundaryDash;
  PathWidthByPercent? _dynamicBoundaryWidth;

  /// 小于等于该片段数时直接线性命中测试，避免构建 RTree
  static const int _rtreeMinSegments = 16;

  @override
  bool get supportsMorphFill => false;

  /// 局部样式和额外端点绘制可能重叠，仅统一的单路径描边允许合并透明度
  @override
  bool get supportsInlineAlpha =>
      runtimeType == PathsShape &&
      fillStyleFilter == null &&
      strokeStyleFilter == null &&
      widthByPercent == null &&
      rangeStyles.isEmpty &&
      !needCallLastEnd &&
      (dash.isEmpty || curveDashByPath || meta.allIsLine);

  @override
  bool get supportsPathMorph => strokeWidth == null && widthByPercent == null && rangeStyles.isEmpty;

  PathsShape(
    List<List<Curve>> segList, {
    List<double> dash = const [],
    this.curveDashByPath = true,
    this.curveSampleStep = 2,
    this.paintShaderRect,
    this.labelIsFollow = false,
    double? strokeWidth,
    PathWidthByPercent? widthByPercent,
    List<PathStyleRange> styleRanges = const [],
  }) : _strokeWidth = strokeWidth,
       _widthByPercent = widthByPercent,
       super(dash: dash) {
    if (!curveSampleStep.isFinite || curveSampleStep <= 0) {
      throw ArgumentError.value(curveSampleStep, 'curveSampleStep', 'must be positive and finite');
    }
    rawSegList = List<List<Curve>>.unmodifiable(
      segList.map<List<Curve>>((group) => List<Curve>.unmodifiable(group)),
    );
    if (styleRanges.isNotEmpty) {
      setStyles(styleRanges);
    }
  }

  PathsShape._owned(
    this.rawSegList, {
    List<double> dash = const [],
    this.curveDashByPath = true,
    this.curveSampleStep = 2,
    this.paintShaderRect,
    this.labelIsFollow = false,
    double? strokeWidth,
    PathWidthByPercent? widthByPercent,
    List<PathStyleRange> styleRanges = const [],
  }) : _strokeWidth = strokeWidth,
       _widthByPercent = widthByPercent,
       super(dash: dash) {
    if (!curveSampleStep.isFinite || curveSampleStep <= 0) {
      throw ArgumentError.value(curveSampleStep, 'curveSampleStep', 'must be positive and finite');
    }
    if (styleRanges.isNotEmpty) {
      setStyles(styleRanges);
    }
  }

  /// 根据顶点列表和线型创建路径形状
  factory PathsShape.fromVertex(
    List<Offset?> vertex, {
    LineStyle style = const NormalLineStyle(),
    List<double> dash = const [],
    bool curveDashByPath = true,
    double curveSampleStep = 2,
    Rect? paintShaderRect,
    double? strokeWidth,
    PathWidthByPercent? widthByPercent,
    List<PathStyleRange> styleRanges = const [],
    bool closed = false,
    bool labelIsFollow = false,
  }) {
    final segList = <List<Offset>>[];
    var next = <Offset>[];
    for (var i = 0; i < vertex.length; i++) {
      final p = vertex[i];
      if (p == null) {
        if (next.isNotEmpty) {
          _closeVertexSegmentInPlace(next, closed);
          segList.add(next);
          next = <Offset>[];
        }
      } else {
        next.add(p);
      }
    }
    if (next.isNotEmpty) {
      _closeVertexSegmentInPlace(next, closed);
      segList.add(next);
    }
    final resultList = List<List<Curve>>.generate(
      segList.length,
      (i) => List<Curve>.unmodifiable(style.apply(segList[i])),
      growable: false,
    );
    return PathsShape._owned(
      List<List<Curve>>.unmodifiable(resultList),
      dash: dash,
      curveDashByPath: curveDashByPath,
      curveSampleStep: curveSampleStep,
      styleRanges: styleRanges,
      strokeWidth: strokeWidth,
      widthByPercent: widthByPercent,
      paintShaderRect: paintShaderRect,
      labelIsFollow: labelIsFollow,
    );
  }

  static void _closeVertexSegmentInPlace(List<Offset> segment, bool closed) {
    if (!closed || segment.length < 3) {
      return;
    }
    final first = segment.first;
    final last = segment.last;
    final dx = last.dx - first.dx;
    final dy = last.dy - first.dy;
    if (dx * dx + dy * dy <= _distancePrecisionSquared) {
      return;
    }
    segment.add(first);
  }

  /// 初始化片段数据（轻量化：仅构建路径、包围盒与段长，点采样按需延迟执行）
  PathsMeta _buildMeta() {
    int globalIndex = 0;
    double start = 0;
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;
    bool hasBounds = false;

    final groupCount = rawSegList.length;
    var totalSegCount = 0;
    for (var g = 0; g < groupCount; g++) {
      totalSegCount += rawSegList[g].length;
    }

    final resultList = List<List<PathsSegment>>.filled(groupCount, const [], growable: false);
    final allSegments = <PathsSegment>[];
    final subPathSpans = <PathsSubPathSpan>[];
    final fullPath = Path();
    var allIsLine = true;
    late final PathsMeta builtMeta;
    // 全部片段共享单一解析闭包，避免每段分配独立闭包对象
    PathSampleRange? resolveSampleRange(int index) => builtMeta.segmentSampleRangeAt(index);

    for (var groupIndex = 0; groupIndex < groupCount; groupIndex++) {
      final group = rawSegList[groupIndex];
      final groupLen = group.length;
      final subStartLength = start;
      bool fullPathStarted = false;
      Offset? previousEnd;

      final tmp = groupLen == 0
          ? const <PathsSegment>[]
          : List<PathsSegment>.generate(groupLen, (i) {
              final curve = group[i];
              if (previousEnd != null) {
                final pdx = curve.start.dx - previousEnd!.dx;
                final pdy = curve.start.dy - previousEnd!.dy;
                if (pdx * pdx + pdy * pdy > _distancePrecisionSquared) {
                  throw ArgumentError('曲线片段必须在每个子路径内连续');
                }
              }
              previousEnd = curve.end;
              final cb = curve.boundary;
              if (!hasBounds) {
                minX = cb.left;
                minY = cb.top;
                maxX = cb.right;
                maxY = cb.bottom;
                hasBounds = true;
              } else {
                if (cb.left < minX) minX = cb.left;
                if (cb.top < minY) minY = cb.top;
                if (cb.right > maxX) maxX = cb.right;
                if (cb.bottom > maxY) maxY = cb.bottom;
              }
              if (!fullPathStarted) {
                fullPath.moveTo(curve.start.dx, curve.start.dy);
                fullPathStarted = true;
              }
              final double curveLen;
              if (curve.isLine) {
                fullPath.lineTo(curve.end.dx, curve.end.dy);
                final dx = curve.end.dx - curve.start.dx;
                final dy = curve.end.dy - curve.start.dy;
                curveLen = math.sqrt(dx * dx + dy * dy);
              } else {
                allIsLine = false;
                fullPath.cubicTo(curve.c1.dx, curve.c1.dy, curve.c2.dx, curve.c2.dy, curve.end.dx, curve.end.dy);
                curveLen = curve.length;
              }

              final segStart = start;
              if (curveLen > 1e-8) {
                start = segStart + curveLen;
              }
              final seg = PathsSegment(
                group: group,
                curve: curve,
                globalIndex: globalIndex,
                groupIndex: groupIndex,
                index: i,
                startLen: segStart,
                endLen: start,
                sampleRange: null,
                indexedSampleRangeResolver: resolveSampleRange,
              );
              globalIndex += 1;
              allSegments.add(seg);
              return seg;
            }, growable: false);

      final isClosed = groupLen > 0 && group.last.end == group.first.start;
      if (isClosed) {
        fullPath.close();
      }
      if (groupLen > 0) {
        subPathSpans.add(
          PathsSubPathSpan(
            groupIndex: groupIndex,
            startLen: subStartLength,
            endLen: start,
            isClosed: isClosed,
          ),
        );
      }
      resultList[groupIndex] = tmp;
    }

    assert(allSegments.length == totalSegCount);
    builtMeta = PathsMeta.lazy(
      owner: this,
      segGroups: resultList,
      segList: allSegments,
      totalLength: start,
      allIsLine: allIsLine,
      bounds: hasBounds ? Rect.fromLTRB(minX, minY, maxX, maxY) : Rect.zero,
      fullPath: fullPath,
      subPathSpans: List.unmodifiable(subPathSpans),
      sampleBuilder: () => _buildSampleData(resultList),
    );
    return builtMeta;
  }

  /// 按需执行曲线密集采样与原地切线平滑（SoA 紧缩存储，仅在变宽轮廓、采样查询或曲线折线虚线时触发）
  PathsSampleData _buildSampleData(List<List<PathsSegment>> segGroups) {
    final posXList = <double>[];
    final posYList = <double>[];
    final globalLenList = <double>[];
    final localLenList = <double>[];
    final subPathIdxList = <int>[];
    final curveIdxList = <int>[];
    final subPathRanges = <PathSampleRange>[];
    final segSampleRanges = <PathSampleRange?>[];
    double start = 0;

    for (var groupIndex = 0; groupIndex < segGroups.length; groupIndex++) {
      final segments = segGroups[groupIndex];
      final subStartIndex = posXList.length;
      final subStartLength = start;
      bool subHasPoint = false;
      double subMinX = double.infinity;
      double subMinY = double.infinity;
      double subMaxX = double.negativeInfinity;
      double subMaxY = double.negativeInfinity;
      bool subHasBounds = false;

      for (var i = 0; i < segments.length; i++) {
        final segment = segments[i];
        final curve = segment.curve;
        final cb = curve.boundary;
        if (!subHasBounds) {
          subMinX = cb.left;
          subMinY = cb.top;
          subMaxX = cb.right;
          subMaxY = cb.bottom;
          subHasBounds = true;
        } else {
          if (cb.left < subMinX) subMinX = cb.left;
          if (cb.top < subMinY) subMinY = cb.top;
          if (cb.right > subMaxX) subMaxX = cb.right;
          if (cb.bottom > subMaxY) subMaxY = cb.bottom;
        }
        final samples = PathHelper.sampleCurve(curve, step: curveSampleStep);
        PathSampleRange? sampleRange;
        final segStart = start;
        int? segSampleStart;
        int? segSampleEnd;

        for (int sampleIndex = 0; sampleIndex < samples.length; sampleIndex++) {
          final sampleData = samples[sampleIndex];
          final sample = sampleData.position;
          final sx = sample.dx;
          final sy = sample.dy;
          if (posXList.isEmpty || !subHasPoint) {
            posXList.add(sx);
            posYList.add(sy);
            globalLenList.add(start);
            localLenList.add(0.0);
            subPathIdxList.add(groupIndex);
            curveIdxList.add(i);
            segSampleStart = posXList.length - 1;
            segSampleEnd = segSampleStart;
            subHasPoint = true;
            continue;
          }

          if (sampleIndex == 0) {
            final ldx = posXList.last - sx;
            final ldy = posYList.last - sy;
            if (ldx * ldx + ldy * ldy <= _distancePrecisionSquared) {
              segSampleStart ??= posXList.length - 1;
              segSampleEnd = segSampleStart;
              continue;
            }
          }

          final sampleGlobalLength = segStart + sampleData.length;
          if (sampleGlobalLength - start <= kAccuracy) {
            continue;
          }
          start = sampleGlobalLength;
          posXList.add(sx);
          posYList.add(sy);
          globalLenList.add(start);
          localLenList.add(sampleData.length);
          subPathIdxList.add(groupIndex);
          curveIdxList.add(i);
          segSampleStart ??= posXList.length - 1;
          segSampleEnd = posXList.length - 1;
        }

        if (segSampleStart != null && segSampleEnd != null) {
          sampleRange = PathSampleRange(
            startIndex: segSampleStart,
            endIndex: segSampleEnd,
            startLen: segStart,
            endLen: start,
            bounds: _boundsForCoords(posXList, posYList, segSampleStart, segSampleEnd),
          );
        }
        segSampleRanges.add(sampleRange);
      }

      if (subHasPoint) {
        final rawGroup = rawSegList[groupIndex];
        subPathRanges.add(
          PathSampleRange(
            startIndex: subStartIndex,
            endIndex: posXList.length - 1,
            startLen: subStartLength,
            endLen: start,
            bounds: subHasBounds
                ? Rect.fromLTRB(subMinX, subMinY, subMaxX, subMaxY)
                : _boundsForCoords(posXList, posYList, subStartIndex, posXList.length - 1),
            isClosed: rawGroup.isNotEmpty && rawGroup.last.end == rawGroup.first.start,
          ),
        );
      }
    }

    final count = posXList.length;
    final posX = Float64List.fromList(posXList);
    final posY = Float64List.fromList(posYList);
    final lengthIndex = Float64List.fromList(globalLenList);
    final localLen = Float64List.fromList(localLenList);
    final subPathIndex = Int32List.fromList(subPathIdxList);
    final curveIndex = Int32List.fromList(curveIdxList);
    final tanX = Float64List(count);
    final tanY = Float64List(count);
    _computeSmoothedTangents(posX, posY, tanX, tanY, subPathRanges);

    return PathsSampleData.packed(
      posX: posX,
      posY: posY,
      tanX: tanX,
      tanY: tanY,
      lengthIndex: lengthIndex,
      localLen: localLen,
      subPathIndex: subPathIndex,
      curveIndex: curveIndex,
      subPathRanges: List.unmodifiable(subPathRanges),
      segmentSampleRanges: List.unmodifiable(segSampleRanges),
    );
  }

  /// 当前缓存的路径绘制器
  PathsDrawer? _mDrawer;

  /// 根据路径和虚线状态获取匹配的绘制器
  PathsDrawer get _drawer {
    PathsDrawer? drawer = _mDrawer;
    if (drawer != null) {
      return drawer;
    }
    if (dash.isEmpty) {
      return _mDrawer = meta.allIsLine ? NoDashLineDrawer(meta) : NoDashCurveDrawer(meta);
    }
    return _mDrawer = meta.allIsLine ? DashLineDrawer(meta) : DashCurveDrawer(meta);
  }

  /// 根据路径百分比采样路径点
  PathPoint? sampleAtPercent(double percent) {
    if (meta.totalLength <= 0) {
      return meta.points.firstOrNull;
    }
    return sampleAtLength(meta.totalLength * percent.clamp(0.0, 1.0));
  }

  /// 根据路径长度采样路径点
  PathPoint? sampleAtLength(double length) => meta.sampleAtLength(length);

  /// 更新局部样式后使动画准备结果和派生边界失效
  @override
  void setStyles(List<PathStyleRange> ranges) {
    super.setStyles(ranges);
    _invalidateStyleCaches();
    rebuild();
  }

  @override
  void addStyle(PathStyleRange range) {
    super.addStyle(range);
    _invalidateStyleCaches();
    rebuild();
  }

  @override
  void clearStyles() {
    if (rangeStyles.isEmpty) {
      return;
    }
    super.clearStyles();
    _invalidateStyleCaches();
    rebuild();
  }

  void _invalidateStyleCaches() {
    _resolvedStyles = null;
    _staticStyledBatch = null;
    _staticRibbonBatch = null;
    _dynamicBoundary = null;
  }

  /// 按路径片段索引追加局部样式范围
  @override
  void addStyle2({required int startIndex, required int endIndex, required PaintStyle style}) {
    final segList = meta.segList;
    if (startIndex < 0 || startIndex >= segList.length) {
      throw RangeError.index(startIndex, meta.segList, "startIndex");
    }
    if (endIndex < startIndex || endIndex >= segList.length) {
      throw RangeError.range(endIndex, startIndex, segList.length - 1, "endIndex");
    }
    addStyle(PathStyleRange(start: segList[startIndex].startLen, end: segList[endIndex].endLen, style: style));
  }

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    if (widthByPercent != null) {
      _drawVariableWidth(canvas, style, animateT);
    } else if (rangeStyles.isNotEmpty) {
      _drawStyledRanges(canvas, style, animateT);
    } else {
      _drawer.draw(canvas, viewport, style, animateT);
    }
    if (!needCallLastEnd && !labelIsFollow) {
      return;
    }
    final drawT = animateT.clamp(0.0, 1.0).toDouble();
    final visibleLength = meta.totalLength * drawT;
    if (!needCallLastEnd) {
      // 仅需标签跟随位置时直接按曲线段求点，不触发全路径密集采样
      _followPoint = meta.positionAtLength(visibleLength);
      return;
    }
    final point = sampleAtLength(visibleLength);
    _followPoint = point?.position;
    if (point == null) {
      return;
    }
    onDrawLastEnd(canvas, style, point, visibleLength, drawT);
  }

  @override
  void onDrawShadow(Canvas2 canvas, List<BoxShadow> shadowList, double animateT) {
    final widthByPercent = this.widthByPercent;
    if (widthByPercent == null) {
      super.onDrawShadow(canvas, shadowList, animateT);
      return;
    }
    final path = meta.ribbonPathForRanges(_visibleRanges(animateT), widthByPercent);
    if (path != null) {
      drawShadows(canvas, path, shadowList);
    }
  }

  /// 绘制当前路径动画端点
  void onDrawLastEnd(Canvas2 canvas, PaintStyle style, PathPoint point, double visibleLength, double percent) {}

  /// 当前动画和虚线配置下实际显示的长度范围
  List<DoubleRange> _visibleRanges(double animateT) {
    final drawLen = meta.totalLength * animateT.clamp(0.0, 1.0);
    if (drawLen <= 0) {
      return const [];
    }
    final ranges = dash.isEmpty ? [DoubleRange(0, drawLen)] : meta.visibleDashRanges(drawLen);
    if (rangeStyles.isEmpty) {
      return ranges;
    }
    final styled = _styleSegments(drawLen, const PaintStyle(), canDraw: _canDrawRibbon);
    return PathHelper.intersectRanges(
      styled.map((range) => DoubleRange(range.start, range.end)).toList(),
      ranges,
      precision: kAccuracy,
    );
  }

  /// 以填充轮廓绘制变宽路径
  void _drawVariableWidth(Canvas2 canvas, PaintStyle style, double animateT) {
    final widthByPercent = this.widthByPercent;
    if (widthByPercent == null) {
      return;
    }
    final drawLen = meta.totalLength * animateT.clamp(0.0, 1.0).toDouble();
    if (drawLen <= 0) {
      return;
    }
    if (rangeStyles.isEmpty) {
      final paintStyle = _ribbonStyleOf(style);
      if (paintStyle == null) {
        return;
      }
      final drawRanges = dash.isEmpty ? [DoubleRange(0, drawLen)] : meta.visibleDashRanges(drawLen);
      final path = meta.ribbonPathForRanges(drawRanges, widthByPercent);
      if (path != null) {
        canvas.drawPath(path, getFillPaint(paintStyle));
      }
      return;
    }

    final isStaticFull = drawLen >= meta.totalLength - kAccuracy;
    if (isStaticFull) {
      var batch = _staticRibbonBatch;
      if (batch == null ||
          _staticRibbonBaseStyle != style ||
          !identical(_staticRibbonDash, dash) ||
          !identical(_staticRibbonWidth, widthByPercent)) {
        batch = _buildRibbonBatch(drawLen, style, widthByPercent);
        _staticRibbonBatch = batch;
        _staticRibbonBaseStyle = style;
        _staticRibbonDash = dash;
        _staticRibbonWidth = widthByPercent;
      }
      for (var i = 0; i < batch.length; i++) {
        final entry = batch[i];
        canvas.drawPath(entry.path, getFillPaint(entry.style));
      }
      return;
    }

    final batch = _buildRibbonBatch(drawLen, style, widthByPercent);
    for (var i = 0; i < batch.length; i++) {
      final entry = batch[i];
      canvas.drawPath(entry.path, getFillPaint(entry.style));
    }
  }

  /// 变宽路径能否使用该样式绘制
  static bool _canDrawRibbon(PaintStyle style) =>
      style.strokeColor != null ||
      style.strokeGradient != null ||
      style.fillColor != null ||
      style.fillGradient != null;

  /// 将样式转换为变宽轮廓使用的填充样式
  ///
  /// 优先沿用描边颜色/渐变，符合 line/path mark 默认只配置描边的习惯。
  static PaintStyle? _ribbonStyleOf(PaintStyle style) {
    if (style.strokeColor != null || style.strokeGradient != null) {
      return PaintStyle(fillColor: style.strokeColor, fillGradient: style.strokeGradient);
    }
    if (style.fillColor != null || style.fillGradient != null) {
      return PaintStyle(fillColor: style.fillColor, fillGradient: style.fillGradient);
    }
    return null;
  }

  List<({PaintStyle style, Path path})> _buildRibbonBatch(
    double drawLen,
    PaintStyle baseStyle,
    PathWidthByPercent widthByPercent,
  ) {
    final segments = _styleSegments(drawLen, baseStyle, canDraw: _canDrawRibbon);
    if (segments.isEmpty) {
      return const [];
    }
    final grouped = <PaintStyle, List<DoubleRange>>{};
    final dashes = dash.isEmpty ? null : meta.dashRanges;
    var dashCursor = 0;
    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      final paintStyle = _ribbonStyleOf(seg.style);
      if (paintStyle == null) {
        continue;
      }
      final bucket = grouped.putIfAbsent(paintStyle, () => <DoubleRange>[]);
      if (dashes == null) {
        bucket.add(DoubleRange(seg.start, seg.end));
      } else {
        dashCursor = _appendDashIntersection(bucket, seg.start, seg.end, dashes, dashCursor);
      }
    }
    final batch = <({PaintStyle style, Path path})>[];
    for (final entry in grouped.entries) {
      if (entry.value.isEmpty) {
        continue;
      }
      final path = Path();
      if (meta.appendRibbonRangesToPath(path, entry.value, widthByPercent)) {
        batch.add((style: entry.key, path: path));
      }
    }
    return batch;
  }

  /// 按长度范围拆分样式，并截取原始路径绘制样式覆盖（预解析 + 单游标虚线交集 + 同样式合批）
  void _drawStyledRanges(Canvas2 canvas, PaintStyle style, double animateT) {
    final drawLen = meta.totalLength * animateT.clamp(0.0, 1.0).toDouble();
    if (drawLen <= 0) {
      return;
    }
    final isStaticFull = drawLen >= meta.totalLength - kAccuracy;
    if (isStaticFull) {
      var batch = _staticStyledBatch;
      if (batch == null || _staticStyledBaseStyle != style || !identical(_staticStyledDash, dash)) {
        batch = _buildStyledBatch(drawLen, style);
        _staticStyledBatch = batch;
        _staticStyledBaseStyle = style;
        _staticStyledDash = dash;
      }
      for (var i = 0; i < batch.length; i++) {
        final entry = batch[i];
        canvas.drawPath(entry.path, getStrokePaint(entry.style, strokeWidth: strokeWidth));
      }
      return;
    }

    final batch = _buildStyledBatch(drawLen, style);
    for (var i = 0; i < batch.length; i++) {
      final entry = batch[i];
      canvas.drawPath(entry.path, getStrokePaint(entry.style, strokeWidth: strokeWidth));
    }
  }

  List<({PaintStyle style, Path path})> _buildStyledBatch(double drawLen, PaintStyle baseStyle) {
    final segments = _styleSegments(drawLen, baseStyle);
    if (segments.isEmpty) {
      return const [];
    }
    final grouped = <PaintStyle, List<DoubleRange>>{};
    final dashes = dash.isEmpty ? null : meta.dashRanges;
    var dashCursor = 0;
    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      final bucket = grouped.putIfAbsent(seg.style, () => <DoubleRange>[]);
      if (dashes == null) {
        bucket.add(DoubleRange(seg.start, seg.end));
      } else {
        dashCursor = _appendDashIntersection(bucket, seg.start, seg.end, dashes, dashCursor);
      }
    }
    final batch = <({PaintStyle style, Path path})>[];
    for (final entry in grouped.entries) {
      if (entry.value.isEmpty) {
        continue;
      }
      final path = Path();
      if (meta.appendRangesToPath(path, entry.value)) {
        batch.add((style: entry.key, path: path));
      }
    }
    return batch;
  }

  static int _appendDashIntersection(
    List<DoubleRange> out,
    double start,
    double end,
    List<DoubleRange> dashes,
    int dashCursor,
  ) {
    var cursor = dashCursor;
    while (cursor < dashes.length && dashes[cursor].end <= start + kAccuracy) {
      cursor++;
    }
    var j = cursor;
    while (j < dashes.length) {
      final d = dashes[j];
      if (d.start >= end - kAccuracy) {
        break;
      }
      final s = start > d.start ? start : d.start;
      final e = end < d.end ? end : d.end;
      if (e - s > kAccuracy) {
        out.add(DoubleRange(s, e));
      }
      if (d.end <= end + kAccuracy) {
        cursor = j + 1;
      }
      j++;
    }
    return cursor;
  }

  /// 预解析完整路径上的非重叠局部样式区间（仅在 rangeStyles 变化后运行一次扫描线）
  List<({double start, double end, PaintStyle? style})> _ensureResolvedStyles() {
    final cached = _resolvedStyles;
    if (cached != null) {
      return cached;
    }
    final total = meta.totalLength;
    if (total <= kAccuracy) {
      return _resolvedStyles = const [];
    }
    final overrides = <PathStyleRange>[];
    final events = <({double offset, int index, bool starts})>[];
    for (final range in rangeStyles) {
      final start = math.min(range.start, range.end).clamp(0.0, total);
      final end = math.max(range.start, range.end).clamp(0.0, total);
      if (end - start <= kAccuracy) {
        continue;
      }
      final index = overrides.length;
      overrides.add(PathStyleRange(start: start, end: end, style: range.style));
      events.add((offset: start, index: index, starts: true));
      events.add((offset: end, index: index, starts: false));
    }
    events.sort((a, b) => a.offset.compareTo(b.offset));

    final resolved = <({double start, double end, PaintStyle? style})>[];
    final activeOverrides = SplayTreeSet<int>();
    double cursor = 0;
    int eventIndex = 0;

    void pushSpan(double s, double e) {
      if (e - s <= kAccuracy) {
        return;
      }
      final PaintStyle? style = activeOverrides.isEmpty ? null : overrides[activeOverrides.last].style;
      if (resolved.isNotEmpty) {
        final last = resolved.last;
        if (last.style == style && s - last.end <= kAccuracy) {
          resolved[resolved.length - 1] = (start: last.start, end: e, style: last.style);
          return;
        }
      }
      resolved.add((start: s, end: e, style: style));
    }

    while (eventIndex < events.length) {
      final offset = events[eventIndex].offset;
      pushSpan(cursor, offset);

      int nextEventIndex = eventIndex;
      while (nextEventIndex < events.length && (events[nextEventIndex].offset - offset).abs() <= kAccuracy) {
        nextEventIndex += 1;
      }
      for (int i = eventIndex; i < nextEventIndex; i++) {
        if (!events[i].starts) {
          activeOverrides.remove(events[i].index);
        }
      }
      for (int i = eventIndex; i < nextEventIndex; i++) {
        if (events[i].starts) {
          activeOverrides.add(events[i].index);
        }
      }
      eventIndex = nextEventIndex;
      cursor = offset;
    }
    pushSpan(cursor, total);
    return _resolvedStyles = resolved;
  }

  /// 将当前可见长度拆分成带样式的连续范围（直接切分预解析结果，O(visible) 零排序）
  List<PathStyleRange> _styleSegments(
    double maxLen,
    PaintStyle baseStyle, {
    bool Function(PaintStyle style)? canDraw,
  }) {
    final resolved = _ensureResolvedStyles();
    if (resolved.isEmpty || maxLen <= kAccuracy) {
      return const [];
    }
    final result = <PathStyleRange>[];
    for (var i = 0; i < resolved.length; i++) {
      final span = resolved[i];
      if (span.start >= maxLen - kAccuracy) {
        break;
      }
      final end = span.end < maxLen ? span.end : maxLen;
      if (end - span.start <= kAccuracy) {
        continue;
      }
      final style = span.style ?? baseStyle;
      if (!(canDraw?.call(style) ?? style.canDrawStroke)) {
        continue;
      }
      _addStyleSegment(result, PathStyleRange(start: span.start, end: end, style: style));
    }
    return result;
  }

  /// 追加样式范围并合并相邻的同样式范围
  void _addStyleSegment(List<PathStyleRange> result, PathStyleRange next) {
    final last = result.isEmpty ? null : result.last;
    if (last != null && last.style == next.style && next.start - last.end <= kAccuracy) {
      result[result.length - 1] = PathStyleRange(start: last.start, end: next.end, style: last.style);
      return;
    }
    result.add(next);
  }

  /// 是否需要实时计算当前结尾端点
  bool get needCallLastEnd => false;

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    final widthByPercent = this.widthByPercent;
    if (widthByPercent != null) {
      if (!boundary.asRect.contains(point)) {
        return false;
      }
      final path = meta.ribbonPathForRanges(_visibleRanges(animationT ?? 1), widthByPercent);
      return path?.contains(point) ?? false;
    }
    // 粗筛半径同时也是命中容差，并额外考虑线宽
    final slop = math.max(accuracy, 2.0) + (strokeWidth ?? 0) / 2;
    final b = meta.bounds;
    final px = point.dx;
    final py = point.dy;
    // O(1) 包围盒预过滤，避免未命中路径误触发 RTree 构建
    if (px < b.left - slop || px > b.right + slop || py < b.top - slop || py > b.bottom + slop) {
      return false;
    }
    final segList = meta.segList;
    if (segList.length <= _rtreeMinSegments) {
      for (var i = 0; i < segList.length; i++) {
        final curve = segList[i].curve;
        final cb = curve.boundary;
        if (px < cb.left - slop || px > cb.right + slop || py < cb.top - slop || py > cb.bottom + slop) {
          continue;
        }
        if (curve.contains(point, epsilon: slop)) {
          return true;
        }
      }
      return false;
    }
    for (var e in meta.rtree.search(Rect.fromCircle(center: point, radius: slop))) {
      if (e.curve.contains(point, epsilon: slop)) {
        return true;
      }
    }
    return false;
  }

  @override
  Boundary get boundary {
    final fullBounds = super.boundary;
    final widthByPercent = this.widthByPercent;
    final animT = animationT ?? 1.0;
    if (widthByPercent == null || (dash.isEmpty && rangeStyles.isEmpty && animT >= 1)) {
      return fullBounds;
    }
    final cached = _dynamicBoundary;
    if (cached != null &&
        _dynamicBoundaryT == animT &&
        identical(_dynamicBoundaryDash, dash) &&
        identical(_dynamicBoundaryWidth, widthByPercent)) {
      return cached;
    }
    // 范围端点可能新增采样位置，边界需要包含其真实宽度和偏移
    final path = meta.ribbonPathForRanges(_visibleRanges(animT), widthByPercent);
    final result = path == null
        ? fullBounds
        : RectBoundary.fromRect(fullBounds.asRect.expandToInclude(path.getBounds()));
    _dynamicBoundary = result;
    _dynamicBoundaryT = animT;
    _dynamicBoundaryDash = dash;
    _dynamicBoundaryWidth = widthByPercent;
    return result;
  }

  @override
  Boundary onBoundary() {
    final widthByPercent = this.widthByPercent;
    final path = widthByPercent == null
        ? null
        : meta.ribbonPathForRanges([DoubleRange(0, meta.totalLength)], widthByPercent);
    return RectBoundary.fromRect(path?.getBounds() ?? meta.bounds);
  }

  @override
  Rect? get shaderRect => paintShaderRect ?? boundary.asRect;

  @override
  Path getPath() => meta.fullPath;

  @override
  bool hasSameMorphGeometry(Shape end) {
    if (identical(this, end)) {
      return true;
    }
    if (end is! PathsShape || runtimeType != PathsShape || end.runtimeType != PathsShape) {
      return false;
    }
    if (strokeWidth != end.strokeWidth ||
        !identical(widthByPercent, end.widthByPercent) ||
        curveDashByPath != end.curveDashByPath ||
        curveSampleStep != end.curveSampleStep ||
        rawSegList.length != end.rawSegList.length ||
        !listEquals(dash, end.dash) ||
        !listEquals(rangeStyles, end.rangeStyles)) {
      return false;
    }
    if (_meta != null && end._meta != null) {
      if ((_meta!.totalLength - end._meta!.totalLength).abs() > kAccuracy || _meta!.bounds != end._meta!.bounds) {
        return false;
      }
    }
    for (var g = 0; g < rawSegList.length; g++) {
      final aGroup = rawSegList[g];
      final bGroup = end.rawSegList[g];
      if (aGroup.length != bGroup.length) {
        return false;
      }
      for (var i = 0; i < aGroup.length; i++) {
        final a = aGroup[i];
        final b = bGroup[i];
        if (a.start != b.start || a.end != b.end || a.c1 != b.c1 || a.c2 != b.c2) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  Rect? morphBoundsTo(Shape end) {
    if (end is! PathsShape ||
        runtimeType != PathsShape ||
        end.runtimeType != PathsShape ||
        !supportsPathMorph ||
        !end.supportsPathMorph) {
      return null;
    }
    final b1 = meta.bounds;
    final b2 = end.meta.bounds;
    var minX = math.min(b1.left, b2.left);
    var minY = math.min(b1.top, b2.top);
    var maxX = math.max(b1.right, b2.right);
    var maxY = math.max(b1.bottom, b2.bottom);
    // 控制点的凸包覆盖路径形变，避免曲线在中间帧越出端点包围盒
    for (var s = 0; s < 2; s++) {
      final groups = s == 0 ? rawSegList : end.rawSegList;
      for (var g = 0; g < groups.length; g++) {
        final curves = groups[g];
        for (var i = 0; i < curves.length; i++) {
          final curve = curves[i];
          final c1 = curve.c1;
          final c2 = curve.c2;
          if (c1.dx < minX) minX = c1.dx;
          if (c1.dy < minY) minY = c1.dy;
          if (c1.dx > maxX) maxX = c1.dx;
          if (c1.dy > maxY) maxY = c1.dy;
          if (c2.dx < minX) minX = c2.dx;
          if (c2.dy < minY) minY = c2.dy;
          if (c2.dx > maxX) maxX = c2.dx;
          if (c2.dy > maxY) maxY = c2.dy;
        }
      }
    }
    final bounds = Rect.fromLTRB(minX, minY, maxX, maxY);
    return bounds.isFinite ? bounds : null;
  }

  @override
  List<Curve?> onBuildSegments() {
    final groupCount = rawSegList.length;
    if (groupCount == 0) {
      return const [];
    }
    var totalLen = groupCount - 1;
    for (var i = 0; i < groupCount; i++) {
      totalLen += rawSegList[i].length;
    }
    final result = List<Curve?>.filled(totalLen, null);
    var offset = 0;
    for (var i = 0; i < groupCount; i++) {
      if (i > 0) {
        offset++;
      }
      final group = rawSegList[i];
      for (var j = 0; j < group.length; j++) {
        result[offset++] = group[j];
      }
    }
    return result;
  }

  @override
  Path? Function(double) prepareLerp(covariant PathsShape end) {
    final morph = preparePathMorph(end);
    return (t) => morph?.lerp(t);
  }

  @override
  Path? lerp(covariant PathsShape end, double t) {
    if (identical(this, end)) {
      return null;
    }
    return PathMorph.fromSegments(segments, end.segments).lerp(t);
  }

  @override
  void rebuild() {
    _staticStyledBatch = null;
    _staticRibbonBatch = null;
    _dynamicBoundary = null;
    _meta?.clearRibbonCache();
    super.rebuild();
    _mDrawer?.dispose();
    _mDrawer = null;
  }

  @override
  void onDashChanged() {
    _meta?.clearRenderCaches();
    rebuild();
  }

  @override
  void dispose() {
    _resolvedStyles = null;
    _staticStyledBatch = null;
    _staticRibbonBatch = null;
    _dynamicBoundary = null;
    _meta?.clearRenderCaches();
    _mDrawer?.dispose();
    _mDrawer = null;
    super.dispose();
  }

  @override
  LabelResult labelPosition(LabelPosition pos) {
    if (pos == LabelPosition.follow) {
      final p = _followPoint;
      if (p != null) {
        return LabelResult(p, Alignment.center);
      }
    }
    return LabelHelper.computeOfShape(this, pos);
  }

  /// 单遍原地平滑采样点切向量，复用相邻段方向将开方次数减半且零临时对象分配
  static void _computeSmoothedTangents(
    Float64List posX,
    Float64List posY,
    Float64List tanX,
    Float64List tanY,
    List<PathSampleRange> ranges,
  ) {
    for (var r = 0; r < ranges.length; r++) {
      final range = ranges[r];
      final start = range.startIndex;
      final end = range.endIndex;
      if (start == end) {
        tanX[start] = 1.0;
        tanY[start] = 0.0;
        continue;
      }
      final closed = range.isClosed && end - start >= 2;
      double prevOutX = 0.0;
      double prevOutY = 0.0;
      double firstOutX = 0.0;
      double firstOutY = 0.0;

      for (var i = start; i <= end; i++) {
        double inX = 0.0;
        double inY = 0.0;
        if (i > start) {
          inX = prevOutX;
          inY = prevOutY;
        } else if (closed) {
          final dx = posX[start] - posX[end - 1];
          final dy = posY[start] - posY[end - 1];
          final d = math.sqrt(dx * dx + dy * dy);
          if (d > kAccuracy && d.isFinite) {
            inX = dx / d;
            inY = dy / d;
          }
        }

        double outX = 0.0;
        double outY = 0.0;
        if (i < end) {
          final dx = posX[i + 1] - posX[i];
          final dy = posY[i + 1] - posY[i];
          final d = math.sqrt(dx * dx + dy * dy);
          if (d > kAccuracy && d.isFinite) {
            outX = dx / d;
            outY = dy / d;
          }
          if (i == start) {
            firstOutX = outX;
            firstOutY = outY;
          }
        } else if (closed) {
          outX = firstOutX;
          outY = firstOutY;
        }

        final sx = inX + outX;
        final sy = inY + outY;
        final sd = math.sqrt(sx * sx + sy * sy);
        if (sd > kAccuracy && sd.isFinite) {
          tanX[i] = sx / sd;
          tanY[i] = sy / sd;
        } else if (closed && i == end) {
          tanX[i] = tanX[start];
          tanY[i] = tanY[start];
        } else if (i > start && (inX != 0.0 || inY != 0.0)) {
          tanX[i] = inX;
          tanY[i] = inY;
        } else if (i == start && (outX != 0.0 || outY != 0.0)) {
          tanX[i] = outX;
          tanY[i] = outY;
        } else {
          tanX[i] = 1.0;
          tanY[i] = 0.0;
        }

        prevOutX = outX;
        prevOutY = outY;
      }
    }
  }

  static Rect _boundsForCoords(List<double> xs, List<double> ys, int start, int end) {
    if (start > end) {
      return Rect.zero;
    }
    var minX = xs[start];
    var maxX = minX;
    var minY = ys[start];
    var maxY = minY;
    for (var i = start + 1; i <= end; i++) {
      final x = xs[i];
      final y = ys[i];
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }
}
