import 'package:flutter/gestures.dart';
import 'package:graviz/graviz.dart';

enum GestureType {
  point,
  tap,
  doubleTap,
  longPressStart,
  longPressMove,
  longPressEnd,
  scrollStart,
  scrollMove,
  scrollEnd,
  zoomStart,
  zoomUpdate,
  zoomEnd,
  hoverStart,
  hoverMove,
  hoverEnd,
}

final class GestureEvent extends ChartEvent {
  final GestureType type;
  final PointerEvent rawEvent;
  final Velocity velocity;
  final Offset? _delta;

  final Offset focalPoint;
  final double scale;
  final double rotation;

  GestureEvent({
    required this.type,
    required this.rawEvent,
    this.velocity = Velocity.zero,
    Offset? delta,
    this.focalPoint = Offset.zero,
    this.scale = 1,
    this.rotation = 0,
  }) : _delta = delta,
       super(source: EventSource.userInput);

  Offset get position => rawEvent.localPosition;

  Offset get screenPosition => rawEvent.position;

  Offset get localDelta => _delta ?? rawEvent.localDelta;

  Offset get delta => _delta ?? rawEvent.delta;
}
