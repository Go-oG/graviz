import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Align, Viewport;

/// 绑定一条比例尺的坐标轴视图，[C] 为所属坐标系的视图类型。
///
/// 子类在测量时为标签和标题预留空间，并通过各个 `onBuild*` 方法
/// 将比例尺上的位置转换为具体图形。构建方法返回 `null` 时跳过该图形。
///
/// 绘制时，[getShowRange] 确定可见区间，[computeAxisShowData] 生成刻度、
/// 标签和分区。缩放连续轴或时间轴时，刻度间隔可随可见区间变化，
/// 刻度和数据图元仍使用同一条全域比例尺定位。
abstract class AxisView<C extends CoordView> extends ViewNode with ScaleEventMixin, DisposerMixin {
  final C coord;
  final ScaleBinding scaleBinding;
  final AxisIndex axisIndex = AxisIndex();

  /// 按刻度缓存分隔线。值为 `null` 表示子类已处理该刻度并决定跳过绘制
  final Map<AxisTickInfo, AxisSplitLineShape?> splitLineMap = {};

  /// 按区间缓存分隔区域，与 [splitLineMap] 一样保留空的构建结果
  final Map<ScaleBand, AxisSplitAreaShape?> splitAreaMap = {};

  /// 先布局标签并处理重叠，再按可见性规则生成刻度，管理两者的复用和过渡动画
  @protected
  late final axisBuffer = AxisBuffer(
    coordTransposed: coord.isTransposed,
    axisDim: axisDim,
    tickFun: onBuildTick,
    labelFun: onBuildLabel,
    placeLabel: labelPlacer,
    calculateFun: (scale, range, scaleSpec, axisSpec) => computeAxisShowData(scale, range),
    repaint: () => repaint(),
  );

  AxisView(super.context, this.coord, this.scaleBinding) {
    layoutParams = LayoutParams.matchAll();
    zIndex = Priority.lowest;
  }

  Shape? _axisLine;
  Text2? _titleNode;
  List<AxisSplitLineShape>? _cachedSplitLines;
  List<(AxisSplitAreaShape, PaintStyle)>? _cachedSplitAreas;

  /// 子类测量后记录的标签占用尺寸，用于确定轴厚度和绘制偏移
  @protected
  Size labelMaxSize = Size.zero;

  // 动画期间新旧标签可能同时可见，预留尺寸可以暂时大于本次测量的目标尺寸
  Size _reservedLabelSize = Size.zero;
  Size _targetLabelSize = Size.zero;

  // 仅缓存全域采样的测量结果，缩放后可见标签的尺寸单独计算
  ({List<Object?> domain, AxisSpec spec, LabelStyle style, Size size})? _labelMeasure;

  // 测量阶段已算出的刻度可供紧接着的绘制复用一次
  ({Scale scale, AxisShowData data})? _measuredTicks;

  List<AnimNode> _axisShapeAnimations = [];

  // 视口、布局或比例尺变化后，延迟到下一次绘制统一重建图形
  bool _axisShapeDirty = true;

  // 标记下次更新是否允许过渡动画。缩放和数据变化都可能置位
  bool _axisZoomChanged = false;
  double _lastProjectedZoom = 1;

  AxisSpec? _axisSpec;
  int _defaultSpecIndex = 0;

  Iterable<AxisSpec> get _directionSpecs => coord.coord.axisStyles.where(
    (spec) => spec.isX ? encoder.dim.isXPos : encoder.dim.isYPos,
  );

  AxisSpec? get _scaleSpec {
    final scaleId = encoder.scaleId;
    if (scaleId == null || scaleId.isEmpty) return null;
    return _directionSpecs.firstWhereOrNull((spec) => spec.scaleId == scaleId);
  }

  /// 已通过 `scaleId` 匹配配置的轴不占用同方向的默认配置名额
  @internal
  bool get hasScaleAxisSpec => _scaleSpec != null;

  /// 由坐标系在分配未指定 `scaleId` 的轴配置时调用，序号从零开始
  @internal
  void setDefaultSpecIndex(int index) {
    if (_defaultSpecIndex == index) return;
    _defaultSpecIndex = index;
    _axisSpec = null;
    _axisShapeDirty = true;
    clearShape();
  }

