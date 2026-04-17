import 'dart:ui';

import 'package:graviz/graviz.dart';

enum BrushOp { start, update, end, clear, filter }

class BrushEvent extends ChartEvent {
  final BrushOp op;
  final Brush brush;
  final Rect? globalRect;

  BrushEvent({
    required this.op,
    required super.source,
    required this.brush,
    this.globalRect,
    super.bubbles,
    super.cancelable,
  });
}

class BrushAction implements ChartAction {
  final CoordView coord;
  final BrushOp op;
  final Brush brush;
  final Rect globalRect;
  final bool notifyEvent;

  BrushAction({
    required this.globalRect,
    required this.coord,
    required this.op,
    required this.brush,
    this.notifyEvent = true,
  });
}
