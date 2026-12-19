import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

abstract class ParallelAxisView extends AxisView<ParallelCoordView> {
  ParallelAxisView(super.context, super.coord, super.scaleBinding);

  double get axisPos;

  @override
  NormalizedRange getShowRange() {
    if (axisScale is! ContinuousScale) return NormalizedRange.full;
    final visible = coord.visibleContentRect.shift(coord.windowBox.topLeft);
    return isVertical ? rangeForPixels(visible.top, visible.bottom) : rangeForPixels(visible.left, visible.right);
  }

  @override
  Clipper? get clipper => null;

  @override
  AxisSplitAreaShape? onBuildSplitArea(SplitArea splitArea, Scale scale, range, ScaleBand band) {
    return null;
  }

  @override
  AxisSplitLineShape? onBuildSplitLine(SplitLine splitLine, Scale scale, range, AxisTickInfo tickInfo) {
    return null;
  }

  bool get isVertical => this is ParallelVAxisView;

  bool get isHorizontal => this is ParallelHAxisView;

  bool inRange(double t, NormalizedRange range, [double epsilon = 1e-9]) {
    return t >= range.start.value - epsilon && t <= range.end.value + epsilon;
  }

  double get mainLabelSize => isVertical ? labelMaxSize.width : labelMaxSize.height;

  double get labelOffset {
    if (axisSpec.label == null || mainLabelSize == 0) {
      return 0;
    }
    return mainLabelSize + labelPadding;
  }

  double get axisNameStartSize {
    final axisName = axisSpec.title;
    if (axisName?.align != Align.start) {
      return 0;
    }
    return axisNameMainSize(axisName);
  }

  double get axisNameEndSize {
    final axisName = axisSpec.title;
    if (axisName?.align != Align.end) {
      return 0;
    }
    return axisNameMainSize(axisName);
  }

  double axisNameMainSize(AxisTitle? axisName) {
    final size = titleSize(axisName);
    if (size == Size.zero) {
      return 0;
    }
    return (isVertical ? size.height : size.width) + axisName!.nameGap;
  }

  double axisNameDrawInset(AxisTitle axisName) {
    final rawSize = titleRawSize(axisName);
    final rotatedSize = titleSize(axisName);
    final rawMainSize = isVertical ? rawSize.height : rawSize.width;
    final rotatedMainSize = isVertical ? rotatedSize.height : rotatedSize.width;
    return (rotatedMainSize - rawMainSize) / 2;
  }

  double axisLabelDrawInset(AxisLabel axisLabel, String text) {
    final rawSize = axisLabelRawSize(axisLabel, text);
    final rotatedSize = axisLabelSize(axisLabel, text);
    final rawMainSize = isVertical ? rawSize.width : rawSize.height;
    final rotatedMainSize = isVertical ? rotatedSize.width : rotatedSize.height;
    return (rotatedMainSize - rawMainSize) / 2;
  }

  Rect get drawClipRect => Rect.fromLTWH(0, 0, width, height);

  double localValuePosition(Normalized value) {
    final pixel = coord.pixelOf(scaleBinding, value);
    return isVertical ? pixel - top : pixel - left;
  }

  void drawAxisLineWithClip(Canvas2 canvas, Scale scale, AxisShowData result) {
    final axisLine = axisSpec.line;
    if (axisLine == null) return;

    final line = getLines(scale, result);
    if (line == null) return;

    canvas.save();
    canvas.clipRect(drawClipRect);
    line.draw(canvas, null, axisLine.resolveStyle(context.option.theme));
    canvas.restore();
  }

  /// 垂直轴 axisLine 的 x
  double resolveVAxisLineX({required bool inside, required double tickSize}) {
    if (isAlignToEnd) {
      double x = width - labelOffset;
      if (!inside) {
        x -= tickSize;
      }
      return x;
    } else {
      double x = labelOffset;
      if (!inside) {
        x += tickSize;
      }
      return x;
    }
  }

  /// 水平轴 axisLine 的 y
  double resolveHAxisLineY({required bool inside, required double tickSize}) {
    if (isAlignToEnd) {
      double y = labelOffset;
      if (!inside) {
        y += tickSize;
      }
      return y;
    } else {
      double y = height - labelOffset;
      if (!inside) {
        y -= tickSize;
      }
      return y;
    }
  }
}

/// 垂直轴
class ParallelVAxisView extends ParallelAxisView {
  ParallelVAxisView(super.context, super.coord, super.encoder);

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final axisStyle = axisSpec;
    if (!axisStyle.enable) {
      return Size(0, heightSpec.size);
    }

    double widthValue = axisLineWidth + tickLength;
    final axisLabel = axisSpec.label;
    if (axisLabel != null) {
      labelMaxSize = measureLabelMaxSize(axisLabel);
      if (labelMaxSize != Size.zero) {
        widthValue += axisLabel.padding + labelMaxSize.width;
      }
    } else {
      labelMaxSize = Size.zero;
    }