  /// 优先按 `scaleId` 匹配，其次按序选取同一数据方向的默认配置
  /// 序号越界时复用第一份默认配置，没有默认配置时由 [onBuildAxisSpec] 推断
  AxisSpec get axisSpec {
    final spec = _axisSpec ?? _scaleSpec;
    if (spec != null) {
      return _axisSpec = spec;
    }
    final defaults = _directionSpecs.where((spec) => spec.scaleId?.isNotEmpty != true).toList(growable: false);
    if (defaults.isEmpty) {
      return _axisSpec = onBuildAxisSpec();
    }
    return _axisSpec = _defaultSpecIndex < defaults.length ? defaults[_defaultSpecIndex] : defaults.first;
  }

  @override
  void onCreated() {
    super.onCreated();
    addDispose(axisViewPort.listen(onAxisViewportChange, Priority.normal));
  }

  @override
  void dispose() {
    _clearAxisAnimations();
    clearShape();
    axisBuffer.dispose();
    super.dispose();
  }

  /// 停止当前动画并释放轴线、标题、分隔线和分隔区域
  ///
  /// [keepAnimRecords] 为真时保留刻度和标签，供 [AxisBuffer] 在下次更新时
  /// 匹配新旧图形并复用已有对象
  @protected
  void clearShape({bool keepAnimRecords = false}) {
    _clearAxisAnimations();
    if (!keepAnimRecords) {
      axisBuffer.clearShape();
    }
    _cachedSplitAreas = null;
    disposeList(splitAreaMap.values);
    splitAreaMap.clear();

    _cachedSplitLines = null;
    disposeList(splitLineMap.values);
    splitLineMap.clear();
    _axisLine?.dispose();
    _axisLine = null;
    _titleNode?.dispose();
    _titleNode = null;
  }

  @override
  void themeChange(ChartTheme oldTheme, ChartTheme newTheme) {
    super.themeChange(oldTheme, newTheme);
    _labelMeasure = null;
    _measuredTicks = null;
    _cachedSplitLines = null;
    _cachedSplitAreas = null;
    _axisShapeDirty = true;
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    final isZoom = reason == LayoutReason.coordZoom;
    final isDataAnimation = reason == LayoutReason.dataChange && axisSpec.animation != null;
    final keepAnimRecords = isZoom || isDataAnimation;
    _axisShapeDirty = true;
    _axisZoomChanged = _axisZoomChanged || keepAnimRecords;
    clearShape(keepAnimRecords: keepAnimRecords);
  }

  @override
  void onScaleChanged(ScaleChangeEvent e) {
    if (scaleKey != e.scaleKey) return;
    _labelMeasure = null;
    _measuredTicks = null;
    _axisShapeDirty = true;
    _axisZoomChanged = true;
    clearShape(keepAnimRecords: true);
  }

  @protected
  Shape? getLines(Scale scale, AxisShowData result) {
    if (_axisLine != null) {
      return _axisLine;
    }
    final axisLine = axisSpec.line;
    if (axisLine != null) {
      _axisLine = onBuildAxisLine(axisLine, scale, result.visibleRange);
    }
    return _axisLine;
  }

  @protected
  List<AxisSplitLineShape> getDrawSplitLines(Scale scale, AxisShowData result) {
    final cached = _cachedSplitLines;
    if (cached != null) {
      return cached;
    }
    final splitLine = axisSpec.splitLine;
    if (splitLine == null) {
      return _cachedSplitLines = const [];
    }
    final theme = context.option.theme;
    final ticks = result.ticks;
    final shapeList = <AxisSplitLineShape>[];
    for (final tick in ticks) {
      AxisSplitLineShape? tickShape;
      if (splitLineMap.containsKey(tick)) {
        tickShape = splitLineMap[tick];
      } else {
        tickShape = onBuildSplitLine(splitLine, scale, result.visibleRange, tick);
        splitLineMap[tick] = tickShape;
      }
      if (tickShape != null) {
        tickShape.style = splitLine.getStyle(theme, tickShape.value);
        shapeList.add(tickShape);
      }
    }
    return _cachedSplitLines = shapeList;
  }

  @protected
  List<AxisSplitAreaShape> getDrawSplitAreas(Scale scale, AxisShowData result) {
    final splitArea = axisSpec.splitArea;
    if (splitArea == null) {
      return const [];
    }
    final cached = _cachedSplitAreas;
    if (cached != null) {
      return [for (final entry in cached) entry.$1];
    }
    final entries = _resolveSplitAreas(scale, splitArea, result);
    return [for (final entry in entries) entry.$1];
  }

