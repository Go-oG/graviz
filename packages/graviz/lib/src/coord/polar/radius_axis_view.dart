import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

/// 半径轴
class RadiusAxisView<C extends BasicPolarView> extends AxisView<C> with PolarAxisMixin<C> {
  RadiusAxisView(super.context, super.coord, super.scaleBinding);

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final size = math.min(widthSpec.size, heightSpec.size);
    return Size(size, size);
  }

  @protected
  Angle get axisAngle => coord.coord.radiusAxisAngle ?? coord.coord.startAngle;

  Offset get _axisStart => CoordUtil.circlePoint(coord.radius.inner, axisAngle, center: center);

  Offset get _axisEnd => CoordUtil.circlePoint(coord.radius.outer, axisAngle, center: center);

  Offset get _axisDir {
    final v = _axisEnd - _axisStart;
    final len = v.distance;
    if (len <= kAccuracy) return const Offset(1, 0);
    return Offset(v.dx / len, v.dy / len);
  }

  Offset get _axisNormal {
    final d = _axisDir;
    return Offset(-d.dy, d.dx);
  }

  Offset _axisPointAt(double t) => Offset.lerp(_axisStart, _axisEnd, t)!;

  bool _labelInside(AxisLabel axisLabel) {
    final axisTick = axisSpec.tick;
    return (axisLabel.inside ?? axisTick?.inside) == true;
  }

  int _sideSign(bool inside) => inside ? -1 : 1;

  Alignment _labelAlignment(AxisLabel axisLabel) {
    final inside = _labelInside(axisLabel);

    final v = _axisNormal * _sideSign(inside).toDouble();

    double ax = 0.0;
    double ay = 0.0;

    if (v.dx > 0.1) {
      ax = -1.0;
    } else if (v.dx < -0.1) {
      ax = 1.0;
    }

    if (v.dy > 0.1) {
      ay = -1.0;
    } else if (v.dy < -0.1) {
      ay = 1.0;
    }

    return Alignment(ax, ay);
  }

  List<Offset> _buildSplitAreaPoints(double radius) {
    if (!splitUseLine) {
      return const [];
    }
    final angleAxis = _angleAxisView;
    final slots = angleSlotsOf(angleAxis?.axisScale, angleAxis?.encoder.scale);
    if (slots.length < 2) {
      return const [];
    }
    return slots
        .map((t) => CoordUtil.circlePoint(radius, coord.angleAt(t).asRadians, center: center))
        .toList(growable: false);
  }

  AngleAxisView? get _angleAxisView {
    for (final view in coord.axisViewMap.values) {
      if (view is AngleAxisView) {
        return view;
      }
    }
    return null;
  }

  Path? _buildRadiusPath(double radius) {
    final angleAxis = _angleAxisView;
    final slots = angleSlotsOf(angleAxis?.axisScale, angleAxis?.encoder.scale);
    if (slots.length < 2) {
      return null;
    }
    final path = Path();
    for (var i = 0; i < slots.length; i++) {
      final p = CoordUtil.circlePoint(radius, coord.angleAt(slots[i]).asRadians, center: center);
      if (i == 0) {
        path.moveTo2(p);
      } else {
        path.lineTo2(p);
      }
    }
    if (isFullCircle && slots.length >= 3) {
      path.close();
    }
    return path;
  }

  @override
  Shape? onBuildAxisLine(AxisLine axisLine, Scale scale, NormalizedRange range) {
    final start = _axisPointAt(range.start.value);
    final end = _axisPointAt(range.end.value);
    return LineShape(start, end);
  }

  @override
  AxisTickShape? onBuildTick(axisTick, scale, range, AxisTickInfo tickInfo) {
    final tick = tickInfo.tick;
    final p = _axisPointAt(tick.pos);
    final normal = _axisNormal;
    final dir = _sideSign(axisTick.inside).toDouble();
    final len = axisTick.tick.length;
    final end = Offset(p.dx + normal.dx * len * dir, p.dy + normal.dy * len * dir);

    return AxisTickShape(tickInfo, p, end, microTick: buildMinorTicks(axisTick, scale, tick), value: tick);
  }

  List<Pair<Offset, Offset>> buildMinorTicks(AxisTick axisTick, Scale scale, ScaleData tick) {
    final band = tick.band;
    if (band == null) {
      return [];
    }
    final minorTick = axisTick.minorTick;
    final scaleType = scale.scaleType;
    if (minorTick == null || !scaleType.isContinuous || scaleType == ScaleType.time) {
      return const [];
    }

    final result = <Pair<Offset, Offset>>[];
    final minorCount = minorTick.count;
    if (minorCount <= 0) return result;

    final normal = _axisNormal;
    final dir = _sideSign(axisTick.inside).toDouble();
    final len = minorTick.length;

    final startPos = tick.pos.value;
    final endPos = tick.pos.value + band.range;

    for (int j = 1; j <= minorCount; j++) {
      final t = j / (minorCount + 1);
      final pos = startPos + (endPos - startPos) * t;
      final p = _axisPointAt(pos);
      final end = Offset(p.dx + normal.dx * len * dir, p.dy + normal.dy * len * dir);
      result.add(Pair(p, end));
    }

    return result;
  }

  @override
  AxisLabelShape? onBuildLabel(axisLabel, scale, range, AxisLabelInfo labelInfo) {
    final label = labelInfo.scaleData;
    final base = _axisPointAt(label.pos);
    final normal = _axisNormal * ((tickLength + axisLabel.padding) * _sideSign(_labelInside(axisLabel)));
    final alignPoint = normal + base;

    return AxisLabelShape(
      labelInfo,
      labelStyle: axisLabelStyle(axisLabel),
      alignPoint: alignPoint,
      align: _labelAlignment(axisLabel),
    );
  }

  @override
  AxisSplitLineShape? onBuildSplitLine(splitLine, scale, range, AxisTickInfo tickInfo) {
    final tick = tickInfo.tick;
    final sa = coord.startAngle;
    final sweep = coord.endAngle - sa;
    final radius = coord.radius.atT(tick.pos);

    if (!splitUseLine) {
      return CurveAxisShape(
        radius: radius,
        startAngle: sa,
        sweepAngle: sweep,
        center: center,
        value: tick,
        dash: splitLine.dash,
      );
    }

    final path = _buildRadiusPath(radius);
    if (path == null) {
      return CurveAxisShape(
        radius: radius,
        startAngle: sa,
        sweepAngle: sweep,
        center: center,
        value: tick,
        dash: splitLine.dash,
      );
    }
    return PathAxisShape(shapePath: path.dashPath(splitLine.dash), value: tick, useStroke: true);
  }

  @override
  AxisSplitAreaShape? onBuildSplitArea(splitArea, scale, range, ScaleBand band) {
    final sa = coord.startAngle;
    final sweep = coord.endAngle - sa;
    final r1 = coord.radius.atT(band.start);
    final r2 = coord.radius.atT(band.end);
    final ir = math.min(r1, r2);
    final or = math.max(r1, r2);
    if ((or - ir) <= 1e-6) {
      return null;
    }

    if (!splitUseLine) {
      return ArcAxisShape(
        arc: Arc(innerRadius: ir, outRadius: or, startAngle: sa, sweepAngle: sweep, center: center),
        value: band,
      );
    }

    final outer = _buildSplitAreaPoints(or);
    final inner = _buildSplitAreaPoints(ir);

    if (outer.length < 3 || inner.length < 3) {
      return ArcAxisShape(
        arc: Arc(innerRadius: ir, outRadius: or, startAngle: sa, sweepAngle: sweep, center: center),
        value: band,
      );
    }

    final path = Path()..fillType = PathFillType.evenOdd;
    path.addPolygon(outer, isFullCircle);
    path.addPolygon(inner.reversed.toList(), isFullCircle);

    if (!isFullCircle) {
      final fix = Path()..moveTo(outer.first.dx, outer.first.dy);
      for (var i = 1; i < outer.length; i++) {
        fix.lineTo(outer[i].dx, outer[i].dy);
      }
      for (var i = inner.length - 1; i >= 0; i--) {
        fix.lineTo(inner[i].dx, inner[i].dy);
      }
      fix.close();
      return PathAxisShape(shapePath: fix, value: band, useStroke: false);
    }

    return PathAxisShape(shapePath: path, value: band, useStroke: false);
  }

  @override
  Text2? onBuildAxisTitle(Scale scale, NormalizedRange range) {
    final axisTitle = axisSpec.title;
    if (axisTitle == null || axisTitle.name.isEmpty) {
      return null;
    }
    final t = axisTitleAlignT(axisTitle);
    final base = _axisPointAt(t);
    final normal = _axisNormal * axisTitle.nameGap;
    final point = base + normal;
    return buildAxisName(axisTitle, point, _radiusNameAlignment());
  }

  Alignment _radiusNameAlignment() {
    final v = _axisNormal;

    double ax = 0.0;
    double ay = 0.0;

    if (v.dx > 0.1) {
      ax = -1.0;
    } else if (v.dx < -0.1) {
      ax = 1.0;
    }

    if (v.dy > 0.1) {
      ay = -1.0;
    } else if (v.dy < -0.1) {
      ay = 1.0;
    }

    return Alignment(ax, ay);
  }
}
