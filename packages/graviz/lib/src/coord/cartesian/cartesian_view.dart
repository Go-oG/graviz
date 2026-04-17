import 'package:collection/collection.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class GridCoordView extends CoordView<Cartesian> implements SliderDataSource {
  final Map<AxisDim, List<Normalized>> _syncTickSlots = {};
  final List<CoordControlView<Object?>> _controlViews = [];
  bool _controlInitialValuesApplied = false;

  GridCoordView(super.context, super.coord) {
    defaultActionList.add(const FlipContinuousVisualYTransform());
    _initControlViews();
  }

  @override
  AxisDim visualAxisOf(AxisDim dataAxis) {
    if (!coord.transposed) {
      return dataAxis;
    }
    return dataAxis.transposed;
  }

  @override
  AxisView<CoordView<Coord>> onBuildAxisView(ScaleBinding binding) {
    if (visualAxisOfBinding(binding).isX) {
      return XAxisView(context, this, binding);
    }
    return YAxisView(context, this, binding);
  }

  @override
  Viewport buildViewport(AxisDim axisDim) {
    final coord = this.coord;
    final slider = coord.sliders.firstWhereOrNull((e) => e.enableDraw && visualAxisOf(e.direction) == axisDim);
    double? zoomFactor;
    if (slider != null) {
      if (slider.pageRatio < 1) {
        zoomFactor = 1 / slider.pageRatio;
      }
    }
    if (zoomFactor == null || zoomFactor <= 1) {
      return FiniteViewport(viewSize: 10);
    }
    return FiniteViewport(viewSize: 10, maxZoom: zoomFactor, zoom: 1);
  }

  @override
  void dispose() {
    _controlViews.clear();
    super.dispose();
  }

  void _initControlViews() {
    if (_controlViews.isNotEmpty) {
      return;
    }

    for (final config in coord.sliders) {
      if (!config.enableDraw) {
        continue;
      }
      final view = SliderView(context, config, dataSource: this);
      _controlViews.add(view);
      addViewInner(view, relayout: false);
    }
  }

  void _applyControlInitialValues() {
    if (_controlInitialValuesApplied) {
      return;
    }
    for (final view in _controlViews) {
      view.applyInitialRange();
    }
    _controlInitialValuesApplied = true;
  }

  @override
  Coord get controlCoord => coord;

  @override
  SliderState sliderStateOf(AxisDim direction) {
    final viewport = dataViewportOf(direction);
    return SliderState(
      range: viewport.dataRange,
      scroll: viewport.scroll,
      contentLength: viewport.contentLength,
      scrollEnabled: viewport.enableScroll,
      zoomEnabled: viewport.enableZoom,
    );
  }

  @override
  void onAllocateAxisIndex(List<AxisView> axisViewList) {
    List<AxisView> leftList = [];
    List<AxisView> rightList = [];
    List<AxisView> topList = [];
    List<AxisView> bottomList = [];
    for (var child in children) {
      if (child is! AxisView) {
        continue;
      }
      if (child.axisDim.isX) {
        if (child.isAlignToEnd) {
          topList.add(child);
        } else {
          bottomList.add(child);
        }
        continue;
      }

      if (child.isAlignToEnd) {
        rightList.add(child);
      } else {
        leftList.add(child);
      }
    }

    void allocateIndex(List<AxisView> list) {
      list.each((e, i) {
        e.axisIndex.index = i;
        e.axisIndex.total = list.length;
      });
    }

    allocateIndex(leftList);
    allocateIndex(topList);
    allocateIndex(rightList);
    allocateIndex(bottomList);
  }

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final parentWidth = widthSpec.size;
    final parentHeight = heightSpec.size;
    var lp = layoutParams;
    double pw = lp.width.convert(parentWidth - lp.hPadding);
    double ph = lp.height.convert(parentHeight - lp.vPadding);
    var ws = MeasureSpec.exactly(pw);
    var hs = MeasureSpec.exactly(ph);
    for (var child in children) {
      child.measure(reason, ws, hs);
    }
    return Size(parentWidth, parentHeight);
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    _syncTickSlots.clear();
    double left = layoutParams.leftPadding;
    double top = layoutParams.topPadding;
    double bottom = height - layoutParams.bottomPadding;
    double right = width - layoutParams.rightPadding;

    ///存储每个方向上的坐标轴并计算
    List<BaseGridAxis> leftList = [];
    List<BaseGridAxis> rightList = [];
    List<BaseGridAxis> topList = [];
    List<BaseGridAxis> bottomList = [];

    List<CoordControlView> leftControls = [];
    List<CoordControlView> rightControls = [];
    List<CoordControlView> topControls = [];
    List<CoordControlView> bottomControls = [];

    List<ViewNode> childSnapList = [];

    ///分离坐标轴 并统计坐标轴区域
    for (var child in children) {
      if (child is CoordControlView) {
        if (child.isXAxis) {
          (child.isAlignToEnd ? topControls : bottomControls).add(child);
          continue;
        }
        (child.isAlignToEnd ? rightControls : leftControls).add(child);
        continue;
      }
      if (child is! BaseGridAxis) {
        childSnapList.add(child);
        continue;
      }
      if (child.isXAxis) {
        (child.isAlignToEnd ? topList : bottomList).add(child);
        continue;
      }
      (child.isAlignToEnd ? rightList : leftList).add(child);
    }

    top += _computeAxisSize(topList, false);
    top += _computeRangeControlSize(topControls);
    bottom -= _computeAxisSize(bottomList, false);
    bottom -= _computeRangeControlSize(bottomControls);
    left += _computeAxisSize(leftList, true);
    left += _computeRangeControlSize(leftControls);
    right -= _computeAxisSize(rightList, true);
    right -= _computeRangeControlSize(rightControls);

    ///设置区域
    if (left > right) {
      right = left;
    }
    if (top > bottom) {
      bottom = top;
    }

    windowBox = Rect.fromLTRB(left, top, right, bottom);
    viewport.freeze();
    updateAxisViewport(windowBox.width, windowBox.height);
    viewport.unfreeze();
    _applyControlInitialValues();

    ///布局X轴
    layoutXAxis(reason, topList, bottomList, windowBox);

    ///布局Y轴
    layoutYAxis(reason, leftList, rightList, windowBox);

    _layoutXRangeControls(reason, topControls, bottomControls, topList, bottomList, windowBox);
    _layoutYRangeControls(reason, leftControls, rightControls, leftList, rightList, windowBox);

    double ll = windowBox.left;
    double tt = windowBox.top;
    for (var view in childSnapList) {
      double rr, bb;
      if (view.layoutParams.width.isMatch) {
        rr = windowBox.right;
      } else {
        rr = ll + view.width;
      }
      if (view.layoutParams.height.isMatch) {
        bb = windowBox.bottom;
      } else {
        bb = tt + view.height;
      }
      view.layout(reason, ll, tt, rr, bb);
    }
  }

  void updateAxisViewport(double contentWidth, double contentHeight) {
    if (xViewPort.viewSize.equal(contentWidth) && yViewPort.viewSize.equal(contentHeight)) {
      return;
    }
    viewport.setViewSize(contentWidth, contentHeight);
  }

  void layoutXAxis(LayoutReason reason, List<BaseGridAxis> topList, List<BaseGridAxis> bottomList, Rect contentBox) {
    double bottomOffset = (contentBox.top + 0.5).ceilToDouble();
    topList.each((axis, i) {
      bottomOffset -= axis.axisSpec.offset;
      axis.layout(reason, contentBox.left, bottomOffset - axis.height, contentBox.right, bottomOffset);
      bottomOffset -= axis.height;
    });

    double topOffset = (contentBox.bottom - 0.5).floorToDouble();
    for (var axis in bottomList) {
      topOffset += axis.axisSpec.offset;
      axis.layout(reason, contentBox.left, topOffset, contentBox.right, topOffset + axis.height);
      topOffset += axis.height;
    }
  }

  void layoutYAxis(LayoutReason reason, List<BaseGridAxis> leftList, List<BaseGridAxis> rightList, Rect contentBox) {
    double rightOffset = (contentBox.left + 0.5).ceilToDouble();
    leftList.each((axis, i) {
      rightOffset -= axis.axisSpec.offset;
      double w = axis.width;
      axis.layout(reason, rightOffset - w, contentBox.top, rightOffset, contentBox.bottom);
      rightOffset -= w;
    });

    double leftOffset = (contentBox.right - 0.5).floorToDouble();
    rightList.each((value, index) {
      leftOffset += value.axisSpec.offset;
      double w = value.width;
      value.layout(reason, leftOffset, contentBox.top, leftOffset + w, contentBox.bottom);
      leftOffset += w;
    });
  }

  ///计算坐标轴在单边位置上占据的宽度或者高度
  double _computeAxisSize(List<BaseGridAxis> axisList, bool useWidth) {
    double size = 0;
    axisList.each((axis, i) {
      size += useWidth ? axis.width : axis.height;
      size += axis.axisSpec.offset;
    });
    return size;
  }

  double _computeRangeControlSize(List<CoordControlView> controlList) {
    double size = 0;
    controlList.each((view, i) {
      size += view.controlOffset;
      size += view.controlSize;
    });
    return size;
  }

  void _layoutXRangeControls(
    LayoutReason reason,
    List<CoordControlView> topControls,
    List<CoordControlView> bottomControls,
    List<BaseGridAxis> topList,
    List<BaseGridAxis> bottomList,
    Rect contentBox,
  ) {
    double bottomOffset = contentBox.top - _computeAxisSize(topList, false);
    for (final view in topControls) {
      bottomOffset -= view.controlOffset;
      view.layout(reason, contentBox.left, bottomOffset - view.controlSize, contentBox.right, bottomOffset);
      bottomOffset -= view.controlSize;
    }

    double topOffset = contentBox.bottom + _computeAxisSize(bottomList, false);
    for (final view in bottomControls) {
      topOffset += view.controlOffset;
      view.layout(reason, contentBox.left, topOffset, contentBox.right, topOffset + view.controlSize);
      topOffset += view.controlSize;
    }
  }

  void _layoutYRangeControls(
    LayoutReason reason,
    List<CoordControlView> leftControls,
    List<CoordControlView> rightControls,
    List<BaseGridAxis> leftList,
    List<BaseGridAxis> rightList,
    Rect contentBox,
  ) {
    double rightOffset = contentBox.left - _computeAxisSize(leftList, true);
    for (final view in leftControls) {
      rightOffset -= view.controlOffset;
      view.layout(reason, rightOffset - view.controlSize, contentBox.top, rightOffset, contentBox.bottom);
      rightOffset -= view.controlSize;
    }

    double leftOffset = contentBox.right + _computeAxisSize(rightList, true);
    for (final view in rightControls) {
      leftOffset += view.controlOffset;
      view.layout(reason, leftOffset, contentBox.top, leftOffset + view.controlSize, contentBox.bottom);
      leftOffset += view.controlSize;
    }
  }

  @override
  Boundary get paintBoundary => RectBoundary.fromLTWH(0, 0, xViewPort.contentLength, yViewPort.contentLength);

  @override
  double onPixelOf(ScaleBinding? binding, double normalizedV) {
    if (binding != null && visualAxisOfBinding(binding) == AxisDim.x) {
      return xViewPort.pixelOf(normalizedV);
    }
    return yViewPort.pixelOf(normalizedV);
  }

  @override
  List<IndicatorItem> buildIndicatorItems(IndicatorContext ctx, List<IndicatorValue> values) {
    final content = ctx.contentRect;
    final result = <IndicatorItem>[];

    for (final value in values) {
      if (!value.visible) {
        continue;
      }
      final kind = value.kind;
      final visualAxis = visualAxisOf(kind);
      final text = formatIndicatorText(value, ctx);
      final position = visualAxis.isX ? ctx.resolvedLocal.dx : ctx.resolvedLocal.dy;
      final start = visualAxis.isX ? Offset(position, content.top) : Offset(content.left, position);
      final end = visualAxis.isX ? Offset(position, content.bottom) : Offset(content.right, position);
      final labelPoint = visualAxis.isX ? Offset(position, content.bottom) : Offset(content.left, position);
      final labels = text == null
          ? <Text2>[]
          : [
              buildIndicatorText(
                text,
                labelPoint,
                ctx.config.label,
                labelAlign: ctx.config.labelAlign,
                autoAlign: visualAxis.isX ? Alignment.topCenter : Alignment.centerRight,
              ),
            ];
      result.add(
        IndicatorItem(
          kind: kind,
          visible: true,
          shapes: [
            StyledShape(
              shape: LineShape(start, end, dash: ctx.config.dash),
              style: ctx.config.style,
            ),
          ],
          labels: labels,
        ),
      );
    }
    return result;
  }

  @override
  ScaleData? lookupScaleLabel(IndicatorValue value) {
    switch (value.kind) {
      case AxisDim.x:
        final axis = axisViewList.where((e) => e.encoder.dim.isX).firstOrNull;
        return axis?.labelAt(value.value);

      case AxisDim.y:
        final axis = axisViewList.where((e) => e.encoder.dim.isY).firstOrNull;
        return axis?.labelAt(value.value);
    }
  }

  @override
  Size get contentSize => Size(xViewPort.contentLength, yViewPort.contentLength);

  @override
  void onScalerChange(ScaleChangeEvent e) {
    _syncTickSlots.clear();
    super.onScalerChange(e);
  }

  @override
  void onViewportChanged(CoordViewportEvent e) {
    _syncTickSlots.clear();
    super.onViewportChanged(e);
  }

  AxisShowData syncAxisShowData(BaseGridAxis axis, Scale scale, NormalizedRange range, AxisShowData result) {
    if (!coord.syncAxisTicks || !result.scaleType.isContinuous) {
      return result;
    }

    final dim = axis.isXAxis ? AxisDim.x : AxisDim.y;
    final currentSlots = result.ticks.map((e) => e.tick.pos).toList(growable: false);
    if (currentSlots.isEmpty) {
      return result;
    }
    final hasSlots = _syncTickSlots.containsKey(dim);
    final slots = _syncTickSlots.putIfAbsent(dim, () => currentSlots);
    if (!hasSlots) {
      return result;
    }
    return _rebuildAxisShowData(axis, scale, range, result, slots);
  }

  AxisShowData _rebuildAxisShowData(
    BaseGridAxis axis,
    Scale scale,
    NormalizedRange range,
    AxisShowData result,
    List<Normalized> slots,
  ) {
    final rawData = <({int index, Normalized pos, Object value})>[];
    for (var i = 0; i < slots.length; i++) {
      final pos = slots[i];
      if (!range.contains(pos)) {
        continue;
      }
      final value = scale.invert(pos.value);
      if (value == null) {
        continue;
      }
      rawData.add((index: i, pos: pos, value: value));
    }

    final bandInput = rawData
        .map((e) => ScaleData(index: e.index, allIndex: slots.length, pos: e.pos, value: e.value))
        .toList(growable: false);
    final bands = scale.bandsBetween(bandInput);
    final data = <ScaleData>[];
    for (var i = 0; i < rawData.length; i++) {
      final item = rawData[i];
      final ownerBand = bands.isEmpty
          ? ScaleBand(index: 0, allBandCount: 0, start: item.pos.value, end: item.pos.value)
          : bands[i < bands.length ? i : bands.length - 1];
      data.add(ScaleData(index: item.index, allIndex: slots.length, pos: item.pos, band: ownerBand, value: item.value));
    }

    final unit = scale is TimeScale ? scale.timeUnit : axis.encoder.scale?.timeUnit ?? TimeUnit.day;
    final ticks = data
        .map((tick) {
          final value = tick.value;
          return AxisTickInfo(
            tick: tick,
            value: value,
            label: AxisHelper.formatLabel(axis.axisSpec, value, unit: unit),
          );
        })
        .toList(growable: false);
    final labels = data
        .map((label) {
          final value = label.value;
          return AxisLabelInfo(
            scaleData: label,
            value: value,
            label: AxisHelper.formatLabel(axis.axisSpec, value, unit: unit),
          );
        })
        .toList(growable: false);

    return AxisShowData(
      scaleType: result.scaleType,
      visibleRange: result.visibleRange,
      queryRange: result.queryRange,
      ticks: ticks,
      labels: labels,
      bands: bands,
      splitLines: ticks,
      splitAreas: bands,
    );
  }
}
