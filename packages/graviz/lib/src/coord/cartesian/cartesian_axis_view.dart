import 'dart:math' show max, min;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

/// 适用于笛卡尔坐标系的坐标轴
abstract class BaseGridAxis extends AxisView<GridCoordView> {
  BaseGridAxis(super.context, super.coord, super.scaleBinding);

  bool get isXAxis => axisDim.isX;

  bool get isYAxis => axisDim == AxisDim.y;

  @override
  NormalizedRange getShowRange() {
    final viewport = axisViewPort;
    final firstPixel = pixelOf(Normalized.zero);
    final lastPixel = pixelOf(Normalized.one);
    final pixelSpan = lastPixel - firstPixel;
    if (pixelSpan.abs() <= Viewport.defaultEpsilon) {
      return viewport.dataRange;
    }
    final first = ((viewport.scroll - firstPixel) / pixelSpan).clamp(0.0, 1.0);
    final last = ((viewport.scroll + viewport.viewSize - firstPixel) / pixelSpan).clamp(0.0, 1.0);
    return NormalizedRange.of(min(first, last), max(first, last));
  }

  @override
  AxisShowData computeAxisShowData(Scale scale, NormalizedRange range) {
    final result = super.computeAxisShowData(scale, range);
    return coord.syncAxisShowData(this, scale, range, result);
  }

  /// 第一根轴的 tick 可以延伸到内容区
  bool get tickExpandToContent {
    if (axisIndex.index != 0) {
      return false;
    }
    if (isXAxis && axisSpec.tick?.inside == false) {
      return false;
    }
    if (isYAxis && axisSpec.tick?.inside == false) {
      return false;
    }
    return true;
  }

  double get labelOffset {
    if (axisSpec.label == null || labelMainSize == 0) return 0;
    return labelMainSize + labelPadding;
  }

  double labelDrawInset(AxisLabel axisLabel, String text) {
    final rawSize = axisLabelRawSize(axisLabel, text);
    final rotatedSize = axisLabelSize(axisLabel, text);
    final rawMainSize = isXAxis ? rawSize.height : rawSize.width;
    final rotatedMainSize = isXAxis ? rotatedSize.height : rotatedSize.width;
    return (rotatedMainSize - rawMainSize) / 2;
  }

  double titleMainSize(AxisTitle? axisTitle) {
    final size = titleSize(axisTitle);
    if (size == Size.zero) {
      return 0;
    }
    return (isXAxis ? size.height : size.width) + axisTitle!.nameGap;
  }

  double axisTitleDrawInset(AxisTitle axisName) {
    final rawSize = titleRawSize(axisName);
    final rotatedSize = titleSize(axisName);
    final rawMainSize = isXAxis ? rawSize.height : rawSize.width;
    final rotatedMainSize = isXAxis ? rotatedSize.height : rotatedSize.width;
    return (rotatedMainSize - rawMainSize) / 2;
  }

  double axisTitleAlongInset(AxisTitle axisName) {
    final rawSize = titleRawSize(axisName);
    final rotatedSize = titleSize(axisName);
    final rawMainSize = isXAxis ? rawSize.width : rawSize.height;
    final rotatedMainSize = isXAxis ? rotatedSize.width : rotatedSize.height;
    return (rotatedMainSize - rawMainSize) / 2;
  }

  double titleAlongAlign(AxisTitle axisName, NormalizedRange range) {
    switch (axisName.align) {
      case Align.start:
        return pixelOf(range.start) <= pixelOf(range.end) ? -1 : 1;
      case Align.center:
        return 0;
      case Align.end:
        return pixelOf(range.end) <= pixelOf(range.start) ? -1 : 1;
    }
  }

  double titleAlongPositionWithInset(AxisTitle axisName, NormalizedRange range) {
    final align = titleAlongAlign(axisName, range);
    final inset = axisTitleAlongInset(axisName);
    final pos = titleAlongPosition(axisName, range);
    if (align < 0) {
      return pos + inset;
    }
    if (align > 0) {
      return pos - inset;
    }
    return pos;
  }

