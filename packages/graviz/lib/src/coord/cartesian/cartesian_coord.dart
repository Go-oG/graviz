import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class Cartesian extends Coord {
  final bool containLabel;

  /// 是否交换逻辑横纵轴对应的屏幕方向
  final bool transposed;

  /// 是否同步同维度连续坐标轴刻度位置
  final bool syncAxisTicks;

  ///配置缩略轴或滚动条
  final List<SliderSpec> sliders;

  Cartesian({
    this.containLabel = false,
    this.transposed = false,
    this.syncAxisTicks = false,
    this.sliders = const [],
    super.axisStyles,
    super.flingBehavior,
    super.brush,
    super.toolTip,
    super.background,
    super.id,
    super.padding = const EdgeInsets.fromLTRB(16, 16, 16, 16),
    super.width,
    super.height,
    super.transform,
    super.round,
  });

  @override
  CoordType get type => CoordType.grid;

  @override
  bool get isTransposed => transposed;

  @override
  CoordView<Coord> asCoordView(Context context) => GridCoordView(context, this);

  @override
  Coord copyWith({required String id}) {
    return Cartesian(
      id: id,
      containLabel: containLabel,
      transposed: transposed,
      syncAxisTicks: syncAxisTicks,
      sliders: sliders,
      axisStyles: axisStyles,
      flingBehavior: flingBehavior,
      brush: brush,
      toolTip: toolTip,
      background: background,
      padding: padding,
      width: width,
      height: height,
      transform: transform,
      round: round,
    );
  }
}
