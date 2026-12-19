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

  factory Cartesian.noAxes({
    String? id,
    EdgeInsets padding = EdgeInsets.zero,
    bool transposed = false,
    Color? background,
    SizeParams width = const SizeParams.match(),
    SizeParams height = const SizeParams.match(),
  }) {
    return Cartesian(
      id: id,
      padding: padding,
      transposed: transposed,
      background: background,
      width: width,
      height: height,
      axisStyles: noneAxes,
    );
  }

  factory Cartesian.axes({
    String? id,
    String? xTitle,
    String? yTitle,
    FormatterFun? xFormat,
    FormatterFun? yFormat,
    bool xGrid = false,
    bool yGrid = true,
    bool showTicks = true,
    bool transposed = false,
    SplitLine? gridStyle,
    LabelStyle? labelStyle,
    LabelStyle? titleStyle,
    List<SliderSpec> sliders = const [],
    EdgeInsets padding = const EdgeInsets.fromLTRB(16, 16, 16, 16),
    Color? background,
  }) {
    final resolvedGrid = gridStyle ?? SplitLine.dashed();
    final tick = showTicks ? const AxisTick() : null;
    return Cartesian(
      id: id,
      transposed: transposed,
      sliders: sliders,
      padding: padding,
      background: background,
      axisStyles: [
        AxisSpec.ofX(
          title: xTitle == null
              ? null
              : AxisTitle(xTitle, align: Align.center, labelStyle: titleStyle ?? const LabelStyle()),
          label: AxisLabel(style: labelStyle, formatter: xFormat),
          tick: tick,
          splitLine: xGrid ? resolvedGrid : null,
        ),
        AxisSpec.ofY(
          title: yTitle == null ? null : AxisTitle.ofY(yTitle, labelStyle: titleStyle ?? const LabelStyle()),
          label: AxisLabel(style: labelStyle, formatter: yFormat),
          tick: tick,
          splitLine: yGrid ? resolvedGrid : null,
        ),
      ],
    );
  }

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