  double titleAlongPosition(AxisTitle axisName, NormalizedRange range) {
    switch (axisName.align) {
      case Align.start:
        return pixelOf(range.start);
      case Align.center:
        return (pixelOf(range.start) + pixelOf(range.end)) / 2;
      case Align.end:
        return pixelOf(range.end);
    }
  }

  List<double> getYRangePixel() {
    final rect = coord.windowBox;
    final originY = positionOffset.dy;
    return [rect.top - originY, rect.bottom - originY];
  }

  List<double> getXRangePixel() {
    final rect = coord.windowBox;
    final originX = positionOffset.dx;
    return [rect.left - originX, rect.right - originX];
  }

  /// X 轴 axisLine 所在的 y
  double getXAxisLineY({required bool inside, required double tickSize}) {
    final nameSize = titleMainSize(axisSpec.title);
    if (isAlignToEnd) {
      double y = nameSize + labelOffset;
      if (!inside) {
        y += tickSize;
      }
      return y;
    } else {
      double y = height - nameSize - labelOffset;
      if (!inside) {
        y -= tickSize;
      }
      return y;
    }
  }

  /// Y 轴 axisLine 所在的 x
  double getYAxisLineX({required bool inside, required double tickSize}) {
    final nameSize = titleMainSize(axisSpec.title);
    if (isAlignToEnd) {
      double x = width - nameSize - labelOffset;
      if (!inside) {
        x -= tickSize;
      }
      return x;
    } else {
      double x = nameSize + labelOffset;
      if (!inside) {
        x += tickSize;
      }
      return x;
    }
  }

  @override
  LineShape? onBuildAxisLine(AxisLine axisLine, Scale scale, NormalizedRange range);
}

class XAxisView extends BaseGridAxis {
  XAxisView(super.context, super.coord, super.scaleBinding);

  @override
  Size onMeasure(reason, widthSpec, heightSpec) {
    final axisStyle = axisSpec;
    if (!axisStyle.enable) {
      return Size(widthSpec.size, 0);
    }
    double axisHeight = axisLineWidth;
    if (!tickExpandToContent) {
      axisHeight += tickLength;
    }
    final axisLabel = axisStyle.label;
    if (axisLabel != null) {
      labelMaxSize = measureLabelMaxSize(axisLabel);
      if (labelMaxSize != Size.zero) {
        axisHeight += axisLabel.padding + labelMaxSize.height;
      }
    } else {
      labelMaxSize = Size.zero;
    }
    axisHeight += titleMainSize(axisStyle.title);
    return Size(widthSpec.size, axisHeight);
  }

  @override
  AxisLabelShape? onBuildLabel(AxisLabel axisLabel, Scale scale, NormalizedRange range, AxisLabelInfo label) {
    final placement = _placeLabel(axisLabel, scale, range, label);
    return placement == null ? null : AxisLabelShape.at(label, placement);
  }

  @override
  AxisLabelPlacer? get labelPlacer => runtimeType == XAxisView ? _placeLabel : null;

  AxisLabelPlacement? _placeLabel(AxisLabel axisLabel, Scale scale, NormalizedRange range, AxisLabelInfo label) {
    if (!range.contains(label.scaleData.pos)) return null;
    final isEnd = isAlignToEnd;
    final inset = labelDrawInset(axisLabel, label.label);
    final titleSize = titleMainSize(axisSpec.title);
    final labelY = isEnd ? titleSize + labelMainSize - inset : height - titleSize - labelMainSize + inset;
    return (
      position: Offset(pixelOf(label.scaleData.pos), labelY),
      align: isEnd ? Alignment.bottomCenter : Alignment.topCenter,
      style: axisLabelStyle(axisLabel),
    );
  }

