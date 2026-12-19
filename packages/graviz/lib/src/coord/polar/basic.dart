import 'dart:math' as math;
import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz/src/coord/window_zoom.dart';

abstract class BasicPolar extends Coord {
  final bool transposed;
  final bool silent;
  final Num centerX;
  final Num centerY;
  final Num innerRadius;
  final Num outerRadius;

  final Angle startAngle;
  final Angle sweepAngle;

  ///半径轴的角度
  final Angle? radiusAxisAngle;
  final bool splitUseLine;
  final bool clampSize;

  BasicPolar({
    this.transposed = false,
    this.centerX = const Num.percent(0.5),
    this.centerY = const Num.percent(0.5),
    this.innerRadius = Num.zero,
    this.outerRadius = const Num.percent(0.8),
    this.startAngle = const Angle.degrees(-90),
    this.sweepAngle = Angle.full,
    this.radiusAxisAngle,
    this.silent = true,
    this.splitUseLine = false,
    this.clampSize = false,
    super.round,
    super.brush,
    super.toolTip,
    super.background,
    super.axisStyles,
    super.padding = EdgeInsets.zero,
    super.width,
    super.height,
    super.id,
    super.transform,
    super.flingBehavior,
  });

  @override
  bool get isTransposed => transposed;

  Angle get endAngle => startAngle + sweepAngle;
}

abstract class BasicPolarView<T extends BasicPolar> extends CoordView<T> with WindowZoom<T> {
  CoordRadius radius = const CoordRadius(0, 0);

  Offset _coordCenter = Offset.zero;

  BasicPolarView(super.context, super.coord);

  @override
  CoordViewport buildCoordViewport() {
    return ProjectedCoordViewport(x: buildViewport(AxisDim.x), y: buildViewport(AxisDim.y));
  }

  @override
  AxisDim visualAxisOf(AxisDim dataAxis) {
    if (!coord.transposed) {
      return dataAxis;
    }
    return dataAxis.transposed;
  }

  @override
  Offset onPixelPosOf(ScaleBinding xBinding, double x, ScaleBinding yBinding, double y) {
    final xPixel = onPixelOf(xBinding, x);
    final yPixel = onPixelOf(yBinding, y);
    final xIsAngle = visualAxisOfBinding(xBinding) == AxisDim.angle;
    final angle = (xIsAngle ? xPixel : yPixel).asRadians;
    final radius = xIsAngle ? yPixel : xPixel;
    return CoordUtil.circlePoint(radius, angle, center: coordCenter);
  }

  @override
  double onPixelOf(ScaleBinding binding, double normalizedV) {
    if (visualAxisOfBinding(binding) == AxisDim.angle) {
      return angleAt(normalizedV);
    }
    return radius.atT(normalizedV);
  }

  Angle angleAt(double t) => coord.startAngle + coord.sweepAngle * t;

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final w = widthSpec.size;
    final h = heightSpec.size;
    final childWidthSpec = MeasureSpec.exactly(w);
    final childHeightSpec = MeasureSpec.exactly(h);
    for (final child in children) {
      if (child is! MarkView) {
        child.measure(reason, childWidthSpec, childHeightSpec);
      }
    }
    return Size(w, h);
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    final padding = coord.padding;
    final lp = padding.left;
    final tp = padding.top;
    final hp = padding.horizontal;
    final vp = padding.vertical;

    final rw = width - hp;
    final rh = height - vp;
    final axisNameMargin = _axisNameMargin();
    final childSize = max(0.0, min(rw, rh) - axisNameMargin * 2);
    final r = childSize / 2;
    radius = CoordRadius(coord.innerRadius.resolve(r), coord.outerRadius.resolve(r));

    final center = Offset(lp + coord.centerX.resolve(rw), tp + coord.centerY.resolve(rh));
    windowBox = Rect.fromCircle(center: center, radius: radius.outer);
    _coordCenter = center - windowBox.topLeft;

