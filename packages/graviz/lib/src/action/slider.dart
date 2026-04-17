import 'package:graviz/graviz.dart';

class SliderFilterAction implements ChartAction {
  final Coord? coord;
  final AxisDim direction;
  final NormalizedRange range;
  final bool nativeEvent;
  final bool initValue;
  final bool transposed;

  const SliderFilterAction({
    this.coord,
    required this.direction,
    required this.range,
    this.nativeEvent = true,
    this.initValue = false,
    this.transposed = false,
  });
}

class SliderFilterEvent extends ChartEvent {
  final Coord coord;
  final AxisDim direction;
  final NormalizedRange range;
  final bool nativeEvent;
  final bool initValue;

  SliderFilterEvent({
    required this.coord,
    required this.direction,
    required this.range,
    required this.nativeEvent,
    required this.initValue,
  }) : super(source: nativeEvent ? EventSource.userInput : EventSource.interaction);
}
