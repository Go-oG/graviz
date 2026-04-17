import 'dart:ui';

import 'package:graviz/graviz.dart';

class SliderEvent extends ChartEvent {
  final SliderActionContext details;

  SliderEvent({required this.details})
    : super(source: details.phase == SliderActionPhase.initial ? EventSource.program : EventSource.userInput);

  SliderSpec get spec => details.spec;

  Coord get coord => details.coord;

  SliderState get state => details.state;

  SliderActionPhase get actionPhase => details.phase;

  SliderPart get part => details.part;

  NormalizedRange get targetRange => details.targetRange;

  Offset get localPosition => details.localPosition;
}

abstract interface class SliderActionBuilder {
  const SliderActionBuilder();

  ChartAction? build(SliderActionContext details);
}

class DefaultSliderActionBuilder implements SliderActionBuilder {
  const DefaultSliderActionBuilder();

  @override
  ChartAction? build(SliderActionContext details) {
    if (details.phase == SliderActionPhase.end) {
      return null;
    }
    final initial = details.phase == SliderActionPhase.initial;
    return SliderFilterAction(
      coord: details.coord,
      direction: details.spec.direction,
      range: details.targetRange,
      nativeEvent: !initial,
      initValue: initial,
    );
  }
}
