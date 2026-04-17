import 'package:graviz/graviz.dart';

class Calendar extends Coord {
  final AxisDir axis;
  final Pair<DateTime, DateTime> range;
  final bool sunFirst;

  //日历每格框的大小，可设置单值或数组
  //第一个元素是宽 第二个元素是高
  //支持设置自适应(为空则为自适应)
  //默认为高宽均为20
  final List<double?> cellSize;
  final SplitLine? splitLine;
  final PaintStyle? borderStyle;
  final PaintStyle? gridLineStyle;

  Calendar({
    required this.range,
    this.axis = AxisDir.horizontal,
    this.sunFirst = true,
    this.cellSize = const [20, 20],
    this.splitLine,
    this.borderStyle,
    this.gridLineStyle,
    super.toolTip,
    super.background,
    super.id,
    super.transform,
    super.axisStyles,
    super.brush,
    super.flingBehavior,
    super.padding,
    super.width,
    super.height,
    super.round,
  });

  @override
  CoordType get type => CoordType.calendar;

  @override
  CoordView<Coord> asCoordView(Context context) => CalendarCoordView(context, this);

  @override
  Coord copyWith({required String id}) {
    return Calendar(
      id: id,
      range: range,
      axis: axis,
      sunFirst: sunFirst,
      cellSize: cellSize,
      splitLine: splitLine,
      borderStyle: borderStyle,
      gridLineStyle: gridLineStyle,
      toolTip: toolTip,
      background: background,
      transform: transform,
      axisStyles: axisStyles,
      brush: brush,
      flingBehavior: flingBehavior,
      padding: padding,
      width: width,
      height: height,
      round: round,
    );
  }
}
