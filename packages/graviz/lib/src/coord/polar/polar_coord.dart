import 'package:graviz/graviz.dart';

class Polar extends BasicPolar {
  Polar({
    super.transposed,
    super.centerX,
    super.centerY,
    super.innerRadius,
    super.outerRadius,
    super.startAngle,
    super.sweepAngle,
    super.silent,
    super.splitUseLine,
    super.radiusAxisAngle,
    super.clampSize,
    super.round,
    super.brush,
    super.toolTip,
    super.background,
    super.axisStyles,
    super.padding,
    super.width,
    super.height,
    super.id,
    super.transform,
    super.flingBehavior,
  });

  @override
  CoordType get type => CoordType.polar;

  @override
  CoordView<Coord> asCoordView(Context context) => PolarCoordView(context, this);

  @override
  Coord copyWith({required String id}) {
    return Polar(
      id: id,
      transposed: transposed,
      centerX: centerX,
      centerY: centerY,
      innerRadius: innerRadius,
      outerRadius: outerRadius,
      startAngle: startAngle,
      sweepAngle: sweepAngle,
      silent: silent,
      splitUseLine: splitUseLine,
      radiusAxisAngle: radiusAxisAngle,
      clampSize: clampSize,
      round: round,
      brush: brush,
      toolTip: toolTip,
      background: background,
      axisStyles: axisStyles,
      padding: padding,
      width: width,
      height: height,
      transform: transform,
      flingBehavior: flingBehavior,
    );
  }
}

class PolarCoordView extends BasicPolarView<Polar> {
  PolarCoordView(super.context, super.coord);
}
