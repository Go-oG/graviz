import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

class AxisIndicatorInteraction extends Interaction {
  final List<Indicator> indicators;

  AxisIndicatorInteraction({super.enable = true, required this.indicators, super.events = const [TriggerEvent.hover]});

  final _indicatorController = CoordIndicatorController();
  late final _updateCoalescer = createFrameCoalescer<(Context, Offset)>(
    callback: (payload) => _updateByGlobalOffset(payload.$1, payload.$2),
  );

  @override
  void onDeactivate(Context? context) {
    _indicatorController.hide(context);
  }

  @override
  void onHoverStart(Context c, GestureEvent event) => _updateCoalescer.call((c, event.position));

  @override
  void onHoverUpdate(Context c, GestureEvent event) => _updateCoalescer.call((c, event.position));

  @override
  void onHoverEnd(Context c, GestureEvent event) {
    _updateCoalescer.cancel();
    clearState(c);
  }

  @override
  void onLongPressStart(Context c, GestureEvent event) => _updateCoalescer.call((c, event.position));

  @override
  void onLongPressUpdate(Context c, GestureEvent event) => _updateCoalescer.call((c, event.position));

  @override
  void onLongPressEnd(Context c) {
    _updateCoalescer.cancel();
    clearState(c);
  }

  @override
  void onScrollStart(Context c, GestureEvent event) => _updateCoalescer.call((c, event.position));

  @override
  void onScrollUpdate(Context c, GestureEvent event) => _updateCoalescer.call((c, event.position));

  @override
  void onScrollEnd(Context c, GestureEvent event) {
    _updateCoalescer.cancel();
    clearState(c);
  }

  @override
  void onTap(Context c, GestureEvent event) {
    _updateCoalescer.cancel();
    _updateByGlobalOffset(c, event.position);
  }

  void _updateByGlobalOffset(Context c, Offset globalOffset) {
    final coord = findTopCoord(c, globalOffset, useContainerBox: true);
    if (coord == null) {
      clearState(c);
      return;
    }
    _indicatorController.show(c, coord, indicators, globalOffset);
  }

  void clearState(Context c) => _indicatorController.hide(c);
}
