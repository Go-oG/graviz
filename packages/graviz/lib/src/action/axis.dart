
import 'package:graviz/graviz.dart';

enum AxisOp {
  labelClick,
  tickClick,
  titleClick,
  rangeChange,
  scaleChange;
}

class AxisEvent extends ChartEvent {
  final AxisOp op;
  final AxisView axis;
  final Viewport viewport;

  //ScaleTick or ScaleLabel or Title
  final Object? opData;

  AxisEvent({
    required this.op,
    required this.axis,
    required this.viewport,
    this.opData,
    super.bubbles,
    super.cancelable,
  }) : super(source: EventSource.program);
}
