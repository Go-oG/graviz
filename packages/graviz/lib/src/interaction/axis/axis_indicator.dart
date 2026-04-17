import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

class AxisIndicatorInteraction extends Interaction {
  final List<Indicator> indicators;

  AxisIndicatorInteraction({super.enable = true, required this.indicators, super.events = const [TriggerEvent.hover]});

  CoordView? _lastView;
  Offset? _lastPosition;
  late final FrameCoalescer<(Context, Offset)> _updateCoalescer = FrameCoalescer(
    callback: (payload) {
      if (isDisposed || !enable) return;
      _updateByGlobalOffset(payload.$1, payload.$2);
    },
  );

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled) {
      _updateCoalescer.cancel();
      if (hasContext && !context.actionDispatcher.isDisposed) {
        clearState(context);
      } else {
        _lastView = null;
        _lastPosition = null;
      }
    }
  }

  @override
  void onDetach(Context context) {
    _updateCoalescer.cancel();
    if (_lastView != null && hasContext && !context.actionDispatcher.isDisposed) {
      clearState(context);
    }
    _lastView = null;
    _lastPosition = null;
    super.onDetach(context);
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
    if (identical(_lastView, coord) && _lastPosition == globalOffset) {
      return;
    }
    if (!identical(_lastView, coord)) {
      clearState(c);
    }
    _lastView = coord;
    _lastPosition = globalOffset;
    final action = CoordIndicatorAction.show(coord: coord.coord, config: indicators, position: globalOffset);
    c.dispatchAction(c, action);
  }

  void clearState(Context c) {
    final view = _lastView;
    _lastView = null;
    _lastPosition = null;
    if (view == null) {
      return;
    }
    final action = CoordIndicatorAction.hide(coord: view.coord);
    c.dispatchAction(c, action);
  }
}
