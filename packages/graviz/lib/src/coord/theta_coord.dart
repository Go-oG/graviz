import 'package:graviz/graviz.dart';

/// 默认转置的特殊极坐标系，映射到半径的维度始终返回完整范围
class Theta extends BasicPolar {
  Theta({
    super.transposed = true,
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
  CoordType get type => CoordType.theta;

  @override
  CoordView<Coord> asCoordView(Context context) => ThetaCoordView(context, this);

  @override
  Coord copyWith({required String id}) {
    return Theta(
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

class ThetaCoordView extends BasicPolarView<Theta> {
  ThetaCoordView(super.context, super.coord);

  @override
  NormalizedRange resolveNormalizedRange(ScaleBinding encoder, Normalized start, Normalized end) {
    if (visualAxisOfBinding(encoder) == AxisDim.radius) {
      return NormalizedRange.full;
    }
    return super.resolveNormalizedRange(encoder, start, end);
  }
}