    final markWidthSpec = MeasureSpec.exactly(windowBox.width);
    final markHeightSpec = MeasureSpec.exactly(windowBox.height);
    for (final mark in markViews) {
      mark.measure(reason, markWidthSpec, markHeightSpec);
    }

    viewport.setViewSize(sweepAngle.radians.abs(), radius.length);
    (viewport as ProjectedCoordViewport).setContentViewSize(windowBox.size);

    final childBox = Rect.fromLTWH(windowBox.left, windowBox.top, width, height);

    List<ViewNode> remainChildren = [];

    for (var child in children) {
      if (child is AngleAxisView) {
        child.layout(reason, childBox.left, childBox.top, childBox.right, childBox.bottom);
        continue;
      }
      if (child is RadiusAxisView) {
        child.layout(reason, childBox.left, childBox.top, childBox.right, childBox.bottom);
        continue;
      }
      remainChildren.add(child);
    }

    for (final child in remainChildren) {
      final box = child is MarkView || child is BrushView ? windowBox : childBox;
      child.layout(reason, box.left, box.top, box.right, box.bottom);
    }
  }

  double _axisNameMargin() {
    double margin = 0;
    for (final view in axisViewList) {
      if (view is AngleAxisView) {
        margin = max(margin, view.axisTitleSize(view.axisSpec.title));
      } else if (view is RadiusAxisView) {
        margin = max(margin, view.axisTitleSize(view.axisSpec.title));
      }
    }
    return margin;
  }

  @override
  AxisView onBuildAxisView(ScaleBinding binding) {
    if (visualAxisOfBinding(binding) == AxisDim.angle) {
      return AngleAxisView(context, this, binding);
    }
    return RadiusAxisView(context, this, binding);
  }

  @override
  Boundary? get paintBoundary => RectBoundary.fromCircle(center: coordCenter, radius: radius.outer);

  @override
  Clipper? get clipper {
    return null;
  }

  Offset get coordCenter => _coordCenter;

  Angle get startAngle => coord.startAngle;

  Angle get endAngle => coord.endAngle;

  Angle get sweepAngle => coord.sweepAngle;

  AngleAxisView get firstAngleAxis {
    for (var view in axisViewMap.values) {
      if (view is AngleAxisView) {
        return view;
      }
    }
    throw const IllegalStatusError('not found AngleAxisView');
  }

  /// 角度indicator 画整条射线还是只画到当前 radius
  bool get angleIndicatorUseFullRadius => true;

  @override
  Rect get indicatorVisibleRect => Rect.fromLTWH(0, 0, windowBox.width, windowBox.height);

  @override
  NormalizedOffset? indicatorLocalToNormalized(Offset local) {
    final dx = local.dx - coordCenter.dx;
    final dy = local.dy - coordCenter.dy;
    final rawRadius = sqrt(dx * dx + dy * dy);
    final rawAngle = atan2(dy, dx);
    final angle = _angleToT(rawAngle);
    final radiusT = radius.length <= 0 ? 0.0 : (rawRadius - radius.inner) / radius.length;
    final visual = NormalizedOffset.of(angle, radiusT.clamp(0.0, 1.0));
    final transformed = dataPositionOfVisual(visual);
    final axisList = curIndicatorAxisPair;
    if (axisList == null) {
      return transformed;
    }
    return invertCoordTransform(axisList.first, transformed.dx, axisList.second, transformed.dy);
  }

  @override
  Offset indicatorNormalizedToLocal(NormalizedOffset normalized) {
    final axisList = curIndicatorAxisPair;
    if (axisList == null) {
      final visual = visualPositionOfData(normalized);
      return CoordUtil.circlePoint(radius.atT(visual.dy), angleAt(visual.dx).asRadians, center: coordCenter);
    }
    return pixelPosOf(axisList.first, normalized.dx, axisList.second, normalized.dy);
  }

  @override
  List<IndicatorItem> buildIndicatorItems(ctx, List<IndicatorValue> values) {
    IndicatorValue? radiusValue;
    IndicatorValue? angleValue;
    var showRadius = false;
    var showAngle = false;

    for (final value in values) {
      final kind = value.kind;
      if (visualAxisOf(kind) == AxisDim.radius) {
        radiusValue = value;
        showRadius = value.visible;
      } else {
        angleValue = value;
        showAngle = value.visible;
      }
    }
    if (radiusValue == null || angleValue == null) {
      return const [];
    }
    final radiusPx = radius.atT(radiusValue.value);
    final angleRad = angleAt(angleValue.value);

    final items = <IndicatorItem>[];

    if (showRadius) {
      final text = formatIndicatorText(radiusValue, ctx);

      final labelPoint = CoordUtil.circlePoint(radiusPx, angleRad.asRadians, center: coordCenter);
      final radiusShape = _radiusIndicatorShape(radiusPx, ctx.config.dash);
      items.add(
        IndicatorItem(
          kind: radiusValue.kind,
          visible: true,
          shapes: [StyledShape(shape: radiusShape, style: ctx.config.style)],
          labels: text == null
              ? const []
              : [
                  buildIndicatorText(
                    text,
                    labelPoint,
                    ctx.config.label,
                    labelAlign: ctx.config.labelAlign,
                    autoAlign: angleRad.asAlignment(),
                  ),
                ],
        ),
      );
    }

    if (showAngle) {
      final text = formatIndicatorText(angleValue, ctx);
      final endRadius = angleIndicatorUseFullRadius ? radius.outer : radiusPx;
      final end = CoordUtil.circlePoint(endRadius, angleRad.asRadians, center: coordCenter);

      items.add(
        IndicatorItem(
          kind: angleValue.kind,
          visible: true,
          shapes: [
            StyledShape(
              shape: LineShape(coordCenter, end, dash: ctx.config.dash),
              style: ctx.config.style,
            ),
          ],
          labels: text == null
              ? const []
              : [
                  buildIndicatorText(
                    text,
                    end,
                    ctx.config.label,
                    labelAlign: ctx.config.labelAlign,
                    autoAlign: angleRad.asAlignment(),
                  ),
                ],
        ),
      );
    }
    return items;
  }

  Shape _radiusIndicatorShape(double radiusPx, List<double> dash) {
    final sweep = sweepAngle.radians;
    if ((sweep.abs() - pi * 2).abs() <= kAccuracy) {
      return CircleShape(center: coordCenter, radius: radiusPx, dash: dash);
    }
    return PathsShape([CurveUtil.fromArc(coordCenter, radiusPx, startAngle, sweepAngle)], dash: dash);
  }

  @override
  String? formatIndicatorText(IndicatorValue value, ctx) {
    final label = lookupScaleLabel(value);
    if (label != null) {
      return super.formatIndicatorText(value, ctx);
    }

    switch (visualAxisOf(value.kind)) {
      case AxisDim.radius:
        return value.value.value.toStringAsFixed(3);
      case AxisDim.angle:
        final degrees = value.value.value * 360.0;
        return '${degrees.toStringAsFixed(1)}°';
    }
  }

  @override
  Size get contentSize => Size.square(radius.outer);

  double _angleToT(double radians) {
    var target = _normalizeAngle(radians);
    final start = _normalizeAngle(startAngle.radians);
    final sweep = sweepAngle.radians;
    if (sweep.abs() <= kAccuracy) {
      return 0.0;
    }

    if (sweep > 0) {
      var diff = target - start;
      while (diff < 0) {
        diff += pi * 2;
      }
      return (diff / sweep.abs()).clamp(0.0, 1.0);
    }

    var diff = start - target;
    while (diff < 0) {
      diff += pi * 2;
    }
    return (diff / sweep.abs()).clamp(0.0, 1.0);
  }

  double _normalizeAngle(double radians) {
    var value = radians % (pi * 2);
    if (value < 0) {
      value += pi * 2;
    }
    return value;
  }
}

