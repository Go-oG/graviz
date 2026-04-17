import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Align, Viewport;

abstract class AxisView<C extends CoordView> extends ViewNode with ScaleEventMixin, DisposerMixin {
  final C coord;
  final ScaleBinding scaleBinding;
  final AxisIndex axisIndex = AxisIndex();
  final Map<AxisTickInfo, AxisSplitLineShape?> splitLineMap = {};
  final Map<ScaleBand, AxisSplitAreaShape?> splitAreaMap = {};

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

  @protected
  Size labelMaxSize = Size.zero;

  ///存储解析后的Label尺寸
  Size _reservedLabelSize = Size.zero;
  Size _targetLabelSize = Size.zero;
  ({List<Object?> domain, AxisSpec spec, LabelStyle style, Size size})? _labelMeasure;

  ///控制动画相关
  List<AnimNode> _axisShapeAnimations = [];
  bool _axisShapeDirty = true;
  bool _axisZoomChanged = false;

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

  @internal
  bool get hasScaleAxisSpec => _scaleSpec != null;

  @internal
  void setDefaultSpecIndex(int index) {
    if (_defaultSpecIndex == index) return;
    _defaultSpecIndex = index;
    _axisSpec = null;
    _axisShapeDirty = true;
    clearShape();
  }

  AxisSpec get axisSpec {
    final cached = _axisSpec;
    if (cached != null) return cached;
    final named = _scaleSpec;
    if (named != null) return _axisSpec = named;
    final defaults = _directionSpecs.where((spec) => spec.scaleId?.isNotEmpty != true).toList(growable: false);
    if (defaults.isEmpty) return _axisSpec = onBuildAxisSpec();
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

  @protected
  AxisTickShape? onBuildTick(AxisTick axisTick, Scale scale, NormalizedRange range, AxisTickInfo tick);

  @protected
  AxisSplitLineShape? onBuildSplitLine(SplitLine splitLine, Scale scale, NormalizedRange range, AxisTickInfo tick);

  @protected
  AxisSplitAreaShape? onBuildSplitArea(SplitArea splitArea, Scale scale, NormalizedRange range, ScaleBand band);

  @protected
  AxisLabelShape? onBuildLabel(AxisLabel axisLabel, Scale scale, NormalizedRange range, AxisLabelInfo label);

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

  @protected
  Size axisLabelRawSize(AxisLabel axisLabel, String text, [Angle rotate = Angle.zero]) {
    return axisLabelStyle(axisLabel, rotate).measure(text);
  }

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

  @protected
  Size measureLabelMaxSize(AxisLabel axisLabel) {
    final style = axisLabelStyle(axisLabel);
    if (!style.canDraw) {
      return _targetLabelSize = _reservedLabelSize = Size.zero;
    }

    final domain = axisScale?.domain;
    final cached = _labelMeasure;
    final spec = axisSpec;
    final measure =
        cached != null && identical(cached.domain, domain) && identical(cached.spec, spec) && cached.style == style
        ? cached.size
        : _measureLabelDomain(style, domain);
    // 用户的 formatter 可能读取外部状态，正常的重新布局仍需重新调用它。
    _labelMeasure = domain != null && axisLabel.formatter == null
        ? (domain: domain, spec: spec, style: style, size: measure)
        : null;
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

  Size _measureLabelDomain(LabelStyle style, List<Object?>? domain) {
    if (domain == null || domain.isEmpty) return Size.zero;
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
    for (final text in _sampleMeasureLabels(domain)) {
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

  @protected
  void onAxisViewportChange(ViewportEvent event) {
    if (axisDim.isX) {
      scrollX = axisViewPort.scroll;
    } else {
      scrollY = axisViewPort.scroll;
    }
    if (event == ViewportEvent.zoomChange) {
      _axisZoomChanged = true;
    }
    _axisShapeDirty = true;
    clearShape(keepAnimRecords: true);
  }

  ///返回坐标轴的显示范围[0,1]通过该方法 可以优化绘制效果
  @protected
  NormalizedRange getShowRange() => NormalizedRange.full;

  @protected
  AxisShowData computeAxisShowData(Scale scale, NormalizedRange range) {
    return AxisHelper.calculate(scale, axisSpec, encoder.scale ?? const ScaleSpec(), range, includeBuffer: false);
  }

  ///==========绘制=============
  @override
  void onDraw(Canvas2 canvas) {
    final axisScale = this.axisScale;
    final axisSpec = this.axisSpec;
    if (axisScale == null || !axisSpec.enable) {
      return;
    }

    final range = getShowRange();
    assert((range.begin >= 0 && range.begin <= 1 && range.end >= 0 && range.end <= 1), "获取坐标轴显示范围异常:$range");
    if (_axisShapeDirty) {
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

  @nonVirtual
  @protected
  double pixelOf(Normalized v) {
    assert(v >= 0 && v <= 1);
    return coord.pixelOf(scaleBinding, v);
  }

  Encoder get encoder => scaleBinding.encoder;

  @override
  Clipper? get clipper => null;

  AxisDim get dataAxisDim => scaleBinding.encoder.dim.isXPos ? AxisDim.x : AxisDim.y;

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

  void _onAxisAnimationComplete(AnimNode node) {
    if (!_axisShapeAnimations.contains(node) || _axisShapeAnimations.any((item) => !item.isFinished)) return;
    _axisShapeAnimations = [];
    if (_reservedLabelSize != _targetLabelSize) requestLayout(LayoutReason.other);
  }

  @protected
  String get maxLabelText {
    final domains = axisScale?.domain;
    if (domains == null || domains.isEmpty) {
      return "";
    }
    final labels = domains.map(formatLabel).toList();
    return labels.maxBy((a, b) => a.length.compareTo(b.length))!;
  }

  String formatLabel(Object? value) =>
      AxisHelper.formatLabel(axisSpec, value, unit: encoder.scale?.timeUnit ?? TimeUnit.day);
}

final class AxisIndex {
  int index = 0;
  int total = 0;
}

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