  List<(AxisSplitAreaShape, PaintStyle)> _resolveSplitAreas(Scale scale, SplitArea splitArea, AxisShowData result) {
    final cached = _cachedSplitAreas;
    if (cached != null) {
      return cached;
    }
    final theme = context.option.theme;
    final bands = result.bands;
    final entries = <(AxisSplitAreaShape, PaintStyle)>[];
    for (final band in bands) {
      AxisSplitAreaShape? bandShape;
      if (splitAreaMap.containsKey(band)) {
        bandShape = splitAreaMap[band];
      } else {
        bandShape = onBuildSplitArea(splitArea, scale, result.visibleRange, band);
        splitAreaMap[band] = bandShape;
      }
      if (bandShape != null) {
        entries.add((bandShape, splitArea.getStyle(theme, bandShape.value)));
      }
    }
    return _cachedSplitAreas = entries;
  }

  /// 根据 [tick] 在全域比例尺上的位置构建刻度，[range] 表示当前可见区间
  @protected
  AxisTickShape? onBuildTick(AxisTick axisTick, Scale scale, NormalizedRange range, AxisTickInfo tick);

  /// 构建经过指定刻度的分隔线，具体形状由坐标系决定
  @protected
  AxisSplitLineShape? onBuildSplitLine(SplitLine splitLine, Scale scale, NormalizedRange range, AxisTickInfo tick);

  /// 构建 [band] 覆盖的分隔区域
  @protected
  AxisSplitAreaShape? onBuildSplitArea(SplitArea splitArea, Scale scale, NormalizedRange range, ScaleBand band);

  /// 未提供 [labelPlacer] 时，由子类根据格式化后的 [label] 构建标签图形
  @protected
  AxisLabelShape? onBuildLabel(AxisLabel axisLabel, Scale scale, NormalizedRange range, AxisLabelInfo label);

  /// 可选的标签定位回调。提供后，[AxisBuffer] 可根据新位置直接复用已有标签
  @protected
  AxisLabelPlacer? get labelPlacer => null;

  @protected
  Text2? onBuildAxisTitle(Scale scale, NormalizedRange range);

  @protected
  Shape? onBuildAxisLine(AxisLine axisLine, Scale scale, NormalizedRange range);

  @protected
  LabelStyle axisLabelStyle(AxisLabel axisLabel, [Angle rotate = Angle.zero]) {
    final style = axisLabel.resolveStyle(context.option.theme);
    final angle = axisLabel.rotate + rotate;
    if (angle.isZero) {
      return style;
    }
    return style.copyWith(rotate: angle);
  }

  /// 标签旋转前的文本尺寸，用于计算绘制锚点
  @protected
  Size axisLabelRawSize(AxisLabel axisLabel, String text, [Angle rotate = Angle.zero]) {
    return axisLabelStyle(axisLabel, rotate).measure(text);
  }

  /// 标签旋转后的轴对齐包围盒尺寸，[rotate] 为子类附加的旋转角度
  @protected
  Size axisLabelSize(AxisLabel axisLabel, String text, [Angle rotate = Angle.zero]) {
    final style = axisLabelStyle(axisLabel, rotate);
    final rawSize = style.measure(text);
    final sinValue = style.rotate.sin.abs();
    final cosValue = style.rotate.cos.abs();
    return Size(
      rawSize.width * cosValue + rawSize.height * sinValue,
      rawSize.width * sinValue + rawSize.height * cosValue,
    );
  }