final class CoordRadius extends Equatable {
  final double inner;
  final double outer;

  const CoordRadius(this.inner, this.outer);

  double atT(double t) => inner + (outer - inner) * t;

  double get length => outer - inner;

  @override
  List<Object?> get props => [inner, outer];
}

mixin PolarAxisMixin<C extends BasicPolarView> on AxisView<C> {
  @override
  double get projectedZoom {
    final scale = coord.contentScale;
    return math.max(scale.dx, scale.dy);
  }

  Offset get center => coord.coordCenter;

  bool get isFullCircle => coord.sweepAngle.isFull;

  bool get splitUseLine => coord.coord.splitUseLine;

  double axisTitleSize(AxisTitle? title) {
    final size = titleSize(title);
    if (size == Size.zero) {
      return 0;
    }
    return math.max(size.width, size.height) + title!.nameGap;
  }

  double axisTitleDrawRadius(AxisTitle title) {
    return coord.radius.outer + title.nameGap;
  }

  double axisTitleAlignT(AxisTitle title) {
    switch (title.align) {
      case Align.start:
        return 0;
      case Align.center:
        return 0.5;
      case Align.end:
        return 1;
    }
  }

  List<ScaleBand> get angleBands {
    for (var view in coord.axisViewMap.values) {
      if (view is AngleAxisView) {
        final scale = view.axisScale;
        if (scale == null || scale is! BandScale) {
          continue;
        }
        if (coord is PolarCoordView && isPolarFullCircleBandScale(scale, isFullCircle: isFullCircle)) {
          return polarFullCircleBands(scale);
        }
        return ScaleAdapter.bandsOf(scale);
      }
    }
    return [];
  }

  List<double> _buildAngleSlots() {
    return polarAngleBandSlots(angleBands, isFullCircle: isFullCircle);
  }

  List<double> angleSlotsOf(Scale? angleScale, ScaleSpec? angleScaleSpec) {
    if (!splitUseLine) {
      return const [];
    }
    final bandSlots = _buildAngleSlots();
    if (bandSlots.length >= 3) {
      return bandSlots;
    }
    final tickSlots = _angleTickSlots(angleScale, angleScaleSpec);
    if (tickSlots.length >= 3) {
      return tickSlots;
    }
    if (!isFullCircle) {
      return [0.0, 1.0];
    }
    return const [];
  }

  List<double> _angleTickSlots(Scale? angleScale, ScaleSpec? angleScaleSpec) {
    if (angleScale == null) {
      return const [];
    }
    final axisResult = AxisHelper.calculate(
      angleScale,
      const AxisSpec.ofX(splitLine: SplitLine()),
      angleScaleSpec ?? const ScaleSpec(),
      NormalizedRange.full,
      includeBuffer: false,
      projectedZoom: projectedZoom,
    );
    return axisResult.ticks
        .map((e) => normalizePolarAxisSlot(e.tick.pos, isFullCircle: isFullCircle))
        .toList(growable: false);
  }

  double _getAdjustRadius(double radius, double curPos, ScaleBand? band) {
    if (!splitUseLine || band == null || band.start.value == curPos || band.end.value == curPos) {
      return radius;
    }
    final p0 = CoordUtil.circlePoint(radius, coord.angleAt(band.start).asRadians, center: center);
    final p1 = CoordUtil.circlePoint(radius, coord.angleAt(band.end).asRadians, center: center);
    final p = (p0 + p1) / 2;
    return p.distance2(center);
  }

  @protected
  double getAdjustIR(double curPos, ScaleBand? band) => _getAdjustRadius(coord.radius.inner, curPos, band);

  @protected
  double getAdjustOR(double curPos, ScaleBand? band) => _getAdjustRadius(coord.radius.outer, curPos, band);
}
