import 'dart:ui';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class Helix extends BasicPolar {
  /// 螺旋轨迹法线方向的带宽。
  /// 如果为 0，会按相邻圈间距自动推导一个保守值。
  final double thickness;

  /// 是否让 y=0.5 对齐在轨迹中心。
  /// true: y in `[0,1]` -> offset in `[-th/2, +th/2]`
  /// false: y in `[0,1]` -> offset in `[0, th]`
  final bool centerBand;

  /// 近似螺旋曲线时每一圈的采样数。
  final int samplesPerTurn;

  Helix({
    this.thickness = 0,
    this.centerBand = true,
    this.samplesPerTurn = 96,
    super.centerX,
    super.centerY,
    super.innerRadius,
    super.outerRadius,
    super.startAngle,
    super.sweepAngle,
    super.silent = true,
    super.brush,
    super.toolTip,
    super.background,
    super.axisStyles,
    super.padding,
    super.width,
    super.height,
    super.id,
    super.transform,
    super.clampSize,
    super.flingBehavior,
    super.radiusAxisAngle,
    super.round,
    super.splitUseLine,
  }) : super();

  @override
  CoordType get type => CoordType.helix;

  @override
  CoordView<Coord> asCoordView(Context context) => HelixCoordView(context, this);

  @override
  Coord copyWith({required String id}) {
    return Helix(
      id: id,
      thickness: thickness,
      centerBand: centerBand,
      samplesPerTurn: samplesPerTurn,
      centerX: centerX,
      centerY: centerY,
      innerRadius: innerRadius,
      outerRadius: outerRadius,
      startAngle: startAngle,
      sweepAngle: sweepAngle,
      silent: silent,
      brush: brush,
      toolTip: toolTip,
      background: background,
      axisStyles: axisStyles,
      padding: padding,
      width: width,
      height: height,
      transform: transform,
      clampSize: clampSize,
      flingBehavior: flingBehavior,
      radiusAxisAngle: radiusAxisAngle,
      round: round,
      splitUseLine: splitUseLine,
    );
  }
}

final class HelixSample {
  final double t;
  final double angle;
  final double radius;
  final Offset point;
  final Offset tangent;
  final Offset normal;

  const HelixSample(this.t, this.angle, this.radius, this.point, this.tangent, this.normal);
}