    return Size(widthValue, heightSpec.size + axisNameStartSize + axisNameEndSize);
  }

  @override
  AxisLabelShape? onBuildLabel(AxisLabel axisLabel, Scale scale, range, AxisLabelInfo labelInfo) {
    final label = labelInfo.scaleData;
    final dy = localValuePosition(label.pos);
    final isEnd = isAlignToEnd;
    final inset = axisLabelDrawInset(axisLabel, labelInfo.label);
    final labelX = isEnd ? width - mainLabelSize + inset : mainLabelSize - inset;
    return AxisLabelShape(
      labelInfo,
      labelStyle: axisLabelStyle(axisLabel),
      alignPoint: Offset(labelX, dy),
      align: isEnd ? Alignment.centerLeft : Alignment.centerRight,
    );
  }

  @override
  AxisTickShape? onBuildTick(AxisTick axisTick, Scale scale, range, AxisTickInfo tickInfo) {
    final tick = tickInfo.tick;
    final dy = localValuePosition(tick.pos);
    final tickSize = axisTick.maxTickSize;
    final lineX = resolveVAxisLineX(inside: axisTick.inside, tickSize: tickSize);
    final start = Offset(lineX, dy);
    final end = axisTick.inside
        ? Offset(isAlignToEnd ? lineX - tickSize : lineX + tickSize, dy)
        : Offset(isAlignToEnd ? lineX + tickSize : lineX - tickSize, dy);

    return AxisTickShape(tickInfo, start, end, value: tick);
  }

  @override
  Shape? onBuildAxisLine(AxisLine axisLine, Scale scale, NormalizedRange range) {
    final sy = localValuePosition(range.start);
    final ey = localValuePosition(range.end);
    final dx = resolveVAxisLineX(inside: tickIsInside, tickSize: tickLength);
    return LineShape(Offset(dx, sy), Offset(dx, ey), dash: axisLine.dash);
  }

  @override
  Text2? onBuildAxisTitle(Scale scale, NormalizedRange range) {
    final axisName = axisSpec.title;
    if (axisName == null || axisName.name.isEmpty) {
      return null;
    }
    final lineX = resolveVAxisLineX(inside: tickIsInside, tickSize: tickLength);
    final inset = axisNameDrawInset(axisName);
    final isStart = axisName.align != Align.end;
    return buildAxisName(
      axisName,
      Offset(lineX, isStart ? inset : height - inset),
      isStart ? Alignment.topCenter : Alignment.bottomCenter,
    );
  }

  @override
  void onDrawAxisLine(Canvas2 canvas, Scale scale, AxisLine axisLine, AxisShowData result) {
    drawAxisLineWithClip(canvas, scale, result);
  }

  @override
  double get axisPos {
    return resolveVAxisLineX(inside: tickIsInside, tickSize: tickLength);
  }
}

/// 水平轴
class ParallelHAxisView extends ParallelAxisView {
  ParallelHAxisView(super.context, super.coord, super.encoder);

  @override
  Size onMeasure(reason, widthSpec, heightSpec) {
    final axisStyle = axisSpec;
    if (!axisStyle.enable) {
      return Size(widthSpec.size, 0);
    }

    double axisHeight = axisLineWidth + tickLength;
    final axisLabel = axisSpec.label;
    if (axisLabel != null) {
      labelMaxSize = measureLabelMaxSize(axisLabel);
      if (labelMaxSize != Size.zero) {
        axisHeight += axisLabel.padding + labelMaxSize.height;
      }
    } else {
      labelMaxSize = Size.zero;
    }

    return Size(widthSpec.size + axisNameStartSize + axisNameEndSize, axisHeight);
  }

  @override
  AxisLabelShape? onBuildLabel(axisLabel, scale, range, AxisLabelInfo labelInfo) {
    final label = labelInfo.scaleData;
    final sx = localValuePosition(label.pos);
    final isEnd = isAlignToEnd;
    final inset = axisLabelDrawInset(axisLabel, labelInfo.label);
    final labelY = isEnd ? mainLabelSize - inset : height - mainLabelSize + inset;

    return AxisLabelShape(
      labelInfo,
      alignPoint: Offset(sx, labelY),
      align: isEnd ? Alignment.bottomCenter : Alignment.topCenter,
      labelStyle: axisLabelStyle(axisLabel),
    );
  }

  @override
  Shape? onBuildAxisLine(axisLine, scale, range) {
    final sx = localValuePosition(range.start);
    final ex = localValuePosition(range.end);
    final dy = resolveHAxisLineY(inside: tickIsInside, tickSize: tickLength);
    return LineShape(Offset(sx, dy), Offset(ex, dy), dash: axisLine.dash);
  }

  @override
  AxisTickShape? onBuildTick(axisTick, scale, range, AxisTickInfo tickInfo) {
    final tick = tickInfo.tick;
    final sx = localValuePosition(tick.pos);
    final tickSize = axisTick.tickSize;
    final lineY = resolveHAxisLineY(inside: axisTick.inside, tickSize: tickSize);

    final start = Offset(sx, lineY);
    final end = axisTick.inside
        ? Offset(sx, isAlignToEnd ? lineY + tickSize : lineY - tickSize)
        : Offset(sx, isAlignToEnd ? lineY - tickSize : lineY + tickSize);
    return AxisTickShape(tickInfo, start, end, value: tick);
  }

  @override
  Text2? onBuildAxisTitle(scale, range) {
    final axisTitle = axisSpec.title;
    if (axisTitle == null || axisTitle.name.isEmpty) {
      return null;
    }
    final lineY = resolveHAxisLineY(inside: tickIsInside, tickSize: tickLength);
    final inset = axisNameDrawInset(axisTitle);
    final isStart = axisTitle.align == Align.start;
    return buildAxisName(
      axisTitle,
      Offset(isStart ? inset : width - inset, lineY),
      isStart ? Alignment.centerLeft : Alignment.centerRight,
    );
  }

  @override
  void onDrawAxisLine(canvas, scale, axisLine, AxisShowData result) {
    drawAxisLineWithClip(canvas, scale, result);
  }

  @override
  double get axisPos {
    return resolveHAxisLineY(inside: tickIsInside, tickSize: tickLength);
  }
}