  /// 估算布局时应为标签预留的最大宽高，包含旋转和用户指定的最小占位
  ///
  /// 先从全域采样，避免平移时轴厚度频繁变化。连续轴放大后，
  /// 纵轴或标签有旋转的轴还会测量当前可见标签，以容纳更宽的文本
  @protected
  Size measureLabelMaxSize(AxisLabel axisLabel) {
    final style = axisLabelStyle(axisLabel);
    if (!style.canDraw) {
      return _targetLabelSize = _reservedLabelSize = Size.zero;
    }

    final scale = axisScale;
    final domain = scale?.domain;
    final cached = _labelMeasure;
    final spec = axisSpec;
    var measure =
        cached != null && identical(cached.domain, domain) && identical(cached.spec, spec) && cached.style == style
        ? cached.size
        : _measureLabels(style, _sampleMeasureLabels(domain ?? const []));
    // 用户的 formatter 可能读取外部状态，正常的重新布局仍需重新调用它
    _labelMeasure = domain != null && axisLabel.formatter == null
        ? (domain: domain, spec: spec, style: style, size: measure)
        : null;
    // 小数或时分秒可能比全域端点更宽。未旋转的横轴标签只占用文本高度
    _measuredTicks = null;
    if (scale is ContinuousScale && axisViewPort.zoom > 1 && (axisDim == AxisDim.y || !style.rotate.isZero)) {
      final data = _calculateTicks(scale, getShowRange());
      _measuredTicks = (scale: scale, data: data);
      final visible = _measureLabels(style, data.labels.map((label) => label.label));
      measure = Size(math.max(measure.width, visible.width), math.max(measure.height, visible.height));
    }
    final specifiedSize = axisLabel.labelExtendSize ?? 0;
    _targetLabelSize = Size(math.max(measure.width, specifiedSize), math.max(measure.height, specifiedSize));

    if (!_axisShapeAnimations.any((node) => !node.isFinished)) {
      _reservedLabelSize = _targetLabelSize;
    } else {
      _reservedLabelSize = Size(
        math.max(_reservedLabelSize.width, _targetLabelSize.width),
        math.max(_reservedLabelSize.height, _targetLabelSize.height),
      );
    }
    return _reservedLabelSize;
  }

  Size _measureLabels(LabelStyle style, Iterable<String> labels) {
    final sinValue = style.rotate.sin.abs();
    final cosValue = style.rotate.cos.abs();
    final isZeroRotate = style.rotate.isZero;

    Size measureText(String text) {
      final rawSize = style.measure(text);
      if (isZeroRotate) return rawSize;
      return Size(
        rawSize.width * cosValue + rawSize.height * sinValue,
        rawSize.width * sinValue + rawSize.height * cosValue,
      );
    }

    var maxW = 0.0;
    var maxH = 0.0;
    for (final text in labels) {
      final size = measureText(text);
      if (size.width > maxW) maxW = size.width;
      if (size.height > maxH) maxH = size.height;
    }
    return Size(maxW, maxH);
  }

  Iterable<String> _sampleMeasureLabels(List<Object?> domains) {
    const sampleThreshold = 64;
    if (domains.length <= sampleThreshold) {
      final result = <String>[];
      for (final value in domains) {
        final text = formatLabel(value);
        if (text.isNotEmpty) result.add(text);
      }
      return result;
    }

    final result = <String>{};
    // 采样首尾、均匀分布点，并扫描选出字符长度最长的若干候选，避免万级类目全量 TextPainter 排版
    final step = math.max(1, domains.length ~/ 16);
    var longest = '';
    var secondLongest = '';
    for (var i = 0; i < domains.length; i++) {
      final isSample = i == 0 || i == domains.length - 1 || i % step == 0;
      final text = formatLabel(domains[i]);
      if (text.isEmpty) continue;
      if (isSample) {
        result.add(text);
      }
      if (text.length > longest.length) {
        secondLongest = longest;
        longest = text;
      } else if (text.length > secondLongest.length && text != longest) {
        secondLongest = text;
      }
    }
    if (longest.isNotEmpty) result.add(longest);
    if (secondLongest.isNotEmpty) result.add(secondLongest);
    return result;
  }

  @protected
  LabelStyle axisTitleStyle(AxisTitle axisTitle) {
    final style = axisTitle.labelStyle;
    if (style != const LabelStyle()) {
      return style;
    }
    final axisTheme = context.option.theme.axisTheme;
    return LabelStyle(
      textStyle: TextStyle(color: axisTheme.titleColor, fontSize: axisTheme.titleFontSize),
    );
  }

  @protected
  Size titleRawSize(AxisTitle axisTitle) {
    return axisTitleStyle(axisTitle).measure(axisTitle.name);
  }

  @protected
  Size titleSize(AxisTitle? axisTitle) {
    if (axisTitle == null || axisTitle.name.isEmpty) {
      return Size.zero;
    }
    final textSize = titleRawSize(axisTitle);
    final sinValue = math.sin(axisTitle.rotate).abs();
    final cosValue = math.cos(axisTitle.rotate).abs();
    return Size(
      textSize.width * cosValue + textSize.height * sinValue,
      textSize.width * sinValue + textSize.height * cosValue,
    );
  }