  @override
  LineShape? onBuildAxisLine(AxisLine axisLine, Scale scale, NormalizedRange range) {
    final sx = pixelOf(range.start);
    final ex = pixelOf(range.end);
    final dy = getXAxisLineY(inside: tickIsInside, tickSize: tickLength);
    return LineShape(Offset(sx, dy), Offset(ex, dy),dash: axisLine.dash);
  }

  @override
  AxisTickShape? onBuildTick(AxisTick axisTick, Scale scale, NormalizedRange range, AxisTickInfo tick) {
    final tickSize = axisTick.tickSize;
    final sx = pixelOf(tick.tick.pos);
    final lineY = getXAxisLineY(inside: axisTick.inside, tickSize: tickSize);
    final end = axisTick.inside
        ? Offset(sx, isAlignToEnd ? lineY + tickSize : lineY - tickSize)
        : Offset(sx, isAlignToEnd ? lineY - tickSize : lineY + tickSize);
    return AxisTickShape(tick, Offset(sx, lineY), end, value: tick.tick);
  }

  @override
  AxisSplitLineShape? onBuildSplitLine(SplitLine splitLine, Scale scale, NormalizedRange range, AxisTickInfo tickInfo) {
    final tick = tickInfo.tick;
    final sx = pixelOf(tick.pos);
    final pos = getYRangePixel();

    return LineAxisShape(start: Offset(sx, pos.first), end: Offset(sx, pos.last), dash: splitLine.dash, value: tick);
  }

  @override
  Text2? onBuildAxisTitle(Scale scale, NormalizedRange range) {
    final axisTitle = axisSpec.title;
    if (axisTitle == null || axisTitle.name.isEmpty) {
      return null;
    }
    final isEnd = isAlignToEnd;
    final inset = axisTitleDrawInset(axisTitle);
    return buildAxisName(
      axisTitle,
      Offset(titleAlongPositionWithInset(axisTitle, range), isEnd ? inset : height - inset),
      Alignment(titleAlongAlign(axisTitle, range), isEnd ? -1 : 1),
    );
  }

  @override
  AxisSplitAreaShape? onBuildSplitArea(SplitArea splitArea, Scale scale, NormalizedRange range, ScaleBand band) {
    final x0 = coord.pixelOf(scaleBinding, band.start);
    final x1 = coord.pixelOf(scaleBinding, band.end);
    final yRange = getYRangePixel();
    final top = min(yRange.first, yRange.last);
    final bottom = max(yRange.first, yRange.last);
    final sp = Rect.fromLTRB(min(x0, x1), top, max(x0, x1), bottom);
    return RectAxisShape(rect: sp, value: band);
  }

  @override
  void onDrawSplitArea(Canvas2 canvas, Scale scale, SplitArea splitArea, AxisShowData result) {
    final yRange = getYRangePixel();
    final top = min(yRange.first, yRange.last);
    final bottom = max(yRange.first, yRange.last);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(scrollX, top, scrollX + coord.windowBox.width, bottom));
    super.onDrawSplitArea(canvas, scale, splitArea, result);
    canvas.restore();
  }
}

class YAxisView extends BaseGridAxis {
  YAxisView(super.context, super.coord, super.scaleBinding);

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final axisStyle = axisSpec;
    if (!axisStyle.enable) {
      return Size(0, heightSpec.size);
    }

    double widthValue = axisLineWidth;
    if (!tickExpandToContent) {
      widthValue += tickLength;
    }

    final axisLabel = axisSpec.label;
    if (axisLabel != null) {
      labelMaxSize = measureLabelMaxSize(axisLabel);
      if (labelMaxSize != Size.zero) {
        widthValue += axisLabel.padding + labelMaxSize.width;
      }
    } else {
      labelMaxSize = Size.zero;
    }
    widthValue += titleMainSize(axisStyle.title);

