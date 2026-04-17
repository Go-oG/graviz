import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class HelixAngleAxisView extends AngleAxisView<HelixCoordView> {
  HelixAngleAxisView(super.context, super.coord, super.scaleBinding);

  @override
  Shape? onBuildAxisLine(AxisLine axisLine, Scale scale, NormalizedRange range) {
    var path = coord.pathOfLine(start: range.start, end: range.end);
    if (axisLine.dash.isNotEmpty) {
      path = path.dashPath(axisLine.dash);
    }
    return PathShape(path, false);
  }

  @override
  AxisTickShape? onBuildTick(AxisTick axisTick, Scale scale, NormalizedRange range, AxisTickInfo tickInfo) {
    final tick = tickInfo.tick;
    final sample = coord.sampleAt(tick.pos);
    final len = axisTick.tick.length;
    final dir = axisTick.inside ? -1.0 : 1.0;
    final start = sample.point;
    final end = start + sample.normal * len * dir;
    return AxisTickShape(tickInfo, start, end, value: tick);
  }

  @override
  AxisLabelShape? onBuildLabel(AxisLabel axisLabel, Scale scale, NormalizedRange range, AxisLabelInfo labelInfo) {
    final label = labelInfo.scaleData;
    final sample = coord.sampleAt(label.pos);
    final axisTick = axisSpec.tick;
    final placeInside = (axisLabel.inside ?? axisTick?.inside) == true;
    final sign = placeInside ? -1.0 : 1.0;
    final offset = (axisTick?.tick.length ?? 0) + axisLabel.padding;
    final p = sample.point + sample.normal * offset * sign;
    return AxisLabelShape(
      labelInfo,
      labelStyle: axisLabel.resolveStyle(context.option.theme),
      alignPoint: p,
      align: _alignmentFrom(sample.normal * sign),
      rotate: axisLabel.rotate,
    );
  }

  @override
  AxisSplitLineShape? onBuildSplitLine(SplitLine splitLine, Scale scale, NormalizedRange range, AxisTickInfo tickInfo) {
    final tick = tickInfo.tick;
    final sample = coord.sampleAt(tick.pos);
    final thickness = coord.effectiveThickness;
    final start = coord.coord.centerBand ? sample.point - sample.normal * thickness / 2 : sample.point;
    final end = coord.coord.centerBand
        ? sample.point + sample.normal * thickness / 2
        : sample.point + sample.normal * thickness;
    return LineAxisShape(start: start, end: end, dash: splitLine.dash, value: tick);
  }

  @override
  AxisSplitAreaShape? onBuildSplitArea(SplitArea splitArea, Scale scale, NormalizedRange range, ScaleBand band) {
    if (band.isPadding) return null;
    final path = coord.bandPath(0, 1, start: band.start, end: band.end);
    return PathAxisShape(shapePath: path, value: band, useStroke: false);
  }

  Alignment _alignmentFrom(Offset v) {
    final ax = v.dx > 0.1 ? 1.0 : (v.dx < -0.1 ? -1.0 : 0.0);
    final ay = v.dy > 0.1 ? 1.0 : (v.dy < -0.1 ? -1.0 : 0.0);
    return Alignment(ax, ay);
  }
}

class HelixBandAxisView extends RadiusAxisView<HelixCoordView> {
  HelixBandAxisView(super.context, super.coord, super.scaleBinding);

  HelixSample get _base => coord.sampleAt(0);

  Offset _pointAt(double y) => coord.map(0, y);

  @override
  Shape? onBuildAxisLine(AxisLine axisLine, Scale scale, NormalizedRange range) {
    return LineShape(_pointAt(range.start), _pointAt(range.end));
  }

  @override
  AxisTickShape? onBuildTick(AxisTick axisTick, Scale scale, NormalizedRange range, AxisTickInfo tickInfo) {
    final tick = tickInfo.tick;
    final p = _pointAt(tick.pos);
    final dir = axisTick.inside ? 1.0 : -1.0;
    final end = p + _base.tangent * axisTick.tick.length * dir;
    return AxisTickShape(tickInfo, p, end, value: tick);
  }

  @override
  AxisLabelShape? onBuildLabel(axisLabel, Scale scale, range, AxisLabelInfo labelInfo) {
    final label = labelInfo.scaleData;
    final p = _pointAt(label.pos);
    final axisTick = axisSpec.tick;
    final inside = (axisLabel.inside ?? axisTick?.inside) == true;
    final sign = inside ? 1.0 : -1.0;
    final offset = (axisTick?.tick.length ?? 0) + axisLabel.padding;
    final dir = _base.tangent * sign;
    return AxisLabelShape(
      labelInfo,
      labelStyle: axisLabel.resolveStyle(context.option.theme),
      alignPoint: p + dir * offset,
      align: Alignment(dir.dx.sign, dir.dy.sign),
      rotate: axisLabel.rotate,
    );
  }

  @override
  AxisSplitLineShape? onBuildSplitLine(splitLine, scale, range, AxisTickInfo tickInfo) {
    final tick = tickInfo.tick;
    return PathAxisShape(
      shapePath: coord.pathOfLine(y: tick.pos),
      value: tick,
      useStroke: true,
    );
  }

  @override
  AxisSplitAreaShape? onBuildSplitArea(splitArea, scale, range, ScaleBand band) {
    if (band.isPadding) return null;
    return PathAxisShape(shapePath: coord.bandPath(band.start, band.end), value: band, useStroke: false);
  }
}