  @protected
  Text2? buildAxisName(AxisTitle? axisName, Offset alignPoint, Alignment align) {
    if (axisName == null || axisName.name.isEmpty) {
      return null;
    }
    final style = axisTitleStyle(axisName).copyWith(rotate: Angle.radians(axisName.rotate));
    return Text2(text: axisName.name, labelStyle: style, alignPoint: alignPoint, align: align);
  }

  /// 同步视觉方向上的滚动偏移，并使上次可见区间的刻度和图形失效
  ///
  /// 平移时在下次绘制更新可见内容。连续轴缩放还可能改变标签尺寸，
  /// 因此除非坐标系正在布局，否则会请求重新测量
  @protected
  void onAxisViewportChange(ViewportEvent event) {
    if (axisDim.isX) {
      scrollX = axisViewPort.scroll;
    } else {
      scrollY = axisViewPort.scroll;
    }
    _measuredTicks = null;
    if (event == ViewportEvent.zoomChange) {
      _axisZoomChanged = true;
      if (axisScale is ContinuousScale && coord.mRState != RenderState.inLayout) {
        markSelfDirtyLayout(LayoutReason.coordZoom);
      }
    }
    _axisShapeDirty = true;
    clearShape(keepAnimRecords: true);
  }

  /// 返回可见部分在全域比例尺上的归一化区间，两个端点均在 `[0, 1]` 内
  /// 视口方向与比例尺方向不一致时，直线轴可通过 [rangeForPixels] 换算
  @protected
  NormalizedRange getShowRange() => axisViewPort.dataRange;

  /// 用 [pixelOf] 映射的两个端点反推直线轴的可见区间。
  /// 保留像素跨度的正负号以兼容反向轴，再将结果按比例尺位置升序排列。
  @protected
  NormalizedRange rangeForPixels(double start, double end) {
    final origin = pixelOf(Normalized.zero);
    final span = pixelOf(Normalized.one) - origin;
    if (span.abs() <= Viewport.defaultEpsilon) return axisViewPort.dataRange;
    final a = ((start - origin) / span).clamp(0.0, 1.0);
    final b = ((end - origin) / span).clamp(0.0, 1.0);
    return NormalizedRange.of(math.min(a, b), math.max(a, b));
  }

  /// 坐标投影后的额外放大倍率，默认无额外缩放
  ///
  /// 例如极坐标的矩形选区难以表示为单个角度区间，可覆盖此值，
  /// 让 [AxisHelper] 在原有轴范围内增加目标刻度数
  @protected
  double get projectedZoom => 1;

  // 按可见区间选择步长。例如线性轴目标为 5 段时，可见范围从 0–100
  // 缩小到 40–50，自动步长可从 20 变为 2。时间轴则可改用更细的日历单位
  AxisShowData _calculateTicks(Scale scale, NormalizedRange range) {
    final spec =
        encoder.scale ?? (scale is ContinuousScale ? ScaleSpec(splitCount: scale.tickCount) : const ScaleSpec());
    return AxisHelper.calculate(
      scale,
      axisSpec,
      spec,
      range,
      includeBuffer: false,
      projectedZoom: projectedZoom,
    );
  }

  /// 为当前可见区间生成刻度、标签和分区，供 [axisBuffer] 更新图形
  ///
  /// 测量与绘制之间可能发生视口变化，只有比例尺实例和可见区间
  /// 都匹配时才复用测量结果。子类可在此基础上同步多条轴的刻度
  @protected
  AxisShowData computeAxisShowData(Scale scale, NormalizedRange range) {
    final measured = _measuredTicks;
    _measuredTicks = null;
    if (measured != null && identical(measured.scale, scale) && measured.data.visibleRange == range) {
      return measured.data;
    }
    return _calculateTicks(scale, range);
  }