    return Size(widthValue, heightSpec.size);
  }

  @override
  AxisLabelShape? onBuildLabel(AxisLabel axisLabel, Scale scale, NormalizedRange range, AxisLabelInfo label) {
    final placement = _placeLabel(axisLabel, scale, range, label);
    return placement == null ? null : AxisLabelShape.at(label, placement);
  }

  @override
  AxisLabelPlacer? get labelPlacer => runtimeType == YAxisView ? _placeLabel : null;

  AxisLabelPlacement? _placeLabel(AxisLabel axisLabel, Scale scale, NormalizedRange range, AxisLabelInfo labelInfo) {
    final label = labelInfo.scaleData;
    if (!range.contains(label.pos)) {
      return null;
    }
    final isEnd = isAlignToEnd;
    final inset = labelDrawInset(axisLabel, labelInfo.label);
    final titleSize = titleMainSize(axisSpec.title);
    final labelX = isEnd ? width - titleSize - labelMainSize + inset : titleSize + labelMainSize - inset;
    return (
      style: axisLabelStyle(axisLabel),
      position: Offset(labelX, pixelOf(label.pos)),
      align: isEnd ? Alignment.centerLeft : Alignment.centerRight,
    );
  }

  @override
  AxisTickShape? onBuildTick(axisTick, scale, range, tickInfo) {
    final tick = tickInfo.tick;
    final tickSize = axisTick.maxTickSize;
    final dy = pixelOf(tick.pos);
    final lineX = getYAxisLineX(inside: axisTick.inside, tickSize: tickSize);
    final end = axisTick.inside
        ? Offset(isAlignToEnd ? lineX - tickSize : lineX + tickSize, dy)
        : Offset(isAlignToEnd ? lineX + tickSize : lineX - tickSize, dy);
    return AxisTickShape(tickInfo, Offset(lineX, dy), end, value: tick);
  }

  @override
  LineShape? onBuildAxisLine(axisLine, scale, range) {
    final sy = pixelOf(range.start);
    final ey = pixelOf(range.end);
    final dx = getYAxisLineX(inside: tickIsInside, tickSize: tickLength);
    return LineShape(Offset(dx, sy), Offset(dx, ey),dash: axisLine.dash);
  }

  @override
  Text2? onBuildAxisTitle(scale, range) {
    final axisName = axisSpec.title;
    if (axisName == null || axisName.name.isEmpty) {
      return null;
    }
    final isEnd = isAlignToEnd;
    final inset = axisTitleDrawInset(axisName);
    return buildAxisName(
      axisName,
      Offset(isEnd ? width - inset : inset, titleAlongPositionWithInset(axisName, range)),
      Alignment(isEnd ? 1 : -1, titleAlongAlign(axisName, range)),
    );
  }

  @override
  AxisSplitLineShape? onBuildSplitLine(splitLine, Scale scale, range, AxisTickInfo tickInfo) {
    final tick = tickInfo.tick;
    final pos = pixelOf(tick.pos);
    final vr = getXRangePixel();
    return LineAxisShape(start: Offset(vr.first, pos), end: Offset(vr.last, pos), dash: splitLine.dash, value: tick);
  }

  @override
  AxisSplitAreaShape? onBuildSplitArea(splitArea, Scale scale, range, ScaleBand band) {
    final y0 = pixelOf(band.start);
    final y1 = pixelOf(band.end);
    final xr = getXRangePixel();
    final top = min(y0, y1);
    final bottom = max(y0, y1);
    final sp = Rect.fromLTRB(xr.first, top, xr.last, bottom);
    return RectAxisShape(rect: sp, value: band);
  }

  @override
  void onDrawSplitArea(canvas, scale, splitArea, AxisShowData result) {
    final xRange = getXRangePixel();
    final left = min(xRange.first, xRange.last);
    final right = max(xRange.first, xRange.last);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(left, scrollY, right, scrollY + coord.windowBox.height));
    super.onDrawSplitArea(canvas, scale, splitArea, result);
    canvas.restore();
  }
}
