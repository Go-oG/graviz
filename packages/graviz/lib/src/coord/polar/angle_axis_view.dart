import 'dart:math' as math;

import 'package:d_util/d_util.dart' as dg;
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

/// 角度轴
class AngleAxisView<C extends BasicPolarView> extends AxisView<C> with PolarAxisMixin<C> {
  AngleAxisView(super.context, super.coord, super.scaleBinding);

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final size = math.min(widthSpec.size, heightSpec.size);
    return Size(size, size);
  }

  bool get _useInnerRadius => axisSpec.align == Align.start && coord.radius.inner > kAccuracy;

  @override
  AxisShowData computeAxisShowData(Scale scale, NormalizedRange range) {
    final result = super.computeAxisShowData(scale, range);
    if (coord is! PolarCoordView ||
        !isPolarFullCircleBandScale(scale, isFullCircle: isFullCircle) ||
        scale is! BandScale ||
        scale.domain.isEmpty) {
      return result;
    }
    final data = polarFullCircleData(scale);
    if (data.isEmpty) {
      return result;
    }
    final ticks = data
        .map((tick) => AxisTickInfo(tick: tick, value: tick.value, label: formatLabel(tick.value)))
        .toList();
    final labels = data
        .map((label) => AxisLabelInfo(scaleData: label, value: label.value, label: formatLabel(label.value)))
        .toList();
    final bands = polarFullCircleBands(scale);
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

  double _labelRadius(AxisLabel axisLabel, ScaleData label) {
    final axisTick = axisSpec.tick;
    final tickLength = axisTick?.tick.length ?? 0.0;
    final offset = tickLength + axisLabel.padding;
    final placeInside = (axisLabel.inside ?? axisTick?.inside) == true;

    if (_useInnerRadius) {
      final inner = getAdjustIR(label.pos, label.band);
      return placeInside ? inner + offset : inner - offset;
    }

    final outer = getAdjustOR(label.pos, label.band);
    if (placeInside) {
      return outer - offset;
    } else {
      return outer + offset;
    }
  }

  bool _autoFlipOf(AxisLabel axisLabel) {
    return true;
  }

  double _uprightRotation(double radians) {
    double r = radians;
    while (r <= -kHalfPi) {
      r += math.pi;
    }
    while (r > kHalfPi) {
      r -= math.pi;
    }
    return r;
  }

  double _labelRotation(AxisLabel axisLabel, dg.Angle angle) {
    final layout = axisLabel.layout;
    final autoFlip = _autoFlipOf(axisLabel);
    final a = angle.radians;

    double rotation;
    switch (layout) {
      case AngleLabelLayout.horizontal:
        rotation = 0.0;
        break;
      case AngleLabelLayout.radial:
        rotation = a;
        break;
      case AngleLabelLayout.tangent:
      case AngleLabelLayout.auto:
        rotation = a + kHalfPi;
        break;
    }

    if (!autoFlip || layout == AngleLabelLayout.horizontal) {
      return rotation;
    }
    return _uprightRotation(rotation);
  }

  Alignment _labelAlignment(AxisLabel axisLabel, dg.Angle angle) {
    final axisTick = axisSpec.tick;
    final placeInside = (axisLabel.inside ?? axisTick?.inside) == true;
    return angle.asAlignment(inner: placeInside);
  }

  @override
  Shape? onBuildAxisLine(AxisLine axisLine, Scale scale, NormalizedRange range) {
    final startAngle = coord.angleAt(range.start);
    final endAngle = coord.angleAt(range.end);
    return CurveAxisShape(
      radius: _useInnerRadius ? coord.radius.inner - axisLine.thickness : coord.radius.outer,
      startAngle: startAngle,
      sweepAngle: endAngle - startAngle,
      value: range,
      center: center,
      dash: axisLine.dash,
      strokeWidth: axisLine.thickness,
    );
  }

  @override
  AxisTickShape? onBuildTick(AxisTick axisTick, Scale scale, NormalizedRange range, AxisTickInfo tickInfo) {
    final scaleTick = tickInfo.tick;
    final tick = axisTick.tick;
    final startR = _useInnerRadius
        ? getAdjustIR(scaleTick.pos, scaleTick.band)
        : getAdjustOR(scaleTick.pos, scaleTick.band);
    final angle = coord.angleAt(scaleTick.pos).asRadians;
    final dir = _useInnerRadius ? (axisTick.inside ? 1.0 : -1.0) : (axisTick.inside ? -1.0 : 1.0);
    final endR = startR + tick.length * dir;

    final so = CoordUtil.circlePoint(startR, angle, center: center);
    final eo = CoordUtil.circlePoint(endR, angle, center: center);

    return AxisTickShape(tickInfo, so, eo, value: scaleTick);
  }

  @override
  AxisLabelShape? onBuildLabel(axisLabel, scale, range, labelInfo) {
    final label = labelInfo.scaleData;
    final angle = coord.angleAt(label.pos).asRadians;
    final offset = CoordUtil.circlePoint(_labelRadius(axisLabel, label), angle, center: center);
    final alignment = _labelAlignment(axisLabel, angle);
    final rotation = _labelRotation(axisLabel, angle).asRadians;
    return AxisLabelShape(
      labelInfo,
      labelStyle: axisLabelStyle(axisLabel, rotation),
      alignPoint: offset,
      align: alignment,
    );
  }

  @override
  AxisSplitAreaShape? onBuildSplitArea(splitArea, scale, range, ScaleBand band) {
    if (band.isPadding) {
      return null;
    }
    final ir = coord.radius.inner;
    final or = coord.radius.outer;
    if ((or - ir).abs() <= kAccuracy) {
      return null;
    }
    final center = this.center;
    final sa = coord.angleAt(band.start).asRadians;
    final ea = coord.angleAt(band.end).asRadians;

    if (!splitUseLine) {
      return ArcAxisShape(
        arc: Arc(innerRadius: ir, outRadius: or, startAngle: sa, sweepAngle: ea - sa, center: center),
        value: band,
      );
    }

    final p0 = CoordUtil.circlePoint(ir, sa, center: center);
    final p1 = CoordUtil.circlePoint(or, sa, center: center);
    final p2 = CoordUtil.circlePoint(or, ea, center: center);
    final p3 = CoordUtil.circlePoint(ir, ea, center: center);

    final path = Path()
      ..moveTo2(p0)
      ..lineTo2(p1)
      ..lineTo2(p2)
      ..lineTo2(p3)
      ..close();
    return PathAxisShape(shapePath: path, value: band, useStroke: false);
  }

  @override
  AxisSplitLineShape? onBuildSplitLine(splitLine, scale, range, AxisTickInfo tickInfo) {
    final tick = tickInfo.tick;
    final ir = coord.radius.inner;
    final or = coord.radius.outer;
    if ((or - ir).abs() <= kAccuracy) {
      return null;
    }
    final angle = coord.angleAt(tick.pos).asRadians;
    return LineAxisShape(
      start: CoordUtil.circlePoint(ir, angle, center: center),
      end: CoordUtil.circlePoint(or, angle, center: center),
      dash: splitLine.dash,
      value: tick,
    );
  }

  @override
  Text2? onBuildAxisTitle(Scale scale, NormalizedRange range) {
    final axisName = axisSpec.title;
    if (axisName == null || axisName.name.isEmpty) {
      return null;
    }
    final t = axisTitleAlignT(axisName);
    final angle = coord.angleAt(t);
    final point = CoordUtil.circlePoint(axisTitleDrawRadius(axisName), angle, center: center);
    return buildAxisName(axisName, point, angle.asAlignment());
  }
}