  /// 按需更新轴图形，再从底层到顶层绘制分隔区域、分隔线、轴线、刻度、标签和标题
  @override
  void onDraw(Canvas2 canvas) {
    final axisScale = this.axisScale;
    final axisSpec = this.axisSpec;
    if (axisScale == null || !axisSpec.enable) {
      return;
    }

    final range = getShowRange();
    assert((range.begin >= 0 && range.begin <= 1 && range.end >= 0 && range.end <= 1), "获取坐标轴显示范围异常:$range");
    // 框选缩放可能只改变投影窗口，没有轴视口事件。
    final zoom = projectedZoom;
    if (!_axisShapeDirty && (axisBuffer.result.visibleRange != range || zoom != _lastProjectedZoom)) {
      clearShape(keepAnimRecords: true);
      _axisShapeDirty = true;
    }
    if (_axisShapeDirty) {
      _lastProjectedZoom = zoom;
      _clearAxisAnimations();
      final nodes = axisBuffer.update(axisSpec, range, axisScale, encoder.scale, animate: _axisZoomChanged);
      if (nodes.isNotEmpty) {
        _axisShapeAnimations = nodes;
        final listener = AnimNodeListener.of(onComplete: _onAxisAnimationComplete);
        for (final node in nodes) {
          node.addAnimListener(listener);
        }
        addAnimations(nodes);
      }
      final title = onBuildAxisTitle(axisScale, range);
      if (title != null) {
        titleNode = title;
      } else {
        _titleNode?.dispose();
        _titleNode = null;
      }
      _axisShapeDirty = false;
      _axisZoomChanged = false;
    }
    final result = axisBuffer.result;

    final splitArea = axisSpec.splitArea;
    if (splitArea != null) {
      onDrawSplitArea(canvas, axisScale, splitArea, result);
    }
    final splitLine = axisSpec.splitLine;
    if (splitLine != null) {
      onDrawSplitLine(canvas, axisScale, splitLine, result);
    }

    final axisLine = axisSpec.line;
    if (axisLine != null) {
      onDrawAxisLine(canvas, axisScale, axisLine, result);
    }

    final axisTick = axisSpec.tick;
    if (axisTick != null) {
      onDrawTick(canvas, axisScale, axisTick, result);
    }

    final axisLabel = axisSpec.label;
    if (axisLabel != null) {
      onDrawLabel(canvas, axisScale, axisLabel, result);
    }
    onDrawAxisTitle(canvas);
  }

  @protected
  void onDrawSplitArea(Canvas2 canvas, Scale scale, SplitArea splitArea, AxisShowData result) {
    for (final (shape, style) in _resolveSplitAreas(scale, splitArea, result)) {
      shape.draw(canvas, null, style);
    }
  }

  @protected
  void onDrawSplitLine(Canvas2 canvas, Scale scale, SplitLine splitLine, AxisShowData result) {
    final lineList = getDrawSplitLines(scale, result);
    if (lineList.isEmpty) {
      return;
    }
    for (final sp in lineList) {
      sp.draw(canvas, null, sp.style);
    }
  }

  @protected
  void onDrawAxisTitle(Canvas2 canvas) => _titleNode?.draw(canvas, null);

  @protected
  void onDrawAxisLine(Canvas2 canvas, Scale scale, AxisLine axisLine, AxisShowData result) {
    getLines(scale, result)?.draw(canvas, null, axisLine.resolveStyle(context.option.theme));
  }

  @protected
  void onDrawTick(Canvas2 canvas, Scale scale, AxisTick axisTick, AxisShowData result) {
    final tickList = getDrawTicks(scale, result);
    if (tickList == null || tickList.isEmpty) {
      return;
    }
    final s = axisTick.tick.resolveStyle(context.option.theme);
    AxisTickShape.mergeDraw(tickList, canvas, s);
  }

  @protected
  void onDrawLabel(Canvas2 canvas, Scale scale, AxisLabel axisLabel, AxisShowData result) {
    final labels = getDrawLabels(scale, result);
    if (labels == null || labels.isEmpty) {
      return;
    }
    for (final label in labels) {
      label.draw(canvas, null);
    }
  }

  /// 将全域归一化位置映射到当前轴的像素坐标，与数据图元使用相同的坐标变换。
  @nonVirtual
  @protected
  double pixelOf(Normalized v) {
    assert(v >= 0 && v <= 1);
    return coord.pixelOf(scaleBinding, v);
  }

  Encoder get encoder => scaleBinding.encoder;

  @override
  Clipper? get clipper => null;

  /// 编码器对应的数据方向，用于匹配轴配置，不受坐标系转置影响。
  AxisDim get dataAxisDim => scaleBinding.encoder.dim.isXPos ? AxisDim.x : AxisDim.y;

  /// 考虑坐标系转置后的视觉方向，决定使用哪个视口及如何计算轴厚度。
  AxisDim get axisDim => coord.visualAxisOf(dataAxisDim);

