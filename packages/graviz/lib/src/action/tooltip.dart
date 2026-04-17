import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart';

enum TooltipOp {
  show,
  move,
  hide,
  update,
  pin,
  unpin,
}

class TooltipEvent extends ChartEvent {
  final TooltipOp op;
  final Offset position;
  final String tooltipId;
  final List<TooltipItem> items;
  final Rect? anchorBounds;
  final Offset? anchorPosition;

  TooltipEvent({
    required this.op,
    required this.tooltipId,
    this.position = Offset.zero,
    this.items = const [],
    this.anchorBounds,
    this.anchorPosition,
    super.bubbles,
    super.cancelable,
  }) : super(source: EventSource.program);
}

/// 当menu为空则为隐藏，不为空则为显示
class TooltipAction implements ChartAction {
  final TooltipMenu? menu;
  const TooltipAction({required this.menu});
}
