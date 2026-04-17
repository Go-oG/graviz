import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class RadarAngleAxisView extends AngleAxisView<RadarCoordView> {
  RadarAngleAxisView(super.context, super.coord, super.scaleBinding);

  @override
  AxisSpec get axisSpec => coord.angleAxisSpec ?? super.axisSpec;
}

class RadarRadiusAxisView extends AxisView<RadarCoordView> with PolarAxisMixin<RadarCoordView> {
  RadarRadiusAxisView(super.context, super.coord, super.encoder);

  int radarAxisIndex = 0;

  @override
  AxisSpec get axisSpec => coord.axisSpecOf(this);

  @override
  Scale? get axisScale => coord.radarAxisScaleAt(radarAxisIndex) ?? super.axisScale;

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final size = math.min(widthSpec.size, heightSpec.size);
    return Size(size, size);
  }

  @override
  Shape? onBuildAxisLine(AxisLine axisLine, Scale scale, NormalizedRange range) {
    return LineShape(_axisPointAt(range.start.value), _axisPointAt(range.end.value), dash: axisLine.dash);
  }

  @override
  AxisTickShape? onBuildTick(AxisTick axisTick, Scale scale, NormalizedRange range, AxisTickInfo tickInfo) {
    final tick = tickInfo.tick;
    final p = _axisPointAt(tick.pos);
    final dir = _sideSign(axisTick.inside).toDouble();
    final end = p + _axisNormal * axisTick.tick.length * dir;

    return AxisTickShape(tickInfo, p, end, microTick: _buildMinorTicks(axisTick, scale, tick), value: tick);
  }

  @override
  AxisLabelShape? onBuildLabel(AxisLabel axisLabel, Scale scale, NormalizedRange range, AxisLabelInfo labelInfo) {
    final label = labelInfo.scaleData;
    final base = _axisPointAt(label.pos);
    final normal = _axisNormal * ((tickLength + axisLabel.padding) * _sideSign(_labelInside(axisLabel)));

    return AxisLabelShape(
      labelInfo,
      labelStyle: axisLabelStyle(axisLabel),
      alignPoint: base + normal,
      align: _labelAlignment(axisLabel),
    );
  }

  @override
  AxisSplitLineShape? onBuildSplitLine(SplitLine splitLine, Scale scale, NormalizedRange range, AxisTickInfo tickInfo) {
    if (!_shouldDrawSharedSplit()) {
      return null;
    }
    var path = _radiusPath(coord.radius.atT(tickInfo.tick.pos));
    if (path == null) {
      return null;
    }
    if (splitLine.dash.isNotEmpty) {
      path = path.dashPath(splitLine.dash);
    }
    return PathAxisShape(shapePath: path, value: tickInfo.tick, useStroke: true);
  }

  @override
  AxisSplitAreaShape? onBuildSplitArea(SplitArea splitArea, Scale scale, NormalizedRange range, ScaleBand band) {
    if (!_shouldDrawSharedSplit() || band.isPadding) {
      return null;
    }
    final r1 = coord.radius.atT(band.start);
    final r2 = coord.radius.atT(band.end);
    final ir = math.min(r1, r2);
    final or = math.max(r1, r2);
    if ((or - ir) <= kAccuracy) {
      return null;
    }

    final outer = _ringPoints(or);
    final inner = _ringPoints(ir);
    if (outer.length < 3 || inner.length < 3) {
      return null;
    }

    final path = Path()..fillType = PathFillType.evenOdd;
    path.addPolygon(outer, true);
    path.addPolygon(inner.reversed.toList(), true);
    return PathAxisShape(shapePath: path, value: band, useStroke: false);
  }

  @override
  Text2? onBuildAxisTitle(Scale scale, NormalizedRange range) {
    final axisTitle = axisSpec.title;
    if (axisTitle == null || axisTitle.name.isEmpty) {
      return null;
    }
    final base = _axisPointAt(axisTitleAlignT(axisTitle));
    final point = base + _axisDir * axisTitle.nameGap;
    return buildAxisName(axisTitle, point, _titleAlignment());
  }

  List<Pair<Offset, Offset>> _buildMinorTicks(AxisTick axisTick, Scale scale, ScaleData tick) {
    final band = tick.band;
    final minorTick = axisTick.minorTick;
    final scaleType = scale.scaleType;
    if (band == null || minorTick == null || !scaleType.isContinuous || scaleType == ScaleType.time) {
      return const [];
    }

    final result = <Pair<Offset, Offset>>[];
    final minorCount = minorTick.count;
    if (minorCount <= 0) {
      return result;
    }

    final dir = _sideSign(axisTick.inside).toDouble();
    final len = minorTick.length;
    final startPos = tick.pos.value;
    final endPos = tick.pos.value + band.range;

    for (var i = 1; i <= minorCount; i++) {
      final t = i / (minorCount + 1);
      final pos = startPos + (endPos - startPos) * t;
      final p = _axisPointAt(pos);
      result.add(Pair(p, p + _axisNormal * len * dir));
    }
    return result;
  }

  Path? _radiusPath(double radius) {
    final points = _ringPoints(radius);
    if (points.length < 2) {
      return null;
    }
    final path = Path();
    path.addPolygon(points, coord.sweepAngle.isFull);
    return path;
  }

  List<Offset> _ringPoints(double radius) {
    final slots = coord.radarAxisSlots;
    if (slots.isEmpty) {
      return const [];
    }
    return slots
        .map((slot) => CoordUtil.circlePoint(radius, coord.angleAt(slot).asRadians, center: center))
        .toList(growable: false);
  }

  Offset _axisPointAt(double t) {
    return CoordUtil.circlePoint(coord.radius.atT(t), _axisAngle, center: center);
  }

  bool _labelInside(AxisLabel axisLabel) {
    final axisTick = axisSpec.tick;
    return (axisLabel.inside ?? axisTick?.inside) == true;
  }

  int _sideSign(bool inside) => inside ? -1 : 1;

  bool _shouldDrawSharedSplit() => radarAxisIndex == 0 || coord.hasExplicitRadiusAxisSpec(this);

  Alignment _labelAlignment(AxisLabel axisLabel) {
    final v = _axisNormal * _sideSign(_labelInside(axisLabel)).toDouble();
    return _alignmentFrom(v, invert: true);
  }

  Alignment _titleAlignment() => _alignmentFrom(_axisDir, invert: false);

  Alignment _alignmentFrom(Offset v, {required bool invert}) {
    double ax = 0.0;
    double ay = 0.0;
    final sx = invert ? -1.0 : 1.0;
    final sy = invert ? -1.0 : 1.0;

    if (v.dx > 0.1) {
      ax = sx;
    } else if (v.dx < -0.1) {
      ax = -sx;
    }

    if (v.dy > 0.1) {
      ay = sy;
    } else if (v.dy < -0.1) {
      ay = -sy;
    }
    return Alignment(ax, ay);
  }

  Offset get _axisDir {
    final v = _axisEnd - _axisStart;
    final len = v.distance;
    if (len <= kAccuracy) {
      return const Offset(1, 0);
    }
    return Offset(v.dx / len, v.dy / len);
  }

  Offset get _axisNormal {
    final d = _axisDir;
    return Offset(-d.dy, d.dx);
  }

  Offset get _axisStart => CoordUtil.circlePoint(coord.radius.inner, _axisAngle, center: center);

  Offset get _axisEnd => CoordUtil.circlePoint(coord.radius.outer, _axisAngle, center: center);

  Angle get _axisAngle => coord.angleAt(coord.radarAxisSlotAt(radarAxisIndex)).asRadians;
}