  @protected
  AxisSpec onBuildAxisSpec() =>
      AxisSpecInfer.infer(coord, axisDim, encoder: scaleBinding.encoder, index: axisIndex, scale: axisScale);

  set titleNode(Text2 titleNode) {
    _titleNode?.dispose();
    _titleNode = titleNode;
  }

  String? get scaleKey => context.scaleManager.keyOf(scaleBinding);

  Scale? get axisScale => context.scaleManager.getBy(scaleBinding);

  Viewport get axisViewPort => coord.viewportOf(axisDim);

  double get axisLineWidth => axisSpec.line?.thickness ?? 0;

  double get labelPadding => axisSpec.label?.padding ?? 0;

  double get tickLength => axisSpec.tick?.maxTickSize ?? 0;

  bool get tickIsInside => axisSpec.tick?.inside == true;

  bool get isAlignToEnd => axisSpec.align == Align.end;

  /// 标签在垂直于轴线方向上的占用尺寸。横轴取高度，纵轴取宽度
  double get labelMainSize {
    if (axisDim.isX) return labelMaxSize.height;
    return labelMaxSize.width;
  }

  ScaleData? labelAt(Normalized pos) => axisScale?.labelAtPosition(pos);

  @protected
  List<AxisTickShape>? getDrawTicks(Scale scale, AxisShowData result) => axisBuffer.tickBuffers;

  @protected
  List<AxisLabelShape>? getDrawLabels(Scale scale, AxisShowData result) => axisBuffer.labelBuffers;

  void _clearAxisAnimations() {
    if (_axisShapeAnimations.isEmpty) {
      return;
    }
    final nodes = _axisShapeAnimations;
    _axisShapeAnimations = [];
    removeAnimations(nodes);
  }

  // 当前批次的动画全部结束后，再通过布局回收旧标签多占的空间
  void _onAxisAnimationComplete(AnimNode node) {
    if (!_axisShapeAnimations.contains(node) || _axisShapeAnimations.any((item) => !item.isFinished)) return;
    _axisShapeAnimations = [];
    if (_reservedLabelSize != _targetLabelSize) requestLayout(LayoutReason.other);
  }

  /// 按字符串长度选取全域中最长的标签，实际像素尺寸由 [measureLabelMaxSize] 估算
  @protected
  String get maxLabelText {
    final domains = axisScale?.domain;
    if (domains == null || domains.isEmpty) {
      return "";
    }
    final labels = domains.map(formatLabel).toList();
    return labels.maxBy((a, b) => a.length.compareTo(b.length))!;
  }

  /// 按轴配置格式化全域采样值。缩放后的时间刻度可在计算时另选更细的时间单位
  String formatLabel(Object? value) {
    final scale = value is DateTime ? axisScale : null;
    final unit = scale is TimeScale ? scale.timeUnit : encoder.scale?.timeUnit ?? TimeUnit.day;
    return AxisHelper.formatLabel(axisSpec, value, unit: unit);
  }
}

/// 坐标系分组后为每条轴分配的组内序号（从零开始）和组内轴总数
final class AxisIndex {
  int index = 0;
  int total = 0;
}

/// 无需绘制坐标轴时使用的占位视图，沿 [dim] 方向占满可用空间，厚度为 1
final class NoneAxisView extends AxisView {
  final AxisDim dim;

  NoneAxisView(super.context, super.coord, super.encoder, {required this.dim});

  @override
  Size onMeasure(
    LayoutReason reason,
    MeasureSpec widthSpec,
    MeasureSpec heightSpec,
  ) {
    if (dim == AxisDim.x) {
      return Size(widthSpec.size, 1);
    }
    return Size(1, heightSpec.size);
  }

  @override
  Shape? onBuildAxisLine(
    AxisLine axisLine,
    Scale scale,
    NormalizedRange range,
  ) => null;

  @override
  Text2? onBuildAxisTitle(Scale scale, NormalizedRange range) => null;

  @override
  AxisLabelShape? onBuildLabel(axisLabel, Scale scale, range, label) => null;

  @override
  AxisSplitAreaShape? onBuildSplitArea(splitArea, Scale scale, range, band) => null;

  @override
  AxisSplitLineShape? onBuildSplitLine(splitLine, scale, range, tick) => null;

  @override
  AxisTickShape? onBuildTick(axisTick, scale, range, tick) => null;

  @override
  void onDraw(Canvas2 canvas) {}
}
